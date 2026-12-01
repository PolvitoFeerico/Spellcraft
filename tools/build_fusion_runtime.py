#!/usr/bin/env python3
"""Build the V44 runtime payload; no game execution, no installation."""
import hashlib
import os
from pathlib import Path
import re
import struct
import subprocess
import tempfile

ROOT=Path(__file__).resolve().parents[1]
R=ROOT/"spellcraft/extensions/thermodynamics"
# Exact PE32 808d2a0... bytes, whole instructions; exits terminate in RET.
SITES=[
    (0x7cfa20, "558bec83e4f0", "enter"),
    (0x7d00a8, "8be55dc3cc", "leave"),
    (0x7d0ec0, "558bec83e4f0", "enter"),
    (0x7d13e8, "8be55dc3cc", "leave"),
    (0x842980, "558bec6aff", "enter"),
    (0x842d93, "8be55dc20400", "leave"),
    (0x842da0, "558bec6aff", "enter"),
    (0x843385, "8be55dc20400", "leave"),
    (0x9bcc40, "558bec83ec20", "enter"),
    (0x9bcd05, "8be55dc20400", "leave"),
    (0x9bcd10, "558bec83ec34", "enter"),
    (0x9bcddd, "8be55dc3cc", "leave"),
    (0x73d6a0, "558bec6aff", "enter"),
    (0x73d95b, "8be55dc3cc", "leave"),
    (0x740e70, "558bec6aff", "persist_solid_frame_enter"),
    (0x741af1, "8be55dc3cc", "persist_solid_frame_leave"),
    (0x73dab0, "558bec83ec64", "enter"),
    (0x73dcb5, "8be55dc20800", "leave"),
    (0x73c220, "558bec6aff", "enter"),
    (0x73c42d, "8be55dc3cc", "leave"),
    (0x861820, "558bec6aff", "enter"),
    (0x861944, "8be55dc3cc", "leave"),
    (0x7420f0, "558bec6aff", "enter"),
    (0x7422b0, "8be55dc3cc", "leave"),
    (0x7401e0, "8b0d04702001", "enter"),
    (0x74023e, "5f5e5bc3cc", "leave"),
    (0x6e9cc0, "558bec6aff", "enter"),
    (0x6e9f29, "8be55dc3cc", "leave"),
    (0x6e9f30, "558bec83e4f8", "enter"),
    (0x6eb08a, "8be55dc3cc", "leave"),
    (0x84c1a0, "558bec83ec18", "enter"),
    (0x84c224, "5f5e5b8be55dc20400", "leave"),
    (0x84c235, "5f5e8bc35b8be55dc20400", "leave"),
    (0x84c240, "558bec83ec14", "enter"),
    (0x84c26e, "5f5e5b8be55dc20800", "leave"),
    (0x84c2f8, "5f5e5b8be55dc20800", "leave"),
    (0x84c309, "5f5e8bc35b8be55dc20800", "leave"),
    (0x84c320, "56578bf9ba01000000", "enter"),
    (0x84c38c, "8bc65f66c7462401005ec3", "leave"),
    (0x91f07e, "83f8017e64", "singleton"),
    (0x71b28d, "e82e96feff", "recreate"),
    (0x74045a, "80bd68ffffff00", "persist_capture"),
    (0x921f71, "8d5424148bcf", "persist_append"),
    (0x921b20, "837dc0108b350475f000", "persist_read"),
    (0x73ecff, "8d8d98feffff", "persist_restore"),
    (0x73ed50, "558bec6aff", "persist_drop"),
    (0x7418f4, "8bbdd0feffff", "persist_solid_save"),
    (0x73dcc0, "8bd10f57c0", "persist_solid_descriptor_ctor"),
    (0x73f455, "8b891c010000", "persist_solid_load"),
    (0x73f47e, "c744247800000000", "persist_solid_descriptor_end"),
]
def run(*args):
    return subprocess.check_output(args,text=True,env={**os.environ,"LC_ALL":"C"})
def fnv(data):
    h=2166136261
    for b in data: h=((h^b)*16777619)&0xffffffff
    return h
