"""Independent Python verifier for variable-length sorting kernels.

Usage through verify.py: python3 verify.py --var N kernel.s [kernel2.s ...]
buffer[0] = k (1..N); buffer[1..k] are sorted; buffer[0] and the tail are unchanged.
"""
import itertools
import random
import re

REGS = ["%eax", "%ecx", "%edx", "%r8d", "%r9d", "%r10d"]
COND = {
    "e": lambda a, b: a == b,
    "ne": lambda a, b: a != b,
    "l": lambda a, b: a < b,
    "le": lambda a, b: a <= b,
    "g": lambda a, b: a > b,
    "ge": lambda a, b: a >= b,
}


class Bad(Exception):
    pass


class Unknown:
    """A value derived from an initial register or flag that was not set."""
    def __init__(self):
        self.depth = 0


def memory(tok, n):
    m = re.fullmatch(r"(0x[0-9a-fA-F]+|[0-9]+)?\(%0\)", tok)
    if not m:
        return None
    off = int(m.group(1), 0) if m.group(1) else 0
    if off % 4 or off // 4 > n:
        raise Bad("invalid memory operand " + tok)
    return off // 4


def reg(tok):
    if tok not in REGS:
        raise Bad("register not allowed: " + tok)
    return tok


def parse(path, n):
    prog, labels = [], []
    with open(path) as f:
        for no, raw in enumerate(f, 1):
            line = re.split(r"[#;]", raw, maxsplit=1)[0].strip()
            if not line:
                continue
            if re.fullmatch(r"[0-9]{1,2}:", line):
                labels.append((int(line[:-1]), len(prog)))
                continue
            p = line.split(None, 1)
            op = p[0]
            args = [x.strip() for x in p[1].split(",")] if len(p) > 1 else []
            try:
                if op in ("jmp", "je", "jl", "jle", "jg", "jge", "jne"):
                    if len(args) != 1 or not re.fullmatch(r"[0-9]{1,2}f", args[0]):
                        raise Bad("only forward jumps to numeric labels are allowed")
                    prog.append((op, int(args[0][:-1]), None))
                    continue
                if len(args) != 2:
                    raise Bad("expected two operands")
                a, b = args
                if op == "mov":
                    ma, mb = memory(a, n), memory(b, n)
                    if ma is not None:
                        prog.append(("load", ma, reg(b)))
                    elif mb is not None:
                        if mb == 0:
                            raise Bad("write to buffer[0]")
                        prog.append(("store", reg(a), mb))
                    else:
                        prog.append(("mov", reg(a), reg(b)))
                elif op == "cmpl":
                    if not re.fullmatch(r"\$(0x[0-9a-fA-F]+|[0-9]+)", a) or b != "(%0)":
                        raise Bad("cmpl must be $immediate, (%0)")
                    imm = int(a[1:], 0)
                    if imm >= 2**31:
                        raise Bad("immediate out of range")
                    prog.append(("cmpi", imm, None))
                elif op == "cmp" or op in ("cmovl", "cmovle", "cmovg", "cmovge"):
                    prog.append((op, reg(a), reg(b)))
                else:
                    raise Bad("opcode outside the VarSort model: " + op)
            except Bad as e:
                raise Bad(f"line {no}: {e}")
    linked = []
    for pc, (op, a, b) in enumerate(prog):
        if op.startswith("j"):
            dest = next((pos for lab, pos in labels if lab == a and pos > pc), None)
            if dest is None:
                raise Bad(f"jump at instruction {pc} has no forward label")
            a = dest
        linked.append((op, a, b))
    internal = sum(1 for _, pos in labels if pos < len(prog))
    used = set()
    for op, a, b in prog:
        for x in (a, b):
            if isinstance(x, str) and x in REGS:
                used.add(x)
    return linked, internal, used


# Symbolic execution propagates dependence on unknown initial values.
def unknown(*xs):
    return any(isinstance(x, Unknown) for x in xs)


