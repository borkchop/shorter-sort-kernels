import SortLean.Kernels
import SortLean.BoolProof

namespace SortLean

/-! ## Straight-line paths of `varsort5Prog` for `k = 2, 3, 4, 5` -/

def varsort5Slice (a b : Nat) : List Instr :=
  (varsort5Prog.toList.drop a).take (b - a)

def varsort5Path2 : List Instr :=
  varsort5Slice 2 8 ++ varsort5Slice 50 52

def varsort5Path3 : List Instr :=
  varsort5Slice 2 8 ++ varsort5Slice 10 18 ++ varsort5Slice 49 52

def varsort5Path4 : List Instr :=
  varsort5Slice 2 8 ++ varsort5Slice 10 18 ++ varsort5Slice 20 31 ++ varsort5Slice 48 52

def varsort5Path5 : List Instr :=
  varsort5Slice 2 8 ++ varsort5Slice 10 18 ++ varsort5Slice 20 31 ++ varsort5Slice 33 52

theorem exec_step_one (prog : Array Instr) (fuel pc : Nat) (s : CState)
    (hpc : pc < prog.size) :
    exec prog (fuel + 1) pc s =
      exec prog fuel (stepInstr pc s prog[pc]).1 (stepInstr pc s prog[pc]).2 := by
  simp only [exec, hpc, ↓reduceDIte]

theorem exec_done (prog : Array Instr) (fuel pc : Nat) (s : CState)
    (hge : ¬ (pc < prog.size)) :
    exec prog (fuel + 1) pc s = s := by
  simp only [exec, hge, ↓reduceDIte]

/-- Execute a `cmpl imm 0; jmp cond tgt` pair at `pc, pc+1` in O(1) without unfolding `prog`. -/
theorem exec_cmpl_jmp (prog : Array Instr) (fuel pc tgt : Nat) (imm : Int32)
    (cond : JmpCond) (lbl : String) (s : CState)
    (h1 : pc < prog.size) (h2 : pc + 1 < prog.size)
    (hi1 : prog[pc] = .cmpl imm 0) (hi2 : prog[pc + 1] = .jmp cond tgt lbl) :
    exec prog (fuel + 2) pc s =
      let f := cmpInt32 (s.mem 0) imm
      exec prog fuel (if cond.holds f then tgt else pc + 2) { s with flag := f } := by
  rw [exec_step_one prog (fuel + 1) pc s h1, hi1]
  simp only [stepInstr]
  rw [exec_step_one prog fuel (pc + 1) _ h2, hi2]
  simp only [stepInstr]
  cases cond.holds (cmpInt32 (s.mem 0) imm) <;> rfl

/-- Helper: executing a jump-free slice `[pc, pc + len)` of `prog`. -/
theorem exec_step_block (prog : Array Instr) :
    ∀ (len fuel pc : Nat) (s : CState),
    pc + len ≤ prog.size →
    len ≤ fuel →
    noJmp ((prog.toList.drop pc).take len) = true →
    exec prog fuel pc s =
      exec prog (fuel - len) (pc + len) (execList ((prog.toList.drop pc).take len) s)
  | 0, fuel, pc, s, _, _, _ => by simp [execList]
  | len + 1, 0, _, _, _, hle, _ => by omega
  | len + 1, fuel + 1, pc, s, hbound, hle, hnj => by
    have hpc : pc < prog.size := by omega
    have htake : (prog.toList.drop pc).take (len + 1) =
        prog[pc] :: (prog.toList.drop (pc + 1)).take len := by
      rw [List.drop_eq_getElem_cons (by simp [hpc]), List.take_succ_cons]
      simp
    rw [htake] at hnj ⊢
    have hnotj : (match prog[pc] with | .jmp _ _ _ => false | _ => true) = true := by
      cases h : prog[pc] <;> simp [h, noJmp] at hnj ⊢
    have hnj' : noJmp ((prog.toList.drop (pc + 1)).take len) = true := by
      cases h : prog[pc] <;> simp [h, noJmp] at hnj <;> exact hnj
    simp only [exec, hpc, ↓reduceDIte, execList]
    have ⟨hpc', hs'⟩ := stepInstr_pc_of_not_jmp pc s prog[pc] hnotj
    rw [hpc', hs']
    have ih := exec_step_block prog len fuel (pc + 1) (stepInstr 0 s prog[pc]).2
      (by omega) (by omega) hnj'
    rw [ih]
    congr 1 <;> omega

