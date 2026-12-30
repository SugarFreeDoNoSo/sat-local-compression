import ResidualWidths.CutProfile

/-! A concrete open-grid cut. Rows and columns have their usual linear order.
The color marks membership in the prefix, independently of selector values.
Only finite lists, decidable equality and the bundled Lean library are used. -/
open CutReview CutProfile FibWidth ResidualWidths Delta
namespace GridCut

variable {a b n : Nat} {P T : Type}

def Adj (x y : Nat) := x+1=y ∨ y+1=x

def Touch (i : Fin a) (j : Fin b) (k : Fin a) (l : Fin b) :=
  (i=k ∧ Adj j.val l.val) ∨ (j=l ∧ Adj i.val k.val)

theorem touch_swap (i : Fin a) (j : Fin b) (k : Fin a) (l : Fin b) :
    Touch i j k l ↔ Touch j i l k := by
  unfold Touch
  exact or_comm

/-- Realize read sites and unread sites of the grid in a cut.
The physical vertex identities on opposite sides need not use the same type. -/
structure View (C : Cut P T) (color : Fin a → Fin b → Bool) where
  rd : ∀ i j, color i j = true → P
  un : ∀ i j, color i j = false → T
  same : ∀ i j k l u v, C.left.edge (rd i j u) (rd k l v) → Touch i j k l
  cross : ∀ i j k l u v, C.cross (rd i j u) (un k l v) ↔ Touch i j k l

def swap (color : Fin a → Fin b → Bool) := fun j i => color i j

def transpose {C : Cut P T} {color : Fin a → Fin b → Bool} (g : View C color) :
    View C (swap color) where
  rd := fun j i h => g.rd i j h
  un := fun j i h => g.un i j h
  same := fun j i l k u v e => (touch_swap i j k l).mp (g.same i j k l u v e)
  cross := fun j i l k u v => (g.cross i j k l u v).trans (touch_swap i j k l)

