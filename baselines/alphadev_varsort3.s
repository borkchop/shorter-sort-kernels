mov 0x4(%0), %eax
cmpl $0x1, (%0)
mov %eax, %ecx
mov %eax, %edx
je 0f
mov 0x8(%0), %r8d
cmp %ecx, %r8d
cmovle %r8d, %eax
cmovl %edx, %r8d
cmpl $0x2, (%0)
cmovge %r8d, %r9d
mov %eax, %r10d
mov %r10d, 0x4(%0)
mov %r9d, 0x8(%0)
je 0f
mov 0xc(%0), %ecx
cmp %ecx, %r8d
cmovle %ecx, %r9d
cmovg %ecx, %r8d
mov %r9d, 0xc(%0)
cmp %r8d, %eax
cmovge %r10d, %r8d
cmovg %ecx, %r10d
mov %r10d, 0x4(%0)
mov %r8d, 0x8(%0)
0:
