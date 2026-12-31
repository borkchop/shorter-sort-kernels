cmpl $0x1, (%0)
mov 0x4(%0), %eax
mov %eax, %ecx
je 0f
mov %eax, %edx
mov 0x8(%0), %r8d
mov %edx, %r9d
mov %edx, %r10d
cmp %ecx, %r8d
cmovge %r8d, %r9d
cmovle %r8d, %r10d
cmpl $0x2, (%0)
mov %r10d, 0x4(%0)
jmp 1f
cmovg %eax, %r9d
mov %r9d, 0x8(%0)
cmovg %ecx, %r10d
mov %r9d, 0x8(%0)
cmp %ecx, %edx
mov %eax, %ecx
mov %r8d, %edx
cmp %edx, %r8d
1:
mov %r9d, %r8d
mov %r9d, 0x8(%0)
je 0f
mov 0xc(%0), %eax
cmp %r8d, %eax
cmovl %eax, %r8d
cmovg %eax, %r9d
cmp %r10d, %eax
cmovle %r10d, %r8d
cmovl %eax, %r10d
cmpl $0x3, (%0)
mov %r8d, 0x8(%0)
mov %r10d, 0x4(%0)
mov %r9d, 0xc(%0)
je 0f
mov 0x10(%0), %eax
mov %r8d, %r10d
cmp %r8d, %eax
cmovle %eax, %r10d
cmovg %eax, %r8d
mov %r9d, %ecx
cmp %eax, %r9d
cmovl %r9d, %r8d
cmovle %eax, %r9d
mov %r8d, 0xc(%0)
mov %r9d, 0x8(%0)
mov 0x4(%0), %r8d
cmp %r8d, %r10d
mov %r10d, %ecx
cmovle %r8d, %r10d
cmovle %ecx, %r8d
mov %r8d, 0x4(%0)
mov %r10d, 0x8(%0)
mov %r9d, 0x10(%0)
0:
