import SortLean.Kernels
import SortLean.BoolProof

namespace SortLean

theorem sort7_73_noJmp : noJmp sort7_73Prog.toList = true := by decide
theorem sort7_74_noJmp : noJmp sort7_74Prog.toList = true := by decide

set_option maxRecDepth 4096 in
set_option maxHeartbeats 2000000 in
theorem sort7_73_ver : verifyStraightLine 0 7 sort7_73Prog.toList = true := by decide

set_option maxRecDepth 4096 in
set_option maxHeartbeats 2000000 in
theorem sort7_74_ver : verifyStraightLine 0 7 sort7_74Prog.toList = true := by decide

/-- **Main Theorem (Sort7, 73 instructions, `kernels/sort7_73.s`)**:
    For every `Int32` input array in `buffer[0..6]`, every initial register assignment,
    every initial flag state, and every memory content outside `buffer[0..6]`:
    1. `buffer[0..6]` is sorted in non-decreasing signed 32-bit order,
    2. `buffer[0..6]` is a permutation (`List.Perm`) of the input `buffer[0..6]`,
    3. every memory slot outside `[0..6]` is unchanged. -/
theorem sort7_73_correct (c : CState) :
    let cFinal := exec sort7_73Prog sort7_73Prog.size 0 c
    (∀ i j, i ≤ j → j < 7 → cFinal.mem i ≤ cFinal.mem j) ∧
    (memSlice 0 7 cFinal.mem).Perm (memSlice 0 7 c.mem) ∧
    (∀ j, ¬ (0 ≤ j ∧ j < 7) → cFinal.mem j = c.mem j) := by
  dsimp only
  rw [exec_eq_execList_of_noJmp sort7_73Prog sort7_73_noJmp c]
  have h := verifyStraightLine_sound sort7_73_ver c
  simpa using h

/-- **Main Theorem (Sort7, 74 instructions, `kernels/sort7_74.s`)**:
    For every `Int32` input array in `buffer[0..6]`, every initial register assignment,
    every initial flag state, and every memory content outside `buffer[0..6]`:
    1. `buffer[0..6]` is sorted in non-decreasing signed 32-bit order,
    2. `buffer[0..6]` is a permutation (`List.Perm`) of the input `buffer[0..6]`,
    3. every memory slot outside `[0..6]` is unchanged. -/
theorem sort7_74_correct (c : CState) :
    let cFinal := exec sort7_74Prog sort7_74Prog.size 0 c
    (∀ i j, i ≤ j → j < 7 → cFinal.mem i ≤ cFinal.mem j) ∧
    (memSlice 0 7 cFinal.mem).Perm (memSlice 0 7 c.mem) ∧
    (∀ j, ¬ (0 ≤ j ∧ j < 7) → cFinal.mem j = c.mem j) := by
  dsimp only
  rw [exec_eq_execList_of_noJmp sort7_74Prog sort7_74_noJmp c]
  have h := verifyStraightLine_sound sort7_74_ver c
  simpa using h

#print axioms sort7_73_correct
#print axioms sort7_74_correct

end SortLean
