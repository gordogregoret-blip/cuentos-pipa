"""Emparejado de tiempos de whisper con las palabras del texto (motor qwen)."""
from engines import match_timings


def test_exact_match_keeps_text_words_and_times():
    out = match_timings(["¡Crac!", "El", "huevo"], [(" Crac", 0.0, 0.4), (" el", 0.5, 0.6), (" huevo.", 0.6, 1.0)])
    assert [o["w"] for o in out] == ["¡Crac!", "El", "huevo"]
    assert out[2]["t0"] == 0.6 and out[2]["t1"] == 1.0


def test_missing_word_fills_gap_between_neighbours():
    out = match_timings(["Pipa", "muy", "contenta", "canta"],
                        [("Pipa", 0.0, 0.3), ("contenta", 0.6, 1.0), ("canta", 1.1, 1.4)])
    assert out[1]["t0"] == 0.3 and out[1]["t1"] == 0.6
    assert all(o["t1"] >= o["t0"] for o in out)


def test_too_few_matches_gives_none():
    assert match_timings(["uno", "dos", "tres", "cuatro"], [("otra", 0.0, 1.0)]) is None


def test_accents_and_case_are_ignored():
    out = match_timings(["Árbol"], [("arbol", 0.2, 0.7)])
    assert out == [{"w": "Árbol", "t0": 0.2, "t1": 0.7}]
