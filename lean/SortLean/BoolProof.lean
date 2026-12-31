import SortLean.Machine

namespace SortLean

/-! ## Threshold function and basic `Int32` order lemmas -/

/-- Monotone threshold predicate: `true` iff `t ≤ x`. -/
def thresh (t x : Int32) : Bool := decide (t ≤ x)

theorem thresh_eq_true {t x : Int32} : thresh t x = true ↔ t ≤ x := by
  simp [thresh]

theorem thresh_eq_false {t x : Int32} : thresh t x = false ↔ x < t := by
  simp [thresh, Int32.not_le]

theorem thresh_mono {t x y : Int32} (h : x ≤ y) (hx : thresh t x = true) :
    thresh t y = true := by
  rw [thresh_eq_true] at hx ⊢
  exact Int32.le_trans hx h

theorem thresh_anti {s t x : Int32} (h : s ≤ t) (ht : thresh t x = true) :
    thresh s x = true := by
  rw [thresh_eq_true] at ht ⊢
  exact Int32.le_trans h ht

theorem cmpInt32_lt_of_thresh {t a b : Int32}
    (ha : thresh t a = false) (hb : thresh t b = true) :
    cmpInt32 a b = .lt := by
  rw [thresh_eq_false] at ha
  rw [thresh_eq_true] at hb
  have hlt : a < b := Int32.lt_of_lt_of_le ha hb
  simp [cmpInt32, hlt]

theorem cmpInt32_gt_of_thresh {t a b : Int32}
    (ha : thresh t a = true) (hb : thresh t b = false) :
    cmpInt32 a b = .gt := by
  rw [thresh_eq_true] at ha
  rw [thresh_eq_false] at hb
  have hgt : b < a := Int32.lt_of_lt_of_le hb ha
  have hnotlt : ¬ (a < b) := fun h => Int32.lt_irrefl (Int32.lt_trans h hgt)
  have hne : ¬ (a = b) := fun h => by subst h; exact Int32.lt_irrefl hgt
  simp [cmpInt32, hnotlt, hne]

/-! ## Bitmasks for `k` Boolean inputs -/

/-- Bitmask encoding `i ↦ thresh t (mem (start + i))` for `i < k`. -/
def maskOf (start : Nat) (mem : Nat → Int32) (t : Int32) : Nat → Nat
  | 0 => 0
  | k + 1 =>
    let bit := if thresh t (mem (start + k)) then 1 else 0
    maskOf start mem t k + bit * (2 ^ k)

theorem maskOf_lt (start : Nat) (mem : Nat → Int32) (t : Int32) :
    ∀ k, maskOf start mem t k < 2 ^ k
  | 0 => by simp [maskOf]
  | k + 1 => by
    have ih := maskOf_lt start mem t k
    simp only [maskOf, Nat.pow_succ]
    split <;> omega

/-- Extract bit `i` of a mask. -/
def maskBit (m i : Nat) : Bool := (m / 2 ^ i) % 2 == 1

theorem maskBit_maskOf (start : Nat) (mem : Nat → Int32) (t : Int32) :
    ∀ k i, i < k → maskBit (maskOf start mem t k) i = thresh t (mem (start + i))
  | 0, _, h => by omega
  | k + 1, i, h => by
    simp only [maskOf, maskBit]
    by_cases hik : i < k
    · have ih := maskBit_maskOf start mem t k i hik
      simp only [maskBit] at ih
      have hdvd : 2 ^ (i + 1) ∣ 2 ^ k := Nat.pow_dvd_pow 2 (by omega)
      obtain ⟨q, hq⟩ := hdvd
      have hpow : 2 ^ k = 2 ^ i * (2 * q) := by
        rw [hq, Nat.pow_succ, Nat.mul_assoc]
      have hdiv : ∀ b, (maskOf start mem t k + b * 2 ^ k) / 2 ^ i =
          maskOf start mem t k / 2 ^ i + b * (2 * q) := by
        intro b
        rw [hpow, ← Nat.mul_assoc, Nat.mul_comm b (2 ^ i), Nat.mul_assoc]
        exact Nat.add_mul_div_left _ _ (Nat.two_pow_pos i)
      split
      · rw [hdiv 1]; simp [Nat.add_mul_mod_self_left, ih]
      · rw [hdiv 0]; simp [ih]
    · have heq : i = k := by omega
      subst heq
      have hlt := maskOf_lt start mem t i
      cases ht : thresh t (mem (start + i))
      · simp only [Bool.false_eq_true, ↓reduceIte, Nat.zero_mul, Nat.add_zero]
        rw [Nat.div_eq_of_lt hlt]; rfl
      · simp only [↓reduceIte, Nat.one_mul]
        have hdiv1 : (maskOf start mem t i + 2 ^ i) / 2 ^ i = 1 := by
          have := Nat.add_mul_div_right (maskOf start mem t i) 1 (Nat.two_pow_pos i)
          simp only [Nat.one_mul] at this
          rw [this, Nat.div_eq_of_lt hlt]
        rw [hdiv1]; rfl

/-- Pointwise `≤` on `k`-bit masks: every 1-bit of `m1` is a 1-bit of `m2`. -/
def maskLe (k m1 m2 : Nat) : Bool :=
  (List.range k).all fun i => !maskBit m1 i || maskBit m2 i

theorem maskLe_of_le (start : Nat) (mem : Nat → Int32) {s t : Int32} (hst : s ≤ t) (k : Nat) :
    maskLe k (maskOf start mem t k) (maskOf start mem s k) = true := by
  simp only [maskLe, List.all_eq_true, List.mem_range]
  intro i hi
  rw [maskBit_maskOf start mem t k i hi, maskBit_maskOf start mem s k i hi]
  cases ht : thresh t (mem (start + i))
  · simp
  · simp [thresh_anti hst ht]

/-- Popcount of the low `k` bits of `m`. -/
def popcount (k m : Nat) : Nat :=
  ((List.range k).filter (fun i => maskBit m i)).length

/-! ## Abstract Boolean machine state -/

structure BState where
  r_eax  : Option Bool := none
  r_ebx  : Option Bool := none
  r_ecx  : Option Bool := none
  r_edx  : Option Bool := none
  r_r8d  : Option Bool := none
  r_r9d  : Option Bool := none
  r_r10d : Option Bool := none
  r_r11d : Option Bool := none
  r_r12d : Option Bool := none
  r_r13d : Option Bool := none
  r_r14d : Option Bool := none
  m0     : Option Bool := none
  m1     : Option Bool := none
  m2     : Option Bool := none
  m3     : Option Bool := none
  m4     : Option Bool := none
  m5     : Option Bool := none
  m6     : Option Bool := none
  m7     : Option Bool := none

def beqOptBool : Option Bool → Option Bool → Bool
  | none, none => true
  | some false, some false => true
  | some true, some true => true
  | _, _ => false

theorem beqOptBool_eq_true {a b : Option Bool} (h : beqOptBool a b = true) : a = b := by
  cases a <;> cases b <;> simp [beqOptBool] at h ⊢
  · rename_i x y; cases x <;> cases y <;> simp at h ⊢

