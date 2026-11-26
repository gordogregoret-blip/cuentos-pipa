"""Motores de voz. Cada uno escribe un WAV y devuelve tiempos por palabra o None.

- kokoro: Kokoro-82M (Apache-2.0), voz `ef_dora` con fonemas de español latinoamericano (es-419). Necesita `pip install kokoro soundfile`
  y `espeak-ng` instalado en el sistema.
- piper: Piper (MIT) con voces es_MX (`es_MX-claude-high`, `es_MX-ald-medium`).
  Necesita `pip install piper-tts` y el modelo .onnx (+ .onnx.json).
- placeholder: silencio con la duración estimada por sílabas (para probar sin motor).
"""
from __future__ import annotations

import subprocess
import wave
from pathlib import Path

import syllables


class Engine:
    name = ""

    def synth(self, text: str, wav_path: Path) -> list[dict] | None:
        raise NotImplementedError


class PlaceholderEngine(Engine):
    name = "placeholder"

    def synth(self, text, wav_path):
        words = text.split()
        dur = syllables.natural_duration(words)
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "lavfi", "-i",
                        "anullsrc=r=24000:cl=mono", "-t", f"{dur:.3f}", str(wav_path)], check=True)
        return syllables.estimate_timings(words)


class PiperEngine(Engine):
    name = "piper"

    def __init__(self, model: str, speed: float = 1.0):
        from piper import PiperVoice, SynthesisConfig  # import tardío: solo en la PC del autor
        self.voice = PiperVoice.load(model)
        self.config = SynthesisConfig(length_scale=1.0 / speed, noise_scale=0.5, noise_w_scale=0.6)

    def synth(self, text, wav_path):
        with wave.open(str(wav_path), "wb") as wf:
            self.voice.synthesize_wav(text, wf, syn_config=self.config)
        return None


class KokoroEngine(Engine):
    name = "kokoro"

    def __init__(self, voice: str = "ef_dora", speed: float = 1.0):
        from kokoro import KPipeline  # import tardío
        from misaki import espeak
        self.pipe = KPipeline(lang_code="e", repo_id="hexgrad/Kokoro-82M")
        # Español latinoamericano (seseo): sin esto espeak usa el castellano de España (θ).
        self.pipe.g2p = espeak.EspeakG2P(language="es-419")
        self.voice = voice
        self.speed = speed

    def synth(self, text, wav_path):
        import numpy as np
        import soundfile as sf
        chunks, timings, offset = [], [], 0.0
        for result in self.pipe(text, voice=self.voice, speed=self.speed):
            audio = result.audio.numpy() if hasattr(result.audio, "numpy") else np.asarray(result.audio)
            for tok in (result.tokens or []):
                if getattr(tok, "start_ts", None) is not None and tok.text.strip():
                    timings.append({"w": tok.text, "t0": offset + tok.start_ts, "t1": offset + tok.end_ts})
            chunks.append(audio)
            offset += len(audio) / 24000
        sf.write(str(wav_path), np.concatenate(chunks), 24000)
        words = text.split()
        # Kokoro solo da tiempos fiables en inglés: si no coinciden con las palabras, se estiman.
        if len(timings) == len(words):
            for t, w in zip(timings, words):
                t["w"] = w
            return timings
        return None


NARRATOR_DESIGN = (
    "Narradora de cuentos infantiles, mujer joven y cálida, español latinoamericano neutro, "
    "voz sonriente y expresiva, ritmo pausado y claro, con suspenso suave y alegría al contar, "
    "como una actriz de audiolibros para chicos."
)
NARRATOR_REF_TEXT = (
    "Había una vez, en un pueblo lleno de colores, una pajarita muy curiosa. "
    "¿Y saben qué encontró una mañana? ¡Un huevo que brillaba!"
)