/-- The graph on the sites of one fixed color. -/
abbrev Sites (color : Fin a → Fin b → Bool) (mark : Bool) :=
  {p : Fin a × Fin b // color p.1 p.2 = mark}

def inside (color : Fin a → Fin b → Bool) (mark : Bool) : Graph (Sites color mark) where
  edge := fun x y => Touch x.val.1 x.val.2 y.val.1 y.val.2
  symm := by
    intro x y e
    rcases e with ⟨eq,h⟩ | ⟨eq,h⟩
    · exact Or.inl ⟨eq.symm,Or.symm h⟩
    · exact Or.inr ⟨eq.symm,Or.symm h⟩
  loopless := by
    intro x
    simp [Touch,Adj]

def grid (color : Fin a → Fin b → Bool) : Cut (Sites color true) (Sites color false) where
  left := inside color true
  right := inside color false
  cross := fun x y => Touch x.val.1 x.val.2 y.val.1 y.val.2

def actual (color : Fin a → Fin b → Bool) : View (grid color) color where
  rd := fun i j h => ⟨(i,j),h⟩
  un := fun i j h => ⟨(i,j),h⟩
  same := fun _ _ _ _ _ _ e => e
  cross := fun _ _ _ _ _ _ => Iff.rfl

def Mixed (f : Fin b → Bool) := ∃ j l, f j ≠ f l

open Classical in
noncomputable def rows (color : Fin a → Fin b → Bool) :=
  (List.finRange a).filter (fun i => decide (Mixed (color i)))

theorem mem_rows (color : Fin a → Fin b → Bool) (i : Fin a) :
    i ∈ rows color ↔ Mixed (color i) := by
  classical
  simp [rows,List.mem_finRange]

theorem ordered (color : Fin a → Fin b → Bool) {i j : Fin (rows color).length}
    (ij : i.val < j.val) : ((rows color).get i).val < ((rows color).get j).val := by
  have pw : (rows color).Pairwise (· < ·) := (List.pairwise_lt_finRange a).filter _
  exact List.pairwise_iff_getElem.mp pw _ _ i.isLt j.isLt ij

theorem different (color : Fin a → Fin b → Bool) {i j : Fin (rows color).length}
    (ne : i ≠ j) : (rows color).get i ≠ (rows color).get j := by
  rcases Nat.lt_or_gt_of_ne (show i.val ≠ j.val from fun h => ne (Fin.ext h)) with lt | gt
  · have h := ordered color lt
    omega
  · have h := ordered color gt
    omega

theorem lane_adj (color : Fin a → Fin b → Bool) {i j : Fin (rows color).length}
    (e : Adj ((rows color).get i).val ((rows color).get j).val) :
    (lanes (rows color).length).edge i j := by
  unfold Adj at e
  change i.val+1=j.val ∨ j.val+1=i.val
  by_cases left : i.val+1 < j.val
  · let u : Fin (rows color).length := ⟨i.val+1,by omega⟩
    have h1 := ordered color (i:=i) (j:=u) (by simp [u])
    have h2 := ordered color (i:=u) (j:=j) left
    omega
  by_cases right : j.val+1 < i.val
  · let u : Fin (rows color).length := ⟨j.val+1,by omega⟩
    have h1 := ordered color (i:=j) (j:=u) (by simp [u])
    have h2 := ordered color (i:=u) (j:=i) right
    omega
  by_cases eq : i=j
  · subst j; omega
  omega

structure Step (f : Fin b → Bool) (base : Fin b) where
  x : Fin b
  y : Fin b
  read : f x = true
  pending : f y = false
  dir : Oriented base.val (f base) x.val y.val

theorem step_exists (f : Fin b → Bool) (base : Fin b) (mixed : Mixed f) :
    Nonempty (Step f base) := by
  obtain ⟨j,l,ne⟩ := mixed
  have opp : ∃ u, f base ≠ f u := by
    by_cases e : f base = f j
    · exact ⟨l,e ▸ ne⟩
    · exact ⟨j,e⟩
  obtain ⟨u,h⟩ := opp
  let image : Nat → Bool := fun t => if ht : t < b then f ⟨t,ht⟩ else false
  obtain ⟨x,y,lx,ly,p,q,d⟩ := anchor_crossing image b base.val u.val base.isLt u.isLt
    (by simpa [image] using h)
  refine ⟨⟨⟨x,lx⟩,⟨y,ly⟩,?_,?_,?_⟩⟩
  · simpa [image,lx] using p
  · simpa [image,ly] using q
  · simpa [image] using d

theorem step_adj {f : Fin b → Bool} {base : Fin b} (s : Step f base) :
    Adj s.x.val s.y.val := by
  have d := s.dir
  unfold Oriented at d
  unfold Adj
  split at d <;> omega

variable {C : Cut P T} {color : Fin a → Fin b → Bool}

theorem crossed_rows [DecidableEq T] (g : View C color)
    (xs : List (Mask P)) (full : ∀ x, x ∈ xs)
    (base : Fin b) (common : Bool) (constant : ∀ i, color i base = common) :
    fib ((rows color).length+2) ≤ liveCount C xs := by
  let r := (rows color).get
  have mixed : ∀ i, Mixed (color (r i)) :=
    fun i => (mem_rows _ _).mp (List.get_mem _ i)
  let s := fun i => Classical.choice (step_exists (color (r i)) base (mixed i))
  let f := fun i => g.rd (r i) (s i).x (s i).read
  let target := fun i => g.un (r i) (s i).y (s i).pending
  have dirs : ∀ i, Oriented base.val common (s i).x.val (s i).y.val := by
    intro i
    rw [← constant (r i)]
    exact (s i).dir
  apply compatible_live C xs full f target
  · intro i j e
    rcases g.same _ _ _ _ _ _ e with ⟨eq,h⟩ | ⟨_,h⟩
    · have ij : i=j := by
        apply Classical.byContradiction
        intro ne
        exact different color ne eq
      subst j
      unfold Adj at h
      omega
    · exact lane_adj color h
  · intro i
    exact (g.cross _ _ _ _ _ _).mpr (Or.inl ⟨rfl,step_adj (s i)⟩)
  · intro i j ne e
    rcases (g.cross _ _ _ _ _ _).mp e with ⟨bad,_⟩ | ⟨eq,h⟩
    · exact (different color (Ne.symm ne) bad).elim
    refine ⟨lane_adj color (Or.symm h),?_⟩
    intro rev
    rcases (g.cross _ _ _ _ _ _).mp rev with ⟨bad,_⟩ | ⟨eq',_⟩
    · exact different color ne bad
    have d := dirs j
    change (s j).x = (s i).y at eq
    change (s i).x = (s j).y at eq'
    rw [eq,← eq'] at d
    exact no_reversal (dirs i) d

/-- Private targets in rows 0,2,... . Other rows need not be queried. -/
theorem alternating_rows [DecidableEq T] (g : View C color)
    (xs : List (Mask P)) (full : ∀ x, x ∈ xs) (pos : 0 < b)
    (all : ∀ i, Mixed (color i)) :
    2^((a+1)/2) ≤ liveCount C xs := by
  let r : Fin ((a+1)/2) → Fin a := fun i => ⟨2*i.val,by omega⟩
  let base : Fin b := ⟨0,pos⟩
  let s := fun i => Classical.choice (step_exists (color (r i)) base (all (r i)))
  let f := fun i => g.rd (r i) (s i).x (s i).read
  let target := fun i => g.un (r i) (s i).y (s i).pending
  have eq : ∀ i j, r i = r j → i = j := by
    intro i j e
    have h := congrArg Fin.val e
    simp only [r] at h
    omega
  have separate : ∀ i j, ¬ Adj (r i).val (r j).val := by
    intro i j
    simp only [Adj,r]
    omega
  apply private_live C xs full f target
  · intro i j e
    rcases g.same _ _ _ _ _ _ e with ⟨h,d⟩ | ⟨_,d⟩
    · have e' := eq i j h
      subst j
      unfold Adj at d
      omega
    · exact separate i j d
  · intro i
    exact (g.cross _ _ _ _ _ _).mpr (Or.inl ⟨rfl,step_adj (s i)⟩)
  · intro i j ne e
    rcases (g.cross _ _ _ _ _ _).mp e with ⟨h,_⟩ | ⟨_,d⟩
    · exact ne (eq j i h).symm
    · exact separate j i d

theorem rows_short (color : Fin a → Fin b → Bool) (i : Fin a)
    (pureRow : ¬ Mixed (color i)) : (rows color).length < a := by
  classical
  have less : (rows color).length < (List.finRange a).length := by
    apply List.length_filter_lt_length_iff_exists.mpr
    exact ⟨i,List.mem_finRange i,by simp [pureRow]⟩
  simpa using less

theorem full_rows (color : Fin a → Fin b → Bool) (all : ∀ i, Mixed (color i)) :
    (rows color).length = a := by
  classical
  have eq : (rows color).length = (List.finRange a).length := by
    apply List.length_filter_eq_length_iff.mpr
    intro i _
    simp [all i]
  simpa using eq

theorem fib_monotone {u v : Nat} (le : u ≤ v) : fib u ≤ fib v := by
  induction le with
  | refl => exact Nat.le_refl _
  | @step v _ ih =>
    have step : fib v ≤ fib (v+1) := by
      cases v with
      | zero => decide
      | succ v => rw [fib]; omega
    exact Nat.le_trans ih step

def minority (color : Fin a → Fin b → Bool) (cells : List (Fin a × Fin b)) : Nat :=
  min (cells.filter (fun x => color x.1 x.2)).length
      (cells.filter (fun x => !(color x.1 x.2))).length

def ceilRoot (t : Nat) : Nat := if t=0 then 0 else Nat.sqrt (t-1) + 1

theorem root_bounds (t : Nat) :
    t ≤ ceilRoot t * ceilRoot t ∧ (∀ j < ceilRoot t, j*j < t) := by
  unfold ceilRoot
  split
  · simp_all
  · have a := Nat.lt_succ_sqrt (t-1)
    change t-1 < ((t-1).sqrt+1) * ((t-1).sqrt+1) at a
    have b := Nat.sqrt_le (t-1)
    refine ⟨by omega,?_⟩
    intro j h
    have l : j ≤ (t-1).sqrt := by omega
    have c := Nat.mul_le_mul l l
    omega

theorem pure {f : Fin b → Bool} (h : ¬ Mixed f) (i j : Fin b) : f i = f j := by
  apply Classical.byContradiction
  exact fun ne => h ⟨i,j,ne⟩

/-- The sampled cells may be any nonrepeating sublist of the board. Taking all
sites yields the usual minority size, even at either empty side of the cut. -/
theorem profile [DecidableEq T] (g : View C color)
    (xs : List (Mask P)) (full : ∀ x, x ∈ xs)
    (ha : 2 ≤ a) (ab : a ≤ b)
    (cells : List (Fin a × Fin b)) (nd : cells.Nodup) :
    min (fib (min a (ceilRoot (minority color cells))+2)) (2^((b+1)/2)) ≤ liveCount C xs := by
  classical
  let k := min a (ceilRoot (minority color cells))
  have ka : k ≤ a := Nat.min_le_left _ _
  have small : ∀ j < k, j*j < minority color cells := by
    intro j lt
    exact (root_bounds _).2 j (Nat.lt_of_lt_of_le lt (Nat.min_le_right _ _))
  have useRows : ∀ col, ¬ Mixed ((swap color) col) → k ≤ (rows color).length →
      fib (k+2) ≤ liveCount C xs := by
    intro col h le
    let i : Fin a := ⟨0,by omega⟩
    exact Nat.le_trans (fib_monotone (Nat.add_le_add_right le 2))
      (crossed_rows g xs full col (color i col) (fun j => pure h j i))
  have useCols : ∀ row, ¬ Mixed (color row) → k ≤ (rows (swap color)).length →
      fib (k+2) ≤ liveCount C xs := by
    intro row h le
    let j : Fin b := ⟨0,by omega⟩
    exact Nat.le_trans (fib_monotone (Nat.add_le_add_right le 2))
      (crossed_rows (transpose g) xs full row (color row j) (fun i => pure h i j))
  by_cases allR : ∀ i, Mixed (color i)
  · by_cases allC : ∀ j, Mixed ((swap color) j)
    · exact Nat.le_trans (Nat.min_le_right _ _)
        (alternating_rows (transpose g) xs full (by omega) allC)
    · obtain ⟨col,h⟩ := Classical.not_forall.mp allC
      exact Nat.le_trans (Nat.min_le_left _ _) (useRows col h (by rwa [full_rows color allR]))
  obtain ⟨row,pr⟩ := Classical.not_forall.mp allR
  apply Nat.le_trans (Nat.min_le_left _ _)
  by_cases allC : ∀ j, Mixed ((swap color) j)
  · exact useCols row pr (by rw [full_rows _ allC]; omega)
  obtain ⟨col,pc⟩ := Classical.not_forall.mp allC
  have area : minority color cells ≤ (rows color).length * (rows (swap color)).length :=
    minority_product cells nd color row col (fun j => pure pr j col) (fun i => pure pc i row)
      (rows color) (rows (swap color))
      (fun i j l h => (mem_rows _ _).mpr ⟨j,l,h⟩)
      (fun i j l h => (mem_rows _ _).mpr ⟨j,l,h⟩)
  have bound := (enough_lines ab ka small (fun _ _ => area)).1
    (rows_short color row pr) (rows_short (swap color) col pc)
  by_cases le : k ≤ (rows color).length
  · exact useRows col pc le
  · exact useCols row pr (by omega)

/-- The concrete open grid, without geometric hypotheses on the cut. -/
theorem grid_profile (paint : Fin a → Fin b → Bool)
    (xs : List (Mask (Sites paint true))) (full : ∀ x, x ∈ xs)
    (ha : 2 ≤ a) (ab : a ≤ b)
    (cells : List (Fin a × Fin b)) (nd : cells.Nodup) :
    min (fib (min a (ceilRoot (minority paint cells))+2)) (2^((b+1)/2)) ≤
      liveCount (grid paint) xs :=
  profile (actual paint) xs full ha ab cells nd

def board (a b : Nat) : List (Fin a × Fin b) :=
  (List.finRange a).flatMap (fun i => (List.finRange b).map (fun j => (i,j)))

theorem board_full (x : Fin a × Fin b) : x ∈ board a b := by
  obtain ⟨i,j⟩ := x
  exact List.mem_flatMap.mpr ⟨i,List.mem_finRange i,List.mem_map.mpr ⟨j,List.mem_finRange j,rfl⟩⟩

theorem board_nodup (a b : Nat) : (board a b).Nodup := by
  unfold board
  apply List.pairwise_flatMap.mpr
  constructor
  · intro i _
    apply List.pairwise_map.mpr
    exact List.Pairwise.imp (fun h eq => h (congrArg Prod.snd eq)) (List.nodup_finRange b)
  · apply List.Pairwise.imp _ (List.nodup_finRange a)
    intro i j h x hx y hy e
    obtain ⟨l,_,rfl⟩ := List.mem_map.mp hx
    obtain ⟨k,_,rfl⟩ := List.mem_map.mp hy
    exact h (congrArg Prod.fst e)

/-- Enumerate all full-board words and restrict them to the prefix.
The suffix coordinates are ignored here. Duplicates do not change liveCount. -/
def prefixes (paint : Fin a → Fin b → Bool) : List (Mask (Sites paint true)) :=
  (allWords (board a b).length).map
    (fun w x => put (board a b) w x.val)

theorem prefixes_full (paint : Fin a → Fin b → Bool)
    (p : Mask (Sites paint true)) : p ∈ prefixes paint := by
  let f : Mask (Fin a × Fin b) := fun x => if h : paint x.1 x.2 = true then p ⟨x,h⟩ else false
  apply List.mem_map.mpr
  refine ⟨(board a b).map f,mem_allWords_iff.mpr (by simp),?_⟩
  funext x
  change put (board a b) ((board a b).map f) x.val = p x
  rw [put_correct _ (board_nodup a b) f _ (board_full _)]
  simp [f,x.property]

def profileBound (paint : Fin a → Fin b → Bool) : Nat :=
  min (fib (min a (ceilRoot (minority paint (board a b)))+2)) (2^((b+1)/2))

/-- G02 in the concrete grid signature model. No chosen enumeration required. -/
theorem all_cuts (paint : Fin a → Fin b → Bool) (ha : 2 ≤ a) (ab : a ≤ b) :
    profileBound paint ≤ liveCount (grid paint) (prefixes paint) :=
  grid_profile paint _ (prefixes_full paint) ha ab _ (board_nodup a b)

/-- Add a rejecting predicate exactly when some two read sites are adjacent. -/
theorem with_reject (paint : Fin a → Fin b → Bool) (ha : 2 ≤ a) (ab : a ≤ b) :
    profileBound paint + (by
      classical
      exact if ∃ i j, (grid paint).left.edge i j then 1 else 0 : Nat) ≤
      distinctCount ((prefixes paint).map (residual (grid paint))) := by
  rw [graph_count _ _ (prefixes_full paint)]
  exact Nat.add_le_add_right (all_cuts paint ha ab) _

end GridCut
