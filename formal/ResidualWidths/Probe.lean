import Std

/-! D01 forces a bijective initial encoding at exactly m bits on a grid.
This file proves only the decision-tree divisibility step for S01.
The simulation of word reads and the grid matching count are separate. -/
namespace Probe
variable {V : Type} [DecidableEq V]

inductive Tree (V : Type) where
  | leaf (value : Bool)
  | read (v : V) (yes no : Tree V)

def Tree.run (x : List V) : Tree V → Bool
  | .leaf b => b
  | .read v l r => if v ∈ x then l.run x else r.run x

/-- The number of accepting bit strings on the free coordinates U, with
coordinates in x already set. U will have no duplicates and x will be disjoint
from U in applications. At most h raw probes are made, with repeats allowed. -/
def volume (p : Tree V) : List V → List V → Nat
  | [], x => if p.run x then 1 else 0
  | v::U, x => volume p U (v::x) + volume p U x

def Tree.depth : Tree V → Nat
  | .leaf _ => 0
  | .read _ l r => max l.depth r.depth + 1

theorem run_ext (p : Tree V) {x y : List V}
    (eq : ∀ v, v ∈ x ↔ v ∈ y) : p.run x = p.run y := by
  induction p with
  | leaf => rfl
  | read a l r hl hr => simp [Tree.run,eq a,hl,hr]

theorem volume_ext (p : Tree V) (U : List V) {x y : List V}
    (eq : ∀ v, v ∈ x ↔ v ∈ y) : volume p U x = volume p U y := by
  induction U generalizing x y with
  | nil => simp [volume,run_ext p eq]
  | cons u U ih =>
    rw [volume,volume,ih eq,ih (x:=u::x) (y:=u::y) (by intro v; simp [eq v])]

theorem volume_perm (p : Tree V) {U L : List V} (perm : U.Perm L)
    (x : List V) : volume p U x = volume p L x := by
  induction perm generalizing x with
  | nil => rfl
  | cons a _ ih => simp only [volume,ih]
  | swap a b L =>
    have e : volume p L (a::b::x) = volume p L (b::a::x) :=
      volume_ext p L (by intro v; simp [or_left_comm])
    simp only [volume,e]
    omega
  | trans _ _ ih jh => exact (ih x).trans (jh x)

theorem fixed_yes (l r : Tree V) (U x : List V) (v : V) (h : v ∈ x) :
    volume (.read v l r) U x = volume l U x := by
  induction U generalizing x with
  | nil => simp [volume,Tree.run,h]
  | cons a U ih =>
    rw [volume,volume,ih _ (List.mem_cons_of_mem a h),ih _ h]

theorem fixed_no (l r : Tree V) (U x : List V) (v : V) (h : v ∉ x) (out : v ∉ U) :
    volume (.read v l r) U x = volume r U x := by
  induction U generalizing x with
  | nil => simp [volume,Tree.run,h]
  | cons a U ih =>
    simp only [List.mem_cons,not_or] at out
    rw [volume,volume,ih _ (by simp [out.1,h]) out.2,ih _ h out.2]

theorem constant (b : Bool) (U x : List V) :
    volume (.leaf b) U x = if b then 2^U.length else 0 := by
  induction U generalizing x with
  | nil => cases b <;> simp [volume,Tree.run]
  | cons a U ih =>
    cases b <;> simp [volume,ih,Nat.pow_succ] <;> omega

/-- Deterministic bit queries give a divisibility condition on accepted counts. -/
theorem dyadic (p : Tree V) (U : List V) (nd : U.Nodup) (x : List V)
    (h : Nat) (lim : p.depth ≤ h) : 2^(U.length-h) ∣ volume p U x := by
  induction p generalizing U x h with
  | leaf b =>
    rw [constant]
    cases b
    · simp
    · exact Nat.pow_dvd_pow 2 (Nat.sub_le _ _)
  | read v l r hl hr =>
    simp only [Tree.depth] at lim
    by_cases vx : v ∈ x
    · rw [fixed_yes l r U x v vx]
      exact hl U nd x h (by omega)
    by_cases vu : v ∈ U
    · have perm := List.perm_cons_erase vu
      obtain ⟨fresh,nd'⟩ := List.nodup_cons.mp (perm.nodup_iff.mp nd)
      have eq : U.length-h = (U.erase v).length-(h-1) := by
        have e := perm.length_eq
        rw [List.length_cons] at e
        omega
      rw [volume_perm _ perm,volume,fixed_yes l r _ _ v (by simp),
          fixed_no l r _ _ v vx fresh,eq]
      exact Nat.dvd_add (hl _ nd' _ _ (by omega)) (hr _ nd' _ _ (by omega))
    · rw [fixed_no l r U x v vx vu]
      exact hr U nd x h (by omega)

theorem volume_bound (p : Tree V) (U : List V) (nd : U.Nodup) (x : List V)
    (h : Nat) (lim : p.depth ≤ h) (pos : 0 < volume p U x) :
    2^(U.length-h) ≤ volume p U x :=
  Nat.le_of_dvd pos (dyadic p U nd x h lim)

theorem odd_full (p : Tree V) (U : List V) (nd : U.Nodup) (x : List V)
    (odd : ¬ 2 ∣ volume p U x) : U.length ≤ p.depth := by
  apply Classical.byContradiction
  intro less
  apply odd
  have div : 2^1 ∣ 2^(U.length-p.depth) := Nat.pow_dvd_pow 2 (by omega)
  exact Nat.dvd_trans (by simpa using div) (dyadic p U nd x _ (Nat.le_refl _))

end Probe
