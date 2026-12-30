import ResidualWidths.FibWidth
open FibWidth CutReview Delta ResidualWidths

namespace Square

/-! An orientation of the path with no reciprocal pair gives a rank,
including when the directions change. -/
noncomputable def walk (n : Nat) (up : Nat → Prop) : Nat → Nat :=
  by
    classical
    exact Nat.rec n (fun i prev => if up i then prev+1 else prev-1)

open Classical in
theorem walk_succ (n : Nat) (up : Nat → Prop) (i : Nat) :
    walk n up (i+1) = if up i then walk n up i+1 else walk n up i-1 := rfl

theorem walk_bounds (n : Nat) (up : Nat → Prop) (i : Nat) :
    n ≤ walk n up i + i ∧ walk n up i ≤ n + i := by
  classical
  induction i with
  | zero => exact ⟨Nat.le_refl n,Nat.le_refl n⟩
  | succ i ih =>
    change n ≤ (if up i then walk n up i+1 else walk n up i-1) + (i+1) ∧
      (if up i then walk n up i+1 else walk n up i-1) ≤ n + (i+1)
    split <;> omega

theorem orientation {n : Nat} (arrow : Fin n → Fin n → Prop)
    (near : ∀ i j, arrow i j → (lanes n).edge i j)
    (directed : ∀ i j, arrow i j → ¬arrow j i) :
    ∃ rank : Fin n → Nat, (∀ i, rank i ≤ n+n) ∧
      ∀ i j, arrow i j → rank i < rank j := by
  classical
  let up := fun p : Nat => ∃ i j : Fin n, i.val=p ∧ j.val=p+1 ∧ arrow i j
  refine ⟨fun i => walk n up i.val,?_,?_⟩
  · intro i
    change walk n up i.val ≤ n+n
    have := walk_bounds n up i.val
    omega
  · intro i j e
    change walk n up i.val < walk n up j.val
    rcases near i j e with h|h
    · have yes : up i.val := ⟨i,j,rfl,h.symm,e⟩
      rw [← h]
      rw [walk_succ,ite_eq_left yes]; omega
    · have no : ¬ up j.val := by
        rintro ⟨a,b,ha,hb,r⟩
        have va : a=j := Fin.ext ha
        have vb : b=i := Fin.ext (hb.trans h)
        rw [va,vb] at r
        exact directed i j e r
      rw [← h]
      rw [walk_succ,ite_eq_right no]
      have := walk_bounds n up j.val
      omega

theorem compatibility_bound {T : Type} [DecidableEq T] {n : Nat}
    (C : Cut (Fin n) T) (target : Fin n → T)
    (same : ∀ i j, C.left.edge i j → (lanes n).edge i j)
    (own : ∀ i, C.cross i (target i))
    (outside : ∀ i j, i ≠ j → C.cross j (target i) →
      (lanes n).edge i j ∧ ¬ C.cross i (target j)) :
    distinctCount (((sparse n).map (assign n)).map (CutReview.residual C)) = fib (n+2) := by
  obtain ⟨rank,bd,asc⟩ := orientation (fun i j : Fin n => i ≠ j ∧ C.cross j (target i))
    (fun i j h => (outside i j h.1 h.2).1)
    (fun i j h rev => (outside i j h.1 h.2).2 rev.2)
  rw [ranked_width C (lanes n) same target rank (n+n) bd own _ _ _,sparse_count]
  · intro i j ne e
    exact ⟨(outside i j ne e).1,asc i j ⟨ne,e⟩⟩
  · intro x hx
    obtain ⟨w,hw,rfl⟩ := List.mem_map.mp hx
    exact sparse_valid hw

/-! Arithmetic of the obstruction. D is indexed by the diagonal length,
A by d-1 where d is the surplus outside a k x k core. -/
def D : Nat → Nat
  | 0 => 1
  | 1 => 1
  | 2 => 2
  | 3 => 4
  | n+4 => D (n+3) + D (n+2) + D n

def A (p : Nat) := fib (p+3) * fib (p+3) - 3

theorem diag_step (n : Nat) : D (n+1) + D n ≤ D (n+2) := by
  match n with
  | 0 => decide
  | 1 => decide
  | n+2 => rw [show D (n+2+2) = D (n+3)+D (n+2)+D n by rfl]; exact Nat.le_add_right _ _

theorem fib_base (p : Nat) : 2 ≤ fib (p+3) ∧ 3 ≤ fib (p+4) := by
  induction p with
  | zero => decide
  | succ p ih =>
    have h : fib (p+1+4) = fib (p+4)+fib (p+3) := by rw [fib]
    exact ⟨Nat.le_trans (by decide) ih.2,by omega⟩

theorem arm_step (p : Nat) : A (p+1) + A p + 8 ≤ A (p+2) := by
  have b := fib_base p
  have u := Nat.mul_le_mul b.1 b.2
  have v := Nat.mul_le_mul b.2 b.1
  have h : fib (p+2+3) = fib (p+4)+fib (p+3) := by rw [fib]
  unfold A
  rw [show p+1+3=p+4 by omega,h,Nat.add_mul,Nat.mul_add,Nat.mul_add]
  omega

theorem small_cores (p : Nat) :
    fib (p+5) ≤ 4 + A p ∧ fib (p+6) ≤ 8 + A p := by
  induction p using Nat.strongRecOn with
  | ind p ih =>
    match p with
    | 0 => decide
    | 1 => decide
    | p+2 =>
      have h := ih p (by omega)
      have j := ih (p+1) (by omega)
      have s := arm_step p
      have f : fib (p+2+5)=fib (p+1+5)+fib (p+5) := by rw [fib]
      have g : fib (p+2+6)=fib (p+1+6)+fib (p+6) := by rw [fib]
      omega

theorem core_bound (l p : Nat) :
    fib (l+p+5) ≤ D (l+2) + 2 * D (l+1) + A p * D l := by
  induction l using Nat.strongRecOn with
  | ind l ih =>
    match l with
    | 0 =>
      rw [Nat.zero_add]
      simpa [D] using (small_cores p).1
    | 1 =>
      rw [show 1+p+5=p+6 by omega]
      simpa [D] using (small_cores p).2
    | l+2 =>
      have h := ih l (by omega)
      have j := ih (l+1) (by omega)
      have d := Nat.mul_le_mul_left (A p) (diag_step l)
      rw [Nat.mul_add] at d
      have e := diag_step (l+1)
      have g := diag_step (l+2)
      rw [show l+2+p+5=(l+p+5)+2 by omega,fib,
          show l+p+5+1=l+1+p+5 by omega]
      rw [show l+1+1=l+2 by omega,show l+1+2=l+2+1 by omega] at j e
      omega
end Square