def beqBState (a b : BState) : Bool :=
  beqOptBool a.r_eax b.r_eax &&
  beqOptBool a.r_ebx b.r_ebx &&
  beqOptBool a.r_ecx b.r_ecx &&
  beqOptBool a.r_edx b.r_edx &&
  beqOptBool a.r_r8d b.r_r8d &&
  beqOptBool a.r_r9d b.r_r9d &&
  beqOptBool a.r_r10d b.r_r10d &&
  beqOptBool a.r_r11d b.r_r11d &&
  beqOptBool a.r_r12d b.r_r12d &&
  beqOptBool a.r_r13d b.r_r13d &&
  beqOptBool a.r_r14d b.r_r14d &&
  beqOptBool a.m0 b.m0 &&
  beqOptBool a.m1 b.m1 &&
  beqOptBool a.m2 b.m2 &&
  beqOptBool a.m3 b.m3 &&
  beqOptBool a.m4 b.m4 &&
  beqOptBool a.m5 b.m5 &&
  beqOptBool a.m6 b.m6 &&
  beqOptBool a.m7 b.m7

theorem beqBState_eq_true {a b : BState} (h : beqBState a b = true) : a = b := by
  cases a; cases b
  simp only [beqBState, Bool.and_eq_true] at h
  rcases h with ⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨h1,h2⟩,h3⟩,h4⟩,h5⟩,h6⟩,h7⟩,h8⟩,h9⟩,h10⟩,h11⟩,h12⟩,h13⟩,h14⟩,h15⟩,h16⟩,h17⟩,h18⟩,h19⟩
  congr 1 <;> exact beqOptBool_eq_true (by assumption)


def BState.getReg (b : BState) : Reg → Option Bool
  | .eax  => b.r_eax
  | .ebx  => b.r_ebx
  | .ecx  => b.r_ecx
  | .edx  => b.r_edx
  | .r8d  => b.r_r8d
  | .r9d  => b.r_r9d
  | .r10d => b.r_r10d
  | .r11d => b.r_r11d
  | .r12d => b.r_r12d
  | .r13d => b.r_r13d
  | .r14d => b.r_r14d

def BState.setReg (b : BState) (r : Reg) (v : Option Bool) : BState :=
  match r with
  | .eax  => { b with r_eax := v }
  | .ebx  => { b with r_ebx := v }
  | .ecx  => { b with r_ecx := v }
  | .edx  => { b with r_edx := v }
  | .r8d  => { b with r_r8d := v }
  | .r9d  => { b with r_r9d := v }
  | .r10d => { b with r_r10d := v }
  | .r11d => { b with r_r11d := v }
  | .r12d => { b with r_r12d := v }
  | .r13d => { b with r_r13d := v }
  | .r14d => { b with r_r14d := v }

def BState.getMem (b : BState) : Nat → Option Bool
  | 0 => b.m0 | 1 => b.m1 | 2 => b.m2 | 3 => b.m3
  | 4 => b.m4 | 5 => b.m5 | 6 => b.m6 | 7 => b.m7
  | _ => none

def BState.setMem (b : BState) (i : Nat) (v : Option Bool) : BState :=
  match i with
  | 0 => { b with m0 := v } | 1 => { b with m1 := v }
  | 2 => { b with m2 := v } | 3 => { b with m3 := v }
  | 4 => { b with m4 := v } | 5 => { b with m5 := v }
  | 6 => { b with m6 := v } | 7 => { b with m7 := v }
  | _ => b