def build():
    asm=(R/"fusion_runtime.S").read_text()
    ranges=[]
    for i,(va,h,kind) in enumerate(SITES):
        raw=bytes.fromhex(h)
        if len(raw)<5 or va//4096!=(va+len(raw)-1)//4096:
            raise SystemExit("Invalid site")
        if any(va<end and start<va+len(raw) for start,end in ranges):
            raise SystemExit("Overlapping sites")
        ranges.append((va,va+len(raw)))
        if kind.startswith("persist_"):
            asm+=f"\n.globl fusion_hook_{i}\nfusion_hook_{i}:\n jmp {kind}\n"
            continue
        if kind=="recreate":
            asm+=f"\n.globl fusion_hook_{i}\nfusion_hook_{i}:\n jmp recreated_factory_call\n"
            continue
        if kind=="singleton":
            asm+=f"\n.globl fusion_hook_{i}\nfusion_hook_{i}:\n jmp singleton_classify\n"
            continue
        asm+=f"\n.globl fusion_hook_{i}\nfusion_hook_{i}:\n call scope_{kind}\n"
        if va==0x7401e0:
            asm+=" mov ecx,[DELETE_HANDLE]\n"
        else:
            asm+=" .byte "+",".join(hex(b) for b in raw)+"\n"
        if kind=="enter":
            asm+=f" push {0xa1b21000+i:#x}\n ret\n"
    with tempfile.TemporaryDirectory() as t:
        t=Path(t)
        (t/"scope.S").write_text(asm)
        run("as","--32",str(t/"scope.S"),"-o",str(t/"scope.o"))
        run("gcc","-m32","-msse2","-mfpmath=sse","-O2","-ffreestanding",
            "-fno-pic","-fno-pie","-fno-stack-protector",
            "-fno-asynchronous-unwind-tables","-fno-unwind-tables",
            "-Wall","-Wextra","-Werror","-c",str(R/"solid_retirement.c"),"-o",str(t/"solid.o"))
        for name in ("capture","restore","persistence_native"):
            run("gcc","-m32","-msse2","-mfpmath=sse","-O2","-ffreestanding",
                "-fno-pic","-fno-pie","-fno-stack-protector","-fno-tree-loop-distribute-patterns","-fno-tree-vectorize","-fno-tree-slp-vectorize","-fno-store-merging","-fno-jump-tables",
                "-fno-asynchronous-unwind-tables","-fno-unwind-tables",
                "-Wall","-Wextra","-Werror","-c",str(R/(name+".c")),"-o",str(t/(name+".o")))
        run("ld","-m","elf_i386","-Ttext=0","-e","fusion_world",
            str(t/"scope.o"),str(t/"solid.o"),str(t/"capture.o"),str(t/"restore.o"),str(t/"persistence_native.o"),"-o",str(t/"fusion.elf"))
        elf=str(t/"fusion.elf")
        if run("nm","-u",elf).strip() or "There are no relocations" not in run("readelf","-rW",elf):
            raise SystemExit("Unresolved native payload")
        allocated=[]
        for m in re.finditer(r"^\s*\[\s*\d+\]\s+(\S+)\s+\S+\s+([0-9a-f]+)\s+[0-9a-f]+\s+([0-9a-f]+)\s+\S+\s+(\S+)",run("readelf","-SW",elf),re.M):
            if "A" in m[4]: allocated.append((m[1],int(m[2],16),int(m[3],16),m[4]))
        if len(allocated)!=1 or allocated[0][0:2]!=(".text",0) or allocated[0][3]!="AX":
            raise SystemExit("Non-position-independent allocated sections")
        run("objcopy","-O","binary","-j",".text",elf,str(t/"fusion.bin"))
        code=(t/"fusion.bin").read_bytes()
        if len(code)!=allocated[0][2] or not code or len(code)>0xb000: raise SystemExit("Payload bounds")
        names={name:int(addr,16) for addr,name in re.findall(r"^([0-9a-f]+)\s+T\s+(fusion_\w+)$",run("nm","-n",elf),re.M)}
    required=["fusion_world","fusion_cross_gate","fusion_solid_entry","fusion_solid_tail","fusion_lua_pcall","fusion_ordinary_visit","fusion_ordinary_validate","fusion_ordinary_pair","fusion_freeze_tail","fusion_freeze_pair_tail","fusion_expire_freeze","fusion_pair_source","fusion_preflight_type","fusion_persistence_config","fusion_session_control"]+[f"fusion_hook_{i}" for i in range(len(SITES))]
    if set(names)!=set(required) or any(v>=len(code) for v in names.values()): raise SystemExit("Unexpected entry symbols")
    markers=list(range(0xa1b20001,0xa1b2001c))+[0xa1b21000+i for i,s in enumerate(SITES) if s[2]=="enter"]
    rel=[]
    for v in markers:
        token=struct.pack("<I",v)
        pos=[i for i in range(len(code)-3) if code[i:i+4]==token]
        # GATE is reserved for future stubs, runtime C computes its address.
        if not pos and v!=0xa1b20002: raise SystemExit(f"Missing marker {v:x}")
        rel.extend((i,v) for i in pos)
    rel.sort()
    if any(a+4>b for (a,_),(b,_) in zip(rel,rel[1:])): raise SystemExit("Overlapping relocations")
    out=["-- Generated by tools/build_fusion_runtime.py; do not edit.",
         "return {",f"size={len(code)},fnv=0x{fnv(code):08x},","segments={"]
    for i in range(0,len(code),256): out.append(f'"{code[i:i+256].hex()}",')
    out+=["},entries={"]+[f"{k}={names[k]}," for k in required]+["},relocations={"]
    out += [f"{{{i},0x{v:08x}}}," for i,v in rel]+["},sites={"]
    out += [f'{{rva=0x{va-0x400000:x},original="{h}",slot={0x5000+names[f"fusion_hook_{i}"]}}},' for i,(va,h,_) in enumerate(SITES)]
    out += ["}}",""]
    (R/"fusion_code.lua").write_text("\n".join(out))
    print("V44 payload",len(code),"bytes, FNV",f"{fnv(code):08x}","SHA-256",hashlib.sha256(code).hexdigest(), "relocations",len(rel),"sites",len(SITES))
if __name__=="__main__": build()
