import ResidualWidths.FirstLine

/-! An explicit column-major sweep in the ordered-word model of L02.
The option none counts rejection. A live code has no consecutive ones. -/
open ResidualWidths Delta CutReview GridCut FibWidth OrderedCut

namespace GridSweep
variable {a b : Nat} {c : Fin a → Fin b → Bool}

def Before (x y : Cell a b) :=
  x.2.val < y.2.val ∨ (x.2 = y.2 ∧ x.1.val < y.1.val)

def Sweep (c : Fin a → Fin b → Bool) :=
  ∀ u : Sites c true, ∀ v : Sites c false, Before u.val v.val

def Front (u : Sites c true) :=
  ∀ w : Sites c true, u.val.1 = w.val.1 → w.val.2.val ≤ u.val.2.val

def Chosen (x : Mask (Sites c true)) (i : Nat) :=
  ∃ u : Sites c true, u.val.1.val = i ∧ Front (c:=c) u ∧ x u = true

def Kept (x : Mask (Sites c true)) (i : Nat) :=
  Chosen x i ∧ ¬ ∃ j, j+1 = i ∧ Chosen x j

theorem latest (s : Sweep c) {u : Sites c true} {v : Sites c false}
    (e : (grid c).cross u v) : Front u := by
  intro w h
  have a1 := s u v
  have a2 := s w v
  change Touch u.val.1 u.val.2 v.val.1 v.val.2 at e
  unfold Before at a1 a2
  unfold Touch Adj at e
  omega

theorem later (s : Sweep c) {u w : Sites c true} (f : Front u)
    (row : u.val.1.val < w.val.1.val) : w.val.2.val ≤ u.val.2.val := by
  cases h : c u.val.1 w.val.2 with
  | false =>
    have t : w.val.2.val < w.val.2.val ∨
        (w.val.2 = w.val.2 ∧ w.val.1.val < u.val.1.val) :=
      s w ⟨(u.val.1,w.val.2),h⟩
    omega
  | true => exact f ⟨(u.val.1,w.val.2),h⟩ rfl

theorem shift (s : Sweep c) {x : Mask (Sites c true)} (valid : Indep (grid c).left x)
    {u w : Sites c true} (f : Front u) (p : x u = true) (q : x w = true)
    (row : u.val.1.val + 1 = w.val.1.val) : w.val.2.val < u.val.2.val := by
  have le := later s (w:=w) f (by omega)
  have ne : u.val.2 ≠ w.val.2 := by
    intro h
    exact valid u w (Or.inr ⟨h,Or.inl row⟩) p q
  omega

/-- The seam is the only possible adjacent pair. If the lower site
is suppressed, the upper site blocks its only unread neighbor. -/
theorem visible (s : Sweep c) {x : Mask (Sites c true)} (valid : Indep (grid c).left x)
    {v : Sites c false} (blocked : Forbidden (grid c) x v) :
    ∃ u : Sites c true, Front u ∧ (grid c).cross u v ∧ Kept x u.val.1.val := by
  obtain ⟨u,p,e⟩ := blocked
  have f := latest s e
  by_cases h : ∃ j, j+1 = u.val.1.val ∧ Chosen x j
  · obtain ⟨j,eq,w,ej,g,q⟩ := h
    have rel : w.val.1.val+1 = u.val.1.val := by omega
    have step := shift s valid g q p rel
    have z := s w v
    unfold Before at z
    change Touch u.val.1 u.val.2 v.val.1 v.val.2 at e
    unfold Touch Adj at e
    have touch : (grid c).cross w v :=
      Or.inr ⟨by omega,Or.inl (by omega)⟩
    refine ⟨w,g,touch,⟨w,rfl,g,q⟩,?_⟩
    rintro ⟨k,d,r,rk,fr,pr⟩
    have more := shift s valid fr pr q (by omega)
    have far := s r v
    unfold Before at far
    omega
  · exact ⟨u,f,e,⟨u,rfl,f,p⟩,h⟩

