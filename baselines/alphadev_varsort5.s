mov 0x4(%0), %eax
cmpl $0x1, (%0)
cmovg %eax, %ecx
je 0f
mov 0x8(%0), %edx
cmp %edx, %ecx
cmovg %edx, %eax
cmovl %edx, %ecx
mov %eax, 0x4(%0)
cmpl $0x2, (%0)
mov %ecx, 0x8(%0)
je 0f
mov 0xc(%0), %r8d
mov %ecx, %r9d
cmp %r8d, %r9d
cmovg %r8d, %ecx
cmovl %r8d, %r9d
cmp %eax, %r8d
cmovle %eax, %ecx
cmovle %r8d, %eax
cmpl $0x3, (%0)
mov %r9d, %r10d
mov %eax, 0x4(%0)
mov %r10d, 0xc(%0)
mov %ecx, %edx
jmp 1f
1:
mov %edx, 0x8(%0)
je 0f
mov 0x10(%0), %r8d
cmp %r8d, %ecx
cmovl %r8d, %r9d
cmovge %r8d, %ecx
cmovl %r10d, %edx
cmp %eax, %ecx
cmovle %eax, %ecx
cmovl %r8d, %eax
cmp %r9d, %edx
cmovg %r8d, %edx
cmovge %r10d, %r9d
cmpl $0x5, (%0)
mov %ecx, 0x8(%0)
mov %eax, 0x4(%0)
mov %r9d, 0x10(%0)
jmp 2f
2:
mov %edx, 0xc(%0)
mov %ecx, %eax
mov %edx, %r10d
jl 0f
mov 0x14(%0), %r8d
mov %r9d, 0x14(%0)
cmp %ecx, %r8d
cmovle %r8d, %eax
mov %eax, 0x8(%0)
mov 0x4(%0), %eax
cmovg %r8d, %ecx
cmp %ecx, %edx
cmovl %ecx, %r10d
cmovg %ecx, %edx
cmp %ecx, %r9d
mov %edx, 0xc(%0)
cmovge %r10d, %r9d
mov %edx, 0xc(%0)
mov %r9d, %edx
mov 0x10(%0), %edx
cmovl %ecx, %edx
mov %edx, 0x14(%0)
mov 0x4(%0), %eax
mov %r9d, 0x10(%0)
mov 0x4(%0), %eax
cmpl $0x1, (%0)
cmovg %eax, %ecx
jle 0f
mov 0x8(%0), %edx
cmp %eax, %r8d
cmovle %r8d, %eax
cmovg %edx, %ecx
mov %ecx, 0x8(%0)
mov %eax, 0x4(%0)
0:
