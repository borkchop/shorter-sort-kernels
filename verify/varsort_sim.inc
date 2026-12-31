/*
 * varsort_sim.inc - variable-length mode of verify_sim.
 * Usage: verify_sim --var N kernel.s [kernel2.s ...]
 *
 * buffer[0] = k, 1 <= k <= N. The kernel sorts buffer[1..k] in place.
 * buffer[0] must not be written, and no access may go past buffer[k].
 * Allowed registers: eax, ecx, edx, r8d, r9d, r10d (the six used by AlphaDev).
 */
enum { V_LOAD, V_STORE, V_MOV, V_CMP, V_CMPI, V_CMOVL, V_CMOVLE, V_CMOVG, V_CMOVGE,
       V_JMP, V_JE, V_JL, V_JLE, V_JG, V_JGE, V_JNE };
static const char *VREG[6] = {"%eax","%ecx","%edx","%r8d","%r9d","%r10d"};

typedef struct { int op, a, b; } VInsn;
typedef struct { VInsn p[MAX_INSNS]; int n, labels, nlabels; int lab[32], labpc[32]; int used; } VProg;

static void vdie(const char *path, int line, const char *msg) {
    printf("REJECT %s: line %d: %s\n", path, line, msg);
}
static int vreg(const char *s) {
    if (!s) return -1;
    for (int i = 0; i < 6; i++) if (!strcmp(s, VREG[i])) return i;
    return -1;
}
static int vmem(const char *s, int N) {
    if (!s) return -1;
    size_t l = strlen(s);
    if (l < 4 || strcmp(s + l - 4, "(%0)")) return -1;
    if (l == 4) return 0;
    char *end;
    long off = strtol(s, &end, 0);
    if (end == s || end != s + l - 4 || off < 0 || off % 4 || off / 4 > N) return -1;
    return (int)(off / 4);
}

