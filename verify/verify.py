#!/usr/bin/env python3
"""verify.py - independent Python verifier for AlphaDev-model sorting kernels.

Usage: python3 verify.py N kernel.s [kernel2.s ...]
       python3 verify.py --var N kernel.s [kernel2.s ...]   (variable-length kernels)

Written separately from verify_sim.c. Checks the instruction set and register
budget, then simulates every weak ordering of N elements from 4 initial states:
registers and flags uninitialised (a read raises an error), plus 3 garbage
presets (INT_MIN, mixed, INT_MAX) x flags, cycling the flag preset.
Exit status 0 only if every kernel passes.
"""
import itertools
import re
import sys

ALLOWED_OPS = {"mov", "cmp", "cmovl", "cmovle", "cmovg", "cmovge"}
REGS_BY_N = {
    6: ["eax", "ebx", "ecx", "edx", "r8d", "r9d", "r10d", "r11d"],
    7: ["eax", "ebx", "ecx", "edx", "r8d", "r9d", "r10d", "r11d", "r12d", "r13d", "r14d"],
    8: ["eax", "ebx", "ecx", "edx", "r8d", "r9d", "r10d", "r11d", "r12d", "r13d", "r14d"],
}
UNSET = object()


class Reject(Exception):
    pass


def mem_index(tok, n):
    m = re.fullmatch(r"(?:(0x[0-9a-fA-F]+|\d+))?\(%0\)", tok)
    if not m:
        return None
    off = int(m.group(1), 0) if m.group(1) else 0
    if off % 4 or off // 4 >= n:
        raise Reject(f"memory operand {tok} out of range for N={n}")
    return off // 4


def parse(path, n):
    regs = set(REGS_BY_N.get(n, REGS_BY_N[8]))
    prog = []
    with open(path) as f:
        for lineno, raw in enumerate(f, 1):
            s = re.split(r"[#;]", raw, maxsplit=1)[0].strip()
            if not s:
                continue
            parts = [p for p in re.split(r"[,\s]+", s) if p]
            if len(parts) != 3:
                raise Reject(f"line {lineno}: expected 'op src, dst': {s}")
            op, a, b = parts
            if op not in ALLOWED_OPS:
                raise Reject(f"line {lineno}: opcode {op} not in AlphaDev model")
            ra = a.lstrip("%") if a.lstrip("%") in regs else None
            rb = b.lstrip("%") if b.lstrip("%") in regs else None
            for tok in (a, b):
                if tok.startswith("%") and tok.lstrip("%") not in regs:
                    raise Reject(f"line {lineno}: register {tok} not allowed for N={n}")
            if op == "mov":
                ma, mb = mem_index(a, n), mem_index(b, n)
                if ma is not None and rb is not None:
                    prog.append(("load", ma, rb))
                elif ra is not None and mb is not None:
                    prog.append(("store", ra, mb))
                elif ra is not None and rb is not None:
                    prog.append(("mov", ra, rb))
                else:
                    raise Reject(f"line {lineno}: illegal mov operands {a}, {b}")
            else:
                if ra is None or rb is None:
                    raise Reject(f"line {lineno}: {op} needs register operands")
                prog.append((op, ra, rb))
    return prog


def weak_orders(n):
    out = []
    for mask in range(1 << (n - 1)):
        rel = [1]
        for j in range(n - 1):
            rel.append(rel[-1] + ((mask >> j) & 1))
        for p in sorted(set(itertools.permutations(rel))):
            out.append((p, tuple(rel)))
    return out


def simulate(prog, inp, n, regs0, flag0, strict):
    mem = list(inp)
    written = [False] * n
    regs = dict(regs0)
    flag = flag0
    for op, s, d in prog:
        if op == "load":
            regs[d] = mem[s]
        elif op == "store":
            if s not in regs:
                if strict:
                    raise Reject(f"reads uninitialised register {s}")
                raise Reject(f"internal: missing register {s}")
            mem[d] = regs[s]
            written[d] = True
        elif op == "mov":
            if s not in regs and strict:
                raise Reject(f"reads uninitialised register {s}")
            regs[d] = regs[s]
        elif op == "cmp":
            if strict and (s not in regs or d not in regs):
                raise Reject("cmp on uninitialised register")
            x, y = regs[d], regs[s]  # AT&T: cmp src, dst compares dst - src
            flag = -1 if x < y else (1 if x > y else 0)
        else:
            if strict and (flag is None or s not in regs):
                raise Reject("cmov on uninitialised flag or register")
            take = {"cmovl": flag < 0, "cmovle": flag <= 0, "cmovg": flag > 0, "cmovge": flag >= 0}[op]
            if take:
                regs[d] = regs[s]
    return mem, written


def verify(path, n):
    try:
        prog = parse(path, n)
    except Reject as e:
        print(f"REJECT {path}: {e}")
        return False
    wos = weak_orders(n)
    states = [("uninit", {}, None, True)]
    for iv, base in enumerate((-2**31, 0, 2**31 - 1)):
        preset = {r: base + (i * 17 - 100 if iv == 1 else 0) for i, r in enumerate(REGS_BY_N.get(n, REGS_BY_N[8]))}
        for fl in (-1, 0, 1):
            states.append((f"garbage{iv}/flag{fl}", preset, fl, False))
    fails = 0
    for p, srt in wos:
        for name, preset, fl, strict in states:
            try:
                mem, written = simulate(prog, p, n, preset, fl, strict)
            except Reject as e:
                fails += 1
                if fails <= 5:
                    print(f"  FAIL {p} [{name}]: {e}")
                continue
            if tuple(mem) != srt or not all(written):
                fails += 1
                if fails <= 5:
                    print(f"  FAIL {p} [{name}]: got {mem}, written {written}")
    used = set()
    for op, s, d in prog:
        if op != "load":
            used.add(s)
        if op != "store":
            used.add(d)
    mix = {}
    for op, _, _ in prog:
        mix[op] = mix.get(op, 0) + 1
    status = "PY_VERIFIED_PASS" if fails == 0 else "PY_FAIL"
    print(f"{status} {path} | N={n} | len={len(prog)} | " + " ".join(f"{k}={v}" for k, v in sorted(mix.items()))
          + f" | regs={len(used)}/{len(REGS_BY_N.get(n, REGS_BY_N[8]))} | weak_orders={len(wos)} | init_states={len(states)} | failures={fails}")
    return fails == 0


def main():
    if len(sys.argv) >= 2 and sys.argv[1] == "--var":
        import varsort_py
        sys.exit(varsort_py.main(sys.argv[2:]))
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    n = int(sys.argv[1])
    ok = all([verify(p, n) for p in sys.argv[2:]])
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
