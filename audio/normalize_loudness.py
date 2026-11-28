#!/usr/bin/env python3
"""Evens out how loud the game's sound effects are.

Measures every .wav under audio/sfx/ the way broadcasters and streaming apps
do (LUFS, ITU-R BS.1770: weighted towards the frequencies ears are most
sensitive to, ignoring silent parts), then turns each file up or down so they
all sit at the same loudness. That's "sounds equally loud" - not just "peaks
at the same level", which is all GarageBand's Auto Normalize does.

Run it from the project folder:

    python3 audio/normalize_loudness.py            # just report, change nothing
    python3 audio/normalize_loudness.py --apply    # rewrite the files

Options:
    --target -16    loudness to aim for, in LUFS (default -16; closer to 0 is
                    louder)
    --ceiling -1    no peak may go above this (dBFS, default -1), so nothing
                    clips. A very spiky sound (a click, a footstep) may stop
                    short of the target because of this - it says "limited".
    --folder PATH   folder to scan (default audio/sfx)

Only .wav files (16-bit, 24-bit or 32-bit float) are changed; anything else
is listed and skipped. Loop points, markers and other info in the file are
kept. Running it again is harmless: files already on target are left alone.
Godot reimports changed files by itself the next time the editor has focus.

After evening the files out, set how loud each thing is *in the game* with
the volume settings (e.g. Loop Volume Db on a sink) - a ghost's cry can be
louder than a dripping tap on purpose.

Needs numpy and scipy (pip3 install numpy scipy).
"""
import argparse
import struct
import sys
from pathlib import Path

import numpy as np
from scipy.signal import lfilter

# Files within this many dB of the target are left as they are.
TOLERANCE_DB = 0.5


# --- Reading and writing WAV files, keeping every chunk -----------------------

def read_wav(path):
    data = path.read_bytes()
    if data[:4] != b"RIFF" or data[8:12] != b"WAVE":
        raise ValueError("not a WAV file")
    chunks = []
    i = 12
    while i + 8 <= len(data):
        cid = data[i:i + 4]
        size = struct.unpack("<I", data[i + 4:i + 8])[0]
        chunks.append([cid, data[i + 8:i + 8 + size]])
        i += 8 + size + (size & 1)
    fmt = next((c[1] for c in chunks if c[0] == b"fmt "), None)
    if fmt is None or not any(c[0] == b"data" for c in chunks):
        raise ValueError("missing fmt or data chunk")
    tag, channels, rate, _, _, bits = struct.unpack("<HHIIHH", fmt[:16])
    if tag == 0xFFFE and len(fmt) >= 26:  # WAVE_FORMAT_EXTENSIBLE
        tag = struct.unpack("<H", fmt[24:26])[0]
    if (tag, bits) not in ((1, 16), (1, 24), (3, 32)):
        raise ValueError(f"unsupported format (tag {tag}, {bits}-bit)")
    return chunks, tag, channels, rate, bits


