import os, re, sys
HERE=os.path.dirname(os.path.abspath(__file__))
base=os.path.join(HERE,'..','..','kernels')
kernels=[('VarSort5','varsort5_52.s',5,True),('Sort6','sort6_56.s',6,False),('Sort7_73','sort7_73.s',7,False),('Sort7_74','sort7_74.s',7,False),('Sort8','sort8_90.s',8,False),('VarSort4','varsort4_35.s',4,True)]
regs=['eax','ebx','ecx','edx','r8d','r9d','r10d','r11d','r12d','r13d','r14d']
def operand(s):
    s=s.strip()
    if s.startswith('%'): return s[1:]
    m=re.match(r'(-?0x[0-9a-f]+|-?\d+)?\(%0\)',s)
    if m:
        off=int(m.group(1),0) if m.group(1) else 0
        return f'buf[{off//4}]'
    if s.startswith('$'): return s[1:]
    raise ValueError(s)
out=[]
out.append('#include <stdio.h>\n#include <stdlib.h>\n#include <string.h>\n#include <stdint.h>\n#include <stdbool.h>\nstatic uint64_t rng=88172645463325252ULL; static uint32_t rnd(){rng^=rng<<13;rng^=rng>>7;rng^=rng<<17;return (uint32_t)rng;}')
for name,file,n,var in kernels:
    lines=[l.strip() for l in open(os.path.join(base,file)) if l.strip()]
    # resolve numeric local labels: label occurrences in order, jump Nf = next occurrence
    label_pos={}
    for i,l in enumerate(lines):
        m=re.match(r'(\d+):$',l)
        if m: label_pos.setdefault(m.group(1),[]).append(i)
    out.append(f'static void run_{name}(int32_t*buf,int32_t*init,int flaginit){{')
    for r in regs: out.append(f'int32_t {r}=init[{regs.index(r)}];')
    out.append('int cmpv=flaginit;')
    for i,l in enumerate(lines):
        m=re.match(r'(\d+):$',l)
        if m:
            out.append(f'L_{name}_{i}: ;'); continue
        parts=l.split(None,1); op=parts[0]; args=[a.strip() for a in parts[1].split(',')] if len(parts)>1 else []
        if op=='mov': out.append(f'{operand(args[1])}={operand(args[0])};')
        elif op in ('cmp','cmpl'): out.append(f'cmpv=({operand(args[1])}>{operand(args[0])})-({operand(args[1])}<{operand(args[0])});')
        elif op.startswith('cmov'):
            cond={'cmovl':'cmpv<0','cmovle':'cmpv<=0','cmovg':'cmpv>0','cmovge':'cmpv>=0','cmove':'cmpv==0'}[op]
            out.append(f'if({cond}) {operand(args[1])}={operand(args[0])};')
        elif op in ('je','jle','jl','jg','jge','jmp'):
            cond={'je':'cmpv==0','jle':'cmpv<=0','jl':'cmpv<0','jg':'cmpv>0','jge':'cmpv>=0','jmp':'1'}[op]
            tgt=args[0]; num=tgt[:-1]
            dest=[p for p in label_pos[num] if p>i][0]
            out.append(f'if({cond}) goto L_{name}_{dest};')
        else: raise ValueError(l)
    out.append('}')
    out.append(f'static long long total_{name}=0,fail_{name}=0;')
    out.append(f'static void check_{name}(int32_t*vals,int k){{int32_t buf[16],orig[16],init[11]; for(int i=0;i<16;i++)buf[i]=orig[i]=777000+i; if({str(var).lower()}){{buf[0]=orig[0]=k; for(int i=0;i<k;i++)buf[1+i]=orig[1+i]=vals[i];}} else for(int i=0;i<k;i++)buf[i]=orig[i]=vals[i]; for(int i=0;i<11;i++)init[i]=(int32_t)rnd(); run_{name}(buf,init,(int)(rnd()%3)-1); total_{name}++; int bad=0; int32_t sorted[8]; for(int i=0;i<k;i++)sorted[i]=vals[i]; for(int i=0;i<k;i++)for(int j=i+1;j<k;j++)if(sorted[j]<sorted[i]){{int32_t t=sorted[i];sorted[i]=sorted[j];sorted[j]=t;}} if({str(var).lower()}){{if(buf[0]!=k)bad=1; for(int i=0;i<k;i++)if(buf[1+i]!=sorted[i])bad=1; for(int i=k+1;i<16;i++)if(buf[i]!=orig[i])bad=1;}} else {{for(int i=0;i<k;i++)if(buf[i]!=sorted[i])bad=1; for(int i=k;i<16;i++)if(buf[i]!=orig[i])bad=1;}} if(bad){{fail_{name}++; if(fail_{name}<=3){{printf("FAIL {name} k=%d vals=",k); for(int i=0;i<k;i++)printf("%d ",vals[i]); printf("buf="); for(int i=0;i<10;i++)printf("%d ",buf[i]); printf("\\n");}}}} }}')
    out.append(f'static void gen_{name}(int32_t*vals,int pos,int maxr,int k){{if(pos==k){{check_{name}(vals,k);return;}} for(int r=0;r<k;r++){{vals[pos]=r; gen_{name}(vals,pos+1,r>maxr?r:maxr,k);}}}}')
out.append('int main(){int32_t vals[8];')
for name,file,n,var in kernels:
    if var:
        out.append(f'for(int k=1;k<={n};k++) gen_{name}(vals,0,-1,k);')
    else:
        out.append(f'gen_{name}(vals,0,-1,{n});')
    # random inputs, random initial states (check_ uses random init each run)
    out.append(f'for(int t=0;t<20000;t++){{int k={n}; if({str(var).lower()}) k=1+rnd()%{n}; for(int i=0;i<k;i++)vals[i]=(int32_t)rnd(); if(t%7==0&&k>1)vals[1]=vals[0]; check_{name}(vals,k);}}')
    out.append(f'printf("{name} total=%lld fail=%lld\\n",total_{name},fail_{name});')
out.append('return 0;}')
open(os.path.join(HERE,'sim.c'),'w').write('\n'.join(out))
print('generated')
