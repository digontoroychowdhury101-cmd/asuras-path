#!/usr/bin/env python3
"""Convert a linear Radiance HDR panorama to six sRGB Roblox skybox faces.

World +Y is up. Azimuth is atan2(X, -Z), measured from -Z toward +X:
0° = Ft, 90° = Lf, 180° = Bk, 270° = Rt. Roblox draws SkyboxLf on the +X side
and SkyboxRt on the -X side (checked in Studio, 3 Dec 2026). Elevation is positive above
the horizon. With zero yaw, the panorama center is azimuth 0°, azimuth
increases to the right, and the wrap at the left and right edges is 180°.
Positive --yaw adds to the source azimuth and leaves elevation unchanged.

For face coordinates u right and v down, ranging from -1 to +1, these
are the world ray directions. The table includes all rotations and flips.

    Roblox property      File    World ray (X, Y, Z)
    SkyboxFt             Ft.png  ( u, -v, -1)
    SkyboxLf             Lf.png  ( 1, -v,  u)
    SkyboxBk             Bk.png  (-u, -v,  1)
    SkyboxRt             Rt.png  (-1, -v, -u)
    SkyboxUp             Up.png  (-v,  1, -u)
    SkyboxDn             Dn.png  ( u, -1,  v)

The side images join right edge to left edge in table order. Up is turned
a quarter left of the usual cube layout, which is how Roblox lays it (checked
in Studio, 3 Dec 2026): its right edge meets Ft's top edge. Dn's top edge meets
Ft's bottom edge, left to right; Dn sits under the title's ground and is unchecked. All six images are written in the orientation sampled here.
"""

from __future__ import annotations

import argparse
import math
import re
from pathlib import Path
from typing import BinaryIO

import numpy as np
from PIL import Image, PngImagePlugin


DEFAULT_EXPOSURE = -0.25
SIDE_DIRECTIONS = ("Ft", "Lf", "Bk", "Rt")
FACE_NAMES = SIDE_DIRECTIONS + ("Up", "Dn")
LUMA = np.array([0.2126, 0.7152, 0.0722], dtype=np.float32)


def read_exact(stream: BinaryIO, length: int) -> bytes:
    data = stream.read(length)
    if len(data) != length:
        raise ValueError("Truncated Radiance RGBE data")
    return data


def read_scanline(stream: BinaryIO, width: int) -> np.ndarray:
    first = read_exact(stream, 4)
    row = np.empty((width, 4), dtype=np.uint8)
    if 8 <= width <= 32767 and first[:2] == b"\x02\x02" and first[2] < 128:
        if int.from_bytes(first[2:], "big") != width:
            raise ValueError("RGBE scanline width does not match the header")
        for channel in range(4):
            offset = 0
            while offset < width:
                code = read_exact(stream, 1)[0]
                count = code - 128 if code > 128 else code
                if count == 0 or offset + count > width:
                    raise ValueError("Invalid RGBE run length")
                target = row[offset : offset + count, channel]
                if code > 128:
                    target[:] = read_exact(stream, 1)[0]
                else:
                    target[:] = np.frombuffer(read_exact(stream, count), dtype=np.uint8)
                offset += count
        return row

    offset = 0
    shift = 0
    pixel = first
    while offset < width:
        if pixel[:3] == b"\x01\x01\x01":
            count = pixel[3] << shift
            if offset == 0 or offset + count > width or shift >= 24:
                raise ValueError("Invalid legacy RGBE run length")
            row[offset : offset + count] = row[offset - 1]
            offset += count
            shift += 8
        else:
            row[offset] = np.frombuffer(pixel, dtype=np.uint8)
            offset += 1
            shift = 0
        if offset < width:
            pixel = read_exact(stream, 4)
    return row


