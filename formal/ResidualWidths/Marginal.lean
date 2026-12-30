import Std

/-! Monotonicity of the extra cost of a vertex in a bipartite graph.
A minimum cover is represented by the complement of a maximum independent set.
The argument does not require a matching identity or independent random sites. -/
namespace Marginal
variable {P Q : Type}

open Classical in
noncomputable def count (S : P → Prop) : List P → Int
  | [] => 0
  | u::us => (if S u then 1 else 0) + count S us

def Meet (X X' : P → Prop) : P → Prop := fun v => X v ∧ X' v
def Join (X X' : P → Prop) : P → Prop := fun v => X v ∨ X' v
def Add (v : P) (X : P → Prop) : P → Prop := fun w => w=v ∨ X w

theorem modular (X X' : P → Prop) (vs : List P) :
    count X vs + count X' vs = count (Meet X X') vs + count (Join X X') vs := by
  induction vs with
  | nil => rfl
  | cons v vs ih =>
    by_cases h : X v <;> by_cases j : X' v <;>
      simp only [count,Meet,Join,h,j] at * <;> simp <;> omega

theorem common_gain (A A' : P → Prop) (v : P)
    (ha : ¬A v) (ha' : ¬A' v) (vs : List P) :
    count (Add v A) vs + count A' vs = count A vs + count (Add v A') vs := by
  induction vs with
  | nil => rfl
  | cons u vs ih =>
    by_cases h : u=v
    · subst u
      simp [count,Add,ha,ha'] at *
      omega
    · by_cases m : A u <;> by_cases n : A' u <;>
        simp [count,Add,h,m,n] <;> omega

structure Bipartite (P Q : Type) where
  left : List P
  right : List Q
  edge : P → Q → Prop

variable (G : Bipartite P Q)

structure Free (A : P → Prop) (B : Q → Prop) (X : P → Prop) (Y : Q → Prop) : Prop where
  left : ∀ v, X v → A v
  right : ∀ u, Y u → B u
  ok : ∀ v u, X v → Y u → ¬G.edge v u

def Best (A : P → Prop) (B : Q → Prop) (m : Int) : Prop :=
  (∃ X Y, Free G A B X Y ∧ count X G.left + count Y G.right = m) ∧
  (∀ X Y, Free G A B X Y → count X G.left + count Y G.right ≤ m)

def CoverSize (A : P → Prop) (B : Q → Prop) (c : Int) :=
  Best G A B (count A G.left + count B G.right - c)

theorem marginal (A A' : P → Prop) (B B' : Q → Prop)
    (al : ∀ u, A u → A' u) (br : ∀ w, B' w → B w)
    (v : P) (out : ¬A' v) (a b c d : Int)
    (before : CoverSize G A B a) (after : CoverSize G (Add v A) B b)
    (larger : CoverSize G A' B' c) (later : CoverSize G (Add v A') B' d) :
    d-c ≤ b-a := by
  obtain ⟨X,Y,p,hp⟩ := after.1
  obtain ⟨Z,W,r,hr⟩ := larger.1
  have first : Free G A B (Meet X Z) (Join Y W) := by
    constructor
    · intro u xu
      rcases p.left u xu.1 with h|h
      · subst u;exact (out (r.left v xu.2)).elim
      · exact h
    · intro w yw
      exact yw.elim (p.right w) (fun h => br w (r.right w h))
    · intro u w xu yw
      exact yw.elim (p.ok u w xu.1) (r.ok u w xu.2)
  have second : Free G (Add v A') B' (Join X Z) (Meet Y W) := by
    constructor
    · intro u xu
      rcases xu with h|h
      · rcases p.left u h with i|i
        · exact Or.inl i
        · exact Or.inr (al u i)
      · exact Or.inr (r.left u h)
    · intro w yw
      exact r.right w yw.2
    · intro u w xu yw
      exact xu.elim (fun h => p.ok u w h yw.1) (fun h => r.ok u w h yw.2)
  have f := before.2 _ _ first
  have s := later.2 _ _ second
  have m := modular X Z G.left
  have n := modular Y W G.right
  have g := common_gain A A' v (fun h => out (al v h)) out G.left
  omega

end Marginal
