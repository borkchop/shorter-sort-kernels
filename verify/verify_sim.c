/*
 * verify_sim.c - exhaustive simulator for AlphaDev-model fixed-length sorting kernels.
 *
 * Usage: verify_sim N kernel.s [kernel2.s ...]
 *        verify_sim --var N kernel.s [kernel2.s ...]   (variable-length kernels)
 *
 * Model checked (AlphaDev, Mankowitz et al., Nature 618 (2023)):
 *   - instructions: mov, cmp, cmovl, cmovle, cmovg, cmovge (AT&T syntax)
 *   - cmp and cmov take register operands only; mov may load/store buffer[i] as off(%0)
 *   - registers: Sort6 uses eax, ebx, ecx, edx, r8d-r11d (8);
 *                Sort7/Sort8 use eax, ebx, ecx, edx, r8d-r14d (11)
 *   - length = number of instructions
 *   - the kernel sorts N signed 32-bit ints in place, buffer[0..N-1]
 *
 * For every weak ordering of N elements (all tie patterns; 4683 / 47293 / 545835 for
 * N = 6 / 7 / 8) the kernel is simulated from 9 adversarial initial states:
 * 3 garbage presets for every register (INT_MIN, a mixed pattern, INT_MAX) x
 * 3 initial flag states (less, equal, greater). A read of a register or flag that the
 * kernel has not written is allowed and yields the garbage value, as on real hardware.
 * Every output cell must be written by the kernel itself.
 *
 * Exit status 0 only if every kernel passes.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <limits.h>

#define MAX_REGS 11
#define MAX_INSNS 512
#define MAX_N 8

enum { OP_LOAD, OP_STORE, OP_MOV, OP_CMP, OP_CMOVL, OP_CMOVLE, OP_CMOVG, OP_CMOVGE };
static const char *REGNAME[MAX_REGS] = {"eax","ebx","ecx","edx","r8d","r9d","r10d","r11d","r12d","r13d","r14d"};

typedef struct { int op, src, dst; } Insn;

static int parse_reg(const char *s) {
    while (*s == '%') s++;
    for (int i = 0; i < MAX_REGS; i++) if (strcmp(s, REGNAME[i]) == 0) return i;
    return -1;
}

static int parse_mem(const char *s, int N) {
    long off;
    if (strcmp(s, "(%0)") == 0) off = 0;
    else {
        char *end;
        off = strtol(s, &end, 0);
        if (end == s || strcmp(end, "(%0)") != 0 || off < 0 || off % 4) return -1;
    }
    if (off / 4 >= N) return -1;
    return (int)(off / 4);
}

static int load_prog(const char *path, int N, Insn *prog, char *err, size_t errsz) {
    FILE *f = fopen(path, "r");
    if (!f) { snprintf(err, errsz, "cannot open %s", path); return -1; }
    char line[512];
    int n = 0, lineno = 0;
    while (fgets(line, sizeof line, f)) {
        lineno++;
        char *h = strpbrk(line, "#;");
        if (h) *h = 0;
        for (char *q = line; *q; q++) if (*q == ',') *q = ' ';
        char op[32], a[64], b[64], extra[64];
        int k = sscanf(line, "%31s %63s %63s %63s", op, a, b, extra);
        if (k <= 0) continue;
        if (k != 3) { snprintf(err, errsz, "line %d: expected 'op src, dst'", lineno); fclose(f); return -1; }
        if (n >= MAX_INSNS) { snprintf(err, errsz, "too many instructions"); fclose(f); return -1; }
        Insn ins;
        if (strcmp(op, "mov") == 0) {
            int ma = parse_mem(a, N), mb = parse_mem(b, N);
            int ra = parse_reg(a), rb = parse_reg(b);
            if (ma >= 0 && rb >= 0) { ins.op = OP_LOAD; ins.src = ma; ins.dst = rb; }
            else if (ra >= 0 && mb >= 0) { ins.op = OP_STORE; ins.src = ra; ins.dst = mb; }
            else if (ra >= 0 && rb >= 0) { ins.op = OP_MOV; ins.src = ra; ins.dst = rb; }
            else { snprintf(err, errsz, "line %d: illegal mov operands '%s, %s' (memory index out of range, unknown register, or mem-to-mem)", lineno, a, b); fclose(f); return -1; }
        } else {
            int ra = parse_reg(a), rb = parse_reg(b);
            if (ra < 0 || rb < 0) { snprintf(err, errsz, "line %d: %s needs two registers from the allowed set, got '%s, %s'", lineno, op, a, b); fclose(f); return -1; }
            ins.src = ra; ins.dst = rb;
            if (!strcmp(op, "cmp")) ins.op = OP_CMP;
            else if (!strcmp(op, "cmovl")) ins.op = OP_CMOVL;
            else if (!strcmp(op, "cmovle")) ins.op = OP_CMOVLE;
            else if (!strcmp(op, "cmovg")) ins.op = OP_CMOVG;
            else if (!strcmp(op, "cmovge")) ins.op = OP_CMOVGE;
            else { snprintf(err, errsz, "line %d: opcode '%s' is not in the AlphaDev model", lineno, op); fclose(f); return -1; }
        }
        prog[n++] = ins;
    }
    fclose(f);
    return n;
}

static int next_perm(int *a, int n) {
    int i = n - 2;
    while (i >= 0 && a[i] >= a[i + 1]) i--;
    if (i < 0) return 0;
    int j = n - 1;
    while (a[j] <= a[i]) j--;
    int t = a[i]; a[i] = a[j]; a[j] = t;
    for (int l = i + 1, r = n - 1; l < r; l++, r--) { t = a[l]; a[l] = a[r]; a[r] = t; }
    return 1;
}

static int verify_one(const char *path, int N) {
    Insn prog[MAX_INSNS];
    char err[256];
    int len = load_prog(path, N, prog, err, sizeof err);
    if (len < 0) { printf("REJECT %s: %s\n", path, err); return 1; }
    int allowed = (N <= 6) ? 8 : 11;
    int counts[8] = {0};
    unsigned used = 0;
    for (int i = 0; i < len; i++) {
        counts[prog[i].op]++;
        if (prog[i].op != OP_LOAD && prog[i].src >= allowed) { printf("REJECT %s: register %%%s is outside the %d-register budget for N=%d\n", path, REGNAME[prog[i].src], allowed, N); return 1; }
        if (prog[i].op != OP_STORE && prog[i].dst >= allowed) { printf("REJECT %s: register %%%s is outside the %d-register budget for N=%d\n", path, REGNAME[prog[i].dst], allowed, N); return 1; }
        if (prog[i].op != OP_LOAD) used |= 1u << prog[i].src;
        if (prog[i].op != OP_STORE) used |= 1u << prog[i].dst;
    }
    int nregs = __builtin_popcount(used);
    int nwo = 0, fails = 0;
    long runs = 0;
    int init_vals[3] = { INT_MIN, 0, INT_MAX };
    int init_flags[3] = { -1, 0, 1 };
    for (int mask = 0; mask < (1 << (N - 1)); mask++) {
        int rel[MAX_N];
        rel[0] = 1;
        for (int j = 0; j < N - 1; j++) rel[j + 1] = rel[j] + ((mask >> j) & 1);
        int perm[MAX_N];
        memcpy(perm, rel, sizeof perm);
        do {
            nwo++;
            for (int iv = 0; iv < 3; iv++) for (int fl = 0; fl < 3; fl++) {
                int mem[MAX_N]; uint8_t written[MAX_N] = {0};
                memcpy(mem, perm, N * sizeof(int));
                int reg[MAX_REGS];
                for (int r = 0; r < MAX_REGS; r++) reg[r] = init_vals[iv] + (iv == 1 ? r * 17 - 100 : 0);
                int flag = init_flags[fl];
                runs++;
                for (int i = 0; i < len; i++) {
                    Insn in = prog[i];
                    switch (in.op) {
                        case OP_LOAD: reg[in.dst] = mem[in.src]; break;
                        case OP_STORE: mem[in.dst] = reg[in.src]; written[in.dst] = 1; break;
                        case OP_MOV: reg[in.dst] = reg[in.src]; break;
                        case OP_CMP: flag = (reg[in.dst] < reg[in.src]) ? -1 : (reg[in.dst] > reg[in.src]) ? 1 : 0; break;
                        case OP_CMOVL: if (flag < 0) reg[in.dst] = reg[in.src]; break;
                        case OP_CMOVLE: if (flag <= 0) reg[in.dst] = reg[in.src]; break;
                        case OP_CMOVG: if (flag > 0) reg[in.dst] = reg[in.src]; break;
                        case OP_CMOVGE: if (flag >= 0) reg[in.dst] = reg[in.src]; break;
                    }
                }
                int bad = 0;
                for (int k = 0; k < N; k++) if (mem[k] != rel[k] || !written[k]) bad = 1;
                if (bad) {
                    if (fails < 5) {
                        printf("  FAIL input=[");
                        for (int k = 0; k < N; k++) printf("%s%d", k ? "," : "", perm[k]);
                        printf("] init_regs=%d init_flags=%d got=[", iv, fl);
                        for (int k = 0; k < N; k++) printf("%s%d%s", k ? "," : "", mem[k], written[k] ? "" : "(unwritten)");
                        printf("]\n");
                    }
                    fails++;
                }
            }
        } while (next_perm(perm, N));
    }
    printf("%s %s | N=%d | len=%d | loads=%d stores=%d mov=%d cmp=%d cmov=%d | regs=%d/%d | weak_orders=%d | init_states=9 | runs=%ld | failures=%d\n",
           fails ? "SIM_FAIL" : "SIM_VERIFIED_PASS", path, N, len, counts[OP_LOAD], counts[OP_STORE], counts[OP_MOV],
           counts[OP_CMP], counts[OP_CMOVL] + counts[OP_CMOVLE] + counts[OP_CMOVG] + counts[OP_CMOVGE],
           nregs, allowed, nwo, runs, fails);
    return fails ? 1 : 0;
}

#include "varsort_sim.inc"

int main(int argc, char **argv) {
    if (argc >= 2 && !strcmp(argv[1], "--var")) return vmain(argc, argv);
    if (argc < 3) { fprintf(stderr, "usage: %s N kernel.s [kernel2.s ...]\n", argv[0]); return 2; }
    int N = atoi(argv[1]);
    if (N < 2 || N > MAX_N) { fprintf(stderr, "N must be 2..%d\n", MAX_N); return 2; }
    int rc = 0;
    for (int i = 2; i < argc; i++) rc |= verify_one(argv[i], N);
    return rc;
}
