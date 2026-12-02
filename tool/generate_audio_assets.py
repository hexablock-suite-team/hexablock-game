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


def _render_tone_step(
    *,
    duration_s: float,
    start_freq: float,
    end_freq: float,
    decay_rate: float,
    amplitude: float,
    overtone_ratio: float = 1.5,
    overtone_mix: float = 0.25,
) -> list[float]:
    total_samples = int(SAMPLE_RATE * duration_s)
    attack_samples = max(1, int(SAMPLE_RATE * 0.004))
    release_samples = max(1, int(SAMPLE_RATE * 0.008))
    samples: list[float] = []
    phase = 0.0
    overtone_phase = 0.0
    for i in range(total_samples):
        t = i / SAMPLE_RATE
        progress = i / max(1, total_samples - 1)
        freq = start_freq + (end_freq - start_freq) * progress
        phase += 2.0 * math.pi * freq / SAMPLE_RATE
        overtone_phase += 2.0 * math.pi * (freq * overtone_ratio) / SAMPLE_RATE
        attack = min(1.0, i / attack_samples)
        release = min(1.0, (total_samples - 1 - i) / release_samples)
        envelope = attack * release * math.exp(-t * decay_rate)
        fundamental = (1.0 - overtone_mix) * math.sin(phase)
        overtone = overtone_mix * math.sin(overtone_phase)
        samples.append(amplitude * envelope * (fundamental + overtone))
    return samples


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


def _synthesize_undo() -> list[float]:
    """Gentle descending two-note cue (~120 ms) for undo."""
    first = _render_tone_step(
        duration_s=0.055,
        start_freq=660.0,
        end_freq=620.0,
        decay_rate=28.0,
        amplitude=0.38,
    )
    second = _render_tone_step(
        duration_s=0.065,
        start_freq=494.0,
        end_freq=440.0,
        decay_rate=26.0,
        amplitude=0.36,
    )
    return first + second


def _synthesize_redo() -> list[float]:
    """Gentle ascending two-note cue (~120 ms) for redo."""
    first = _render_tone_step(
        duration_s=0.055,
        start_freq=494.0,
        end_freq=523.25,
        decay_rate=28.0,
        amplitude=0.36,
    )
    second = _render_tone_step(
        duration_s=0.065,
        start_freq=659.25,
        end_freq=700.0,
        decay_rate=26.0,
        amplitude=0.38,
    )
    return first + second


def _synthesize_invalid_move() -> list[float]:
    """Short muted low buzz (~130 ms) for rejected moves."""
    duration_s = 0.130
    total_samples = int(SAMPLE_RATE * duration_s)
    attack_samples = max(1, int(SAMPLE_RATE * 0.005))
    samples: list[float] = []
    for i in range(total_samples):
        t = i / SAMPLE_RATE
        attack = min(1.0, i / attack_samples)
        decay = math.exp(-t * 24.0)
        freq = 185.0 - 40.0 * (i / total_samples)
        tone = 0.65 * math.sin(2.0 * math.pi * freq * t) + 0.35 * math.sin(
            2.0 * math.pi * (freq * 1.41) * t
        )
        samples.append(0.42 * attack * decay * tone)
    return samples


def _synthesize_victory() -> list[float]:
    """Bright ascending major arpeggio (~400 ms) for victory."""
    notes = (523.25, 659.25, 783.99, 1046.50)
    samples: list[float] = []
    for idx, freq in enumerate(notes):
        is_last = idx == len(notes) - 1
        samples.extend(
            _render_tone_step(
                duration_s=0.160 if is_last else 0.080,
                start_freq=freq,
                end_freq=freq,
                decay_rate=10.0 if is_last else 18.0,
                amplitude=0.42,
                overtone_ratio=2.0,
                overtone_mix=0.20,
            )
        )
    return samples


def _synthesize_game_over() -> list[float]:
    """Soft descending minor cadence (~360 ms) for game over."""
    notes = (392.00, 349.23, 311.13, 261.63)
    samples: list[float] = []
    for idx, freq in enumerate(notes):
        is_last = idx == len(notes) - 1
        samples.extend(
            _render_tone_step(
                duration_s=0.150 if is_last else 0.070,
                start_freq=freq,
                end_freq=freq * 0.96,
                decay_rate=11.0 if is_last else 20.0,
                amplitude=0.38,
                overtone_ratio=1.5,
                overtone_mix=0.20,
            )
        )
    return samples


def _synthesize_piece_pickup() -> list[float]:
    """Light quick upward pluck (~50 ms) when picking up or selecting a piece."""
    return _render_tone_step(
        duration_s=0.050,
        start_freq=520.0,
        end_freq=780.0,
        decay_rate=42.0,
        amplitude=0.35,
        overtone_ratio=1.5,
        overtone_mix=0.22,
    )


