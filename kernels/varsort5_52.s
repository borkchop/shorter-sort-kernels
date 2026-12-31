cmpl $0x1, (%0)
jle 0f
mov 0x4(%0), %eax
mov 0x8(%0), %ecx
mov %eax, %edx
cmp %ecx, %eax
cmovg %ecx, %eax
cmovl %ecx, %edx
cmpl $0x2, (%0)
je 1f
mov 0xc(%0), %r8d
mov %edx, %r9d
cmp %r8d, %edx
cmovl %r8d, %r9d
cmovg %r8d, %edx
cmp %edx, %eax
cmovg %eax, %edx
cmovg %r8d, %eax
cmpl $0x3, (%0)
je 2f
mov 0x10(%0), %r8d
mov %r9d, %r10d
cmp %r8d, %r9d
cmovl %r8d, %r10d
cmovg %r8d, %r9d
cmp %r9d, %edx
cmovg %edx, %r9d
cmovg %r8d, %edx
cmp %edx, %eax
cmovg %eax, %edx
cmovg %r8d, %eax
cmpl $0x4, (%0)
je 3f
mov 0x14(%0), %r8d
mov %r10d, %ecx
cmp %r8d, %r10d
cmovl %r8d, %ecx
cmovg %r8d, %r10d
mov %ecx, 0x14(%0)
cmp %r10d, %r9d
cmovg %r9d, %r10d
cmovg %r8d, %r9d
cmp %r9d, %edx
cmovg %edx, %r9d
cmovg %r8d, %edx
cmp %edx, %eax
cmovg %eax, %edx
cmovg %r8d, %eax
3:
mov %r10d, 0x10(%0)
2:
mov %r9d, 0xc(%0)
1:
mov %eax, 0x4(%0)
mov %edx, 0x8(%0)
0:
