import ResidualWidths.Square

/-! Parts of the pointwise cut bound. The polarity is the read/unread
status of a site, not its selector value. Coordinates run from zero.
The final bridge to graph cuts is described in formal/README.md. -/
open CutReview FibWidth Square ResidualWidths
namespace CutProfile

/-- If a row and column are both
monochromatic, the opposite color fits inside the product of mixed lines. -/
theorem minority_product {I J : Type} (cells : List (I × J)) (nd : cells.Nodup)
    (paint : I → J → Bool) (ri : I) (cj : J)
    (pr : ∀ j, paint ri j = paint ri cj)
    (pc : ∀ i, paint i cj = paint ri cj)
    (rs : List I) (cs : List J)
    (rows : ∀ i j k, paint i j ≠ paint i k → i ∈ rs)
    (cols : ∀ j i k, paint i j ≠ paint k j → j ∈ cs) :
    min (cells.filter (fun x => paint x.1 x.2)).length
        (cells.filter (fun x => !(paint x.1 x.2))).length ≤ rs.length * cs.length := by
  let pairs := rs.flatMap (fun i => cs.map (fun j => (i,j)))
  have len : pairs.length = rs.length * cs.length := by
    unfold pairs
    clear rows
    induction rs with
    | nil => simp
    | cons i is ih =>
      simp only [List.flatMap_cons,List.length_append,List.length_map,ih,List.length_cons]
      rw [Nat.add_mul,Nat.one_mul,Nat.add_comm]
  let other := cells.filter (fun x => paint x.1 x.2 != paint ri cj)
  have sub : other ⊆ pairs := by
    intro x mem
    obtain ⟨i,j⟩ := x
    have ne : paint i j ≠ paint ri cj := by
      simpa using (List.mem_filter.mp mem).2
    have mi := rows i j cj (by rw [pc]; exact ne)
    have mj := cols j i ri (by rw [pr]; exact ne)
    exact List.mem_flatMap.mpr ⟨i,mi,List.mem_map.mpr ⟨j,mj,rfl⟩⟩
  have small : other.length ≤ rs.length * cs.length := by
    rw [← len]
    exact List.Nodup.length_le_of_subset (show other.Nodup from nd.filter _) sub
  cases e : paint ri cj
  · apply Nat.le_trans (Nat.min_le_left _ _)
    simpa [other,e] using small
  · apply Nat.le_trans (Nat.min_le_right _ _)
    simpa [other,e] using small

/-- k is at most the short side and the ceiling of the square root.
When a whole direction is mixed, use its actual length, which may be
smaller than the number of mixed lines in the other direction. -/
theorem enough_lines {a b r c t k : Nat} (ab : a ≤ b) (ka : k ≤ a)
    (small : ∀ j < k, j*j < t)
    (area : r < a → c < b → t ≤ r*c) :
    (r < a → c < b → k ≤ max r c) ∧ (a ≤ r → k ≤ r) ∧ (b ≤ c → k ≤ c) := by
  refine ⟨?_, by omega, by omega⟩
  intro hr hc
  apply Nat.le_of_not_gt
  intro bad
  have h := small (max r c) bad
  have u := Nat.mul_le_mul (Nat.le_max_left r c) (Nat.le_max_right r c)
  exact Nat.not_lt.mpr (Nat.le_trans (area hr hc) u) h

theorem interval_change (color : Nat → Bool) (start d : Nat)
    (ne : color start ≠ color (start+d)) :
    ∃ j, start ≤ j ∧ j < start+d ∧ color j = color start ∧ color (j+1) ≠ color start := by
  induction d with
  | zero => simp at ne
  | succ d ih =>
    by_cases eq : color start = color (start+d)
    · exact ⟨start+d,by omega,by omega,eq.symm,Ne.symm ne⟩
    · obtain ⟨j,lo,hi,a,b⟩ := ih eq
      exact ⟨j,lo,by omega,a,b⟩

/-- The ordered pair goes from a read to an unread site. Its orientation
is determined by the side of the monochromatic line and the base color. -/
def Oriented (base : Nat) (common : Bool) (x y : Nat) : Prop :=
  if common then (base ≤ x ∧ y=x+1) ∨ (x ≤ base ∧ x=y+1)
  else (base ≤ y ∧ x=y+1) ∨ (y ≤ base ∧ y=x+1)

theorem anchor_crossing (color : Nat → Bool) (n base u : Nat)
    (inside : base < n) (other : u < n) (ne : color base ≠ color u) :
    ∃ x y, x<n ∧ y<n ∧ color x=true ∧ color y=false ∧ Oriented base (color base) x y := by
  by_cases le : base ≤ u
  · obtain ⟨i,lo,hi,hx,hy⟩ := interval_change color base (u-base) (by
      rw [Nat.add_sub_of_le le]; exact ne)
    cases hb : color base <;> simp [hb] at hx hy
    · exact ⟨i+1,i,by omega,by omega,hy,hx,by simp [Oriented,lo]⟩
    · exact ⟨i,i+1,by omega,by omega,hx,hy,by simp [Oriented,lo]⟩
  · obtain ⟨i,lo,hi,hx,hy⟩ := interval_change color u (base-u) (by
      rw [Nat.add_sub_of_le (by omega)]; exact Ne.symm ne)
    cases hb : color base <;> cases hu : color u <;> simp [hb,hu] at ne hx hy
    · exact ⟨i,i+1,by omega,by omega,hx,hy,by simp [Oriented];omega⟩
    · exact ⟨i+1,i,by omega,by omega,hy,hx,by simp [Oriented];omega⟩

theorem no_reversal {base x y : Nat} {common : Bool}
    (forward : Oriented base common x y) : ¬ Oriented base common y x := by
  cases common <;> simp [Oriented] at * <;> omega

theorem from_anchor {T : Type} [DecidableEq T] {n : Nat}
    (C : Cut (Fin n) T) (target : Fin n → T) (base : Nat) (common : Bool)
    (x y : Fin n → Nat) (dirs : ∀ i, Oriented base common (x i) (y i))
    (same : ∀ i j, C.left.edge i j → (lanes n).edge i j)
    (own : ∀ i, C.cross i (target i))
    (other : ∀ i j, i ≠ j → C.cross j (target i) →
      (lanes n).edge i j ∧ x j = y i) :
    distinctCount (((sparse n).map (assign n)).map (CutReview.residual C)) = fib (n+2) := by
  apply compatibility_bound C target same own
  intro i j ne e
  obtain ⟨lane,eq⟩ := other i j ne e
  refine ⟨lane,?_⟩
  intro reversed
  have back := (other j i (Ne.symm ne) reversed).2
  have d := dirs j
  rw [eq,← back] at d
  exact no_reversal (dirs i) d


/-- Count all patterns when crossings have private markers. -/
theorem private_markers {T : Type} [DecidableEq T] {n : Nat}
    (C : Cut (Fin n) T) (target : Fin n → T)
    (clean : ∀ i j, ¬C.left.edge i j)
    (own : ∀ i, C.cross i (target i))
    (privateEdge : ∀ i j, i ≠ j → ¬C.cross j (target i)) :
    distinctCount (((allWords n).map (assign n)).map (CutReview.residual C)) = 2^n := by
  have valid : ∀ x ∈ (allWords n).map (assign n), Delta.Indep C.left x := by
    intro _ _ i j e
    exact (clean i j e).elim
  have rank := ranked_width C C.left (fun _ _ e => e) target (fun _ => 0) 0
    (fun _ => Nat.le_refl _) own (fun i j ne e => (privateEdge i j ne e).elim) _ valid
  rw [rank]
  have eq := distinctCount_eq_of_fiber_iff (allWords n) (assign n) (fun x => x) (by
    intro x hx y hy
    have lx := mem_allWords_iff.mp hx
    have ly := mem_allWords_iff.mp hy
    constructor
    · intro e; rw [e]
    · intro e
      apply List.ext_getElem (lx.trans ly.symm)
      intro i ix iy
      have h := congrFun e ⟨i,by omega⟩
      simpa [assign,List.getElem?_eq_getElem ix,List.getElem?_eq_getElem iy] using h)
  simpa [Delta.all_words_count] using eq

variable {P T U : Type}

/-- Restrict the prefix to a chosen family. The suffix is unchanged. -/
def select (C : Cut P T) (f : U → P) : Cut U T where
  left := {
    edge := fun i j => C.left.edge (f i) (f j)
    symm := fun e => C.left.symm e
    loopless := fun i => C.left.loopless (f i) }
  right := C.right
  cross := fun i j => C.cross (f i) j