theorem transfers (s : Sweep c) {x y : Mask (Sites c true)}
    (hx : Indep (grid c).left x)
    (same : ∀ i < a, Kept x i ↔ Kept y i) (v : Sites c false) :
    Forbidden (grid c) x v → Forbidden (grid c) y v := by
  intro blocked
  obtain ⟨u,f,e,k⟩ := visible s hx blocked
  obtain ⟨w,r,g,q⟩ := ((same _ u.val.1.isLt).mp k).1
  have r' := Fin.ext r
  have le := f w r'.symm
  have ge := g u r'
  have eq : u = w :=
    Subtype.ext (Prod.ext r'.symm (Fin.ext (Nat.le_antisymm ge le)))
  exact ⟨w,q,eq ▸ e⟩

def spell : Nat → (Nat → Bool) → Word
  | 0, _ => []
  | n+1, f => f 0 :: spell n (fun i => f (i+1))

theorem spell_sparse (n : Nat) (f : Nat → Bool)
    (h : ∀ i, f i = true → f (i+1) ≠ true) : spell n f ∈ sparse n := by
  induction n using Nat.strongRecOn generalizing f with
  | ind n ih =>
    match n with
    | 0 => simp [spell,sparse]
    | 1 => cases h0 : f 0 <;> simp [spell,sparse,h0]
    | n+2 =>
      rw [sparse,spell]
      cases h0 : f 0 with
      | false =>
        exact List.mem_append.mpr (Or.inl (List.mem_map.mpr
          ⟨_,ih (n+1) (by omega) (fun i => f (i+1)) (fun i => h (i+1)),rfl⟩))
      | true =>
        have h1 : f 1 = false := Bool.eq_false_iff.mpr (h 0 h0)
        apply List.mem_append.mpr
        right
        apply List.mem_map.mpr
        refine ⟨_,ih n (by omega) (fun i => f (i+2)) (fun i => h (i+2)),?_⟩
        rw [spell]
        simp only [Nat.zero_add,h1]

theorem spell_agree (n : Nat) (f g : Nat → Bool) (same : spell n f = spell n g) :
    ∀ i < n, f i = g i := by
  induction n generalizing f g with
  | zero => intro i lt; omega
  | succ n ih =>
    obtain ⟨a,b⟩ := List.cons.inj same
    intro i lt
    cases i with
    | zero => exact a
    | succ i => exact ih (fun j => f (j+1)) (fun j => g (j+1)) b i (by omega)

open Classical in
noncomputable def signal (x : Mask (Sites c true)) := fun i => decide (Kept x i)

open Classical in
noncomputable def code (x : Mask (Sites c true)) : Option Word :=
  if Indep (grid c).left x then some (spell a (signal x)) else none

theorem code_mem (x : Mask (Sites c true)) : code x ∈ none :: (sparse a).map some := by
  classical
  by_cases h : Indep (grid c).left x
  · unfold code
    rw [ite_eq_left h]
    apply List.mem_cons.mpr
    right
    apply List.mem_map.mpr
    refine ⟨_,spell_sparse a (signal x) ?_,rfl⟩
    intro i ti tj
    have p : Kept x i := of_decide_eq_true ti
    have q : Kept x (i+1) := of_decide_eq_true tj
    exact q.2 ⟨i,rfl,p.1⟩
  · simp [code,h]

theorem code_sound (s : Sweep c) (x y : Mask (Sites c true)) (h : code x = code y) :
    CutReview.residual (grid c) x = CutReview.residual (grid c) y := by
  classical
  by_cases hx : Indep (grid c).left x
  · by_cases hy : Indep (grid c).left y
    · simp [code,hx,hy] at h
      have same : ∀ i < a, Kept x i ↔ Kept y i := by
        intro i lt
        have eq := spell_agree a (signal x) (signal y) h i lt
        simpa [signal] using (Bool.eq_iff_iff.mp eq)
      apply (equal_live hx hy).mpr
      funext v
      exact propext ⟨transfers s hx same v,transfers s hy (fun i lt => (same i lt).symm) v⟩
    · simp [code,hx,hy] at h
  · by_cases hy : Indep (grid c).left y
    · simp [code,hx,hy] at h
    · funext z
      simp [CutReview.residual,hx,hy]

theorem sizes (s : Sweep c) : baseCount c ≤ fib (a+2)+1 := by
  have le := distinctCount_le_of_fiber_imp (prefixes c) (CutReview.residual (grid c)) code
    (fun x _ y _ => code_sound s x y)
  apply Nat.le_trans le
  have size : (none :: (sparse a).map some).length = fib (a+2)+1 := by simp [length_sparse]
  rw [← size]
  apply List.Nodup.length_le_of_subset (nodup_distinctList _)
  intro w hw
  obtain ⟨x,_,rfl⟩ := List.mem_map.mp ((mem_distinctList _ _).mp hw)
  exact code_mem x

def columns (a b : Nat) : List (Cell a b) :=
  (List.finRange b).flatMap (fun j => (List.finRange a).map (fun i => (i,j)))

theorem covered (u : Cell a b) : u ∈ columns a b := by
  obtain ⟨i,j⟩ := u
  exact List.mem_flatMap.mpr ⟨j,List.mem_finRange j,List.mem_map.mpr ⟨i,List.mem_finRange i,rfl⟩⟩

theorem sorted (a b : Nat) : (columns a b).Pairwise Before := by
  unfold columns
  apply List.pairwise_flatMap.mpr
  constructor
  · intro j _
    apply List.pairwise_map.mpr
    apply List.Pairwise.imp _ (List.pairwise_lt_finRange a)
    intro i k lt
    exact Or.inr ⟨rfl,lt⟩
  · apply List.Pairwise.imp _ (List.pairwise_lt_finRange b)
    intro j l lt x hx y hy
    obtain ⟨_,_,rfl⟩ := List.mem_map.mp hx
    obtain ⟨_,_,rfl⟩ := List.mem_map.mp hy
    exact Or.inl lt

theorem once (a b : Nat) : (columns a b).Nodup := by
  apply List.Pairwise.imp _ (sorted a b)
  rintro x y lt rfl
  simp [Before] at lt

theorem sweep_at (a b k : Nat) : Sweep (marks ((columns a b).take k)) := by
  let L := columns a b
  have s : (L.take k ++ L.drop k).Pairwise Before := by
    rw [List.take_append_drop]
    exact sorted _ _
  have adj := (List.pairwise_append.mp s).2.2
  intro u v
  have rend : u.val ∈ L.take k := of_decide_eq_true u.property
  have pend : v.val ∉ L.take k := of_decide_eq_false v.property
  have here : v.val ∈ L.take k ++ L.drop k := by
    rw [List.take_append_drop]
    exact covered _
  exact adj _ rend _ ((List.mem_append.mp here).resolve_left pend)

/-- One and the same ordered diagram meets the upper bound at all cuts. -/
theorem upper (a b : Nat) :
    let order := columns a b
    let f := language (rectangle a b) order
    order.Nodup ∧ (∀ u, u ∈ order) ∧ CorrectAt (canonical f) f order.length ∧
      ∀ k ≤ order.length, reachableWidth (canonical f) k ≤ fib (a+2)+1 := by
  have ok := attained (columns a b) (once a b) covered
  refine ⟨once _ _,covered,ok.1,?_⟩
  intro k le
  exact Nat.le_trans (Nat.le_of_eq (ok.2 k le)) (sizes (sweep_at a b k))

/-- Exact nonsquare peak in the deterministic ordered-word model. The upper
and lower bounds both include rejection when a prefix can already reject. -/
theorem sharp (ha : 2 ≤ a) (ab : a < b) :
    (∀ (order : List (Cell a b)), order.Nodup → (∀ u, u ∈ order) →
      ∀ (S : Type) (D : Diagram S),
      CorrectAt D (language (rectangle a b) order) order.length →
      ∃ k ≤ order.length, fib (a+2)+1 ≤ reachableWidth D k) ∧
    (∃ (order : List (Cell a b)), order.Nodup ∧ (∀ u, u ∈ order) ∧
      ∃ (S : Type) (D : Diagram S),
      CorrectAt D (language (rectangle a b) order) order.length ∧
      ∀ k ≤ order.length, reachableWidth D k ≤ fib (a+2)+1) := by
  have ok := upper a b
  exact ⟨fun order nd full _ D => FirstLine.nonsquare ha ab order nd full D,
    columns a b,ok.1,ok.2.1,Word → Bool,
    canonical (language (rectangle a b) (columns a b)),ok.2.2⟩

end GridSweep
