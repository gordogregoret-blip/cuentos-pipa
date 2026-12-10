"""Tests del validador de cuentos (tools/validate.py)."""
import json
import shutil
from pathlib import Path

import pytest

import validate

ROOT = Path(__file__).resolve().parents[2]
MINI = ROOT / "test" / "fixtures" / "stories" / "mini"


@pytest.fixture
def story_dir(tmp_path: Path) -> Path:
    """Copia del cuento mínimo con todos los archivos que el validador espera."""
    dest = tmp_path / "mini"
    shutil.copytree(MINI, dest)
    story = json.loads((dest / "story.json").read_text(encoding="utf-8"))
    for rel in validate.required_files(story):
        f = dest / rel
        if not f.exists():
            f.parent.mkdir(parents=True, exist_ok=True)
            f.write_bytes(b"x")
    return dest


def load(d: Path) -> dict:
    return json.loads((d / "story.json").read_text(encoding="utf-8"))


def save(d: Path, story: dict) -> None:
    (d / "story.json").write_text(json.dumps(story, ensure_ascii=False), encoding="utf-8")


def errors_with(story_dir: Path, mutate) -> list[str]:
    s = load(story_dir)
    mutate(s)
    save(story_dir, s)
    return validate.validate_story(story_dir)


def test_valid_story_has_no_errors(story_dir):
    assert validate.validate_story(story_dir) == []


def test_schema_violation_is_reported(story_dir):
    errs = errors_with(story_dir, lambda s: s["pages"]["p1"]["text"].pop("cuento"))
    assert any("esquema" in e and "cuento" in e for e in errs)


def test_unreachable_page(story_dir):
    def m(s):
        s["pages"]["suelta"] = dict(s["pages"]["a6"])
    errs = errors_with(story_dir, m)
    assert any("suelta" in e and "inalcanzable" in e for e in errs)


def test_cycle_never_reaches_end(story_dir):
    def m(s):
        s["pages"]["a5"]["next"] = "p2"
    errs = errors_with(story_dir, m)
    assert any("ciclo" in e for e in errs)


def test_decision_needs_exactly_two_options(story_dir):
    def m(s):
        opts = s["pages"]["p2"]["decision"]["options"]
        opts.append(dict(opts[0]))
    errs = errors_with(story_dir, m)
    assert any("p2" in e and "2 opciones" in e for e in errs)


@pytest.mark.parametrize("n", [2, 6])
def test_tappable_count_between_3_and_5(story_dir, n):
    def m(s):
        taps = s["pages"]["p1"]["tappables"]
        while len(taps) < n:
            t = dict(taps[0])
            t["id"] = f"extra{len(taps)}"
            taps.append(t)
        del taps[n:]
    errs = errors_with(story_dir, m)
    assert any("p1" in e and "tocables" in e for e in errs)


def test_missing_background_file(story_dir):
    (story_dir / "art" / "fondo.svg").unlink()
    errs = validate.validate_story(story_dir)
    assert any("art/fondo.svg" in e for e in errs)


def test_missing_voice_file_by_convention(story_dir):
    (story_dir / "vo" / "p1_aventura.ogg").unlink()
    errs = validate.validate_story(story_dir)
    assert any("vo/p1_aventura.ogg" in e for e in errs)


def test_link_to_missing_page(story_dir):
    errs = errors_with(story_dir, lambda s: s["pages"]["p1"].__setitem__("next", "nada"))
    assert any("nada" in e and "no existe" in e for e in errs)


def test_secret_flag_nobody_sets(story_dir):
    errs = errors_with(story_dir, lambda s: s["secret"]["requires"].append("huella_9"))
    assert any("huella_9" in e for e in errs)


def test_path_reaching_closing_without_ending(story_dir):
    def m(s):
        s["pages"]["a5"]["next"] = "p7"
    errs = errors_with(story_dir, m)
    assert any("a5" in e and "final" in e for e in errs)