def preservesMem0 : List Instr → Bool
  | [] => true
  | .mov _ (.mem 0) :: _ => false
  | _ :: rest => preservesMem0 rest

theorem execList_preservesMem0 :
    ∀ {ops : List Instr} (_h : preservesMem0 ops = true) (s : CState),
      (execList ops s).mem 0 = s.mem 0
  | [], _, _ => rfl
  | op :: ops, h, s => by
    have ⟨h1, hrest⟩ : (stepInstr 0 s op).2.mem 0 = s.mem 0 ∧ preservesMem0 ops = true := by
      cases op with
      | mov src dst =>
        cases dst with
        | reg r => exact ⟨rfl, h⟩
        | mem i =>
          cases i with
          | zero => simp [preservesMem0] at h
          | succ _ => exact ⟨by simp [stepInstr, CState.writeLoc], h⟩
      | cmp _ _ => exact ⟨rfl, h⟩
      | cmpl _ _ => exact ⟨rfl, h⟩
      | cmov _ _ _ =>
        refine ⟨?_, h⟩; simp only [stepInstr]; split <;> rfl
      | jmp _ _ _ =>
        refine ⟨?_, h⟩; simp only [stepInstr]; split <;> rfl
    simp only [execList]
    rw [execList_preservesMem0 hrest, h1]

theorem execList_append' : ∀ (l1 l2 : List Instr) (s : CState),
    execList (l1 ++ l2) s = execList l2 (execList l1 s)
  | [], _, _ => rfl
  | _ :: l1, l2, s => execList_append' l1 l2 (stepInstr 0 s _).2

theorem execList_flag_indep_movOnly :
    ∀ {ops : List Instr} (_h : isMovOnly ops = true) (s : CState) (f : Ordering),
      (execList ops { s with flag := f }).regs = (execList ops s).regs ∧
      (execList ops { s with flag := f }).mem = (execList ops s).mem
  | [], _, _, _ => ⟨rfl, rfl⟩
  | .mov src dst :: ops, h, s, f => by
    simp only [isMovOnly] at h
    simp only [execList, stepInstr]
    have hstep : CState.writeLoc { s with flag := f } dst (CState.readLoc { s with flag := f } src) =
        { CState.writeLoc s dst (CState.readLoc s src) with flag := f } := by
      cases src <;> cases dst <;> rfl
    rw [hstep]
    exact execList_flag_indep_movOnly h _ f

theorem execList_flag_indep_of_starts_cmp :
    ∀ (ops : List Instr) (_h : isMovOnly (splitBlocks ops).1 = true)
      (_hnonempty : (splitBlocks ops).2 ≠ []) (s : CState) (f : Ordering),
      execList ops { s with flag := f } = execList ops s := by
  intro ops h hne s f
  rw [execList_eq_execBlocks ops { s with flag := f }, execList_eq_execBlocks ops s]
  obtain ⟨hregs, hmem⟩ := execList_flag_indep_movOnly h s f
  cases hb : (splitBlocks ops).2 with
  | nil => exact absurd hb hne
  | cons blk rest =>
    rcases blk with ⟨src, dst, body⟩
    simp only [execBlocks, stepInstr]
    have heq : { execList (splitBlocks ops).1 { s with flag := f } with
          flag := cmpInt32 ((execList (splitBlocks ops).1 { s with flag := f }).regs dst)
                           ((execList (splitBlocks ops).1 { s with flag := f }).regs src) } =
        { execList (splitBlocks ops).1 s with
          flag := cmpInt32 ((execList (splitBlocks ops).1 s).regs dst)
                           ((execList (splitBlocks ops).1 s).regs src) } := by
      cases h1 : execList (splitBlocks ops).1 { s with flag := f }
      cases h2 : execList (splitBlocks ops).1 s
      simp only [h1, h2] at hregs hmem
      simp [hregs, hmem]
    rw [heq]

