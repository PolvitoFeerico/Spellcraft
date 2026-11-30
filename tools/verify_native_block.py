#!/usr/bin/env python3
"""Reassemble the EXT-003 runtime template and compare every byte; never install it."""
import hashlib
import os
from pathlib import Path
import re
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
RUNTIME = ROOT / 'spellcraft/extensions/thermodynamics'


def run(*args):
    return subprocess.check_output(args, text=True, env={**os.environ, 'LC_ALL': 'C'})


def template(text, size):
    table = re.search(r'local segments\s*=\s*\{\s*([\s\S]*?)\n\}', text)
    if not table:
        raise SystemExit('Missing code.lua segment table')
    pattern = r'\{\s*(0x[0-9a-fA-F]+),\s*"([0-9a-fA-F]+)"\s*\}\s*,?'
    if re.sub(pattern, '', table.group(1)).strip():
        raise SystemExit('Unexpected segment table syntax')
    expected = bytearray(size)
    end = 0
    count = 0
    for m in re.finditer(pattern, table.group(1)):
        offset = int(m.group(1), 16)
        data = bytes.fromhex(m.group(2))
        if offset < end or offset + len(data) > size or not data:
            raise SystemExit('Invalid segment ordering or bounds')
        expected[offset:offset + len(data)] = data
        end = offset + len(data)
        count += 1
    if not count:
        raise SystemExit('Empty segment table')
    return bytes(expected), count


def fnv1a(data):
    value = 2166136261
    for byte in data:
        value = ((value ^ byte) * 16777619) & 0xffffffff
    return value


def main():
    source = RUNTIME / 'native.S'
    lua = (RUNTIME / 'native.lua').read_text(encoding='utf-8')
    size_match = re.search(r'local DATA_SIZE,CODE_SIZE\s*=\s*0x[\da-fA-F]+,\s*(0x[\da-fA-F]+)', lua)
    hash_match = re.search(r'if hash\s*~=\s*(0x[\da-fA-F]+)\s+then return nil end', lua)
    if not size_match or not hash_match:
        raise SystemExit('Cannot identify installer size and FNV contract')
    size = int(size_match.group(1), 16)
    expected, count = template((RUNTIME / 'code.lua').read_text(encoding='utf-8'), size)
    if fnv1a(expected) != int(hash_match.group(1), 16):
        raise SystemExit('Published template FNV differs from installer')
    with tempfile.TemporaryDirectory(prefix='spellcraft-native-') as tmp:
        obj, elf, binary = (str(Path(tmp) / name) for name in ('native.o', 'native.elf', 'native.bin'))
        run('as', '--32', str(source), '-o', obj)
        run('ld', '-m', 'elf_i386', '-Ttext=0', '-e', '0', obj, '-o', elf)
        if run('nm', '-u', elf).strip() or 'There are no relocations' not in run('readelf', '-rW', elf):
            raise SystemExit('Unresolved symbols or relocations')
        header = run('readelf', '-hW', elf)
        if not all(re.search(p, header) for p in (r'Class:\s+ELF32', r'Data:.*little endian', r'Machine:\s+Intel 80386')):
            raise SystemExit('Unexpected ELF target')
        run('objcopy', '-O', 'binary', '-j', '.text', elf, binary)
        actual = Path(binary).read_bytes()
        if len(actual) != size:
            raise SystemExit(f'Assembled size {len(actual)} != {size}')
        if actual != expected:
            mismatches = [i for i, (a, b) in enumerate(zip(actual, expected)) if a != b]
            detail = ', '.join(f'0x{i:04x}: {actual[i]:02x}!={expected[i]:02x}' for i in mismatches[:16])
            raise SystemExit(f'{len(mismatches)} mismatched bytes (assembled != published): {detail}')
    print(f'Match: {size} bytes, {count} segments, FNV-1a {fnv1a(actual):08x}')
    print(f'SHA-256: {hashlib.sha256(actual).hexdigest()}')
    print(run('as', '--version').splitlines()[0])
    print(run('ld', '--version').splitlines()[0])


if __name__ == '__main__':
    main()