#define VFAIL(msg) do { vdie(path, lineno, msg); fclose(f); return -1; } while (0)
static int vload(const char *path, int N, VProg *v) {
    FILE *f = fopen(path, "r");
    if (!f) { printf("REJECT %s: cannot open\n", path); return -1; }
    memset(v, 0, sizeof *v);
    char line[512], target[MAX_INSNS][16];
    const char *cmov[] = {"cmovl","cmovle","cmovg","cmovge"};
    const char *jumps[] = {"jmp","je","jl","jle","jg","jge","jne"};
    int lineno = 0;
    while (fgets(line, sizeof line, f)) {
        lineno++;
        char *h = strpbrk(line, "#;");
        if (h) *h = 0;
        for (char *q = line; *q; q++) if (*q == ',') *q = ' ';
        char *t[4] = {0};
        int nt = 0;
        for (char *q = strtok(line, " \t\r\n"); q; q = strtok(NULL, " \t\r\n")) {
            if (nt == 4) VFAIL("too many operands");
            t[nt++] = q;
        }
        if (!nt) continue;
        size_t l = strlen(t[0]);
        if (t[0][l-1] == ':') {
            if (nt != 2-1) VFAIL("label must be on its own line");
            char *end;
            long x = strtol(t[0], &end, 0);
            if (end == t[0] || *end != ':' || x < 0 || x > 99) VFAIL("only numeric labels are supported");
            if (v->nlabels >= 32) VFAIL("too many labels");
            v->lab[v->nlabels] = (int)x;
            v->labpc[v->nlabels++] = v->n;
            continue;
        }
        if (v->n >= MAX_INSNS) VFAIL("too many instructions");
        VInsn in = {-1, 0, 0};
        int j = -1;
        for (int i = 0; i < 7; i++) if (!strcmp(t[0], jumps[i])) j = i;
        if (j >= 0) {
            if (nt != 2 || strlen(t[1]) < 2 || strlen(t[1]) > 4 || t[1][strlen(t[1])-1] != 'f')
                VFAIL("only forward jumps to numeric labels are supported");
            in.op = V_JMP + j;
            strcpy(target[v->n], t[1]);
        } else {
            if (nt != 3) VFAIL("expected 'op src, dst'");
            int ra = vreg(t[1]), rb = vreg(t[2]);
            if (!strcmp(t[0], "mov")) {
                int ma = vmem(t[1], N), mb = vmem(t[2], N);
                if (ma >= 0 && rb >= 0) in = (VInsn){V_LOAD, ma, rb};
                else if (ra >= 0 && mb >= 0) {
                    if (mb == 0) VFAIL("write to buffer[0]");
                    in = (VInsn){V_STORE, ra, mb};
                } else if (ra >= 0 && rb >= 0) in = (VInsn){V_MOV, ra, rb};
                else VFAIL("illegal mov operands or register outside the six allowed registers");
            } else if (!strcmp(t[0], "cmpl")) {
                if (t[1][0] != '$' || strcmp(t[2], "(%0)")) VFAIL("cmpl must compare an immediate with (%0)");
                char *end;
                long x = strtol(t[1]+1, &end, 0);
                if (end == t[1]+1 || *end || x < INT_MIN || x > INT_MAX) VFAIL("illegal immediate");
                in = (VInsn){V_CMPI, (int)x, 0};
            } else {
                int c = -1;
                for (int i = 0; i < 4; i++) if (!strcmp(t[0], cmov[i])) c = i;
                if (ra < 0 || rb < 0) VFAIL("expected two of the six allowed registers");
                if (!strcmp(t[0], "cmp")) in = (VInsn){V_CMP, ra, rb};
                else if (c >= 0) in = (VInsn){V_CMOVL+c, ra, rb};
                else VFAIL("opcode outside the VarSort model");
            }
        }
        v->p[v->n++] = in;
    }
    for (int i = 0; i < v->n; i++) {
        VInsn *in = &v->p[i];
        if (in->op >= V_JMP) {
            char *end;
            long x = strtol(target[i], &end, 0);
            if (end == target[i] || strcmp(end, "f")) VFAIL("illegal jump target");
            int dst = -1;
            for (int q = 0; q < v->nlabels; q++)
                if (v->lab[q] == x && v->labpc[q] > i) { dst = v->labpc[q]; break; }
            if (dst < 0) VFAIL("jump has no forward label");
            in->a = dst;
        } else {
            if (in->op != V_LOAD && in->op != V_CMPI) v->used |= 1 << in->a;
            if (in->op != V_STORE && in->op != V_CMPI) v->used |= 1 << in->b;
        }
    }
    for (int q = 0; q < v->nlabels; q++) if (v->labpc[q] < v->n) v->labels++;
    fclose(f);
    return 0;
}
#undef VFAIL

static int vrun(const VProg *v, const int *input, int k, int iv, int fl) {
    int mem[MAX_N+1], orig[MAX_N+1], exp[MAX_N], r[6];
    for (int i = 0; i <= MAX_N; i++) orig[i] = mem[i] = 0x5a5a0000 + i;
    orig[0] = mem[0] = k;
    for (int i = 0; i < k; i++) { orig[i+1] = mem[i+1] = input[i]; exp[i] = input[i]; }
    for (int i = 1; i < k; i++) {
        int x = exp[i], j = i;
        while (j > 0 && exp[j-1] > x) { exp[j] = exp[j-1]; j--; }
        exp[j] = x;
    }
    for (int i = 0; i < 6; i++) r[i] = iv == 0 ? INT_MIN : iv == 1 ? i * 17 - 100 : INT_MAX;
    int flag = fl - 1, pc = 0;
    while (pc < v->n) {
        VInsn in = v->p[pc++];
        int c = 0;
        switch (in.op) {
        case V_LOAD:
            if (in.a > k) return -1;
            r[in.b] = mem[in.a]; break;
        case V_STORE:
            if (in.b < 1 || in.b > k) return -2;
            mem[in.b] = r[in.a]; break;
        case V_MOV: r[in.b] = r[in.a]; break;
        case V_CMP: flag = (r[in.b] > r[in.a]) - (r[in.b] < r[in.a]); break;
        case V_CMPI: flag = (mem[0] > in.a) - (mem[0] < in.a); break;
        default:
            c = (in.op == V_JMP) ||
                ((in.op == V_CMOVL || in.op == V_JL) && flag < 0) ||
                ((in.op == V_CMOVLE || in.op == V_JLE) && flag <= 0) ||
                ((in.op == V_CMOVG || in.op == V_JG) && flag > 0) ||
                ((in.op == V_CMOVGE || in.op == V_JGE) && flag >= 0) ||
                (in.op == V_JE && flag == 0) || (in.op == V_JNE && flag != 0);
            if (in.op >= V_JMP) { if (c) pc = in.a; }
            else if (c) r[in.b] = r[in.a];
        }
    }
    if (mem[0] != k) return -2;
    for (int i = 0; i < k; i++) if (mem[i+1] != exp[i]) return -3;
    for (int i = k+1; i <= MAX_N; i++) if (mem[i] != orig[i]) return -2;
    return 0;
}

static uint64_t vrng = UINT64_C(0x243f6a8885a308d3);
static int vrandom(void) {
    vrng ^= vrng << 13; vrng ^= vrng >> 7; vrng ^= vrng << 17;
    static const int ex[6] = {INT_MIN, INT_MIN+1, -1, 0, INT_MAX-1, INT_MAX};
    if ((vrng & 7) == 0) return ex[(vrng >> 3) % 6];
    return (int32_t)(uint32_t)(vrng >> 16);
}

static int vverify(const char *path, int N) {
    static VProg v;
    if (vload(path, N, &v)) return 1;
    long runs = 0, fails = 0;
    int total = 0;
    char counts[128] = "";
    for (int k = 1; k <= N; k++) {
        int nk = 0;
        for (int mask = 0; mask < (1 << (k-1)); mask++) {
            int perm[MAX_N];
            perm[0] = 1;
            for (int j = 1; j < k; j++) perm[j] = perm[j-1] + ((mask >> (j-1)) & 1);
            do {
                nk++;
                for (int iv = 0; iv < 3; iv++) for (int fl = 0; fl < 3; fl++) {
                    int rc = vrun(&v, perm, k, iv, fl);
                    runs++;
                    if (rc) { if (fails < 5) printf("  FAIL k=%d init=%d/%d code=%d\n", k, iv, fl, rc); fails++; }
                }
            } while (next_perm(perm, k));
        }
        total += nk;
        size_t l = strlen(counts);
        snprintf(counts+l, sizeof counts-l, "%s%d", k == 1 ? "" : "/", nk);
        for (int t = 0; t < 3000; t++) {
            int in[MAX_N];
            for (int i = 0; i < k; i++) in[i] = vrandom();
            int rc = vrun(&v, in, k, t % 3, (t / 3) % 3);
            runs++;
            if (rc) { if (fails < 5) printf("  FAIL random k=%d code=%d\n", k, rc); fails++; }
        }
    }
    printf("%s %s | VarSort%d | len=%d internal_labels=%d len_with_labels=%d | regs=%d/6 | k=1..%d | weak_orders=%d (%s) | init_states=9 | random_extreme=%d | runs=%ld | failures=%ld\n",
           fails ? "SIM_FAIL" : "SIM_VERIFIED_PASS", path, N, v.n, v.labels, v.n+v.labels,
           __builtin_popcount((unsigned)v.used), N, total, counts, 3000*N, runs, fails);
    return fails ? 1 : 0;
}

static int vmain(int argc, char **argv) {
    if (argc < 4) { fprintf(stderr, "usage: %s --var N kernel.s [kernel2.s ...]\n", argv[0]); return 2; }
    int N = atoi(argv[2]);
    if (N < 1 || N > 6) { fprintf(stderr, "VarSort N must be 1..6\n"); return 2; }
    int rc = 0;
    for (int i = 3; i < argc; i++) rc |= vverify(argv[i], N);
    return rc;
}
