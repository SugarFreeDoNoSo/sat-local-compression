import ResidualWidths.GridCut

/-! Correspondence under review for L04 and G02. A list gives the chronological
order of a total, read-once diagram. A cut can be at either endpoint.
No complexity bound on building the canonical diagram is intended. -/
open ResidualWidths Delta CutReview GridCut CutProfile FibWidth

namespace OrderedCut

variable {V : Type} [DecidableEq V] {Q : Type} {a b : Nat}

abbrev part (A : List V) (side : Bool) := {v : V // decide (v ∈ A) = side}

def induced (G : Graph V) (A : List V) (side : Bool) : Graph (part A side) where
  edge := fun x y => G.edge x.val y.val
  symm := G.symm
  loopless := fun x => G.loopless x.val

def split (G : Graph V) (A : List V) : Cut (part A true) (part A false) where
  left := induced G A true
  right := induced G A false
  cross := fun x y => G.edge x.val y.val

open Classical in
/-- The same word function is used at every cut of the order. -/
noncomputable def language (G : Graph V) (order : List V) : Word → Bool :=
  atLength order.length (fun w => decide (Indep G (put order w)))

/-- The graph clauses are fixed. The input only chooses the positive units. -/
def Formula (G : Graph V) (x : Mask V) : Prop :=
  ∃ z : Mask V, (∀ u v, G.edge u v → z u = false ∨ z v = false) ∧
    (∀ v, x v = true → z v = true)

omit [DecidableEq V] in
theorem clause_iff (G : Graph V) (x : Mask V) : Formula G x ↔ Indep G x := by
  constructor
  · rintro ⟨z,negative,positive⟩ u v e hu hv
    have bad := negative u v e
    simp [positive u hu,positive v hv] at bad
  · intro ok
    refine ⟨x,?_,fun _ h => h⟩
    intro u v e
    cases hu : x u <;> cases hv : x v <;> simp
    exact ok u v e hu hv

theorem selector_semantics (G : Graph V) (order : List V) (w : Word) :
    language G order w = true ↔ w.length = order.length ∧ Formula G (put order w) := by
  classical
  by_cases e : w.length = order.length
  · rw [clause_iff,language,atLength_agrees _ _ _ e,decide_eq_true_iff]
    exact (and_iff_right e).symm
  · simp [language,atLength,e]

theorem read_assignment (G : Graph V) (order : List V) (nd : order.Nodup)
    (full : ∀ v, v ∈ order) (x : Mask V) :
    language G order (order.map x) = true ↔ Formula G x := by
  have recovers : put order (order.map x) = x := funext (fun v => put_correct order nd x v (full v))
  rw [selector_semantics,recovers]
  simp

def left (A : List V) (x : Word) : Mask (part A true) := fun i => put A x i.val
def right (A B : List V) (y : Word) : Mask (part A false) := fun i => put B y i.val

theorem left_full (A : List V) (nd : A.Nodup) (u : Mask (part A true)) :
    ∃ x ∈ allWords A.length, left A x = u := by
  let f : Mask V := fun v => if h : decide (v ∈ A) = true then u ⟨v,h⟩ else false
  refine ⟨A.map f,mem_allWords_iff.mpr (by simp),?_⟩
  funext i
  unfold left
  rw [put_correct A nd f _ (of_decide_eq_true i.property)]
  simp only [f,dite_eq_left i.property]

theorem right_full (A B : List V) (nd : B.Nodup)
    (full : ∀ v, v ∈ A ++ B) (u : Mask (part A false)) :
    ∃ y, y.length = B.length ∧ right A B y = u := by
  let f : Mask V := fun v => if h : decide (v ∈ A) = false then u ⟨v,h⟩ else false
  refine ⟨B.map f,by simp,?_⟩
  funext i
  have mem : i.val ∈ B := (List.mem_append.mp (full i.val)).resolve_left
    (of_decide_eq_false i.property)
  unfold right
  rw [put_correct B nd f _ mem]
  simp only [f,dite_eq_left i.property]

theorem join_left {A B : List V} {x y : Word} (len : x.length = A.length)
    (v : V) (mem : v ∈ A) : put (A ++ B) (x ++ y) v = put A x v := by
  induction A generalizing x with
  | nil => simp at mem
  | cons a A ih =>
    cases x with
    | nil => simp at len
    | cons b x =>
      by_cases h : v = a
      · simp [put,h]
      · have m : v ∈ A := (List.mem_cons.mp mem).resolve_left h
        simp [put,h,ih (by simpa using len : x.length = A.length) m]

theorem join_right {A B : List V} {x y : Word} (len : x.length = A.length)
    (v : V) (miss : v ∉ A) : put (A ++ B) (x ++ y) v = put B y v := by
  induction A generalizing x with
  | nil => simp at len; simp [len]
  | cons a A ih =>
    cases x with
    | nil => simp at len
    | cons b x =>
      have h : v ≠ a ∧ v ∉ A := by simpa using miss
      simp [put,h.1,ih (by simpa using len : x.length = A.length) h.2]

theorem interpretation (G : Graph V) {A B : List V} {x y : Word}
    (hx : x.length = A.length) (hy : y.length = B.length) :
    language G (A ++ B) (x ++ y) = true ↔
      CutReview.residual (split G A) (left A x) (right A B y) := by
  classical
  unfold language
  rw [atLength_agrees _ _ _ (by simp [hx,hy]),decide_eq_true_iff]
  let z := put (A ++ B) (x ++ y)
  have hl : ∀ i : part A true, z i.val = left A x i :=
    fun i => join_left hx _ (of_decide_eq_true i.property)
  have hr : ∀ i : part A false, z i.val = right A B y i :=
    fun i => join_right hx _ (of_decide_eq_false i.property)
  constructor
  · intro h
    refine ⟨?_,?_,?_⟩
    · intro i j e pi pj
      exact h i.val j.val e ((hl i).trans pi) ((hl j).trans pj)
    · intro i j e pi pj
      exact h i.val j.val e ((hr i).trans pi) ((hr j).trans pj)
    · rintro j pj ⟨i,pi,e⟩
      exact h i.val j.val e ((hl i).trans pi) ((hr j).trans pj)
  · rintro ⟨l,r,c⟩ i j e pi pj
    cases hi : decide (i ∈ A) <;> cases hj : decide (j ∈ A)
    · exact r ⟨i,hi⟩ ⟨j,hj⟩ e ((hr ⟨i,hi⟩).symm.trans pi) ((hr ⟨j,hj⟩).symm.trans pj)
    · exact c ⟨i,hi⟩ ((hr ⟨i,hi⟩).symm.trans pi) ⟨⟨j,hj⟩,(hl ⟨j,hj⟩).symm.trans pj,G.symm e⟩
    · exact c ⟨j,hj⟩ ((hr ⟨j,hj⟩).symm.trans pj) ⟨⟨i,hi⟩,(hl ⟨i,hi⟩).symm.trans pi,e⟩
    · exact l ⟨i,hi⟩ ⟨j,hj⟩ e ((hl ⟨i,hi⟩).symm.trans pi) ((hl ⟨j,hj⟩).symm.trans pj)

theorem supported (G : Graph V) (order : List V) :
    SupportedAt (language G order) order.length :=
  atLength_supported _ _

theorem residual_iff (G : Graph V) {A B : List V}
    (nd : B.Nodup) (full : ∀ v, v ∈ A ++ B)
    {x x' : Word} (hx : x.length = A.length) (hx' : x'.length = A.length) :
    ResidualWidths.residual (language G (A ++ B)) x =
      ResidualWidths.residual (language G (A ++ B)) x' ↔
    CutReview.residual (split G A) (left A x) =
      CutReview.residual (split G A) (left A x') := by
  rw [residual_eq_iff_on_valid_suffix _ _ _ (supported G (A ++ B)) hx hx']
  constructor
  · intro h
    funext u
    obtain ⟨w,hw,rfl⟩ := right_full A B nd full u
    apply propext
    rw [← interpretation G hx hw,← interpretation G hx' hw,h w (by simp [hw])]
  · intro h w valid
    have hw : w.length = B.length := by simpa using valid
    rw [Bool.eq_iff_iff,interpretation G hx hw,interpretation G hx' hw,h]

theorem count_congr {U : Type} {xs ys : List U} (same : ∀ u, u ∈ xs ↔ u ∈ ys) :
    distinctCount xs = distinctCount ys := by
  apply Nat.le_antisymm
  · apply List.Nodup.length_le_of_subset (nodup_distinctList _)
    intro u hu
    exact (mem_distinctList _ _).mpr ((same u).mp ((mem_distinctList _ _).mp hu))
  · apply List.Nodup.length_le_of_subset (nodup_distinctList _)
    intro u hu
    exact (mem_distinctList _ _).mpr ((same u).mpr ((mem_distinctList _ _).mp hu))

/-- An arbitrary exhaustive list of masks on the read sites is sufficient. -/
theorem word_count (G : Graph V) {A B : List V} (nd : (A ++ B).Nodup)
    (full : ∀ v, v ∈ A ++ B) (xs : List (Mask (part A true))) (every : ∀ x, x ∈ xs) :
    residualCount (language G (A ++ B)) A.length =
      distinctCount (xs.map (CutReview.residual (split G A))) := by
  obtain ⟨na,nb,_⟩ := List.nodup_append.mp nd
  unfold residualCount
  let f := CutReview.residual (split G A)
  calc
    _ = distinctCount ((allWords A.length).map (fun x => f (left A x))) := by
      apply distinctCount_eq_of_fiber_iff
      intro p hp q hq
      exact (residual_iff G nb full (mem_allWords_iff.mp hp) (mem_allWords_iff.mp hq)).symm
    _ = _ := by
      apply count_congr
      intro v
      constructor
      · intro h
        obtain ⟨x,_,rfl⟩ := List.mem_map.mp h
        exact List.mem_map.mpr ⟨_,every (left A x),rfl⟩
      · intro h
        obtain ⟨u,_,rfl⟩ := List.mem_map.mp h
        obtain ⟨x,hx,rfl⟩ := left_full A na u
        exact List.mem_map.mpr ⟨x,hx,rfl⟩

open Classical in
/-- L04 including a dead state exactly at those cuts that can already reject. -/
theorem exact_ordered (G : Graph V) {A B : List V} (nd : (A ++ B).Nodup)
    (full : ∀ v, v ∈ A ++ B) (xs : List (Mask (part A true))) (every : ∀ x, x ∈ xs) :
    residualCount (language G (A ++ B)) A.length = liveCount (split G A) xs +
      (if ∃ u v, (split G A).left.edge u v then 1 else 0) := by
  rw [word_count G nd full xs every,graph_count _ _ every]
  rfl

abbrev Cell (a b : Nat) := Fin a × Fin b

def rectangle (a b : Nat) : Graph (Cell a b) where
  edge := fun i j => Touch i.1 i.2 j.1 j.2
  symm := by
    rintro i j (⟨e,h⟩ | ⟨e,h⟩)
    · exact Or.inl ⟨e.symm,Or.symm h⟩
    · exact Or.inr ⟨e.symm,Or.symm h⟩
  loopless := fun v => by simp [Touch,Adj]

def marks (A : List (Cell a b)) := fun i j => decide ((i,j) ∈ A)

noncomputable def baseCount (paint : Fin a → Fin b → Bool) :=
  distinctCount ((prefixes paint).map (CutReview.residual (grid paint)))

theorem rectangle_count {A B : List (Cell a b)} (nd : (A ++ B).Nodup)
    (full : ∀ v, v ∈ A ++ B) :
    residualCount (language (rectangle a b) (A ++ B)) A.length = baseCount (marks A) :=
  word_count (rectangle a b) nd full (prefixes (marks A)) (prefixes_full (marks A))

theorem count_at (order : List (Cell a b)) (nd : order.Nodup) (full : ∀ v, v ∈ order)
    (i : Nat) (le : i ≤ order.length) :
    residualCount (language (rectangle a b) order) i = baseCount (marks (order.take i)) := by
  have he := List.take_append_drop i order
  have h := rectangle_count (A := order.take i) (B := order.drop i)
    (by rwa [he]) (by rwa [he] : ∀ v, v ∈ order.take i ++ order.drop i)
  rwa [he,List.length_take,Nat.min_eq_left le] at h

theorem dominates (order : List (Cell a b)) (nd : order.Nodup) (full : ∀ v, v ∈ order)
    (D : Diagram Q) (correct : CorrectAt D (language (rectangle a b) order) order.length)
    (i : Nat) (le : i ≤ order.length) :
    baseCount (marks (order.take i)) ≤ reachableWidth D i := by
  rw [← count_at order nd full i le]
  exact residualCount_le_reachableWidth D _ _ (supported _ _) correct i le

open Classical in
/-- G02 for the actual reachable widths of a single total read-once diagram. -/
theorem ordered_profile (ha : 2 ≤ a) (ab : a ≤ b)
    (order : List (Cell a b)) (nd : order.Nodup) (full : ∀ v, v ∈ order)
    (D : Diagram Q) (correct : CorrectAt D (language (rectangle a b) order) order.length)
    (i : Nat) (le : i ≤ order.length) :
    let paint := marks (order.take i)
    profileBound paint + (if ∃ u v, (grid paint).left.edge u v then 1 else 0) ≤
      reachableWidth D i :=
  Nat.le_trans (with_reject _ ha ab) (dominates order nd full D correct i le)

theorem attained (order : List (Cell a b)) (nd : order.Nodup) (full : ∀ v, v ∈ order) :
    let f := language (rectangle a b) order
    CorrectAt (canonical f) f order.length ∧
      ∀ i, i ≤ order.length → reachableWidth (canonical f) i = baseCount (marks (order.take i)) := by
  exact ⟨canonical_correct _ _, fun i le => (canonical_width _ _).trans (count_at order nd full i le)⟩

end OrderedCut