def _synthesize_piece_snap_back() -> list[float]:
    """Soft descending return cue (~90 ms) when a drag snaps back to the tray."""
    return _render_tone_step(
        duration_s=0.090,
        start_freq=420.0,
        end_freq=210.0,
        decay_rate=28.0,
        amplitude=0.36,
        overtone_ratio=1.5,
        overtone_mix=0.20,
    )


def _synthesize_piece_place() -> list[float]:
    """Warm tactile placement thud (~75 ms) when a piece settles on the board."""
    return _render_tone_step(
        duration_s=0.075,
        start_freq=340.0,
        end_freq=210.0,
        decay_rate=34.0,
        amplitude=0.44,
        overtone_ratio=2.0,
        overtone_mix=0.18,
    )


def _synthesize_line_clear() -> list[float]:
    """Crisp ascending two-note chime (~180 ms) for clearing a single line."""
    first = _render_tone_step(
        duration_s=0.075,
        start_freq=523.25,
        end_freq=587.33,
        decay_rate=22.0,
        amplitude=0.38,
        overtone_ratio=2.0,
        overtone_mix=0.22,
    )
    second = _render_tone_step(
        duration_s=0.105,
        start_freq=783.99,
        end_freq=880.00,
        decay_rate=18.0,
        amplitude=0.42,
        overtone_ratio=2.0,
        overtone_mix=0.24,
    )
    return first + second


def _synthesize_combo_clear() -> list[float]:
    """Sparkling ascending arpeggio (~280 ms) for multi-line combo clears."""
    notes = (587.33, 739.99, 880.00, 1174.66)
    samples: list[float] = []
    for idx, freq in enumerate(notes):
        is_last = idx == len(notes) - 1
        samples.extend(
            _render_tone_step(
                duration_s=0.115 if is_last else 0.055,
                start_freq=freq,
                end_freq=freq * (1.03 if is_last else 1.0),
                decay_rate=13.0 if is_last else 24.0,
                amplitude=0.42,
                overtone_ratio=2.0,
                overtone_mix=0.26,
            )
        )
    return samples


def _synthesize_tile_slide() -> list[float]:
    """Soft airy upward glide (~95 ms) for Hexa Merge tile slides."""
    return _render_tone_step(
        duration_s=0.095,
        start_freq=320.0,
        end_freq=510.0,
        decay_rate=22.0,
        amplitude=0.30,
        overtone_ratio=1.25,
        overtone_mix=0.15,
    )


def _synthesize_tile_merge() -> list[float]:
    """Crisp bright two-step harmonic chime (~145 ms) for Hexa Merge merges."""
    first = _render_tone_step(
        duration_s=0.055,
        start_freq=523.25,
        end_freq=587.33,
        decay_rate=26.0,
        amplitude=0.36,
        overtone_ratio=2.0,
        overtone_mix=0.22,
    )
    second = _render_tone_step(
        duration_s=0.090,
        start_freq=783.99,
        end_freq=880.00,
        decay_rate=18.0,
        amplitude=0.40,
        overtone_ratio=2.0,
        overtone_mix=0.24,
    )
    return first + second


def _synthesize_fit_piece_rotate() -> list[float]:
    """Crisp mechanical click-tick (~55 ms) for Hexa Fit 60-degree rotation."""
    return _render_tone_step(
        duration_s=0.055,
        start_freq=680.0,
        end_freq=920.0,
        decay_rate=52.0,
        amplitude=0.34,
        overtone_ratio=1.5,
        overtone_mix=0.28,
    )


def _synthesize_fit_piece_remove() -> list[float]:
    """Soft airy upward unpop (~70 ms) when returning a placed Hexa Fit piece."""
    return _render_tone_step(
        duration_s=0.070,
        start_freq=300.0,
        end_freq=540.0,
        decay_rate=32.0,
        amplitude=0.36,
        overtone_ratio=1.5,
        overtone_mix=0.20,
    )


ASSET_GENERATORS: dict[str, Callable[[], list[float]]] = {
    "ui_tap.wav": _synthesize_ui_tap,
    "undo.wav": _synthesize_undo,
    "redo.wav": _synthesize_redo,
    "invalid_move.wav": _synthesize_invalid_move,
    "victory.wav": _synthesize_victory,
    "game_over.wav": _synthesize_game_over,
    "piece_pickup.wav": _synthesize_piece_pickup,
    "piece_snap_back.wav": _synthesize_piece_snap_back,
    "piece_place.wav": _synthesize_piece_place,
    "line_clear.wav": _synthesize_line_clear,
    "combo_clear.wav": _synthesize_combo_clear,
    "tile_slide.wav": _synthesize_tile_slide,
    "tile_merge.wav": _synthesize_tile_merge,
    "fit_piece_rotate.wav": _synthesize_fit_piece_rotate,
    "fit_piece_remove.wav": _synthesize_fit_piece_remove,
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