def decode(raw, tag, channels, bits):
    if bits == 16:
        x = np.frombuffer(raw, "<i2").astype(np.float64) / 32768.0
    elif bits == 24:
        b = np.frombuffer(raw[: len(raw) // 3 * 3], np.uint8).reshape(-1, 3)
        v = b[:, 0].astype(np.int32) | (b[:, 1].astype(np.int32) << 8) | (b[:, 2].astype(np.int32) << 16)
        v = np.where(v & 0x800000, v - 0x1000000, v)
        x = v.astype(np.float64) / 8388608.0
    else:
        x = np.frombuffer(raw, "<f4").astype(np.float64)
    return x[: len(x) // channels * channels].reshape(-1, channels)


def encode(x, tag, bits):
    flat = x.reshape(-1)
    if bits == 16:
        return np.clip(np.round(flat * 32768.0), -32768, 32767).astype("<i2").tobytes()
    if bits == 24:
        v = np.clip(np.round(flat * 8388608.0), -8388608, 8388607).astype(np.int32)
        v = np.where(v < 0, v + 0x1000000, v).astype(np.uint32)
        out = np.stack([v & 0xFF, (v >> 8) & 0xFF, (v >> 16) & 0xFF], axis=1).astype(np.uint8)
        return out.tobytes()
    return flat.astype("<f4").tobytes()


def write_wav(path, chunks):
    body = b""
    for cid, payload in chunks:
        body += cid + struct.pack("<I", len(payload)) + payload
        if len(payload) & 1:
            body += b"\0"
    path.write_bytes(b"RIFF" + struct.pack("<I", 4 + len(body)) + b"WAVE" + body)


# --- Loudness (ITU-R BS.1770 / EBU R128) ------------------------------------

def k_weighting(rate):
    """The two filters that weight the sound like ears do, for this rate."""
    # High shelf (head acoustics)
    f0, g, q = 1681.974450955533, 3.999843853973347, 0.7071752369554196
    k = np.tan(np.pi * f0 / rate)
    vh = 10 ** (g / 20)
    vb = vh ** 0.4996667741545416
    a0 = 1 + k / q + k * k
    shelf = ([(vh + vb * k / q + k * k) / a0, 2 * (k * k - vh) / a0, (vh - vb * k / q + k * k) / a0],
             [1, 2 * (k * k - 1) / a0, (1 - k / q + k * k) / a0])
    # High pass (ignores rumble below ~38 Hz)
    f0, q = 38.13547087602444, 0.5003270373238773
    k = np.tan(np.pi * f0 / rate)
    a0 = 1 + k / q + k * k
    highpass = ([1, -2, 1], [1, 2 * (k * k - 1) / a0, (1 - k / q + k * k) / a0])
    return shelf, highpass


def loudness(x, rate):
    """Integrated loudness in LUFS (-inf for silence)."""
    shelf, highpass = k_weighting(rate)
    y = lfilter(*shelf, x, axis=0)
    y = lfilter(*highpass, y, axis=0)
    block, step = int(0.4 * rate), int(0.1 * rate)
    if len(y) < block:  # shorter than one measuring block: use all of it
        powers = np.array([np.mean(y ** 2, axis=0).sum()])
    else:
        starts = range(0, len(y) - block + 1, step)
        powers = np.array([np.mean(y[s:s + block] ** 2, axis=0).sum() for s in starts])
    with np.errstate(divide="ignore"):
        lufs = -0.691 + 10 * np.log10(powers)
    keep = powers[lufs > -70]  # ignore silence
    if keep.size == 0:
        return float("-inf")
    rel = -0.691 + 10 * np.log10(keep.mean()) - 10  # ignore the quiet tails
    keep = keep[(-0.691 + 10 * np.log10(keep)) > rel]
    return float(-0.691 + 10 * np.log10(keep.mean()))


# --- Main --------------------------------------------------------------------

def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("--apply", action="store_true", help="rewrite the files (default: just report)")
    ap.add_argument("--target", type=float, default=-16.0, help="loudness to aim for, LUFS (default -16)")
    ap.add_argument("--ceiling", type=float, default=-1.0, help="highest peak allowed, dBFS (default -1)")
    ap.add_argument("--folder", default=str(Path(__file__).resolve().parent / "sfx"))
    args = ap.parse_args()

    folder = Path(args.folder)
    files = sorted(p for p in folder.rglob("*") if p.is_file() and p.suffix.lower() in (".wav", ".ogg", ".mp3"))
    if not files:
        sys.exit(f"No sound files in {folder}")

    print(f"Target {args.target:g} LUFS, peaks at most {args.ceiling:g} dBFS"
          + ("" if args.apply else "   (report only - add --apply to change the files)"))
    print(f"{'file':<36}{'now':>9}{'peak':>8}{'change':>9}")
    changed = 0
    for path in files:
        name = str(path.relative_to(folder))
        if path.suffix.lower() != ".wav":
            print(f"{name:<36}  skipped: only .wav files can be changed")
            continue
        try:
            chunks, tag, channels, rate, bits = read_wav(path)
        except ValueError as e:
            print(f"{name:<36}  skipped: {e}")
            continue
        data = next(c for c in chunks if c[0] == b"data")
        x = decode(data[1], tag, channels, bits)
        now = loudness(x, rate)
        peak = float(np.abs(x).max()) if x.size else 0.0
        if now == float("-inf") or peak == 0:
            print(f"{name:<36}  skipped: silent")
            continue
        peak_db = 20 * np.log10(peak)
        gain = args.target - now
        note = ""
        if peak_db + gain > args.ceiling:
            gain = args.ceiling - peak_db
            note = "  limited (peaks)"
        if abs(gain) < TOLERANCE_DB:
            print(f"{name:<36}{now:>9.1f}{peak_db:>8.1f}{'ok':>9}{note}")
            continue
        print(f"{name:<36}{now:>9.1f}{peak_db:>8.1f}{gain:>+6.1f} dB{note}")
        if args.apply:
            data[1] = encode(x * 10 ** (gain / 20), tag, bits)
            write_wav(path, chunks)
            changed += 1
    if args.apply:
        print(f"\nChanged {changed} file(s).")


if __name__ == "__main__":
    main()