class QwenEngine(Engine):
    """Qwen3-TTS (Apache-2.0). Una voz narradora diseñada por descripción y luego
    clonada para que todas las frases suenen con la misma persona. Los tiempos
    por palabra salen de alinear el audio con faster-whisper (MIT)."""

    name = "qwen"

    def __init__(self, ref_wav: str | None = None, speed: float = 1.0):
        import torch
        from qwen_tts import Qwen3TTSModel  # import tardío: solo en la PC del autor
        self.torch = torch
        self.ref = Path(ref_wav) if ref_wav else Path(__file__).with_name("voices") / "narradora.wav"
        if not self.ref.exists():
            self._design_reference()
        self.model = Qwen3TTSModel.from_pretrained(
            "Qwen/Qwen3-TTS-12Hz-1.7B-Base", device_map="cuda:0", dtype=torch.bfloat16)
        self._aligner = None

    def _design_reference(self):
        import soundfile as sf
        from qwen_tts import Qwen3TTSModel
        design = Qwen3TTSModel.from_pretrained(
            "Qwen/Qwen3-TTS-12Hz-1.7B-VoiceDesign", device_map="cuda:0", dtype=self.torch.bfloat16)
        wavs, sr = design.generate_voice_design(text=NARRATOR_REF_TEXT, language="Spanish",
                                                instruct=NARRATOR_DESIGN)
        self.ref.parent.mkdir(parents=True, exist_ok=True)
        sf.write(str(self.ref), wavs[0], sr)
        del design
        self.torch.cuda.empty_cache()

    def synth(self, text, wav_path):
        import soundfile as sf
        wavs, sr = self.model.generate_voice_clone(
            text=text, language="Spanish", ref_audio=str(self.ref), ref_text=NARRATOR_REF_TEXT)
        sf.write(str(wav_path), wavs[0], sr)
        return self.align(text, wav_path)

    def align(self, text: str, wav_path: Path) -> list[dict] | None:
        """Tiempos por palabra del texto original, tomados de whisper y emparejados
        en orden; si no se pueden emparejar todas, None (se estiman por sílabas)."""
        try:
            import numpy as np
            import soundfile as sf
            from scipy.signal import resample_poly
            if self._aligner is None:
                import os
                # ctranslate2 (faster-whisper) usa las DLL de CUDA que ya trae PyTorch.
                if hasattr(os, "add_dll_directory"):
                    os.add_dll_directory(str(Path(self.torch.__file__).parent / "lib"))
                from faster_whisper import WhisperModel
                self._aligner = WhisperModel("small", device="cuda", compute_type="float16")
            # Se le pasa el audio ya cargado (16 kHz mono): evita el decodificador de PyAV.
            audio, sr = sf.read(str(wav_path), dtype="float32")
            if audio.ndim > 1:
                audio = audio.mean(axis=1)
            if sr != 16000:
                audio = resample_poly(audio, 16000, sr).astype(np.float32)
            segs, _ = self._aligner.transcribe(audio, language="es", word_timestamps=True)
            heard = [w for s in segs for w in (s.words or [])]
            return match_timings(text.split(), [(w.word, w.start, w.end) for w in heard])
        except Exception as e:  # sin alineación, tts.py estima los tiempos por sílabas
            print(f"    (alineación no disponible: {e})", flush=True)
            return None


def _norm(w: str) -> str:
    import unicodedata
    w = unicodedata.normalize("NFD", w.lower())
    return "".join(c for c in w if c.isalnum())


def match_timings(words: list[str], heard: list[tuple[str, float, float]]) -> list[dict] | None:
    """Empareja las palabras del texto con las oídas (en orden, tolerando que
    whisper una o parta alguna). Las que no aparezcan toman el hueco entre vecinas."""
    import difflib
    a = [_norm(w) for w in words]
    b = [_norm(h[0]) for h in heard]
    if not heard:
        return None
    times: list[tuple[float, float] | None] = [None] * len(words)
    for blk in difflib.SequenceMatcher(None, a, b, autojunk=False).get_matching_blocks():
        for k in range(blk.size):
            _, t0, t1 = heard[blk.b + k]
            times[blk.a + k] = (t0, t1)
    if sum(t is not None for t in times) < 0.6 * len(words):
        return None
    out, last = [], 0.0
    for i, w in enumerate(words):
        if times[i] is None:
            nxt = next((t[0] for t in times[i + 1:] if t), last + 0.3)
            times[i] = (last, max(last, nxt))
        t0, t1 = times[i]
        out.append({"w": w, "t0": round(t0, 3), "t1": round(t1, 3)})
        last = t1
    return out


def make(name: str, voice: str | None, speed: float) -> Engine:
    if name == "qwen":
        return QwenEngine(voice, speed)
    if name == "placeholder":
        return PlaceholderEngine()
    if name == "piper":
        return PiperEngine(voice or str(Path.home() / "voices" / "es_MX-claude-high.onnx"), speed)
    if name == "kokoro":
        return KokoroEngine(voice or "ef_dora", speed)
    raise ValueError(name)