def read_radiance(path: Path) -> np.ndarray:
    with path.open("rb") as stream:
        if stream.readline(4096).strip() not in (b"#?RADIANCE", b"#?RGBE"):
            raise ValueError("Expected a Radiance HDR file")
        file_format = None
        for _ in range(256):
            line = stream.readline(4096)
            if not line.endswith(b"\n"):
                raise ValueError("Incomplete or oversized Radiance header")
            line = line.strip()
            if not line:
                break
            if line.startswith(b"FORMAT="):
                file_format = line.split(b"=", 1)[1]
        else:
            raise ValueError("Oversized Radiance header")
        if file_format != b"32-bit_rle_rgbe":
            raise ValueError("Expected 32-bit RGBE pixels")

        match = re.fullmatch(rb"([+-])([XY])\s+(\d+)\s+([+-])([XY])\s+(\d+)",
                             stream.readline(128).strip())
        if match is None or match[2] == match[5]:
            raise ValueError("Invalid RGBE dimensions or orientation")
        axis1, axis2 = match[2], match[5]
        size1, size2 = int(match[3]), int(match[6])
        image_width, image_height = (size2, size1) if axis1 == b"Y" else (size1, size2)
        if image_width != 2 * image_height or not 2 <= image_height <= 4096:
            raise ValueError("Expected a 2:1 panorama up to 8192 × 4096")

        image = np.empty((size1, size2, 3), dtype=np.float32)
        for index in range(size1):
            packed = read_scanline(stream, size2)
            exponent = packed[:, 3].astype(np.int16)
            scale = np.ldexp((exponent != 0).astype(np.float32), exponent - 136)
            image[index] = (packed[:, :3].astype(np.float32) + 0.5) * scale[:, None]

    # Radiance +X runs left to right, and -Y runs top to bottom.
    if match[1] != (b"-" if axis1 == b"Y" else b"+"):
        image = image[::-1]
    if match[4] != (b"-" if axis2 == b"Y" else b"+"):
        image = image[:, ::-1]
    if axis1 == b"X":
        image = image.transpose(1, 0, 2)
    return image


