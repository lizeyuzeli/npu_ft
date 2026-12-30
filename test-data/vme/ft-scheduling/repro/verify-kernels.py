"""Verify that rebuilt RV32 ELF entry points and loadable segments match the measured ELF files."""

import argparse
import hashlib
import json
from pathlib import Path
import struct


def fingerprint(path):
    data = path.read_bytes()
    if data[:6] != b"\x7fELF\x01\x01":
        raise ValueError(f"Expected a little-endian ELF32 file: {path}")
    _, _, _, entry, phoff, _, _, _, phsize, phnum, *_ = struct.unpack_from("<HHIIIIIHHHHHH", data, 16)
    segments = []
    for index in range(phnum):
        ptype, offset, vaddr, paddr, filesz, memsz, flags, align = struct.unpack_from(
            "<8I", data, phoff + index * phsize)
        if ptype == 1:
            payload = data[offset:offset + filesz]
            assert len(payload) == filesz
            segments.append({
                "vaddr": vaddr, "paddr": paddr, "filesz": filesz, "memsz": memsz,
                "flags": flags, "align": align, "sha256": hashlib.sha256(payload).hexdigest(),
            })
    return {"entry": entry, "segments": segments}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("elf_dir", type=Path)
    args = parser.parse_args()
    manifest = json.loads(Path(__file__).with_name("provenance.json").read_text())
    for name, original in manifest["kernels"].items():
        rebuilt = args.elf_dir / f"{name}.elf"
        if fingerprint(rebuilt) != original["load_image"]:
            raise SystemExit(f"Loaded ELF image differs: {rebuilt}")
        print(f"{name}: load image matches")


if __name__ == "__main__":
    main()