def test_preview_allows_open_end(story_dir):
    def m(s):
        s["preview"] = True
        s.pop("secret")
        s["pages"] = {"p1": s["pages"]["p1"]}
        s["pages"]["p1"]["next"] = None
    assert errors_with(story_dir, m) == []


def test_mermaid_tree(story_dir):
    tree = validate.mermaid(load(story_dir))
    assert tree.startswith("flowchart TD")
    assert "p1 --> p2" in tree
    assert 'p2 -->|"Ir por el río"| a5' in tree
    assert "a5 -.->|secreto| s6" in tree


def test_cli_writes_trees_and_exit_code(story_dir, tmp_path):
    trees = tmp_path / "trees"
    assert validate.main([str(story_dir.parent), "--trees", str(trees)]) == 0
    assert (trees / "mini.md").read_text(encoding="utf-8").startswith("# Árbol de")
    (story_dir / "art" / "fondo.svg").unlink()
    assert validate.main([str(story_dir.parent)]) == 1


def test_check_trees_detects_stale(story_dir, tmp_path):
    trees = tmp_path / "trees"
    validate.main([str(story_dir.parent), "--trees", str(trees)])
    assert validate.main([str(story_dir.parent), "--trees", str(trees), "--check-trees"]) == 0
    (trees / "mini.md").write_text("viejo", encoding="utf-8")
    assert validate.main([str(story_dir.parent), "--trees", str(trees), "--check-trees"]) == 1


# ---------------------------------------------------------------- cues

def _set_cues(cues):
    def mutate(s):
        s["pages"]["p1"]["cues"] = cues
    return mutate


def test_cue_with_unknown_actor_is_an_error(story_dir):
    cues = [{"at": 0.5, "do": [{"actor": "nadie", "action": "jump"}]}]
    errs = errors_with(story_dir, _set_cues(cues))
    assert any("nadie" in e for e in errs)


def test_cue_without_at_fails_schema(story_dir):
    cues = [{"on": "plaza", "do": [{"actor": "pipa", "action": "jump"}]}]
    errs = errors_with(story_dir, _set_cues(cues))
    assert any(e.startswith("esquema:") for e in errs)


def test_cue_with_unknown_action_fails_schema(story_dir):
    cues = [{"at": 0.5, "do": [{"actor": "pipa", "action": "volar_al_espacio"}]}]
    errs = errors_with(story_dir, _set_cues(cues))
    assert any(e.startswith("esquema:") for e in errs)


def test_valid_cue_passes(story_dir):
    cues = [{"on": "plaza", "at": 0.5, "do": [{"actor": "pipa", "action": "jump"}]}]
    assert errors_with(story_dir, _set_cues(cues)) == []


def test_cue_can_target_a_tappable_and_use_params(story_dir):
    cues = [{"at": 0.2, "do": [
        {"actor": "sol", "action": "roll_to", "x": 0.4, "y": 0.5, "time": 1.0, "delay": 0.2},
        {"actor": "pipa", "action": "face", "target": "sol", "state": "sorpresa"},
    ]}]
    assert errors_with(story_dir, _set_cues(cues)) == []


def test_cue_with_unknown_state_fails_schema(story_dir):
    cues = [{"at": 0.5, "do": [{"actor": "pipa", "action": "face", "state": "volando"}]}]
    errs = errors_with(story_dir, _set_cues(cues))
    assert any(e.startswith("esquema:") for e in errs)


def _hide(tap_id, cues):
    def mutate(s):
        for t in s["pages"]["p1"]["tappables"]:
            if t["id"] == tap_id:
                t["hidden"] = True
        s["pages"]["p1"]["cues"] = cues
    return mutate


def test_hidden_tappable_with_appear_cue_passes(story_dir):
    cues = [{"at": 0.5, "do": [{"actor": "sol", "action": "appear"}]}]
    assert errors_with(story_dir, _hide("sol", cues)) == []


def test_hidden_tappable_without_appear_is_an_error(story_dir):
    errs = errors_with(story_dir, _hide("sol", []))
    assert any("sol" in e and "appear" in e for e in errs)


