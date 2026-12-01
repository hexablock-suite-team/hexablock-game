#!/usr/bin/env python3
"""Deterministic offline WAV SFX asset generator for HexaBlock Suite (ADR-0010).

Uses only Python standard library modules (`math`, `struct`, `wave`) so assets
can be regenerated identically across developer machines and CI without external
binary dependencies.
"""

from __future__ import annotations

import argparse
import math
import struct
import wave
from pathlib import Path
from typing import Callable

SAMPLE_RATE = 44100
MAX_INT16 = 32767


def _clamp_sample(value: float) -> int:
    scaled = int(round(max(-1.0, min(1.0, value)) * MAX_INT16))
    return max(-32768, min(MAX_INT16, scaled))


def _write_wav(path: Path, samples: list[float]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    frames = b"".join(struct.pack("<h", _clamp_sample(sample)) for sample in samples)
    with wave.open(str(path), "wb") as wav_file:
        wav_file.setnchannels(1)
        wav_file.setsampwidth(2)
        wav_file.setframerate(SAMPLE_RATE)
        wav_file.writeframes(frames)


def _synthesize_ui_tap() -> list[float]:
    """Short crisp tactile pop (~45 ms) for UI taps and slider previews."""
    duration_s = 0.045
    total_samples = int(SAMPLE_RATE * duration_s)
    attack_samples = max(1, int(SAMPLE_RATE * 0.002))
    samples: list[float] = []
    for i in range(total_samples):
        t = i / SAMPLE_RATE
        attack = min(1.0, i / attack_samples)
        decay = math.exp(-t * 95.0)
        freq = 920.0 - 260.0 * (i / total_samples)
        tone = 0.65 * math.sin(2.0 * math.pi * freq * t) + 0.35 * math.sin(
            2.0 * math.pi * (freq * 1.5) * t
        )
        samples.append(0.45 * attack * decay * tone)
    return samples


ASSET_GENERATORS: dict[str, Callable[[], list[float]]] = {
    "ui_tap.wav": _synthesize_ui_tap,
}


def generate_all(output_dir: Path) -> list[Path]:
    written: list[Path] = []
    for filename, generator in sorted(ASSET_GENERATORS.items()):
        target = output_dir / filename
        _write_wav(target, generator())
        written.append(target)
    return written


def main() -> int:
    default_dir = Path(__file__).resolve().parent.parent / "assets" / "audio"
    parser = argparse.ArgumentParser(
        description="Generate deterministic offline WAV SFX assets."
    )
    parser.add_argument(
        "--output-dir",
        type=Path,
        default=default_dir,
        help="Destination directory for generated WAV assets.",
    )
    args = parser.parse_args()
    written = generate_all(args.output_dir.resolve())
    for path in written:
        print(f"Generated {path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
