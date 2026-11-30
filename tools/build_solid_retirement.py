#!/usr/bin/env python3
"""Build the private static-fusion component; does not install or run Noita."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile

SOURCE = Path(__file__).resolve().parents[1] / "spellcraft/extensions/thermodynamics/solid_retirement.c"
ENTRY = "thermal_solid_execute"
FLAGS = ["-m32", "-msse2", "-mfpmath=sse", "-O2", "-ffreestanding", "-fno-pic",
         "-fno-pie", "-fno-stack-protector", "-fno-asynchronous-unwind-tables",
         "-fno-unwind-tables", "-Wall", "-Wextra", "-Werror"]


def run(*args):
    return subprocess.check_output(args, text=True, env={**os.environ, "LC_ALL": "C"})


def sha(data):
    return hashlib.sha256(data).hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", required=True, type=Path,
                        help="Directory for private build artifacts, outside the runtime mod")
    args = parser.parse_args()
    source = SOURCE.read_bytes()
    output = args.output.resolve()
    runtime = SOURCE.parents[2].resolve()
    if output == runtime or runtime in output.parents:
        raise SystemExit("Output must be outside the runtime mod directory")
    with tempfile.TemporaryDirectory() as tmp:
        obj, elf, binary = (str(Path(tmp) / name) for name in ("solid.o", "solid.elf", "solid.bin"))
        run("gcc", *FLAGS, "-c", str(SOURCE), "-o", obj)
        relocations = re.findall(r"\bR_386_\w+\b", run("readelf", "-rW", obj))
        if any(kind != "R_386_PC32" for kind in relocations):
            raise SystemExit("Unexpected absolute or unsupported relocation")
        run("ld", "-m", "elf_i386", "-Ttext=0", "-e", ENTRY, obj, "-o", elf)
        header = run("readelf", "-hW", elf)
        if not all(re.search(pattern, header) for pattern in (
                r"Class:\s+ELF32", r"Data:.*little endian", r"Machine:\s+Intel 80386")):
            raise SystemExit("Unexpected ELF format")
        if run("nm", "-u", elf).strip() or "There are no relocations" not in run("readelf", "-rW", elf):
            raise SystemExit("Unresolved symbols or relocations")
        sections = re.findall(r"^\s*\[\s*\d+\]\s+(\S+)\s+\S+\s+([0-9a-f]+)\s+[0-9a-f]+\s+([0-9a-f]+)\s+\S+\s+(\S+)",
                              run("readelf", "-SW", elf), re.M)
        allocated = [(name, int(addr, 16), int(size, 16), flags)
                     for name, addr, size, flags in sections if "A" in flags]
        if len(allocated) != 1 or allocated[0][:2] != (".text", 0) or allocated[0][3] != "AX":
            raise SystemExit("Expected one allocated executable .text section at zero")
        run("objcopy", "-O", "binary", "-j", ".text", elf, binary)
        body = Path(binary).read_bytes()
        if not body or len(body) != allocated[0][2]:
            raise SystemExit("Extracted section size mismatch")
        symbols = {name: int(addr, 16) for addr, name in re.findall(
            r"^([0-9a-f]+)\s+T\s+(thermal_solid_\w+)$", run("nm", "-n", elf), re.M)}
        if ENTRY not in symbols or any(offset >= len(body) for offset in symbols.values()):
            raise SystemExit("Invalid entry points")
        if SOURCE.read_bytes() != source:
            raise SystemExit("Source changed during build")
        manifest = {"format": "elf32-i386-text", "source_sha256": sha(source),
                    "text_sha256": sha(body), "text_bytes": len(body),
                    "entries": symbols, "compiler": run("gcc", "--version").splitlines()[0],
                    "linker": run("ld", "--version").splitlines()[0],
                    "installed": False}
        output.mkdir(parents=True, exist_ok=True)
        (output / "solid_retirement.bin").write_bytes(body)
        (output / "solid_retirement.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
        print(json.dumps(manifest, indent=2))


if __name__ == "__main__":
    main()