theorem BState.getReg_setReg (b : BState) (r r' : Reg) (v : Option Bool) :
    (b.setReg r v).getReg r' = if r' = r then v else b.getReg r' := by
  cases r <;> cases r' <;> rfl

theorem BState.getMem_setReg (b : BState) (r : Reg) (v : Option Bool) (i : Nat) :
    (b.setReg r v).getMem i = b.getMem i := by
  cases r <;> rfl

theorem BState.getReg_setMem (b : BState) (i : Nat) (v : Option Bool) (r : Reg) :
    (b.setMem i v).getReg r = b.getReg r := by
  match i with
  | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 => rfl
  | _ + 8 => rfl

theorem BState.getMem_setMem (b : BState) (i j : Nat) (hi : i < 8) (v : Option Bool) :
    (b.setMem i v).getMem j = if j = i then v else b.getMem j := by
  match i with
  | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 =>
    match j with
    | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 => simp [BState.setMem, BState.getMem]
    | _ + 8 => simp [BState.getMem]
  | _ + 8 => omega

def BState.readLoc (b : BState) : Loc → Option Bool
  | .reg r => b.getReg r
  | .mem i => b.getMem i

/-- Simulation relation: every known Boolean value in `b` equals `thresh t` of the concrete value,
    and every `none` memory slot is untouched from `initMem`. -/
def Matches (initMem : Nat → Int32) (t : Int32) (c : CState) (b : BState) : Prop :=
  (∀ r bv, b.getReg r = some bv → thresh t (c.regs r) = bv) ∧
  (∀ i bv, b.getMem i = some bv → thresh t (c.mem i) = bv) ∧
  (∀ i, b.getMem i = none → c.mem i = initMem i)

theorem Matches.readLoc {initMem t c b} (hm : Matches initMem t c b) {l : Loc} {bv : Bool}
    (h : b.readLoc l = some bv) : thresh t (c.readLoc l) = bv := by
  cases l with
  | reg r => exact hm.1 r bv h
  | mem i => exact hm.2.1 i bv h

/-! ## Abstract stepping of `mov` and `cmov` blocks -/

/-- Step a single `mov` or `cmov` instruction under a known comparison flag `f`.
    Returns `none` if an uninitialized register/memory is read or out-of-bounds memory is written. -/
def stepOpBool (start k : Nat) (f : Ordering) (b : BState) : Instr → Option BState
  | .mov src dst =>
    match b.readLoc src with
    | none => none
    | some bv =>
      match dst with
      | .reg r => some (b.setReg r (some bv))
      | .mem i =>
        if start ≤ i && i < start + k && i < 8 then
          some (b.setMem i (some bv))
        else none
  | .cmov cond src dst =>
    if cond.holds f then
      match b.getReg src with
      | none => none
      | some bv => some (b.setReg dst (some bv))
    else
      some b
  | _ => none

def stepOpsBool (start k : Nat) (f : Ordering) : List Instr → BState → Option BState
  | [], b => some b
  | op :: ops, b =>
    match stepOpBool start k f b op with
    | none => none
    | some b' => stepOpsBool start k f ops b'

theorem stepOpBool_sound {initMem t c b b' start k} {op : Instr}
    (hm : Matches initMem t c b)
    (hstep : stepOpBool start k c.flag b op = some b') :
    Matches initMem t (stepInstr 0 c op).2 b' ∧ (stepInstr 0 c op).2.flag = c.flag := by
  cases op with
  | mov src dst =>
    simp only [stepOpBool] at hstep
    cases hread : b.readLoc src with
    | none => simp [hread] at hstep
    | some bv =>
      simp only [hread] at hstep
      have hval := hm.readLoc hread
      cases dst with
      | reg r =>
        injection hstep with hstep
        subst hstep
        refine ⟨⟨?_, ?_, ?_⟩, rfl⟩
        · intro r' bv' hr'
          rw [BState.getReg_setReg] at hr'
          simp only [stepInstr, CState.writeLoc]
          split at hr'
          · rename_i heq; subst heq; injection hr' with hr'; subst hr'; simp [hval]
          · rename_i hne; simp [hne]; exact hm.1 r' bv' hr'
        · intro i bv' hi; rw [BState.getMem_setReg] at hi; exact hm.2.1 i bv' hi
        · intro i hi; rw [BState.getMem_setReg] at hi; exact hm.2.2 i hi
      | mem idx =>
        by_cases hbounds : (start ≤ idx && idx < start + k && idx < 8) = true
        · simp only [hbounds, ↓reduceIte] at hstep
          injection hstep with hstep
          subst hstep
          have hlt8 : idx < 8 := by
            simp only [Bool.and_eq_true, decide_eq_true_eq] at hbounds
            exact hbounds.2
          refine ⟨⟨?_, ?_, ?_⟩, rfl⟩
          · intro r' bv' hr'; rw [BState.getReg_setMem] at hr'; exact hm.1 r' bv' hr'
          · intro i bv' hi
            rw [BState.getMem_setMem _ _ _ hlt8] at hi
            simp only [stepInstr, CState.writeLoc]
            split at hi
            · rename_i heq; subst heq; injection hi with hi; subst hi; simp [hval]
            · rename_i hne; simp [hne]; exact hm.2.1 i bv' hi
          · intro i hi
            rw [BState.getMem_setMem _ _ _ hlt8] at hi
            simp only [stepInstr, CState.writeLoc]
            split at hi
            · contradiction
            · rename_i hne; simp [hne]; exact hm.2.2 i hi
        · simp [hbounds] at hstep
  | cmov cond src dst =>
    simp only [stepOpBool] at hstep
    simp only [stepInstr]
    cases hcond : cond.holds c.flag with
    | false =>
      simp [hcond] at hstep
      subst hstep
      exact ⟨hm, rfl⟩
    | true =>
      simp only [hcond, ↓reduceIte] at hstep ⊢
      cases hread : b.getReg src with
      | none => simp [hread] at hstep
      | some bv =>
        simp only [hread] at hstep
        injection hstep with hstep
        subst hstep
        have hval := hm.1 src bv hread
        refine ⟨⟨?_, ?_, ?_⟩, rfl⟩
        · intro r' bv' hr'
          rw [BState.getReg_setReg] at hr'
          simp only [CState.writeLoc]
          split at hr'
          · rename_i heq; subst heq; injection hr' with hr'; subst hr'; simp [hval]
          · rename_i hne; simp [hne]; exact hm.1 r' bv' hr'
        · intro i bv' hi; rw [BState.getMem_setReg] at hi; exact hm.2.1 i bv' hi
        · intro i hi; rw [BState.getMem_setReg] at hi; exact hm.2.2 i hi
  | cmp _ _ => simp [stepOpBool] at hstep
  | cmpl _ _ => simp [stepOpBool] at hstep
  | jmp _ _ _ => simp [stepOpBool] at hstep

theorem stepOpsBool_sound {initMem t start k} {ops : List Instr} {c : CState} {b b' : BState}
    (hm : Matches initMem t c b)
    (hstep : stepOpsBool start k c.flag ops b = some b') :
    Matches initMem t (execList ops c) b' := by
  induction ops generalizing c b with
  | nil =>
    simp only [stepOpsBool] at hstep
    injection hstep with h; subst h; exact hm
  | cons op ops ih =>
    simp only [stepOpsBool] at hstep
    cases h1 : stepOpBool start k c.flag b op with
    | none => simp [h1] at hstep
    | some b1 =>
      simp only [h1] at hstep
      have ⟨hm1, hflag⟩ := stepOpBool_sound hm h1
      have hstep' : stepOpsBool start k (stepInstr 0 c op).2.flag ops b1 = some b' := by
        rw [hflag]; exact hstep
      exact ih hm1 hstep'

/-! ## Block decomposition & Two-Threshold Boolean Equivariance checker -/

/-- Split a straight-line instruction list into initial non-`cmp` ops and a list of `cmp` blocks. -/
def splitBlocks : List Instr → List Instr × List (Reg × Reg × List Instr)
  | [] => ([], [])
  | .cmp src dst :: rest =>
    let (body, blocks) := splitBlocks rest
    ([], (src, dst, body) :: blocks)
  | op :: rest =>
    let (init, blocks) := splitBlocks rest
    (op :: init, blocks)

def execBlocks : List (Reg × Reg × List Instr) → CState → CState
  | [], s => s
  | (src, dst, body) :: rest, s =>
    let s1 := (stepInstr 0 s (.cmp src dst)).2
    execBlocks rest (execList body s1)

theorem execList_eq_execBlocks : ∀ (ops : List Instr) (s : CState),
    execList ops s = execBlocks (splitBlocks ops).2 (execList (splitBlocks ops).1 s)
  | [], _ => rfl
  | .cmp src dst :: rest, s => by
    simp only [splitBlocks, execList, execBlocks]
    exact execList_eq_execBlocks rest _
  | .mov a b :: rest, s => by
    simp only [splitBlocks, execList]
    exact execList_eq_execBlocks rest _
  | .cmpl a b :: rest, s => by
    simp only [splitBlocks, execList]
    exact execList_eq_execBlocks rest _
  | .cmov c a b :: rest, s => by
    simp only [splitBlocks, execList]
    exact execList_eq_execBlocks rest _
  | .jmp c t l :: rest, s => by
    simp only [splitBlocks, execList]
    exact execList_eq_execBlocks rest _

/-- Initial `BState` for bitmask `m`: inputs at `start .. start + k - 1`, everything else `none`. -/
def mkInitBState (start : Nat) (m : Nat) : Nat → BState
  | 0 => {}
  | k + 1 => (mkInitBState start m k).setMem (start + k) (some (maskBit m k))

theorem getReg_mkInitBState (start m : Nat) : ∀ k r, (mkInitBState start m k).getReg r = none
  | 0, r => by cases r <;> rfl
  | k + 1, r => by
    simp only [mkInitBState, BState.getReg_setMem]
    exact getReg_mkInitBState start m k r

theorem getMem_mkInitBState (start m : Nat) :
    ∀ k, start + k ≤ 8 → ∀ i,
      (mkInitBState start m k).getMem i =
        if start ≤ i ∧ i < start + k then some (maskBit m (i - start)) else none
  | 0, _, i => by
    have hnot : ¬ (start ≤ i ∧ i < start + 0) := by omega
    rw [ite_eq_right_iff.mpr (fun h => absurd h hnot)]
    match i with
    | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 => rfl
    | _ + 8 => rfl
  | k + 1, hle, i => by
    have hlt8 : start + k < 8 := by omega
    simp only [mkInitBState, BState.getMem_setMem _ _ _ hlt8]
    by_cases heq : i = start + k
    · subst heq
      have hsub : start + k - start = k := by omega
      have hin : start ≤ start + k ∧ start + k < start + (k + 1) := by omega
      simp [hin, hsub]
    · have ih := getMem_mkInitBState start m k (by omega) i
      simp only [heq, ↓reduceIte, ih]
      have hiff : (start ≤ i ∧ i < start + k) ↔ (start ≤ i ∧ i < start + (k + 1)) := by omega
      by_cases h : start ≤ i ∧ i < start + k
      · simp [h, hiff.mp h]
      · simp [h, mt hiff.mpr h]

theorem matches_mkInitBState (start k : Nat) (hle : start + k ≤ 8) (c : CState) (t : Int32) :
    Matches c.mem t c (mkInitBState start (maskOf start c.mem t k) k) := by
  refine ⟨?_, ?_, ?_⟩
  · intro r bv hr
    rw [getReg_mkInitBState] at hr
    contradiction
  · intro i bv hi
    rw [getMem_mkInitBState start _ k hle i] at hi
    split at hi
    · rename_i hin
      injection hi with hi; subst hi
      have hsub : i - start < k := by omega
      have hadd : start + (i - start) = i := by omega
      rw [maskBit_maskOf start c.mem t k (i - start) hsub, hadd]
    · contradiction
  · intro i _; rfl

/-- Check that no comparable state `(y, by_)` in `states` has `dst = some va ∧ src = some vb`. -/
def noComparableWitness (k : Nat) (states : List (Nat × BState)) (m : Nat) (bit : Bool)
    (dst src : Reg) (va vb : Bool) : Bool :=
  states.all fun (y, by_) =>
    let comp := if bit then maskLe k y m else maskLe k m y
    if comp then
      !(beqOptBool (by_.getReg dst) (some va) && beqOptBool (by_.getReg src) (some vb))
    else true

/-- Step one `(m, b)` entry through a `cmp src dst` + `body` block, checking two-threshold equivariance. -/
def eqBranchOk (start k : Nat) (states : List (Nat × BState))
    (m : Nat) (bit : Bool) (src dst : Reg) (body : List Instr) (b bEq : BState) : Bool :=
  let okLt :=
    match stepOpsBool start k .lt body b with
    | some bLt => beqBState bLt bEq || noComparableWitness k states m bit dst src false true
    | none => noComparableWitness k states m bit dst src false true
  let okGt :=
    match stepOpsBool start k .gt body b with
    | some bGt => beqBState bGt bEq || noComparableWitness k states m bit dst src true false
    | none => noComparableWitness k states m bit dst src true false
  okLt && okGt

def stepOneCmp (start k : Nat) (states : List (Nat × BState))
    (src dst : Reg) (body : List Instr) (entry : Nat × BState) : Option (Nat × BState) :=
  let (m, b) := entry
  match b.getReg dst, b.getReg src with
  | some false, some true =>
    match stepOpsBool start k .lt body b with
    | some b' => some (m, b')
    | none => none
  | some true, some false =>
    match stepOpsBool start k .gt body b with
    | some b' => some (m, b')
    | none => none
  | some false, some false =>
    match stepOpsBool start k .eq body b with
    | none => none
    | some bEq =>
      if eqBranchOk start k states m false src dst body b bEq then some (m, bEq) else none
  | some true, some true =>
    match stepOpsBool start k .eq body b with
    | none => none
    | some bEq =>
      if eqBranchOk start k states m true src dst body b bEq then some (m, bEq) else none
  | _, _ => none

def mapOption {α β : Type} (f : α → Option β) : List α → Option (List β)
  | [] => some []
  | a :: as =>
    match f a, mapOption f as with
    | some b, some bs => some (b :: bs)
    | _, _ => none

theorem mem_mapOption {α β : Type} {f : α → Option β} {xs : List α} {ys : List β}
    (h : mapOption f xs = some ys) {a : α} (ha : a ∈ xs) :
    ∃ b, f a = some b ∧ b ∈ ys := by
  induction xs generalizing ys with
  | nil => cases ha
  | cons x xs ih =>
    simp only [mapOption] at h
    cases hx : f x with
    | none => simp [hx] at h
    | some y =>
      cases hxs : mapOption f xs with
      | none => simp [hx, hxs] at h
      | some ys' =>
        simp only [hx, hxs] at h
        injection h with h; subst h
        cases ha with
        | head => exact ⟨y, hx, List.Mem.head _⟩
        | tail _ hmem =>
          obtain ⟨b, hb, hby⟩ := ih hxs hmem
          exact ⟨b, hb, List.Mem.tail _ hby⟩

/-- Soundness of one `cmp` block under the two-threshold invariant. -/
theorem checkCmpBlock_sound {initMem : Nat → Int32} {start k : Nat}
    {src dst : Reg} {body : List Instr}
    {states states' : List (Nat × BState)} {c : CState}
    (hinv : ∀ t : Int32, ∃ b, (maskOf start initMem t k, b) ∈ states ∧ Matches initMem t c b)
    (hchk : mapOption (stepOneCmp start k states src dst body) states = some states') :
    ∀ t : Int32, ∃ b', (maskOf start initMem t k, b') ∈ states' ∧
      Matches initMem t (execList body (stepInstr 0 c (.cmp src dst)).2) b' := by
  intro t
  let m := maskOf start initMem t k
  obtain ⟨b, hmem, hm⟩ := hinv t
  obtain ⟨⟨m', b'⟩, hstep, hmem'⟩ := mem_mapOption hchk hmem
  simp only [stepOneCmp] at hstep
  cases hd : b.getReg dst with
  | none => simp [hd] at hstep
  | some ba =>
    cases hs : b.getReg src with
    | none => simp [hd, hs] at hstep
    | some bb =>
      have hta : thresh t (c.regs dst) = ba := hm.1 dst ba hd
      have htb : thresh t (c.regs src) = bb := hm.1 src bb hs
      cases ba <;> cases bb
      · -- false, false
        simp only [hd, hs] at hstep
        cases heqRun : stepOpsBool start k .eq body b with
        | none => simp [heqRun] at hstep
        | some bEq =>
          simp only [heqRun] at hstep
          split at hstep
          · rename_i hok
            injection hstep with hp; injection hp with hm_eq hb_eq
            subst hm_eq; subst hb_eq
            refine ⟨bEq, hmem', ?_⟩
            simp only [eqBranchOk, Bool.and_eq_true] at hok
            have hcmp : (stepInstr 0 c (.cmp src dst)).2 = { c with flag := cmpInt32 (c.regs dst) (c.regs src) } := rfl
            rw [hcmp]
            have hm_flag : ∀ f, Matches initMem t { c with flag := f } b := fun _ => hm
            cases hcf : cmpInt32 (c.regs dst) (c.regs src) with
            | eq =>
              exact stepOpsBool_sound (hm_flag .eq) heqRun
            | lt =>
              have hlt : c.regs dst < c.regs src := by
                simp only [cmpInt32] at hcf
                split at hcf
                · assumption
                · split at hcf <;> contradiction
              have hst : c.regs src ≤ t := Int32.le_of_lt (thresh_eq_false.mp htb)
              obtain ⟨by_, hmem_y, hmy⟩ := hinv (c.regs src)
              have hnowit : noComparableWitness k states m false dst src false true = false := by
                simp only [noComparableWitness, List.all_eq_false]
                refine ⟨(maskOf start initMem (c.regs src) k, by_), hmem_y, ?_⟩
                have hle_m : maskLe k m (maskOf start initMem (c.regs src) k) = true :=
                  maskLe_of_le start initMem hst k
                simp only [Bool.false_eq_true, ↓reduceIte, hle_m]
                obtain ⟨_, hstep_y, _⟩ := mem_mapOption hchk hmem_y
                simp only [stepOneCmp] at hstep_y
                cases hyd : by_.getReg dst with
                | none => simp [hyd] at hstep_y
                | some yva =>
                  cases hys : by_.getReg src with
                  | none => simp [hyd, hys] at hstep_y
                  | some yvb =>
                    have hyva : yva = false := by
                      have := hmy.1 dst yva hyd
                      rw [← this, thresh_eq_false]; exact hlt
                    have hyvb : yvb = true := by
                      have := hmy.1 src yvb hys
                      rw [← this, thresh_eq_true]; exact Int32.le_refl _
                    subst hyva; subst hyvb; simp [beqOptBool]
              have hokLt := hok.1
              rw [hnowit] at hokLt
              cases hltRun : stepOpsBool start k .lt body b with
              | none => simp [hltRun] at hokLt
              | some bLt =>
                simp only [hltRun, Bool.or_false] at hokLt
                have hEq := beqBState_eq_true hokLt; subst hEq
                exact stepOpsBool_sound (hm_flag .lt) hltRun
            | gt =>
              have hgt : c.regs src < c.regs dst := by
                simp only [cmpInt32] at hcf
                split at hcf
                · contradiction
                · split at hcf
                  · contradiction
                  · rename_i h1 h2
                    exact Int32.lt_of_le_of_ne (Int32.not_lt.mp h1) (Ne.symm h2)
              have hst : c.regs dst ≤ t := Int32.le_of_lt (thresh_eq_false.mp hta)
              obtain ⟨by_, hmem_y, hmy⟩ := hinv (c.regs dst)
              have hnowit : noComparableWitness k states m false dst src true false = false := by
                simp only [noComparableWitness, List.all_eq_false]
                refine ⟨(maskOf start initMem (c.regs dst) k, by_), hmem_y, ?_⟩
                have hle_m : maskLe k m (maskOf start initMem (c.regs dst) k) = true :=
                  maskLe_of_le start initMem hst k
                simp only [Bool.false_eq_true, ↓reduceIte, hle_m]
                obtain ⟨_, hstep_y, _⟩ := mem_mapOption hchk hmem_y
                simp only [stepOneCmp] at hstep_y
                cases hyd : by_.getReg dst with
                | none => simp [hyd] at hstep_y
                | some yva =>
                  cases hys : by_.getReg src with
                  | none => simp [hyd, hys] at hstep_y
                  | some yvb =>
                    have hyva : yva = true := by
                      have := hmy.1 dst yva hyd
                      rw [← this, thresh_eq_true]; exact Int32.le_refl _
                    have hyvb : yvb = false := by
                      have := hmy.1 src yvb hys
                      rw [← this, thresh_eq_false]; exact hgt
                    subst hyva; subst hyvb; simp [beqOptBool]
              have hokGt := hok.2
              rw [hnowit] at hokGt
              cases hgtRun : stepOpsBool start k .gt body b with
              | none => simp [hgtRun] at hokGt
              | some bGt =>
                simp only [hgtRun, Bool.or_false] at hokGt
                have hEq := beqBState_eq_true hokGt; subst hEq
                exact stepOpsBool_sound (hm_flag .gt) hgtRun
          · simp at hstep
      · -- false, true => concrete is .lt
        simp only [hd, hs] at hstep
        cases hltRun : stepOpsBool start k .lt body b with
        | none => simp [hltRun] at hstep
        | some bLt =>
          simp only [hltRun] at hstep
          injection hstep with hp; injection hp with hm_eq hb_eq
          subst hm_eq; subst hb_eq
          refine ⟨bLt, hmem', ?_⟩
          have hcf : cmpInt32 (c.regs dst) (c.regs src) = .lt := cmpInt32_lt_of_thresh hta htb
          have hcmp : (stepInstr 0 c (.cmp src dst)).2 = { c with flag := .lt } := by
            simp [stepInstr, hcf]
          rw [hcmp]
          exact stepOpsBool_sound hm hltRun
      · -- true, false => concrete is .gt
        simp only [hd, hs] at hstep
        cases hgtRun : stepOpsBool start k .gt body b with
        | none => simp [hgtRun] at hstep
        | some bGt =>
          simp only [hgtRun] at hstep
          injection hstep with hp; injection hp with hm_eq hb_eq
          subst hm_eq; subst hb_eq
          refine ⟨bGt, hmem', ?_⟩
          have hcf : cmpInt32 (c.regs dst) (c.regs src) = .gt := cmpInt32_gt_of_thresh hta htb
          have hcmp : (stepInstr 0 c (.cmp src dst)).2 = { c with flag := .gt } := by
            simp [stepInstr, hcf]
          rw [hcmp]
          exact stepOpsBool_sound hm hgtRun
      · -- true, true
        simp only [hd, hs] at hstep
        cases heqRun : stepOpsBool start k .eq body b with
        | none => simp [heqRun] at hstep
        | some bEq =>
          simp only [heqRun] at hstep
          split at hstep
          · rename_i hok
            injection hstep with hp; injection hp with hm_eq hb_eq
            subst hm_eq; subst hb_eq
            refine ⟨bEq, hmem', ?_⟩
            simp only [eqBranchOk, Bool.and_eq_true] at hok
            have hcmp : (stepInstr 0 c (.cmp src dst)).2 = { c with flag := cmpInt32 (c.regs dst) (c.regs src) } := rfl
            rw [hcmp]
            have hm_flag : ∀ f, Matches initMem t { c with flag := f } b := fun _ => hm
            cases hcf : cmpInt32 (c.regs dst) (c.regs src) with
            | eq =>
              exact stepOpsBool_sound (hm_flag .eq) heqRun
            | lt =>
              have hlt : c.regs dst < c.regs src := by
                simp only [cmpInt32] at hcf
                split at hcf
                · assumption
                · split at hcf <;> contradiction
              have hts : t ≤ c.regs src := Int32.le_trans (thresh_eq_true.mp hta) (Int32.le_of_lt hlt)
              obtain ⟨by_, hmem_y, hmy⟩ := hinv (c.regs src)
              have hnowit : noComparableWitness k states m true dst src false true = false := by
                simp only [noComparableWitness, List.all_eq_false]
                refine ⟨(maskOf start initMem (c.regs src) k, by_), hmem_y, ?_⟩
                have hle_m : maskLe k (maskOf start initMem (c.regs src) k) m = true :=
                  maskLe_of_le start initMem hts k
                simp only [↓reduceIte, hle_m]
                obtain ⟨_, hstep_y, _⟩ := mem_mapOption hchk hmem_y
                simp only [stepOneCmp] at hstep_y
                cases hyd : by_.getReg dst with
                | none => simp [hyd] at hstep_y
                | some yva =>
                  cases hys : by_.getReg src with
                  | none => simp [hyd, hys] at hstep_y
                  | some yvb =>
                    have hyva : yva = false := by
                      have := hmy.1 dst yva hyd
                      rw [← this, thresh_eq_false]; exact hlt
                    have hyvb : yvb = true := by
                      have := hmy.1 src yvb hys
                      rw [← this, thresh_eq_true]; exact Int32.le_refl _
                    subst hyva; subst hyvb; simp [beqOptBool]
              have hokLt := hok.1
              rw [hnowit] at hokLt
              cases hltRun : stepOpsBool start k .lt body b with
              | none => simp [hltRun] at hokLt
              | some bLt =>
                simp only [hltRun, Bool.or_false] at hokLt
                have hEq := beqBState_eq_true hokLt; subst hEq
                exact stepOpsBool_sound (hm_flag .lt) hltRun
            | gt =>
              have hgt : c.regs src < c.regs dst := by
                simp only [cmpInt32] at hcf
                split at hcf
                · contradiction
                · split at hcf
                  · contradiction
                  · rename_i h1 h2
                    exact Int32.lt_of_le_of_ne (Int32.not_lt.mp h1) (Ne.symm h2)
              have hts : t ≤ c.regs dst := Int32.le_trans (thresh_eq_true.mp htb) (Int32.le_of_lt hgt)
              obtain ⟨by_, hmem_y, hmy⟩ := hinv (c.regs dst)
              have hnowit : noComparableWitness k states m true dst src true false = false := by
                simp only [noComparableWitness, List.all_eq_false]
                refine ⟨(maskOf start initMem (c.regs dst) k, by_), hmem_y, ?_⟩
                have hle_m : maskLe k (maskOf start initMem (c.regs dst) k) m = true :=
                  maskLe_of_le start initMem hts k
                simp only [↓reduceIte, hle_m]
                obtain ⟨_, hstep_y, _⟩ := mem_mapOption hchk hmem_y
                simp only [stepOneCmp] at hstep_y
                cases hyd : by_.getReg dst with
                | none => simp [hyd] at hstep_y
                | some yva =>
                  cases hys : by_.getReg src with
                  | none => simp [hyd, hys] at hstep_y
                  | some yvb =>
                    have hyva : yva = true := by
                      have := hmy.1 dst yva hyd
                      rw [← this, thresh_eq_true]; exact Int32.le_refl _
                    have hyvb : yvb = false := by
                      have := hmy.1 src yvb hys
                      rw [← this, thresh_eq_false]; exact hgt
                    subst hyva; subst hyvb; simp [beqOptBool]
              have hokGt := hok.2
              rw [hnowit] at hokGt
              cases hgtRun : stepOpsBool start k .gt body b with
              | none => simp [hgtRun] at hokGt
              | some bGt =>
                simp only [hgtRun, Bool.or_false] at hokGt
                have hEq := beqBState_eq_true hokGt; subst hEq
                exact stepOpsBool_sound (hm_flag .gt) hgtRun
          · simp at hstep

def checkBlocks (start k : Nat) :
    List (Reg × Reg × List Instr) → List (Nat × BState) → Option (List (Nat × BState))
  | [], states => some states
  | (src, dst, body) :: rest, states =>
    match mapOption (stepOneCmp start k states src dst body) states with
    | none => none
    | some states' => checkBlocks start k rest states'

theorem checkBlocks_sound {initMem : Nat → Int32} {start k : Nat}
    {blocks : List (Reg × Reg × List Instr)} {states states' : List (Nat × BState)} {c : CState}
    (hinv : ∀ t : Int32, ∃ b, (maskOf start initMem t k, b) ∈ states ∧ Matches initMem t c b)
    (hchk : checkBlocks start k blocks states = some states') :
    ∀ t : Int32, ∃ b', (maskOf start initMem t k, b') ∈ states' ∧
      Matches initMem t (execBlocks blocks c) b' := by
  induction blocks generalizing states c with
  | nil =>
    simp only [checkBlocks] at hchk
    injection hchk with h; subst h; exact hinv
  | cons blk rest ih =>
    rcases blk with ⟨src, dst, body⟩
    simp only [checkBlocks] at hchk
    cases h1 : mapOption (stepOneCmp start k states src dst body) states with
    | none => simp [h1] at hchk
    | some s1 =>
      simp only [h1] at hchk
      exact ih (checkCmpBlock_sound hinv h1) hchk

/-! ## Checking initial `mov`s (must not depend on `flag`) and final sorted/perm/frame state -/

def isMovOnly : List Instr → Bool
  | [] => true
  | .mov _ _ :: rest => isMovOnly rest
  | _ :: _ => false

theorem stepOpBool_mov_flag_indep (start k : Nat) (src dst : Loc) (f1 f2 : Ordering) (b : BState) :
    stepOpBool start k f1 b (.mov src dst) = stepOpBool start k f2 b (.mov src dst) := by
  simp [stepOpBool]

theorem stepOpsBool_movOnly_flag_indep {start k : Nat} :
    ∀ {ops : List Instr}, isMovOnly ops = true →
    ∀ (f1 f2 : Ordering) (b : BState),
      stepOpsBool start k f1 ops b = stepOpsBool start k f2 ops b
  | [], _, _, _, _ => rfl
  | .mov src dst :: rest, h, f1, f2, b => by
    simp only [isMovOnly] at h
    simp only [stepOpsBool, stepOpBool_mov_flag_indep start k src dst f1 f2 b]
    cases stepOpBool start k f2 b (.mov src dst) with
    | none => rfl
    | some b' => exact stepOpsBool_movOnly_flag_indep h f1 f2 b'

/-- Check that a final `BState` for mask `m` has:
    - every output slot `start + i` (`i < k`) defined as `some out_i`,
    - `out` sorted (`false` before `true`),
    - `countTrue out = popcount k m`,
    - every slot `j < 8` outside `[start, start + k)` is `none` (frame condition). -/
def checkFinalBState (start k m : Nat) (b : BState) : Bool :=
  let outOpts := (List.range k).map (fun i => b.getMem (start + i))
  match mapOption id outOpts with
  | none => false
  | some outs =>
    let sorted := (List.range (k - 1)).all fun i =>
      match outs[i]?, outs[i + 1]? with
      | some a, some c => !a || c
      | _, _ => false
    let sameCount := (outs.filter id).length == popcount k m
    let frameOk := (List.range 8).all fun j =>
      if start ≤ j && j < start + k then true else beqOptBool (b.getMem j) none
    sorted && sameCount && frameOk

/-- Complete Boolean verification procedure for a straight-line kernel on `[start .. start + k - 1]`. -/
def verifyStraightLine (start k : Nat) (ops : List Instr) : Bool :=
  if start + k ≤ 8 then
    let (initOps, blocks) := splitBlocks ops
    if isMovOnly initOps then
      let initStates := (List.range (2 ^ k)).map (fun m => (m, mkInitBState start m k))
      match mapOption (fun (m, b) => match stepOpsBool start k .eq initOps b with
        | some b' => some (m, b')
        | none => none) initStates with
      | none => false
      | some s0 =>
        match checkBlocks start k blocks s0 with
        | none => false
        | some sFinal => sFinal.all (fun (m, b) => checkFinalBState start k m b)
    else false
  else false

/-! ## From Boolean 0-1 postcondition to `Int32` Sortedness, Permutation, and Frame -/

def memSlice (start k : Nat) (mem : Nat → Int32) : List Int32 :=
  (List.range k).map (fun i => mem (start + i))

/-- Two `List Int32` with the same count of elements `≥ t` for every `t : Int32` are permutations. -/
theorem perm_of_filter_ge_eq {l1 l2 : List Int32}
    (h : ∀ t : Int32, (l1.filter (fun x => thresh t x)).length =
                      (l2.filter (fun x => thresh t x)).length) :
    l1.Perm l2 := by
  rw [List.perm_iff_count]
  intro x
  have hsplit : ∀ (l : List Int32),
      (l.filter (fun y => thresh x y)).length =
      l.count x + (l.filter (fun y => decide (x < y))).length := by
    intro l
    induction l with
    | nil => simp
    | cons a as ih =>
      simp only [List.filter_cons, List.count_cons]
      by_cases hax : a = x
      · subst hax
        have ht : thresh a a = true := thresh_eq_true.mpr (Int32.le_refl a)
        simp [ht, ih]; omega
      · by_cases hxa : x < a
        · have ht : thresh x a = true := thresh_eq_true.mpr (Int32.le_of_lt hxa)
          have hne : (a == x) = false := by simp [hax]
          simp [ht, hxa, hne, ih]; omega
        · have hax_lt : a < x := Int32.lt_of_le_of_ne (Int32.not_lt.mp hxa) hax
          have ht : thresh x a = false := thresh_eq_false.mpr hax_lt
          have hne : (a == x) = false := by simp [hax]
          simp [ht, hxa, hne, ih]
  have hgt_eq : (l1.filter (fun y => decide (x < y))).length =
                (l2.filter (fun y => decide (x < y))).length := by
    by_cases hmax : x = Int32.maxValue
    · subst hmax
      have hnone : ∀ (l : List Int32), l.filter (fun y => decide (Int32.maxValue < y)) = [] := by
        intro l
        induction l with
        | nil => rfl
        | cons a as ih =>
          have hnot : ¬ (Int32.maxValue < a) := by
            intro hlt
            have hle : a ≤ Int32.maxValue := Int32.le_maxValue a
            exact Int32.lt_irrefl (Int32.lt_of_le_of_lt hle hlt)
          rw [List.filter_cons, decide_eq_false hnot, ih]; rfl
      rw [hnone l1, hnone l2]
    · have hlt_max : x < Int32.maxValue :=
        Int32.lt_of_le_of_ne (Int32.le_maxValue x) hmax
      have hsucc : ∀ y : Int32, decide (x < y) = thresh (x + 1) y := by
        intro y
        simp only [thresh]
        congr 1
        apply propext
        have hx_lt : x.toInt < Int32.maxValue.toInt := Int32.lt_iff_toInt_lt.mp hlt_max
        have hx_ge : Int32.minValue.toInt ≤ x.toInt := Int32.le_iff_toInt_le.mp (Int32.minValue_le x)
        have hminv : Int32.minValue.toInt = -2147483648 := rfl
        have hmaxv : Int32.maxValue.toInt = 2147483647 := rfl
        have hsucc_int : (x + 1).toInt = x.toInt + 1 := by
          rw [Int32.toInt_add]
          have h1 : (1 : Int32).toInt = 1 := rfl
          rw [h1]
          exact Int.bmod_eq_of_le (by omega) (by omega)
        rw [Int32.lt_iff_toInt_lt, Int32.le_iff_toInt_le, hsucc_int]
        omega
      simp only [hsucc]
      exact h (x + 1)
  have h1 := hsplit l1
  have h2 := hsplit l2
  have heq := h x
  omega

/-- Helper: `mapOption id (List.map f l) = some outs` gives `outs.length = l.length` and elementwise match. -/
theorem mapOption_id_map {α β : Type} {f : α → Option β} :
    ∀ {l : List α} {outs : List β},
    mapOption id (l.map f) = some outs →
    ∃ hlen : outs.length = l.length, ∀ (i : Nat) (hi : i < l.length),
      f l[i] = some (outs[i]'(hlen ▸ hi))
  | [], outs, h => by
    simp only [List.map_nil, mapOption] at h
    injection h with h; subst h
    exact ⟨rfl, fun _ hi => by simp at hi⟩
  | a :: as, outs, h => by
    simp only [List.map_cons, mapOption, id] at h
    cases ha : f a with
    | none => simp [ha] at h
    | some b =>
      cases has : mapOption id (as.map f) with
      | none => simp [ha, has] at h
      | some bs =>
        simp only [ha, has] at h
        injection h with h; subst h
        obtain ⟨hlen, hel⟩ := mapOption_id_map has
        refine ⟨by simp [hlen], ?_⟩
        intro i hi
        cases i with
        | zero => simp [ha]
        | succ i' => exact hel i' (by simp at hi; omega)

/-- Main soundness theorem for straight-line kernels:
    if `verifyStraightLine start k ops = true`, then for EVERY initial concrete state `c`
    (arbitrary `Int32` inputs, arbitrary initial garbage registers, arbitrary initial flag,
    arbitrary memory outside `[start, start + k)`):
    1. `memSlice start k (execList ops c).mem` is sorted (`∀ i j, i ≤ j → j < k → out[i] ≤ out[j]`),
    2. `memSlice start k (execList ops c).mem` is a permutation (`List.Perm`) of `memSlice start k c.mem`,
    3. Every memory slot outside `[start, start + k)` is unchanged (`finalMem j = c.mem j`). -/
theorem verifyStraightLine_sound {start k : Nat} {ops : List Instr}
    (hver : verifyStraightLine start k ops = true) (c : CState) :
    let cFinal := execList ops c
    (∀ i j, i ≤ j → j < k → cFinal.mem (start + i) ≤ cFinal.mem (start + j)) ∧
    (memSlice start k cFinal.mem).Perm (memSlice start k c.mem) ∧
    (∀ j, ¬ (start ≤ j ∧ j < start + k) → cFinal.mem j = c.mem j) := by
  simp only [verifyStraightLine] at hver
  by_cases hle8 : start + k ≤ 8
  · simp only [hle8, ↓reduceIte] at hver
    by_cases hmovOnly : isMovOnly (splitBlocks ops).1 = true
    · simp only [hmovOnly, ↓reduceIte] at hver
      cases hs0 : mapOption (fun (m, b) => match stepOpsBool start k .eq (splitBlocks ops).1 b with
          | some b' => some (m, b') | none => none)
          ((List.range (2 ^ k)).map (fun m => (m, mkInitBState start m k))) with
      | none => simp [hs0] at hver
      | some s0 =>
        simp only [hs0] at hver
        cases hsF : checkBlocks start k (splitBlocks ops).2 s0 with
        | none => simp [hsF] at hver
        | some sFinal =>
          simp only [hsF, List.all_eq_true] at hver
          have hinv_init : ∀ t : Int32, ∃ b,
              (maskOf start c.mem t k, b) ∈ (List.range (2 ^ k)).map (fun m => (m, mkInitBState start m k)) ∧
              Matches c.mem t c b := by
            intro t
            refine ⟨mkInitBState start (maskOf start c.mem t k) k, ?_, matches_mkInitBState start k hle8 c t⟩
            exact List.mem_map.mpr ⟨maskOf start c.mem t k, List.mem_range.mpr (maskOf_lt start c.mem t k), rfl⟩
          have hinv_s0 : ∀ t : Int32, ∃ b,
              (maskOf start c.mem t k, b) ∈ s0 ∧
              Matches c.mem t (execList (splitBlocks ops).1 c) b := by
            intro t
            obtain ⟨b, hmem, hm⟩ := hinv_init t
            obtain ⟨⟨m', b'⟩, hstep, hmem'⟩ := mem_mapOption hs0 hmem
            cases hrun : stepOpsBool start k .eq (splitBlocks ops).1 b with
            | none => simp [hrun] at hstep
            | some b1 =>
              simp only [hrun] at hstep
              injection hstep with hp; injection hp with hm_eq hb_eq
              subst hm_eq; subst hb_eq
              rw [stepOpsBool_movOnly_flag_indep hmovOnly .eq c.flag b] at hrun
              exact ⟨b1, hmem', stepOpsBool_sound hm hrun⟩
          have hinv_final := checkBlocks_sound hinv_s0 hsF
          have heq_exec : execList ops c = execBlocks (splitBlocks ops).2 (execList (splitBlocks ops).1 c) :=
            execList_eq_execBlocks ops c
          dsimp only
          rw [heq_exec]
          generalize hcF : execBlocks (splitBlocks ops).2 (execList (splitBlocks ops).1 c) = cFinal at hinv_final ⊢
          have hpost : ∀ t : Int32,
              (∀ i, i < k - 1 → thresh t (cFinal.mem (start + i)) = true →
                thresh t (cFinal.mem (start + (i + 1))) = true) ∧
              ((memSlice start k cFinal.mem).filter (fun x => thresh t x)).length =
                ((memSlice start k c.mem).filter (fun x => thresh t x)).length ∧
              (∀ j, ¬ (start ≤ j ∧ j < start + k) → cFinal.mem j = c.mem j) := by
            intro t
            obtain ⟨b, hmem, hm⟩ := hinv_final t
            have hfb := hver (maskOf start c.mem t k, b) hmem
            simp only [checkFinalBState] at hfb
            cases houts : mapOption id ((List.range k).map (fun i => b.getMem (start + i))) with
            | none => simp [houts] at hfb
            | some outs =>
              simp only [houts, Bool.and_eq_true, List.all_eq_true, List.mem_range, beq_iff_eq] at hfb
              have ⟨⟨hsorted, hcount⟩, hframe⟩ := hfb
              have ⟨hlen, hel⟩ := mapOption_id_map houts
              simp only [List.length_range] at hlen
              have houts_eq : ∀ (i : Nat) (hi : i < k),
                  outs[i]'(by omega) = thresh t (cFinal.mem (start + i)) := by
                intro i hi
                have hget := hel i (by simp [hi])
                simp only [List.getElem_range] at hget
                exact (hm.2.1 (start + i) _ hget).symm
              refine ⟨?_, ?_, ?_⟩
              · intro i hi hti
                have hsi := hsorted i hi
                have hi1 : i < outs.length := by omega
                have hi2 : i + 1 < outs.length := by omega
                simp only [List.getElem?_eq_getElem hi1, List.getElem?_eq_getElem hi2] at hsi
                rw [houts_eq i (by omega), houts_eq (i + 1) (by omega), hti] at hsi
                simpa using hsi
              · have houts_list : outs = (memSlice start k cFinal.mem).map (fun x => thresh t x) := by
                  apply List.ext_getElem
                  · simp [memSlice, hlen]
                  · intro i hi1 hi2
                    simp only [memSlice, List.getElem_map, List.getElem_range]
                    exact houts_eq i (by omega)
                have hlen_out : ((memSlice start k cFinal.mem).filter (fun x => thresh t x)).length =
                    (outs.filter id).length := by
                  rw [houts_list, List.filter_map]
                  simp [List.length_map]
                have hlen_in : ((memSlice start k c.mem).filter (fun x => thresh t x)).length =
                    popcount k (maskOf start c.mem t k) := by
                  simp only [memSlice, popcount, List.filter_map, List.length_map]
                  congr 1
                  apply List.filter_congr
                  intro i hi
                  rw [List.mem_range] at hi
                  exact (maskBit_maskOf start c.mem t k i hi).symm
                rw [hlen_out, hcount, hlen_in]
              · intro j hj
                by_cases hj8 : j < 8
                · have hfj := hframe j hj8
                  have hnot : ¬ (decide (start ≤ j) = true ∧ decide (j < start + k) = true) := by
                    simp only [decide_eq_true_eq]; exact hj
                  simp only [hnot, ↓reduceIte] at hfj
                  exact hm.2.2 j (beqOptBool_eq_true hfj)
                · have hnone : b.getMem j = none := by
                    match j with
                    | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 => omega
                    | _ + 8 => rfl
                  exact hm.2.2 j hnone
          refine ⟨?_, ?_, ?_⟩
          · intro i j hij hjk
            have hadj : ∀ d, i + d < k → cFinal.mem (start + i) ≤ cFinal.mem (start + (i + d)) := by
              intro d
              induction d with
              | zero => intro _; exact Int32.le_refl _
              | succ d ih =>
                intro hlt
                have h1 := ih (by omega)
                have h2 : cFinal.mem (start + (i + d)) ≤ cFinal.mem (start + (i + d + 1)) := by
                  have ht := (hpost (cFinal.mem (start + (i + d)))).1 (i + d) (by omega)
                    (thresh_eq_true.mpr (Int32.le_refl _))
                  exact thresh_eq_true.mp ht
                exact Int32.le_trans h1 h2
            have heq : i + (j - i) = j := by omega
            rw [← heq]
            exact hadj (j - i) (by omega)
          · exact perm_of_filter_ge_eq (fun t => (hpost t).2.1)
          · exact (hpost 0).2.2
    · simp [hmovOnly] at hver
  · simp [hle8] at hver

/-! ## Connecting `exec` on `Array Instr` to `execList` for jump-free programs -/

def noJmp : List Instr → Bool
  | [] => true
  | .jmp _ _ _ :: _ => false
  | _ :: rest => noJmp rest

theorem stepInstr_pc_of_not_jmp (pc : Nat) (s : CState) (i : Instr)
    (h : (match i with | .jmp _ _ _ => false | _ => true) = true) :
    (stepInstr pc s i).1 = pc + 1 ∧ (stepInstr pc s i).2 = (stepInstr 0 s i).2 := by
  cases i with
  | cmov c src dst => simp only [stepInstr]; split <;> simp
  | jmp _ _ _ => simp at h
  | _ => simp [stepInstr]

theorem exec_drop_eq_execList (prog : Array Instr) :
    ∀ (fuel pc : Nat) (s : CState),
    prog.size - pc ≤ fuel →
    noJmp (prog.toList.drop pc) = true →
    exec prog fuel pc s = execList (prog.toList.drop pc) s
  | 0, pc, s, hfuel, _ => by
    have hge : ¬ (pc < prog.size) := by omega
    have hdrop : prog.toList.drop pc = [] := by
      rw [List.drop_eq_nil_iff]; simp; omega
    simp [exec, hdrop, execList]
  | fuel + 1, pc, s, hfuel, hnj => by
    simp only [exec]
    by_cases hpc : pc < prog.size
    · simp only [hpc, ↓reduceDIte]
      have hdrop : prog.toList.drop pc = prog[pc] :: prog.toList.drop (pc + 1) := by
        rw [List.drop_eq_getElem_cons (by simp [hpc])]
        simp
      rw [hdrop] at hnj ⊢
      have hnotj : (match prog[pc] with | .jmp _ _ _ => false | _ => true) = true := by
        cases h : prog[pc] <;> simp [h, noJmp] at hnj ⊢
      have hnj' : noJmp (prog.toList.drop (pc + 1)) = true := by
        cases h : prog[pc] <;> simp [h, noJmp] at hnj <;> exact hnj
      have ⟨hpc', hs'⟩ := stepInstr_pc_of_not_jmp pc s prog[pc] hnotj
      rw [hpc', hs']
      simp only [execList]
      exact exec_drop_eq_execList prog fuel (pc + 1) _ (by omega) hnj'
    · simp only [hpc, ↓reduceDIte]
      have hdrop : prog.toList.drop pc = [] := by
        rw [List.drop_eq_nil_iff]; simp; omega
      rw [hdrop]; rfl

theorem exec_eq_execList_of_noJmp (prog : Array Instr) (h : noJmp prog.toList = true) (s : CState) :
    exec prog prog.size 0 s = execList prog.toList s := by
  have := exec_drop_eq_execList prog prog.size 0 s (by omega) (by simpa using h)
  simpa using this

end SortLean