open Classical in
noncomputable def extendMask (f : U → P) (x : Delta.Mask U) : Delta.Mask P :=
  fun p => decide (∃ i, x i = true ∧ f i = p)

theorem extension (C : Cut P T) (f : U → P) (x : Delta.Mask U)
    (valid : Delta.Indep (select C f).left x) :
    Delta.Indep C.left (extendMask f x) ∧
    Forbidden C (extendMask f x) = Forbidden (select C f) x := by
  classical
  constructor
  · intro p q e a b
    obtain ⟨i,xi,rfl⟩ := of_decide_eq_true a
    obtain ⟨j,xj,rfl⟩ := of_decide_eq_true b
    exact valid i j e xi xj
  · funext v
    apply propext
    constructor
    · rintro ⟨p,h,e⟩
      obtain ⟨i,xi,rfl⟩ := of_decide_eq_true h
      exact ⟨i,xi,e⟩
    · rintro ⟨i,xi,e⟩
      refine ⟨f i,?_,e⟩
      exact decide_eq_true ⟨i,xi,rfl⟩

noncomputable def liveCount (C : Cut P T) (xs : List (Delta.Mask P)) : Nat :=
  distinctCount ((xs.map (signature C)).filterMap id)

/-- No assignments outside the chosen lanes need be selected. -/
theorem extend_count [DecidableEq T] (C : Cut P T) (xs : List (Delta.Mask P))
    (full : ∀ x, x ∈ xs) (f : U → P) (ys : List (Delta.Mask U))
    (valid : ∀ y ∈ ys, Delta.Indep (select C f).left y) :
    distinctCount (ys.map (CutReview.residual (select C f))) ≤ liveCount C xs := by
  classical
  have eq := distinctCount_eq_of_fiber_iff ys (CutReview.residual (select C f))
    (Forbidden (select C f)) (by
      intro x hx y hy
      exact (equal_live (valid x hx) (valid y hy)).symm)
  rw [eq]
  apply List.Nodup.length_le_of_subset (nodup_distinctList _)
  intro y hy
  apply (mem_distinctList _ _).mpr
  obtain ⟨x,hx,rfl⟩ := List.mem_map.mp ((mem_distinctList _ _).mp hy)
  obtain ⟨ok,agree⟩ := extension C f x (valid x hx)
  apply List.mem_filterMap.mpr
  refine ⟨some (Forbidden (select C f) x), ?_,rfl⟩
  exact List.mem_map.mpr ⟨extendMask f x,full _,by simp [signature,ok,agree]⟩

/-- A compatible family forces live signatures in the actual cut. -/
theorem compatible_live [DecidableEq T] {n : Nat}
    (C : Cut P T) (xs : List (Delta.Mask P)) (full : ∀ x, x ∈ xs)
    (f : Fin n → P) (target : Fin n → T)
    (same : ∀ i j, C.left.edge (f i) (f j) → (lanes n).edge i j)
    (own : ∀ i, C.cross (f i) (target i))
    (other : ∀ i j, i ≠ j → C.cross (f j) (target i) →
      (lanes n).edge i j ∧ ¬ C.cross (f i) (target j)) :
    fib (n+2) ≤ liveCount C xs := by
  rw [← compatibility_bound (select C f) target same own other]
  apply extend_count C xs full
  intro x hx
  obtain ⟨u,hu,rfl⟩ := List.mem_map.mp hx
  intro i j e
  exact sparse_valid hu i j (same i j e)

/-- Every other mixed column supplies these conditions. -/
theorem private_live [DecidableEq T] {n : Nat}
    (C : Cut P T) (xs : List (Delta.Mask P)) (full : ∀ x, x ∈ xs)
    (f : Fin n → P) (target : Fin n → T)
    (clean : ∀ i j, ¬C.left.edge (f i) (f j))
    (own : ∀ i, C.cross (f i) (target i))
    (privateEdge : ∀ i j, i ≠ j → ¬C.cross (f j) (target i)) :
    2^n ≤ liveCount C xs := by
  rw [← private_markers (select C f) target clean own privateEdge]
  apply extend_count C xs full
  intro _ _ i j e
  exact (clean i j e).elim

end CutProfile
