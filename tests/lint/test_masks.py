"""The masks in scripts/masks/ are what python_scripts/masks.py makes (needs
numpy: uv run --group masks pytest tests/lint; skipped without it)."""
import importlib.util
from pathlib import Path

import pytest

pytest.importorskip("numpy")

REPO = Path(__file__).resolve().parents[2]
MASKS = REPO / "scripts" / "masks"


def load_generator():
    spec = importlib.util.spec_from_file_location("masks_generator", REPO / "python_scripts" / "masks.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def test_masks_are_generated(tmp_path):
    load_generator().main(tmp_path)
    made = sorted(p.name for p in tmp_path.glob("*.lua"))
    assert made, "the generator made no files"
    for name in made:
        assert (MASKS / name).read_text() == (tmp_path / name).read_text(), f"{name}: run python_scripts/masks.py"
    # (every generated file the mod has; masks.lua is written by hand)
    committed = sorted(p.name for p in MASKS.glob("*.lua") if p.name != "masks.lua")
    assert committed == made
