# Kernels

| File | Length | Registers |
|---|---:|---|
| sort6_56.s | 56 | eax, ebx, ecx, edx, r8d-r11d |
| sort7_73.s | 73 | eax, ebx, ecx, edx, r8d-r14d |
| sort8_90.s | 90 | eax, ebx, ecx, edx, r8d-r14d |

`sort_kernels.h` contains the same kernels, plus AlphaDev's baselines, as C inline assembly macros (`S6_ASM`, `S7_ASM`, `S8_ASM`, `AD6_ASM`, `AD7_ASM`, `AD8_ASM`). The buffer pointer is operand 0, so memory operands use `(%0)`.

Sort7 is shorter than AlphaDev's 76 but slower in latency. See ../README.md.
