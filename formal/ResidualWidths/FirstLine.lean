import ResidualWidths.OrderedCut

/-! The first completed grid line forces the claimed peak on a non-square
rectangle. On a square simultaneous completion is explicitly left open. -/
open ResidualWidths Delta CutReview GridCut CutProfile FibWidth OrderedCut

namespace FirstLine
variable {a b : Nat} {Q : Type}

def HasRow (c : Fin a → Fin b → Bool) := ∃ i, ∀ j, c i j = true
def Done (c : Fin a → Fin b → Bool) := HasRow c ∨ HasRow (swap c)

/-- A one-step crossing, with no monotonicity assumption on the event. -/
theorem first_step (P : Nat → Prop) (no : ¬ P 0) (n : Nat) (yes : P n) :
    ∃ k < n, ¬ P k ∧ P (k+1) := by
  induction n with
  | zero => exact False.elim (no yes)
  | succ n ih =>
    by_cases h : P n
    · obtain ⟨k,lt,t⟩ := ih h
      exact ⟨k,by omega,t⟩
    · exact ⟨n,by omega,h,yes⟩

theorem started (ha : 2 ≤ a) (ab : a ≤ b) (order : List (Cell a b))
    (full : ∀ v, v ∈ order) :
    ∃ k < order.length, ¬ Done (marks (order.take k)) ∧ Done (marks (order.take (k+1))) := by
  apply first_step (fun i => Done (marks (order.take i)))
  · intro h
    rcases h with ⟨_,h⟩ | ⟨_,h⟩
    · have := h ⟨0,by omega⟩
      simp [marks] at this
    · have := h ⟨0,by omega⟩
      simp [swap,marks] at this
  · rw [List.take_length]
    exact Or.inl ⟨⟨0,by omega⟩,fun j => decide_eq_true (full _)⟩

theorem many_mixed (paint : Fin a → Fin b → Bool) (col : Fin b)
    (black : ∀ i, paint i col = true) (exc : Fin a)
    (one : ∀ i, (∀ j, paint i j = true) → i = exc) :
    a-1 ≤ (rows paint).length := by
  let L := List.finRange a
  have nd := List.nodup_finRange a
  have sub : L.erase exc ⊆ rows paint := by
    intro i hi
    have ne := (nd.mem_erase_iff.mp hi).1
    apply (mem_rows _ _).mpr
    apply Classical.byContradiction
    intro pureRow
    exact ne (one i (fun j => (pure pureRow j col).trans (black i)))
  have le := (nd.erase exc).length_le_of_subset sub
  rw [List.length_erase_of_mem (List.mem_finRange exc)] at le
  simpa using le

theorem all_mixed (paint : Fin a → Fin b → Bool) (col : Fin b)
    (black : ∀ i, paint i col = true) (none : ¬ HasRow paint) :
    (rows paint).length = a := by
  apply full_rows
  intro i
  apply Classical.byContradiction
  intro h
  exact none ⟨i,fun j => (pure h j col).trans (black i)⟩

theorem line_edge (paint : Fin a → Fin b → Bool) (ha : 2 ≤ a) (ab : a ≤ b)
    (yes : Done paint) : ∃ u v, (grid paint).left.edge u v := by
  rcases yes with ⟨i,h⟩ | ⟨j,h⟩
  · let x : Fin b := ⟨0,by omega⟩
    let y : Fin b := ⟨1,by omega⟩
    exact ⟨⟨(i,x),h x⟩,⟨(i,y),h y⟩,Or.inl ⟨rfl,Or.inl rfl⟩⟩
  · let x : Fin a := ⟨0,by omega⟩
    let y : Fin a := ⟨1,by omega⟩
    exact ⟨⟨(x,j),h x⟩,⟨(y,j),h y⟩,Or.inr ⟨rfl,Or.inl rfl⟩⟩

