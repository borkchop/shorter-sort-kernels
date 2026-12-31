namespace SortLean

/-- The 11 32-bit x86-64 registers used across all five kernels. -/
inductive Reg where
  | eax | ebx | ecx | edx
  | r8d | r9d | r10d | r11d | r12d | r13d | r14d
  deriving DecidableEq, Repr, BEq

def Reg.toAsm : Reg → String
  | .eax => "%eax"
  | .ebx => "%ebx"
  | .ecx => "%ecx"
  | .edx => "%edx"
  | .r8d => "%r8d"
  | .r9d => "%r9d"
  | .r10d => "%r10d"
  | .r11d => "%r11d"
  | .r12d => "%r12d"
  | .r13d => "%r13d"
  | .r14d => "%r14d"

def hexDigit : Nat → String
  | 0 => "0" | 1 => "1" | 2 => "2" | 3 => "3"
  | 4 => "4" | 5 => "5" | 6 => "6" | 7 => "7"
  | 8 => "8" | 9 => "9" | 10 => "a" | 11 => "b"
  | 12 => "c" | 13 => "d" | 14 => "e" | _ => "f"

def hexOfNat : Nat → String
  | n =>
    if n < 16 then hexDigit n
    else if n < 256 then hexDigit (n / 16) ++ hexDigit (n % 16)
    else hexDigit (n / 256) ++ hexDigit ((n / 16) % 16) ++ hexDigit (n % 16)

/-- Operands: either a register or a 4-byte-aligned word slot `4*idx(%0)`. -/
inductive Loc where
  | reg (r : Reg)
  | mem (idx : Nat)
  deriving DecidableEq, Repr, BEq

def Loc.toAsm : Loc → String
  | .reg r => r.toAsm
  | .mem 0 => "(%0)"
  | .mem n => "0x" ++ hexOfNat (4 * n) ++ "(%0)"

/-- Signed conditional-move predicates. -/
inductive CmovCond where
  | l | le | g | ge
  deriving DecidableEq, Repr, BEq

def CmovCond.toAsm : CmovCond → String
  | .l => "cmovl"
  | .le => "cmovle"
  | .g => "cmovg"
  | .ge => "cmovge"

def CmovCond.holds (c : CmovCond) (f : Ordering) : Bool :=
  match c, f with
  | .l, .lt => true
  | .le, .lt | .le, .eq => true
  | .g, .gt => true
  | .ge, .gt | .ge, .eq => true
  | _, _ => false

/-- Signed jump predicates used in VarSort5. -/
inductive JmpCond where
  | e | le
  deriving DecidableEq, Repr, BEq

def JmpCond.toAsm : JmpCond → String
  | .e => "je"
  | .le => "jle"

def JmpCond.holds (c : JmpCond) (f : Ordering) : Bool :=
  match c, f with
  | .e, .eq => true
  | .le, .lt | .le, .eq => true
  | _, _ => false

/-- Exact AT&T-syntax x86-64 instruction subset used by the kernels. -/
inductive Instr where
  | mov (src dst : Loc)
  | cmp (src dst : Reg)
  | cmpl (imm : Int32) (memIdx : Nat)
  | cmov (cond : CmovCond) (src dst : Reg)
  | jmp (cond : JmpCond) (targetPc : Nat) (labelName : String)
  deriving DecidableEq, Repr, BEq

def Instr.toAsm : Instr → String
  | .mov src dst => "mov " ++ src.toAsm ++ ", " ++ dst.toAsm
  | .cmp src dst => "cmp " ++ src.toAsm ++ ", " ++ dst.toAsm
  | .cmpl imm idx => "cmpl $0x" ++ hexOfNat imm.toInt.toNat ++ ", " ++ (Loc.mem idx).toAsm
  | .cmov c src dst => c.toAsm ++ " " ++ src.toAsm ++ ", " ++ dst.toAsm
  | .jmp c _ lbl => c.toAsm ++ " " ++ lbl ++ "f"

/-- Concrete machine state over signed 32-bit integers (`Int32`). -/
structure CState where
  regs : Reg → Int32
  mem : Nat → Int32
  flag : Ordering

def CState.readLoc (s : CState) : Loc → Int32
  | .reg r => s.regs r
  | .mem i => s.mem i

def CState.writeLoc (s : CState) (l : Loc) (v : Int32) : CState :=
  match l with
  | .reg r => { s with regs := fun r' => if r' = r then v else s.regs r' }
  | .mem i => { s with mem := fun i' => if i' = i then v else s.mem i' }

/-- Signed 32-bit comparison: AT&T `cmp src, dst` compares `dst` against `src`. -/
def cmpInt32 (dst src : Int32) : Ordering :=
  if dst < src then .lt
  else if dst = src then .eq
  else .gt

/-- Single-step concrete semantics returning `(nextPc, nextState)`. -/
def stepInstr (pc : Nat) (s : CState) : Instr → Nat × CState
  | .mov src dst => (pc + 1, s.writeLoc dst (s.readLoc src))
  | .cmp src dst => (pc + 1, { s with flag := cmpInt32 (s.regs dst) (s.regs src) })
  | .cmpl imm idx => (pc + 1, { s with flag := cmpInt32 (s.mem idx) imm })
  | .cmov c src dst =>
    if c.holds s.flag then (pc + 1, s.writeLoc (.reg dst) (s.regs src))
    else (pc + 1, s)
  | .jmp c tgt _ =>
    if c.holds s.flag then (tgt, s) else (pc + 1, s)

/-- Fuel-bounded execution of a program `Array Instr`. For acyclic (forward-jump) programs,
    `fuel = prog.size` always reaches `pc = prog.size`. -/
def exec (prog : Array Instr) : Nat → Nat → CState → CState
  | 0, _, s => s
  | fuel + 1, pc, s =>
    if h : pc < prog.size then
      let (pc', s') := stepInstr pc s prog[pc]
      exec prog fuel pc' s'
    else s

/-- Straight-line execution of a list of instructions (no jumps). -/
def execList : List Instr → CState → CState
  | [], s => s
  | i :: is, s => execList is (stepInstr 0 s i).2

def renderLines (labels : List (Nat × String)) : Nat → List Instr → List String
  | pc, [] => (labels.filter (fun p => p.1 == pc)).map (fun p => p.2 ++ ":")
  | pc, i :: is =>
    let lbls := (labels.filter (fun p => p.1 == pc)).map (fun p => p.2 ++ ":")
    lbls ++ (i.toAsm :: renderLines labels (pc + 1) is)

/-- Pretty-print a program with optional labels at given PCs, for byte-for-byte audit. -/
def renderAsm (prog : Array Instr) (labels : List (Nat × String) := []) : String :=
  String.intercalate "\n" (renderLines labels 0 prog.toList) ++ "\n"

end SortLean
