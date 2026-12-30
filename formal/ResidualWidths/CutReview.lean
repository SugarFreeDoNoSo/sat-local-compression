import ResidualWidths.Delta

/-! Abstract cut of a finite graph. Prefix and suffix carriers are disjoint
by construction. Outside the chosen prefix vertices one may fix all bits to 0. -/
open ResidualWidths Delta
namespace CutReview
variable {P T : Type}

structure Cut (P T : Type) where
  left : Graph P
  right : Graph T
  cross : P → T → Prop

def Forbidden (C : Cut P T) (x : Mask P) (v : T) : Prop :=
  ∃ i, x i = true ∧ C.cross i v

def residual (C : Cut P T) (x : Mask P) (y : Mask T) : Prop :=
  Indep C.left x ∧ Indep C.right y ∧ ∀ v, y v = true → ¬ Forbidden C x v

theorem live {C : Cut P T} {x : Mask P} :
    residual C x (fun _ => false) ↔ Indep C.left x := by
  simp [residual,Indep]

theorem singleton [DecidableEq T] {C : Cut P T} {x : Mask P}
    (hx : Indep C.left x) (v : T) :
    residual C x (fun w => decide (w = v)) ↔ ¬ Forbidden C x v := by
  constructor
  · intro r; exact r.2.2 v (by simp)
  · intro allow
    refine ⟨hx,?_,?_⟩
    · intro a b e ha hb
      simp at ha hb
      rw [ha,hb] at e
      exact C.right.loopless v e
    · intro a ha
      simp at ha
      rw [ha]
      exact allow

theorem equal_live [DecidableEq T] {C : Cut P T} {x y : Mask P}
    (hx : Indep C.left x) (hy : Indep C.left y) :
    residual C x = residual C y ↔ Forbidden C x = Forbidden C y := by
  constructor
  · intro h
    funext v
    have test := singleton hx v
    rw [h,singleton hy] at test
    classical
    apply propext
    constructor
    · intro x; apply Classical.byContradiction; intro yes; exact test.mp yes x
    · intro y; apply Classical.byContradiction; intro no; exact test.mpr no y
  · intro h
    funext z
    simp [residual,hx,hy,h]

noncomputable def signature (C : Cut P T) (x : Mask P) : Option (T → Prop) := by
  classical
  exact if Indep C.left x then some (Forbidden C x) else none

theorem signature_iff [DecidableEq T] (C : Cut P T) (x y : Mask P) :
    residual C x = residual C y ↔ signature C x = signature C y := by
  classical
  by_cases hx : Indep C.left x
  · by_cases hy : Indep C.left y
    · simp [signature,hx,hy,equal_live hx hy]
    · have ne : residual C x ≠ residual C y := by
        intro h
        have test := (live (C:=C) (x:=x)).mpr hx
        rw [h] at test
        exact hy (live.mp test)
      simp [signature,hx,hy,ne]
  · by_cases hy : Indep C.left y
    · have ne : residual C x ≠ residual C y := by
        intro h
        have test := (live (C:=C) (x:=y)).mpr hy
        rw [← h] at test
        exact hx (live.mp test)
      simp [signature,hx,hy,ne]
    · have eq : residual C x = residual C y := by funext z; simp [residual,hx,hy]
      simp [signature,hx,hy,eq]

theorem signature_count [DecidableEq T] (C : Cut P T) (xs : List (Mask P)) :
    distinctCount (xs.map (residual C)) = distinctCount (xs.map (signature C)) := by
  apply distinctCount_eq_of_fiber_iff
  intro x _ y _
  exact (signature_iff _ _ _).symm

