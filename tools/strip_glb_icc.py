#!/usr/bin/env python3
"""Strip icc_profile/EXIF metadata from embedded images in .glb files so Godot 4.7.2 libjpeg-turbo loads them cleanly."""

from __future__ import annotations

import io
import json
import struct
from pathlib import Path
from PIL import Image

ROOT = Path("/home/muhammet/Work/Gaming-Medya/zombie-apocalypse")


def clean_glb_images(glb_path: Path) -> int:
    data = glb_path.read_bytes()
    magic, version, total_len = struct.unpack_from("<III", data, 0)
    assert magic == 0x46546C67, f"Not a GLB: {glb_path}"
    json_len, json_type = struct.unpack_from("<II", data, 12)
    assert json_type == 0x4E4F534A
    gltf = json.loads(data[20 : 20 + json_len].decode("utf-8"))

    bin_hdr_off = 20 + json_len
    bin_len, bin_type = struct.unpack_from("<II", data, bin_hdr_off)
    assert bin_type == 0x004E4942
    old_bin = data[bin_hdr_off + 8 : bin_hdr_off + 8 + bin_len]

    images = gltf.get("images", [])
    if not images:
        return 0

    bvs = gltf.get("bufferViews", [])
    img_bv_indices = {im["bufferView"] for im in images if "bufferView" in im}

    new_bin = bytearray()
    fixed_count = 0
    for idx, bv in enumerate(bvs):
        old_off = bv.get("byteOffset", 0)
        old_len = bv["byteLength"]
        chunk = old_bin[old_off : old_off + old_len]

        if idx in img_bv_indices:
            pil = Image.open(io.BytesIO(chunk))
            if pil.mode != "RGB":
                pil = pil.convert("RGB")
            buf = io.BytesIO()
            # Clean baseline JFIF JPEG with NO icc_profile, NO exif, NO progressive scan!
            pil.save(buf, format="JPEG", quality=85, subsampling=0, progressive=False, optimize=False)
            chunk = buf.getvalue()
            for im in images:
                if im.get("bufferView") == idx:
                    im["mimeType"] = "image/jpeg"
            fixed_count += 1

        # 4-byte align every bufferView per glTF 2.0 spec
        while len(new_bin) % 4 != 0:
            new_bin.append(0)
        bv["byteOffset"] = len(new_bin)
        bv["byteLength"] = len(chunk)
        new_bin.extend(chunk)

    while len(new_bin) % 4 != 0:
        new_bin.append(0)

    if gltf.get("buffers"):
        gltf["buffers"][0]["byteLength"] = len(new_bin)

    json_bytes = json.dumps(gltf, separators=(",", ":")).encode("utf-8")
    while len(json_bytes) % 4 != 0:
        json_bytes += b" "

    out = bytearray()
    total = 12 + 8 + len(json_bytes) + 8 + len(new_bin)
    out.extend(struct.pack("<III", 0x46546C67, 2, total))
    out.extend(struct.pack("<II", len(json_bytes), 0x4E4F534A))
    out.extend(json_bytes)
    out.extend(struct.pack("<II", len(new_bin), 0x004E4942))
    out.extend(new_bin)
    glb_path.write_bytes(bytes(out))
    return fixed_count


def main() -> None:
    targets = sorted(
        list((ROOT / "assets/models/chars").glob("*.glb"))
        + list((ROOT / "assets/models/pbr").glob("*.glb"))
    )
    total_imgs = 0
    for p in targets:
        n = clean_glb_images(p)
        total_imgs += n
        print(f"  cleaned {p.relative_to(ROOT)} ({n} images, {p.stat().st_size/1024:.1f} KB)")
    print(f"Total: {len(targets)} GLBs, {total_imgs} images re-encoded cleanly (no icc_profile).")


if __name__ == "__main__":
    main()
