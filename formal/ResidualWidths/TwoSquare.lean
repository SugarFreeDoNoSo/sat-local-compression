import ResidualWidths.GridSweep

/-! The two-by-two exception. Read the first diagonal before the second.
State 0 records no selected site on the first diagonal, 1 a selected site
there, and 2 rejection. -/
open ResidualWidths Delta GridCut FibWidth OrderedCut

namespace TwoSquare

def order : List (Cell 2 2) := [(0,0),(1,1),(0,1),(1,0)]
def D : Diagram (Fin 3) where
  initial := 0
  step := fun k s bit =>
    if bit then
      if k < 2 then 1 else if s = 0 then 0 else 2
    else s
  output := fun s => decide (s ≠ 2)

theorem covers : ∀ u, u ∈ order := by
  rintro ⟨i,j⟩
  revert i j
  decide

theorem closed : ∀ p q r s : Bool, D.output (run D [p,q,r,s]) = true ↔
    Indep (rectangle 2 2) (put order [p,q,r,s]) := by
  unfold Indep
  simp only [Prod.forall,rectangle,Touch,Adj]
  decide

theorem correct : CorrectAt D (language (rectangle 2 2) order) order.length := by
  rintro (_|⟨p,_|⟨q,_|⟨r,_|⟨s,_|⟨_,_⟩⟩⟩⟩⟩) h <;> try simp [order] at h
  classical
  rw [Bool.eq_iff_iff,closed]
  unfold language
  rw [atLength_agrees order.length _ [p,q,r,s] rfl,decide_eq_true_iff]

theorem size (i : Nat) : reachableWidth D i ≤ 3 := by
  have sub : distinctList ((allWords i).map (run D)) ⊆ List.finRange 3 :=
    fun x _ => List.mem_finRange x
  have h := List.Nodup.length_le_of_subset (nodup_distinctList _) sub
  rw [List.length_finRange] at h
  exact h

theorem sharp :
    (∀ (L : List (Cell 2 2)), L.Nodup → (∀ u, u ∈ L) →
      ∀ (S : Type) (E : Diagram S),
      CorrectAt E (language (rectangle 2 2) L) L.length →
      ∃ k ≤ L.length, 3 ≤ reachableWidth E k) ∧
    order.Nodup ∧ (∀ u, u ∈ order) ∧
      CorrectAt D (language (rectangle 2 2) order) order.length ∧
      ∀ k ≤ order.length, reachableWidth D k ≤ 3 := by
  exact ⟨fun L nd full _ E => FirstLine.lower (by decide) (by decide) L nd full E,
    by decide,covers,correct,fun k _ => size k⟩

end TwoSquare
