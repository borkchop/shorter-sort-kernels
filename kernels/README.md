# Kernels

| File | Length | Registers |
|---|---:|---|
| sort6_56.s | 56 | eax, ebx, ecx, edx, r8d-r11d |
| sort7_73.s | 73 | eax, ebx, ecx, edx, r8d-r14d |
| sort7_74.s | 74 | eax, ebx, ecx, edx, r8d-r14d |
| sort8_90.s | 90 | eax, ebx, ecx, edx, r8d-r14d |

`sort_kernels.h` contains the same kernels, plus AlphaDev's baselines, as C inline assembly macros (`S6_ASM`, `S7_ASM`, `S7_74_ASM`, `S8_ASM`, `AD6_ASM`, `AD7_ASM`, `AD8_ASM`). The buffer pointer is operand 0, so memory operands use `(%0)`.

Both Sort7 kernels are shorter than AlphaDev's 76. `sort7_73.s` (`S7_ASM`) has the fewest instructions but about 17% higher latency. `sort7_74.s` (`S7_74_ASM`) has latency within about 1% of AlphaDev's on the main benchmark, with about 0.5 to 1.5% slower throughput. See ../README.md.