def simulate(prog, n, k, vals, regs0, flags0):
    tail = [7000 + i for i in range(n + 2)]
    mem = [k] + list(vals) + tail[k + 1:]
    original = list(mem)
    r = dict(regs0)
    flags = flags0

    def get(x):
        return r[x]

    pc = 0
    while pc < len(prog):
        op, a, b = prog[pc]
        pc += 1
        if op == "load":
            if a > k:
                raise Bad(f"read of buffer[{a}] with k={k}")
            r[b] = mem[a]
        elif op == "store":
            if b < 1 or b > k:
                raise Bad(f"write of buffer[{b}] with k={k}")
            mem[b] = get(a)
        elif op == "mov":
            r[b] = get(a)
        elif op == "cmpi":
            flags = (mem[0], a)
        elif op == "cmp":
            flags = (get(b), get(a))
        else:
            c = op[4:] if op.startswith("cmov") else (None if op == "jmp" else op[1:])
            if c is None:
                take = True
            elif unknown(*flags):
                raise Bad("branch or conditional move depends on unknown flags")
            else:
                take = COND[c](*flags)
            if op.startswith("cmov"):
                if take:
                    r[b] = get(a)
            elif take:
                pc = a
    if mem != [k] + sorted(vals) + original[k + 1:]:
        raise Bad(f"k={k}, input={list(vals)}, got={mem}")


def weak(k):
    for mask in range(1 << (k - 1)):
        seq = [1]
        for j in range(k - 1):
            seq.append(seq[-1] + ((mask >> j) & 1))
        yield from sorted(set(itertools.permutations(seq)))


def verify(path, n):
    try:
        prog, internal, used = parse(path, n)
    except (Bad, OSError) as e:
        print(f"REJECT {path}: {e}")
        return False
    states = []
    for iv in range(3):
        rs = {r: (-2**31 if iv == 0 else (i * 17 - 100 if iv == 1 else 2**31 - 1))
              for i, r in enumerate(REGS)}
        for fl in ((-1, 0), (0, 0), (1, 0)):
            states.append((rs, fl))
    # Additional run: initial registers and flags are unknown. Stored outputs
    # and control flow must not depend on them.
    u = Unknown()
    states.append(({r: u for r in REGS}, (u, u)))
    rng = random.Random(20261231 + n)
    failures = runs = total = 0
    counts = []

    def check(k, vals, st):
        nonlocal failures, runs
        runs += 1
        try:
            simulate(prog, n, k, vals, *st)
        except Bad as e:
            failures += 1
            if failures <= 5:
                print(f"  FAIL {path}: k={k}: {e}")

    for k in range(1, n + 1):
        ws = list(weak(k))
        counts.append(len(ws))
        total += len(ws)
        for vals in ws:
            for st in states:
                check(k, vals, st)
        for t in range(1000):
            vals = []
            for _ in range(k):
                if t % 2:
                    vals.append(rng.choice([-2**31, -2**31 + 1, -1, 0, 1, 2**31 - 2, 2**31 - 1]))
                else:
                    vals.append(rng.randrange(-2**31, 2**31))
            check(k, vals, states[t % len(states)])
            t += 1
    status = "PY_VERIFIED_PASS" if failures == 0 else "PY_FAIL"
    print(f"{status} {path} | VarSort{n} | len={len(prog)} internal_labels={internal} len_with_labels={len(prog)+internal}"
          f" | regs={len(used)}/6 | k=1..{n} | weak_orders={total} ({'/'.join(map(str, counts))})"
          f" | init_states=9+1 uninitialized | random_extreme={1000*n} | runs={runs} | failures={failures}")
    return failures == 0


def main(argv):
    if len(argv) < 3:
        raise SystemExit(__doc__)
    n = int(argv[0])
    if not 1 <= n <= 6:
        raise SystemExit("VarSort N must be 1..6")
    return 0 if all([verify(p, n) for p in argv[1:]]) else 1