-- Exact instruction lookups in varsort5Prog (checked by rfl, O(1)!)
theorem vs5_size : varsort5Prog.size = 52 := rfl
theorem vs5_i0  : varsort5Prog[0]  = .cmpl 1 0 := rfl
theorem vs5_i1  : varsort5Prog[1]  = .jmp .le 52 "0" := rfl
theorem vs5_i8  : varsort5Prog[8]  = .cmpl 2 0 := rfl
theorem vs5_i9  : varsort5Prog[9]  = .jmp .e 50 "1" := rfl
theorem vs5_i18 : varsort5Prog[18] = .cmpl 3 0 := rfl
theorem vs5_i19 : varsort5Prog[19] = .jmp .e 49 "2" := rfl
theorem vs5_i31 : varsort5Prog[31] = .cmpl 4 0 := rfl
theorem vs5_i32 : varsort5Prog[32] = .jmp .e 48 "3" := rfl

theorem exec_varsort5_le1 (s : CState) (h : s.mem 0 ≤ 1) :
    (exec varsort5Prog 52 0 s).mem = s.mem := by
  rw [exec_cmpl_jmp varsort5Prog 50 0 52 1 .le "0" s (by decide) (by decide) vs5_i0 vs5_i1]
  have hholds : JmpCond.le.holds (cmpInt32 (s.mem 0) 1) = true := by
    simp only [cmpInt32]
    by_cases hlt : s.mem 0 < 1
    · simp [hlt, JmpCond.holds]
    · have heq : s.mem 0 = 1 := Int32.le_antisymm h (Int32.not_lt.mp hlt)
      simp [heq, JmpCond.holds]
  dsimp only
  rw [hholds]; simp only [↓reduceIte]; rw [exec_done varsort5Prog 49 52 _ (by decide)]

