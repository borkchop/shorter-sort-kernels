cmpl $0x2, (%0)
jl 0f
mov 0x4(%0), %eax
mov 0x8(%0), %ecx
je 1f
mov 0xc(%0), %edx
mov %eax, %r8d
cmp %edx, %eax
cmovg %edx, %eax
cmovl %edx, %r8d
mov %ecx, %r9d
cmp %r8d, %ecx
cmovg %r8d, %ecx
cmovg %r9d, %r8d
mov %r8d, 0xc(%0)
1:
mov %eax, %edx
cmp %ecx, %eax
cmovg %ecx, %eax
cmovl %ecx, %edx
mov %eax, 0x4(%0)
mov %edx, 0x8(%0)
0:
