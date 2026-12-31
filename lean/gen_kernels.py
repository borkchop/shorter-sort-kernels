#!/usr/bin/env python3
import os, re

REPO = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "kernels")
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "SortLean", "Kernels.lean")

KERNELS = [
    ("varsort5", "varsort5_52.s"),
    ("sort6", "sort6_56.s"),
    ("sort7_73", "sort7_73.s"),
    ("sort7_74", "sort7_74.s"),
    ("sort8", "sort8_90.s"),
]

REGS = {"%eax":"eax", "%ebx":"ebx", "%ecx":"ecx", "%edx":"edx",
        "%r8d":"r8d", "%r9d":"r9d", "%r10d":"r10d", "%r11d":"r11d",
        "%r12d":"r12d", "%r13d":"r13d", "%r14d":"r14d"}

def parse_mem(s):
    if s == "(%0)":
        return 0
    m = re.match(r"^0x([0-9a-f]+)\(%0\)$", s)
    assert m, f"bad mem: {s}"
    b = int(m.group(1), 16)
    assert b % 4 == 0, f"unaligned mem: {s}"
    return b // 4

def parse_loc(s):
    if s in REGS:
        return f".reg .{REGS[s]}"
    return f".mem {parse_mem(s)}"

def parse_file(path):
    with open(path, "r") as f:
        raw = f.read()
    lines = raw.splitlines()
    # Ensure no blank lines or trailing spaces differ
    assert "\n".join(lines) + "\n" == raw, f"trailing newline mismatch in {path}"
    label_pos = {}
    labels_list = []
    instr_lines = []
    for l in lines:
        if l.endswith(":"):
            lbl = l[:-1]
            label_pos[lbl] = len(instr_lines)
            labels_list.append((len(instr_lines), lbl))
        else:
            instr_lines.append(l)
    lean_instrs = []
    for l in instr_lines:
        parts = l.split(None, 1)
        op, rest = parts[0], parts[1].strip()
        if op in ("je", "jle"):
            assert rest.endswith("f"), f"expected forward label: {l}"
            lbl = rest[:-1]
            tgt = label_pos[lbl]
            cond = "e" if op == "je" else "le"
            lean_instrs.append(f'.jmp .{cond} {tgt} "{lbl}"')
        else:
            src, dst = [x.strip() for x in rest.split(",")]
            if op == "mov":
                lean_instrs.append(f".mov ({parse_loc(src)}) ({parse_loc(dst)})")
            elif op == "cmp":
                lean_instrs.append(f".cmp .{REGS[src]} .{REGS[dst]}")
            elif op == "cmpl":
                assert src.startswith("$0x"), f"bad imm: {l}"
                imm = int(src[3:], 16)
                lean_instrs.append(f".cmpl {imm} {parse_mem(dst)}")
            elif op.startswith("cmov"):
                cond = op[4:]
                lean_instrs.append(f".cmov .{cond} .{REGS[src]} .{REGS[dst]}")
            else:
                raise ValueError(f"Unknown op: {l}")
    return lines, lean_instrs, labels_list

out_lines = [
    "import SortLean.Machine",
    "",
    "namespace SortLean",
    "",
    "-- Auto-generated from kernels/*.s",
    "-- Every definition below is verified line-for-line against its source .s file.",
    ""
]

for name, fname in KERNELS:
    path = os.path.join(REPO, fname)
    raw_lines, instrs, labels = parse_file(path)
    out_lines.append(f"def {name}Prog : Array Instr := #[")
    for idx, ins in enumerate(instrs):
        comma = "," if idx + 1 < len(instrs) else ""
        out_lines.append(f"  {ins}{comma}")
    out_lines.append("]")
    out_lines.append("")
    if labels:
        lbl_str = ", ".join(f'({pc}, "{lbl}")' for pc, lbl in labels)
        out_lines.append(f"def {name}Labels : List (Nat × String) := [{lbl_str}]")
    else:
        out_lines.append(f"def {name}Labels : List (Nat × String) := []")
    out_lines.append("")
    raw_list = ", ".join(f'"{l}"' for l in raw_lines)
    out_lines.append(f"def {name}RawLines : List String := [{raw_list}]")
    out_lines.append(f"theorem {name}_matches_file : renderLines {name}Labels 0 {name}Prog.toList = {name}RawLines := by decide")
    out_lines.append("")

out_lines.append("end SortLean")
out_lines.append("")

with open(OUT, "w") as f:
    f.write("\n".join(out_lines))

print(f"Wrote {OUT} with {len(KERNELS)} kernels.")