theorem exec_varsort5_k2 (s : CState) (hk : s.mem 0 = 2) :
    (exec varsort5Prog 52 0 s).mem = (execList varsort5Path2 s).mem := by
  rw [exec_cmpl_jmp varsort5Prog 50 0 52 1 .le "0" s (by decide) (by decide) vs5_i0 vs5_i1]
  have hgt1 : cmpInt32 (s.mem 0) 1 = .gt := by rw [hk]; decide
  dsimp only; rw [hgt1]; simp only [JmpCond.holds, Bool.false_eq_true, ↓reduceIte]
  rw [exec_step_block varsort5Prog 6 50 2 _ (by decide) (by decide) (by decide)]
  change (exec varsort5Prog 44 8 (execList (varsort5Slice 2 8) { s with flag := .gt })).mem = _
  rw [execList_flag_indep_of_starts_cmp (varsort5Slice 2 8) (by decide) (by decide) s .gt]
  let s1 := execList (varsort5Slice 2 8) s
  change (exec varsort5Prog 44 8 s1).mem = _
  have hm1 : s1.mem 0 = 2 := by
    have := execList_preservesMem0 (ops := varsort5Slice 2 8) (by decide) s
    simpa [s1, hk] using this
  rw [exec_cmpl_jmp varsort5Prog 42 8 50 2 .e "1" s1 (by decide) (by decide) vs5_i8 vs5_i9]
  have heq2 : cmpInt32 (s1.mem 0) 2 = .eq := by rw [hm1]; decide
  dsimp only; rw [heq2]; simp only [JmpCond.holds, ↓reduceIte]
  rw [exec_step_block varsort5Prog 2 42 50 _ (by decide) (by decide) (by decide)]
  change (exec varsort5Prog 40 52 (execList (varsort5Slice 50 52) { s1 with flag := .eq })).mem = _
  rw [exec_done varsort5Prog 39 52 _ (by decide)]
  rw [(execList_flag_indep_movOnly (ops := varsort5Slice 50 52) (by decide) s1 .eq).2]
  simp [varsort5Path2, execList_append', s1]

theorem exec_varsort5_k3 (s : CState) (hk : s.mem 0 = 3) :
    (exec varsort5Prog 52 0 s).mem = (execList varsort5Path3 s).mem := by
  rw [exec_cmpl_jmp varsort5Prog 50 0 52 1 .le "0" s (by decide) (by decide) vs5_i0 vs5_i1]
  have hgt1 : cmpInt32 (s.mem 0) 1 = .gt := by rw [hk]; decide
  dsimp only; rw [hgt1]; simp only [JmpCond.holds, Bool.false_eq_true, ↓reduceIte]
  rw [exec_step_block varsort5Prog 6 50 2 _ (by decide) (by decide) (by decide)]
  change (exec varsort5Prog 44 8 (execList (varsort5Slice 2 8) { s with flag := .gt })).mem = _
  rw [execList_flag_indep_of_starts_cmp (varsort5Slice 2 8) (by decide) (by decide) s .gt]
  let s1 := execList (varsort5Slice 2 8) s
  change (exec varsort5Prog 44 8 s1).mem = _
  have hm1 : s1.mem 0 = 3 := by
    have := execList_preservesMem0 (ops := varsort5Slice 2 8) (by decide) s
    simpa [s1, hk] using this
  rw [exec_cmpl_jmp varsort5Prog 42 8 50 2 .e "1" s1 (by decide) (by decide) vs5_i8 vs5_i9]
  have hgt2 : cmpInt32 (s1.mem 0) 2 = .gt := by rw [hm1]; decide
  dsimp only; rw [hgt2]; simp only [JmpCond.holds, Bool.false_eq_true, ↓reduceIte]
  rw [exec_step_block varsort5Prog 8 42 10 _ (by decide) (by decide) (by decide)]
  change (exec varsort5Prog 34 18 (execList (varsort5Slice 10 18) { s1 with flag := .gt })).mem = _
  rw [execList_flag_indep_of_starts_cmp (varsort5Slice 10 18) (by decide) (by decide) s1 .gt]
  let s2 := execList (varsort5Slice 10 18) s1
  change (exec varsort5Prog 34 18 s2).mem = _
  have hm2 : s2.mem 0 = 3 := by
    have := execList_preservesMem0 (ops := varsort5Slice 10 18) (by decide) s1
    simpa [s2, hm1] using this
  rw [exec_cmpl_jmp varsort5Prog 32 18 49 3 .e "2" s2 (by decide) (by decide) vs5_i18 vs5_i19]
  have heq3 : cmpInt32 (s2.mem 0) 3 = .eq := by rw [hm2]; decide
  dsimp only; rw [heq3]; simp only [JmpCond.holds, ↓reduceIte]
  rw [exec_step_block varsort5Prog 3 32 49 _ (by decide) (by decide) (by decide)]
  change (exec varsort5Prog 29 52 (execList (varsort5Slice 49 52) { s2 with flag := .eq })).mem = _
  rw [exec_done varsort5Prog 28 52 _ (by decide)]
  rw [(execList_flag_indep_movOnly (ops := varsort5Slice 49 52) (by decide) s2 .eq).2]
  simp [varsort5Path3, execList_append', s1, s2]

theorem exec_varsort5_k4 (s : CState) (hk : s.mem 0 = 4) :
    (exec varsort5Prog 52 0 s).mem = (execList varsort5Path4 s).mem := by
  rw [exec_cmpl_jmp varsort5Prog 50 0 52 1 .le "0" s (by decide) (by decide) vs5_i0 vs5_i1]
  have hgt1 : cmpInt32 (s.mem 0) 1 = .gt := by rw [hk]; decide
  dsimp only; rw [hgt1]; simp only [JmpCond.holds, Bool.false_eq_true, ↓reduceIte]
  rw [exec_step_block varsort5Prog 6 50 2 _ (by decide) (by decide) (by decide)]
  change (exec varsort5Prog 44 8 (execList (varsort5Slice 2 8) { s with flag := .gt })).mem = _
  rw [execList_flag_indep_of_starts_cmp (varsort5Slice 2 8) (by decide) (by decide) s .gt]
  let s1 := execList (varsort5Slice 2 8) s
  change (exec varsort5Prog 44 8 s1).mem = _
  have hm1 : s1.mem 0 = 4 := by
    have := execList_preservesMem0 (ops := varsort5Slice 2 8) (by decide) s
    simpa [s1, hk] using this
  rw [exec_cmpl_jmp varsort5Prog 42 8 50 2 .e "1" s1 (by decide) (by decide) vs5_i8 vs5_i9]
  have hgt2 : cmpInt32 (s1.mem 0) 2 = .gt := by rw [hm1]; decide
  dsimp only; rw [hgt2]; simp only [JmpCond.holds, Bool.false_eq_true, ↓reduceIte]
  rw [exec_step_block varsort5Prog 8 42 10 _ (by decide) (by decide) (by decide)]
  change (exec varsort5Prog 34 18 (execList (varsort5Slice 10 18) { s1 with flag := .gt })).mem = _
  rw [execList_flag_indep_of_starts_cmp (varsort5Slice 10 18) (by decide) (by decide) s1 .gt]
  let s2 := execList (varsort5Slice 10 18) s1
  change (exec varsort5Prog 34 18 s2).mem = _
  have hm2 : s2.mem 0 = 4 := by
    have := execList_preservesMem0 (ops := varsort5Slice 10 18) (by decide) s1
    simpa [s2, hm1] using this
  rw [exec_cmpl_jmp varsort5Prog 32 18 49 3 .e "2" s2 (by decide) (by decide) vs5_i18 vs5_i19]
  have hgt3 : cmpInt32 (s2.mem 0) 3 = .gt := by rw [hm2]; decide
  dsimp only; rw [hgt3]; simp only [JmpCond.holds, Bool.false_eq_true, ↓reduceIte]
  rw [exec_step_block varsort5Prog 11 32 20 _ (by decide) (by decide) (by decide)]
  change (exec varsort5Prog 21 31 (execList (varsort5Slice 20 31) { s2 with flag := .gt })).mem = _
  rw [execList_flag_indep_of_starts_cmp (varsort5Slice 20 31) (by decide) (by decide) s2 .gt]
  let s3 := execList (varsort5Slice 20 31) s2
  change (exec varsort5Prog 21 31 s3).mem = _
  have hm3 : s3.mem 0 = 4 := by
    have := execList_preservesMem0 (ops := varsort5Slice 20 31) (by decide) s2
    simpa [s3, hm2] using this
  rw [exec_cmpl_jmp varsort5Prog 19 31 48 4 .e "3" s3 (by decide) (by decide) vs5_i31 vs5_i32]
  have heq4 : cmpInt32 (s3.mem 0) 4 = .eq := by rw [hm3]; decide
  dsimp only; rw [heq4]; simp only [JmpCond.holds, ↓reduceIte]
  rw [exec_step_block varsort5Prog 4 19 48 _ (by decide) (by decide) (by decide)]
  change (exec varsort5Prog 15 52 (execList (varsort5Slice 48 52) { s3 with flag := .eq })).mem = _
  rw [exec_done varsort5Prog 14 52 _ (by decide)]
  rw [(execList_flag_indep_movOnly (ops := varsort5Slice 48 52) (by decide) s3 .eq).2]
  simp [varsort5Path4, execList_append', s1, s2, s3]

theorem exec_varsort5_k5 (s : CState) (hk : s.mem 0 = 5) :
    (exec varsort5Prog 52 0 s).mem = (execList varsort5Path5 s).mem := by
  rw [exec_cmpl_jmp varsort5Prog 50 0 52 1 .le "0" s (by decide) (by decide) vs5_i0 vs5_i1]
  have hgt1 : cmpInt32 (s.mem 0) 1 = .gt := by rw [hk]; decide
  dsimp only; rw [hgt1]; simp only [JmpCond.holds, Bool.false_eq_true, ↓reduceIte]
  rw [exec_step_block varsort5Prog 6 50 2 _ (by decide) (by decide) (by decide)]
  change (exec varsort5Prog 44 8 (execList (varsort5Slice 2 8) { s with flag := .gt })).mem = _
  rw [execList_flag_indep_of_starts_cmp (varsort5Slice 2 8) (by decide) (by decide) s .gt]
  let s1 := execList (varsort5Slice 2 8) s
  change (exec varsort5Prog 44 8 s1).mem = _
  have hm1 : s1.mem 0 = 5 := by
    have := execList_preservesMem0 (ops := varsort5Slice 2 8) (by decide) s
    simpa [s1, hk] using this
  rw [exec_cmpl_jmp varsort5Prog 42 8 50 2 .e "1" s1 (by decide) (by decide) vs5_i8 vs5_i9]
  have hgt2 : cmpInt32 (s1.mem 0) 2 = .gt := by rw [hm1]; decide
  dsimp only; rw [hgt2]; simp only [JmpCond.holds, Bool.false_eq_true, ↓reduceIte]
  rw [exec_step_block varsort5Prog 8 42 10 _ (by decide) (by decide) (by decide)]
  change (exec varsort5Prog 34 18 (execList (varsort5Slice 10 18) { s1 with flag := .gt })).mem = _
  rw [execList_flag_indep_of_starts_cmp (varsort5Slice 10 18) (by decide) (by decide) s1 .gt]
  let s2 := execList (varsort5Slice 10 18) s1
  change (exec varsort5Prog 34 18 s2).mem = _
  have hm2 : s2.mem 0 = 5 := by
    have := execList_preservesMem0 (ops := varsort5Slice 10 18) (by decide) s1
    simpa [s2, hm1] using this
  rw [exec_cmpl_jmp varsort5Prog 32 18 49 3 .e "2" s2 (by decide) (by decide) vs5_i18 vs5_i19]
  have hgt3 : cmpInt32 (s2.mem 0) 3 = .gt := by rw [hm2]; decide
  dsimp only; rw [hgt3]; simp only [JmpCond.holds, Bool.false_eq_true, ↓reduceIte]
  rw [exec_step_block varsort5Prog 11 32 20 _ (by decide) (by decide) (by decide)]
  change (exec varsort5Prog 21 31 (execList (varsort5Slice 20 31) { s2 with flag := .gt })).mem = _
  rw [execList_flag_indep_of_starts_cmp (varsort5Slice 20 31) (by decide) (by decide) s2 .gt]
  let s3 := execList (varsort5Slice 20 31) s2
  change (exec varsort5Prog 21 31 s3).mem = _
  have hm3 : s3.mem 0 = 5 := by
    have := execList_preservesMem0 (ops := varsort5Slice 20 31) (by decide) s2
    simpa [s3, hm2] using this
  rw [exec_cmpl_jmp varsort5Prog 19 31 48 4 .e "3" s3 (by decide) (by decide) vs5_i31 vs5_i32]
  have hgt4 : cmpInt32 (s3.mem 0) 4 = .gt := by rw [hm3]; decide
  dsimp only; rw [hgt4]; simp only [JmpCond.holds, Bool.false_eq_true, ↓reduceIte]
  rw [exec_step_block varsort5Prog 19 19 33 _ (by decide) (by decide) (by decide)]
  change (exec varsort5Prog 0 52 (execList (varsort5Slice 33 52) { s3 with flag := .gt })).mem = _
  have hend : exec varsort5Prog 0 52 (execList (varsort5Slice 33 52) { s3 with flag := .gt }) =
      execList (varsort5Slice 33 52) { s3 with flag := .gt } := rfl
  rw [hend]
  rw [execList_flag_indep_of_starts_cmp (varsort5Slice 33 52) (by decide) (by decide) s3 .gt]
  simp [varsort5Path5, execList_append', s1, s2, s3]

/-! ## Pure kernel `decide` verification for `k = 2, 3, 4, 5` -/

theorem varsort5_k2_ver : verifyStraightLine 1 2 varsort5Path2 = true := by decide
theorem varsort5_k3_ver : verifyStraightLine 1 3 varsort5Path3 = true := by decide
theorem varsort5_k4_ver : verifyStraightLine 1 4 varsort5Path4 = true := by decide
theorem varsort5_k5_ver : verifyStraightLine 1 5 varsort5Path5 = true := by decide

/-- **Main Theorem (VarSort5, 52 instructions, `kernels/varsort5_52.s`)**:
    For every allowed length `k ∈ {0, 1, 2, 3, 4, 5}` stored in `buffer[0]` (`c.mem 0 = k`),
    every `Int32` input array in `buffer[1..k]`, every initial register assignment,
    every initial flag state, and every memory content outside `buffer[1..k]`:
    1. `buffer[1..k]` is sorted in non-decreasing signed 32-bit order,
    2. `buffer[1..k]` is a permutation (`List.Perm`) of the input `buffer[1..k]`,
    3. every memory slot outside `[1..k]` (including `buffer[0]` and all canaries) is unchanged. -/
theorem varsort5_correct (k : Nat) (hk : k ≤ 5) (c : CState)
    (hmem0 : c.mem 0 = Int32.ofInt k) :
    let cFinal := exec varsort5Prog varsort5Prog.size 0 c
    (∀ i j, i ≤ j → j < k → cFinal.mem (1 + i) ≤ cFinal.mem (1 + j)) ∧
    (memSlice 1 k cFinal.mem).Perm (memSlice 1 k c.mem) ∧
    (∀ j, ¬ (1 ≤ j ∧ j < 1 + k) → cFinal.mem j = c.mem j) := by
  dsimp only
  rw [vs5_size]
  match k with
  | 0 =>
    have hle : c.mem 0 ≤ 1 := by rw [hmem0]; decide
    rw [exec_varsort5_le1 c hle]
    exact ⟨fun _ _ _ h => by omega, List.Perm.refl _, fun _ _ => rfl⟩
  | 1 =>
    have hle : c.mem 0 ≤ 1 := by rw [hmem0]; decide
    rw [exec_varsort5_le1 c hle]
    exact ⟨fun i j hij hj => by
      have hi : i = 0 := by omega
      have hj0 : j = 0 := by omega
      subst hi; subst hj0; exact Int32.le_refl _,
      List.Perm.refl _, fun _ _ => rfl⟩
  | 2 =>
    rw [exec_varsort5_k2 c hmem0]
    exact verifyStraightLine_sound varsort5_k2_ver c
  | 3 =>
    rw [exec_varsort5_k3 c hmem0]
    exact verifyStraightLine_sound varsort5_k3_ver c
  | 4 =>
    rw [exec_varsort5_k4 c hmem0]
    exact verifyStraightLine_sound varsort5_k4_ver c
  | 5 =>
    rw [exec_varsort5_k5 c hmem0]
    exact verifyStraightLine_sound varsort5_k5_ver c
  | _ + 6 => omega

#print axioms varsort5_correct

end SortLean