/-- If an interfering vertex is always higher ranked, a signature
determines any independent pattern of the specified conflict graph H.
The graph H can contain additional incompatibilities. -/
theorem ranked_injection {C : Cut P T} (H : Graph P)
    (target : P → T) (rank : P → Nat) (top : Nat)
    (bounded : ∀ i, rank i ≤ top) (own : ∀ i, C.cross i (target i))
    (external : ∀ i j, i ≠ j → C.cross j (target i) → H.edge i j ∧ rank i < rank j)
    {x y : Mask P} (ix : Indep H x) (iy : Indep H y)
    (same : Forbidden C x = Forbidden C y) : x = y := by
  have recov : ∀ k : Nat, ∀ i, top - rank i = k → x i = y i := by
    intro k
    induction k using Nat.strongRecOn with
    | ind k ih =>
      intro i hik
      have next : ∀ j, i ≠ j → C.cross j (target i) → H.edge i j ∧ x j = y j := by
        intro j ne edge
        rcases external i j ne edge with ⟨h,r⟩
        have bd := bounded j
        exact ⟨h,ih (top - rank j) (by omega) j rfl⟩
      cases hx : x i <;> cases hy : y i
      · rfl
      · have hit : Forbidden C y (target i) := ⟨i,hy,own i⟩
        rw [← same] at hit
        obtain ⟨j,hj,e⟩ := hit
        have ne : i ≠ j := by intro eq; subst j; simp [hx] at hj
        obtain ⟨adj,eq⟩ := next j ne e
        exact (iy i j adj hy (eq.symm.trans hj)).elim
      · have hit : Forbidden C x (target i) := ⟨i,hx,own i⟩
        rw [same] at hit
        obtain ⟨j,hj,e⟩ := hit
        have ne : i ≠ j := by intro eq; subst j; simp [hy] at hj
        obtain ⟨adj,eq⟩ := next j ne e
        exact (ix i j adj hx (eq.trans hj)).elim
      · rfl
  funext i
  exact recov _ _ rfl

theorem ranked_width [DecidableEq T] (C : Cut P T) (H : Graph P)
    (super : ∀ i j, C.left.edge i j → H.edge i j)
    (target : P → T) (rank : P → Nat) (top : Nat)
    (bounded : ∀ i, rank i ≤ top) (own : ∀ i, C.cross i (target i))
    (external : ∀ i j, i ≠ j → C.cross j (target i) → H.edge i j ∧ rank i < rank j)
    (xs : List (Mask P)) (valid : ∀ x ∈ xs, Indep H x) :
    distinctCount (xs.map (residual C)) = distinctCount xs := by
  have left : ∀ x ∈ xs, Indep C.left x := by
    intro x hx a b e
    exact valid x hx a b (super a b e)
  have eq := distinctCount_eq_of_fiber_iff xs (residual C) (fun x => x) (by
    intro x hx y hy
    constructor
    · intro h; exact congrArg (residual C) h
    · intro h
      exact ranked_injection H target rank top bounded own external (valid x hx) (valid y hy)
        ((equal_live (left x hx) (left y hy)).mp h))
  simpa using eq


/-- In the classifier, None adds exactly one state when it occurs. -/
theorem count_options {A : Type} (l : List (Option A)) :
    distinctCount l = distinctCount (l.filterMap id) + (by
      classical
      exact if none ∈ l then 1 else 0 : Nat) := by
  classical
  induction l with
  | nil => simp
  | cons x xs ih =>
    cases x with
    | none =>
      by_cases h : none ∈ xs <;> simp [distinctCount_cons,h,ih]
    | some a =>
      have mem : a ∈ xs.filterMap id ↔ some a ∈ xs := by simp
      by_cases h : some a ∈ xs <;> by_cases k : none ∈ xs <;>
        simp [distinctCount_cons,h,k,ih,mem,Nat.add_comm]

theorem dead_iff (C : Cut P T) (xs : List (Mask P)) (full : ∀ x, x ∈ xs) :
    none ∈ xs.map (signature C) ↔ ∃ a b, C.left.edge a b := by
  classical
  constructor
  · intro dead
    obtain ⟨x,_,h⟩ := List.mem_map.mp dead
    apply Classical.byContradiction
    intro no
    have valid : Indep C.left x := fun a b e _ _ => no ⟨a,b,e⟩
    simp [signature,valid] at h
  · rintro ⟨a,b,e⟩
    have bad : ¬Indep C.left (fun _ => true) := fun h => h a b e rfl rfl
    exact List.mem_map.mpr ⟨_,full (fun _ => true),by simp [signature,bad]⟩

theorem graph_count [DecidableEq T] (C : Cut P T) (xs : List (Mask P)) (full : ∀ x, x ∈ xs) :
    distinctCount (xs.map (residual C)) =
      distinctCount ((xs.map (signature C)).filterMap id) + (by
        classical
        exact if ∃ a b, C.left.edge a b then 1 else 0 : Nat) := by
  classical
  rw [signature_count,count_options]
  simp [dead_iff C xs full]

end CutReview
