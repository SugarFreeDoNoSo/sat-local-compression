import ResidualWidths.CutReview

open CutReview Delta ResidualWidths
namespace FibWidth

def fib : Nat → Nat
  | 0 => 0
  | 1 => 1
  | n+2 => fib (n+1) + fib n

def sparse : Nat → List Word
  | 0 => [[]]
  | 1 => [[false],[true]]
  | n+2 => (sparse (n+1)).map (false :: ·) ++ (sparse n).map (true :: false :: ·)

theorem length_sparse (n : Nat) : (sparse n).length = fib (n+2) := by
  induction n using Nat.strongRecOn with
  | ind n ih =>
    match n with
    | 0 => rfl
    | 1 => rfl
    | n+2 =>
      rw [sparse,List.length_append,List.length_map,List.length_map,ih (n+1) (by omega),
        ih n (by omega)]
      rfl

theorem sparse_nodup (n : Nat) : (sparse n).Nodup := by
  induction n using Nat.strongRecOn with
  | ind n ih =>
    match n with
    | 0 => simp [sparse]
    | 1 => simp [sparse]
    | n+2 =>
      rw [sparse,List.nodup_append]
      refine ⟨?_,?_,?_⟩
      · apply List.pairwise_map.mpr
        apply List.Pairwise.imp _ (ih (n+1) (by omega))
        intro a b h e; exact h (List.cons.inj e).2
      · apply List.pairwise_map.mpr
        apply List.Pairwise.imp _ (ih n (by omega))
        intro a b h e; exact h (List.cons.inj (List.cons.inj e).2).2
      · intro a ha b hb eq
        obtain ⟨_,_,rfl⟩ := List.mem_map.mp ha
        obtain ⟨_,_,rfl⟩ := List.mem_map.mp hb
        cases eq

theorem sparse_ok {n : Nat} {w : Word} (hw : w ∈ sparse n) :
    w.length = n ∧ ∀ i, w[i]? = some true → w[i+1]? ≠ some true := by
  induction n using Nat.strongRecOn generalizing w with
  | ind n ih =>
    match n with
    | 0 => simp [sparse] at hw; subst w; simp
    | 1 =>
      simp [sparse] at hw
      rcases hw with rfl | rfl
      · exact ⟨rfl,fun i _ => by simp⟩
      · exact ⟨rfl,fun i _ => by simp⟩
    | n+2 =>
      rw [sparse] at hw
      rcases List.mem_append.mp hw with h | h
      · obtain ⟨t,ht,rfl⟩ := List.mem_map.mp h
        obtain ⟨len,sp⟩ := ih (n+1) (by omega) ht
        refine ⟨by simp [len],?_⟩
        intro i
        cases i with
        | zero => simp
        | succ i => simpa using sp i
      · obtain ⟨t,ht,rfl⟩ := List.mem_map.mp h
        obtain ⟨len,sp⟩ := ih n (by omega) ht
        refine ⟨by simp [len],?_⟩
        intro i
        cases i with
        | zero => simp
        | succ i =>
          cases i with
          | zero => simp
          | succ i => simpa using sp i

def lanes (n : Nat) : Graph (Fin n) where
  edge := fun i j => i.val + 1 = j.val ∨ j.val + 1 = i.val
  symm := fun h => Or.symm h
  loopless := fun i => by omega

def assign (n : Nat) (w : Word) : Mask (Fin n) := fun i => w[i.val]?.getD false

theorem sparse_valid {n : Nat} {w : Word} (hw : w ∈ sparse n) :
    Indep (lanes n) (assign n w) := by
  have each : ∀ i : Fin n, assign n w i = true → w[i.val]? = some true := by
    intro i h
    cases he : w[i.val]? <;> simp [assign,he] at h ⊢
    exact h
  intro a b adj ha hb
  rcases adj with h | h
  · exact (sparse_ok hw).2 a.val (each a ha) (by rw [h]; exact each b hb)
  · exact (sparse_ok hw).2 b.val (each b hb) (by rw [h]; exact each a ha)

theorem sparse_count (n : Nat) :
    distinctCount ((sparse n).map (assign n)) = fib (n+2) := by
  have inj := distinctCount_eq_of_fiber_iff (sparse n) (assign n) (fun x => x) (by
    intro x hx y hy
    have lx := (sparse_ok hx).1
    have ly := (sparse_ok hy).1
    constructor
    · intro eq; rw [eq]
    · intro eq
      apply List.ext_getElem (lx.trans ly.symm)
      intro i ix iy
      have h := congrFun eq ⟨i,by omega⟩
      simpa [assign,List.getElem?_eq_getElem ix,List.getElem?_eq_getElem iy] using h)
  have cnt : ∀ xs : List Word, xs.Nodup → distinctCount xs = xs.length := by
    intro xs hn
    induction xs with
    | nil => rfl
    | cons a t ih =>
      rcases List.nodup_cons.mp hn with ⟨absent,ht⟩
      simp [distinctCount_cons,absent,ih ht]
  simpa [cnt _ (sparse_nodup n),length_sparse] using inj

/-- The relevant geometry of perpendicular mixed lanes: each chosen target
is one step further from a common completed line. A cross-lane interference
can only come from the same height in an adjacent lane. -/
theorem lane_bound {T : Type} [DecidableEq T] {n : Nat} (C : Cut (Fin n) T)
    (target : Fin n → T) (height : Fin n → Nat) (top : Nat)
    (bounded : ∀ i, height i ≤ top)
    (same_side : ∀ i j, C.left.edge i j → (lanes n).edge i j)
    (own : ∀ i, C.cross i (target i))
    (sideways : ∀ i j, i ≠ j → C.cross j (target i) →
      (lanes n).edge i j ∧ height j = height i + 1) :
    distinctCount (((sparse n).map (assign n)).map (CutReview.residual C)) = fib (n+2) := by
  rw [ranked_width C (lanes n) same_side target height top bounded own _ _ _,sparse_count]
  · intro i j ne cross
    obtain ⟨adj,up⟩ := sideways i j ne cross
    exact ⟨adj,by omega⟩
  · intro x hx
    obtain ⟨w,hw,rfl⟩ := List.mem_map.mp hx
    exact sparse_valid hw

end FibWidth