# ------------------------------------------------- vocabulario de acciones

REQUIRED_PARAM_CASES = [
    ({"action": "walk_to"}, "x o y"),
    ({"action": "roll_to"}, "x o y"),
    ({"action": "move_to"}, "x o y"),
    ({"action": "fly_to"}, "x o y"),
    ({"action": "face"}, "state"),
    ({"action": "look_at"}, "target"),
    ({"action": "point_at"}, "target"),
    ({"action": "hug"}, "target"),
]


@pytest.mark.parametrize("act,needs", REQUIRED_PARAM_CASES, ids=[c[0]["action"] for c in REQUIRED_PARAM_CASES])
def test_cue_missing_required_param_is_error(story_dir, act, needs):
    cues = [{"at": 0.5, "do": [{"actor": "pipa", **act}]}]
    errs = errors_with(story_dir, _set_cues(cues))
    assert any(act["action"] in e and needs in e for e in errs), errs


def test_new_actions_with_their_params_pass(story_dir):
    cues = [{"at": 0.3, "do": [
        {"actor": "pipa", "action": "turn"},
        {"actor": "pipa", "action": "point_at", "target": "sol"},
        {"actor": "pipa", "action": "hug", "target": "sol"},
        {"actor": "pipa", "action": "fly_to", "x": 0.6, "y": 0.3},
        {"actor": "pipa", "action": "scared"},
        {"actor": "pipa", "action": "celebrate", "time": 1.5},
        {"actor": "pipa", "action": "nod"},
        {"actor": "pipa", "action": "shake_head"},
        {"actor": "pipa", "action": "wave"},
        {"actor": "sol", "action": "move_to", "y": 0.4},
        {"actor": "sol", "action": "bounce"},
        {"actor": "sol", "action": "grow", "scale": 1.4},
        {"actor": "sol", "action": "shrink"},
        {"actor": "sol", "action": "glow"},
        {"actor": "sol", "action": "wobble"},
        {"actor": "sol", "action": "hatch"},
        {"actor": "sol", "action": "open"},
    ]}]
    assert errors_with(story_dir, _set_cues(cues)) == []


@pytest.mark.parametrize("bad", [0, -1])
def test_scale_must_be_positive(story_dir, bad):
    cues = [{"at": 0.5, "do": [{"actor": "sol", "action": "grow", "scale": bad}]}]
    errs = errors_with(story_dir, _set_cues(cues))
    assert any(e.startswith("esquema:") for e in errs)


# ------------------------------------------------- entradas desde fuera de cuadro

def _place(kind, x):
    def mutate(s):
        s["pages"]["p1"][kind][0]["x"] = x
    return mutate


@pytest.mark.parametrize("kind", ["characters", "tappables"])
@pytest.mark.parametrize("x", [-0.3, 1.25])
def test_actor_can_start_off_screen(story_dir, kind, x):
    assert errors_with(story_dir, _place(kind, x)) == []


@pytest.mark.parametrize("kind", ["characters", "tappables"])
@pytest.mark.parametrize("x", [-1.5, 3])
def test_actor_too_far_off_screen_fails_schema(story_dir, kind, x):
    errs = errors_with(story_dir, _place(kind, x))
    assert any(e.startswith("esquema:") for e in errs)


def test_creature_rig_character_needs_no_art_file(story_dir):
    """Las criaturas (Rex, Brachi, Tina, pteras, Coco, Kiko) son rigs como el elenco."""
    def add_rex(s):
        page = next(iter(s["pages"].values()))
        page.setdefault("characters", []).append({"id": "rex", "x": 0.5, "y": 0.9, "scale": 0.4})
    errs = errors_with(story_dir, add_rex)
    assert not any("falta el archivo rex" in e for e in errs), errs


def test_hotspot_needs_no_art_file(story_dir):
    def to_hotspot(s):
        s["pages"]["p1"]["tappables"][0]["art"] = "hotspot"
    assert errors_with(story_dir, to_hotspot) == []