/-- At the first completion only the last site can finish a column. -/
theorem unique_col (order : List (Cell a b)) {k : Nat} (lt : k < order.length)
    (no : ¬ Done (marks (order.take k))) :
    ∀ j, (∀ i, marks (order.take (k+1)) i j = true) → j = order[k].2 := by
  intro j h
  apply Classical.byContradiction
  intro ne
  apply no
  refine Or.inr ⟨j,?_⟩
  intro i
  have hmem : (i,j) ∈ order.take (k+1) := of_decide_eq_true (h i)
  rw [List.take_add_one,List.getElem?_eq_getElem lt] at hmem
  have old : (i,j) ∈ order.take k := by
    rcases List.mem_append.mp hmem with t | t
    · exact t
    · have e : (i,j) = order[k] := by simpa using t
      exact False.elim (ne (congrArg Prod.snd e))
  exact decide_eq_true old

theorem step_bound (ha : 2 ≤ a) (ab : a ≤ b) (order : List (Cell a b)) {k : Nat}
    (lt : k < order.length) (no : ¬ Done (marks (order.take k)))
    (yes : Done (marks (order.take (k+1)))) (u : Nat) (ua : u ≤ a)
    (good : u < b ∨ ¬ HasRow (marks (order.take (k+1))) ∨
      ¬ HasRow (swap (marks (order.take (k+1))))) :
    fib (u+2) + 1 ≤ baseCount (marks (order.take (k+1))) := by
  classical
  let c := marks (order.take (k+1))
  have e := line_edge c ha ab yes
  have bound : fib (u+2) ≤ liveCount (grid c) (prefixes c) := by
    by_cases row : HasRow c
    · obtain ⟨i,h⟩ := row
      have len : u ≤ (rows (swap c)).length := by
        rcases good with ub | nr | nc
        · have := many_mixed (swap c) i h _ (unique_col order lt no)
          omega
        · exact False.elim (nr ⟨i,h⟩)
        · rw [all_mixed (swap c) i h nc]; omega
      exact Nat.le_trans (fib_monotone (Nat.add_le_add_right len 2))
        (crossed_rows (transpose (actual c)) _ (prefixes_full c) i true h)
    · obtain ⟨j,h⟩ := Or.resolve_left yes row
      have len : u ≤ (rows c).length := by rwa [all_mixed c j h row]
      exact Nat.le_trans (fib_monotone (Nat.add_le_add_right len 2))
        (crossed_rows (actual c) _ (prefixes_full c) j true h)
  change fib (u+2) + 1 ≤ distinctCount ((prefixes c).map (CutReview.residual (grid c)))
  rw [graph_count _ _ (prefixes_full c),ite_eq_left e]
  exact Nat.add_le_add_right bound 1

/-- Every order and every correct diagram on a non-square open rectangle
attain at least the claimed peak. The theorem also gives a one-index-weaker
Fibonacci bound for squares, including 3 on the two-by-two square. -/
theorem lower (ha : 2 ≤ a) (ab : a ≤ b)
    (order : List (Cell a b)) (nd : order.Nodup) (full : ∀ v, v ∈ order)
    (D : Diagram Q) (correct : CorrectAt D (language (rectangle a b) order) order.length) :
    ∃ i ≤ order.length, fib (min a (b-1)+2) + 1 ≤ reachableWidth D i := by
  obtain ⟨k,lt,no,yes⟩ := started ha ab order full
  have bound := step_bound ha ab order lt no yes (min a (b-1)) (by omega) (Or.inl (by omega))
  exact ⟨k+1,lt,Nat.le_trans bound (dominates order nd full D correct (k+1) lt)⟩

theorem nonsquare (ha : 2 ≤ a) (ab : a < b)
    (order : List (Cell a b)) (nd : order.Nodup) (full : ∀ v, v ∈ order)
    (D : Diagram Q) (correct : CorrectAt D (language (rectangle a b) order) order.length) :
    ∃ i ≤ order.length, fib (a+2) + 1 ≤ reachableWidth D i := by
  have h := lower ha (by omega) order nd full D correct
  rwa [Nat.min_eq_left (by omega : a ≤ b-1)] at h

end FirstLine