def detect_sun(luminance: np.ndarray) -> tuple[float, float]:
    height, width = luminance.shape
    # Pure Sky panoramas can mirror the glow below the horizon.
    sky = luminance[: height // 2]
    step = max(1, round(width / 2048))
    weights = (1 / 16, 4 / 16, 6 / 16, 4 / 16, 1 / 16)
    offsets = range(-2 * step, 2 * step + 1, step)
    blurred_h = sum(weight * np.roll(sky, offset, axis=1)
                    for offset, weight in zip(offsets, weights))
    rows = np.arange(sky.shape[0])
    blurred = sum(weight * blurred_h[np.clip(rows + offset, 0, sky.shape[0] - 1)]
                  for offset, weight in zip(offsets, weights))
    if not np.any(blurred):
        raise ValueError("No light above the horizon")
    row, column = np.unravel_index(np.argmax(blurred), blurred.shape)
    azimuth = ((column + 0.5) * 360 / width - 180) % 360
    elevation = 90 - (row + 0.5) * 180 / height
    return azimuth, elevation


def face_ray(name: str, u: np.ndarray, v: np.ndarray) -> tuple:
    if name == "Ft":
        return u, -v, -1
    if name == "Lf":
        return 1, -v, u
    if name == "Bk":
        return -u, -v, 1
    if name == "Rt":
        return -1, -v, -u
    if name == "Up":
        return -v, 1, -u
    if name == "Dn":
        return u, -1, v
    raise ValueError(f"Unknown face {name}")


def sun_face(azimuth: float, elevation: float) -> str:
    sector = math.floor((azimuth + 45) / 90) % 4
    side_depth = math.cos(math.radians(azimuth - 90 * sector))
    if abs(math.tan(math.radians(elevation))) > side_depth:
        return "Up" if elevation > 0 else "Dn"
    return SIDE_DIRECTIONS[sector]


def sample_panorama(panorama: np.ndarray, azimuth: np.ndarray,
                    elevation: np.ndarray) -> np.ndarray:
    height, width, _ = panorama.shape
    x = (azimuth / math.tau + 0.5) * width - 0.5
    y = np.clip((0.5 - elevation / math.pi) * height - 0.5, 0, height - 1)
    col = np.floor(x).astype(np.intp)
    row = y.astype(np.intp)
    wx = (x - col).astype(np.float32)[..., None]
    wy = (y - row).astype(np.float32)[..., None]
    left, right = col % width, (col + 1) % width
    bottom = np.minimum(row + 1, height - 1)
    top_rgb = (1 - wx) * panorama[row, left] + wx * panorama[row, right]
    bottom_rgb = (1 - wx) * panorama[bottom, left] + wx * panorama[bottom, right]
    return (1 - wy) * top_rgb + wy * bottom_rgb


def tone_map(rgb: np.ndarray, gain: float) -> np.ndarray:
    x = rgb.astype(np.float64) * gain
    # Normalize the Narkowicz fit by its asymptote for a monotonic highlight
    # shoulder. Reserve code 255 so very bright samples never hard-clip.
    mapped = (2.43 / 2.51) * (x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14)
    srgb = np.where(mapped <= 0.0031308,
                    12.92 * mapped,
                    1.055 * np.power(mapped, 1 / 2.4) - 0.055)
    return np.rint(254 * srgb).astype(np.uint8)


def save_rgb(path: Path, pixels: np.ndarray) -> None:
    info = PngImagePlugin.PngInfo()
    info.add(b"sRGB", b"\x00")
    Image.fromarray(pixels).save(path, pnginfo=info)
    height, width = pixels.shape[:2]
    print(f"{path}  {width}x{height} RGB")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--input", required=True, type=Path, help="2:1 Radiance .hdr panorama")
    parser.add_argument("--output-dir", required=True, type=Path, help="Folder for the six PNG faces")
    parser.add_argument("--yaw", required=True, type=float,
                        help="Degrees from Ft (-Z) toward +X (SkyboxLf)")
    parser.add_argument("--size", type=int, default=1024, help="Face width and height (default 1024)")
    parser.add_argument("--exposure", type=float, default=DEFAULT_EXPOSURE,
                        help=f"Stops relative to sky metering (default {DEFAULT_EXPOSURE:+.2f} EV)")
    parser.add_argument("--preview", type=Path, help="Optional 1024x512 PNG of the rotated panorama")
    args = parser.parse_args()
    if not math.isfinite(args.yaw):
        parser.error("--yaw must be finite")
    if not 1 <= args.size <= 4096:
        parser.error("--size must be between 1 and 4096")
    if not -24 <= args.exposure <= 24:
        parser.error("--exposure must be between -24 and 24 stops")

    face_paths = [args.output_dir / f"{name}.png" for name in FACE_NAMES]
    if args.preview and args.preview.resolve() in {path.resolve() for path in face_paths}:
        parser.error("--preview must not overwrite a face")
    if any(path.resolve() == args.input.resolve() for path in [*face_paths, args.preview] if path):
        parser.error("Output paths must differ from the input")

    try:
        panorama = read_radiance(args.input)
        luminance = panorama @ LUMA
        azimuth, elevation = detect_sun(luminance)
    except (OSError, ValueError) as error:
        parser.error(str(error))

    height = panorama.shape[0]
    # Meter above the horizon to keep the sky dark and the warmer glow legible.
    reference = float(np.percentile(luminance[: height // 2], 70))
    if reference <= 0:
        reference = float(luminance[: height // 2].max())
    gain = 0.12 * (2.0 ** args.exposure) / reference
    yaw = args.yaw % 360
    rotated_azimuth = (azimuth + yaw) % 360
    print(f"Sun/glow before yaw: azimuth {azimuth:.2f}°, elevation {elevation:+.2f}° ({sun_face(azimuth, elevation)})")
    print(f"Sun/glow after yaw {args.yaw:+.2f}°: azimuth {rotated_azimuth:.2f}°, elevation {elevation:+.2f}° ({sun_face(rotated_azimuth, elevation)})")
    yaw_radians = math.radians(yaw)

    args.output_dir.mkdir(parents=True, exist_ok=True)
    axis = 2 * (np.arange(args.size) + 0.5) / args.size - 1
    u, v = axis[None, :], axis[:, None]
    for name, path in zip(FACE_NAMES, face_paths):
        x, y, z = face_ray(name, u, v)
        source_az = np.arctan2(x, -z) - yaw_radians
        elevation_map = np.arctan2(y, np.hypot(x, z))
        save_rgb(path, tone_map(sample_panorama(panorama, source_az, elevation_map), gain))

    if args.preview:
        az = math.tau * ((np.arange(1024)[None, :] + 0.5) / 1024 - 0.5)
        el = math.pi * (0.5 - (np.arange(512)[:, None] + 0.5) / 512)
        args.preview.parent.mkdir(parents=True, exist_ok=True)
        save_rgb(args.preview, tone_map(sample_panorama(panorama, az - yaw_radians, el), gain))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
