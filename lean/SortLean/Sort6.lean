import SortLean.Kernels
import SortLean.BoolProof

namespace SortLean

theorem sort6_noJmp : noJmp sort6Prog.toList = true := by decide
theorem sort6_ver : verifyStraightLine 0 6 sort6Prog.toList = true := by decide

/-- **Main Theorem (Sort6, 56 instructions, `kernels/sort6_56.s`)**:
    For every `Int32` input array in `buffer[0..5]`, every initial register assignment,
    every initial flag state, and every memory content outside `buffer[0..5]`:
    1. `buffer[0..5]` is sorted in non-decreasing signed 32-bit order,
    2. `buffer[0..5]` is a permutation (`List.Perm`) of the input `buffer[0..5]`,
    3. every memory slot outside `[0..5]` is unchanged. -/
theorem sort6_correct (c : CState) :
    let cFinal := exec sort6Prog sort6Prog.size 0 c
    (∀ i j, i ≤ j → j < 6 → cFinal.mem i ≤ cFinal.mem j) ∧
    (memSlice 0 6 cFinal.mem).Perm (memSlice 0 6 c.mem) ∧
    (∀ j, ¬ (0 ≤ j ∧ j < 6) → cFinal.mem j = c.mem j) := by
  dsimp only
  rw [exec_eq_execList_of_noJmp sort6Prog sort6_noJmp c]
  have h := verifyStraightLine_sound sort6_ver c
  simpa using h

#print axioms sort6_correct

end SortLean
