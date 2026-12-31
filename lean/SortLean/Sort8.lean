import SortLean.Kernels
import SortLean.BoolProof

namespace SortLean

theorem sort8_noJmp : noJmp sort8Prog.toList = true := by decide

set_option maxRecDepth 4096 in
set_option maxHeartbeats 8000000 in
theorem sort8_ver : verifyStraightLine 0 8 sort8Prog.toList = true := by decide

/-- **Main Theorem (Sort8, 90 instructions, `kernels/sort8_90.s`)**:
    For every `Int32` input array in `buffer[0..7]`, every initial register assignment,
    every initial flag state, and every memory content outside `buffer[0..7]`:
    1. `buffer[0..7]` is sorted in non-decreasing signed 32-bit order,
    2. `buffer[0..7]` is a permutation (`List.Perm`) of the input `buffer[0..7]`,
    3. every memory slot outside `[0..7]` is unchanged. -/
theorem sort8_correct (c : CState) :
    let cFinal := exec sort8Prog sort8Prog.size 0 c
    (∀ i j, i ≤ j → j < 8 → cFinal.mem i ≤ cFinal.mem j) ∧
    (memSlice 0 8 cFinal.mem).Perm (memSlice 0 8 c.mem) ∧
    (∀ j, ¬ (0 ≤ j ∧ j < 8) → cFinal.mem j = c.mem j) := by
  dsimp only
  rw [exec_eq_execList_of_noJmp sort8Prog sort8_noJmp c]
  have h := verifyStraightLine_sound sort8_ver c
  simpa using h

#print axioms sort8_correct

end SortLean
