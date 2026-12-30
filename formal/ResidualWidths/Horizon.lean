import ResidualWidths.Delta
open ResidualWidths Delta

namespace Horizon
variable {V Q : Type} [DecidableEq V]

/-- An enumeration of each open neighborhood. The assumptions include
no isolated vertices and a common bound on the maximum degree. -/
structure Network (G : Graph V) (q : Nat) where
  nbs : V → List V
  nodup : ∀ v, (nbs v).Nodup
  mem : ∀ v u, u ∈ nbs v ↔ G.edge v u
  length : ∀ v, (nbs v).length ≤ q
  active : ∀ v, G.Active v

theorem append (x : Mask V) (f g : List V) :
    advance x (f++g) = advance (advance x f) g := by
  induction f generalizing x with
  | nil => rfl
  | cons a f ih => simp [advance,ih]

theorem cancel (f : List V) {x y : Mask V}
    (eq : advance x f = advance y f) : x = y := by
  induction f generalizing x y with
  | nil => exact eq
  | cons v vs ih =>
    have a : Delta.flip x v = Delta.flip y v := ih eq
    exact (flip_twice x v).symm.trans ((congrArg (fun t => Delta.flip t v) a).trans (flip_twice y v))

variable {G : Graph V} {q h t : Nat}

theorem local_pair (N : Network G q) {x y : Mask V} (hx : Indep G x) (hy : Indep G y)
    (v : V) (xv : x v = false) (yv : y v = true) :
    ∃ edits : List V, edits ≠ [] ∧ edits.length ≤ q ∧
      Indep G (advance x edits) ∧ ¬ Indep G (advance y edits) := by
  obtain ⟨u,e⟩ := N.active v
  have vn : v ≠ u := by intro eq;subst u;exact G.loopless v e
  have uy : y u = false := by
    cases he : y u
    · rfl
    · exact (hy v u e yv he).elim
  let S := N.nbs u
  let f := S.filter x
  have inside : v ∈ S := (N.mem u v).mpr (G.symm e)
  have outside : u ∉ S := fun bad => G.loopless u ((N.mem u u).mp bad)
  have strict : f.length < S.length :=
    List.length_filter_lt_length_iff_exists.mpr ⟨v,inside,by simp [xv]⟩
  have length : S.length ≤ q := N.length u
  have nd : S.Nodup := N.nodup u
  refine ⟨f++[u],by simp,by rw [List.length_append];simp;omega,?_,?_⟩
  · rw [append]
    change Indep G (Delta.flip (advance x f) u)
    have away : ∀ a ∈ S, Delta.flip (advance x f) u a = false := by
      intro a ha
      have ne : a ≠ u := by intro eq; exact outside (eq ▸ ha)
      simp [Delta.flip,ne,f,flip_filter_apply S nd,ha]
    intro a b edge ha hb
    by_cases au : a=u
    · subst a
      exact Bool.noConfusion ((away b ((N.mem u b).mpr edge)).symm.trans hb)
    by_cases bu : b=u
    · subst b
      exact Bool.noConfusion ((away a ((N.mem u a).mpr (G.symm edge))).symm.trans ha)
    have keep : ∀ z, z ≠ u → Delta.flip (advance x f) u z = true → x z = true := by
      intro z ne
      by_cases mem : z ∈ S
      · simp [away z mem]
      · simp [Delta.flip,ne,f,flip_filter_apply S nd,mem]
    exact hx a b edge (keep a au ha) (keep b bu hb)
  · rw [append]
    change ¬Indep G (Delta.flip (advance y f) u)
    intro yes
    apply yes v u e
    · simp [Delta.flip,vn,f,flip_filter_apply S nd,inside,xv,yv]
    · simp [Delta.flip,f,flip_filter_apply S nd,outside,uy]

def Near (G : Graph V) (t : Nat) (x : Mask V) :=
  ∃ f : List V, f.length ≤ t ∧ Indep G (advance x f)

def Agree (G : Graph V) (h : Nat) (x y : Mask V) :=
  ∀ f : List V, f ≠ [] → f.length ≤ h →
    (Indep G (advance x f) ↔ Indep G (advance y f))

theorem singleton (N : Network G q) (budget : t + max 2 q ≤ h)
    {x y : Mask V} (nx : Near G t x) (agree : Agree G h x y) : x=y := by
  obtain ⟨f,hf,fx⟩ := nx
  apply cancel f
  funext v
  have fy : Indep G (advance y f) := by
    by_cases emp : f = []
    · subst f
      have a := agree [v,v] (by simp) (by simp;omega)
      simp [advance,flip_twice] at fx a ⊢
      exact a.mp fx
    · exact (agree f emp (by omega)).mp fx
  have after : Agree G q (advance x f) (advance y f) := by
    intro g ne small
    rw [← append,← append]
    exact agree (f++g) (by simp [ne]) (by rw [List.length_append];omega)
  cases xv : advance x f v <;> cases yv : advance y f v
  · rfl
  · obtain ⟨edits,ne,bd,left,right⟩ := local_pair N fx fy v xv yv
    exact (right ((after edits ne bd).mp left)).elim
  · obtain ⟨edits,ne,bd,left,right⟩ := local_pair N fy fx v yv xv
    exact (right ((after edits ne bd).mpr left)).elim
  · rfl

theorem far_equivalence {x y : Mask V} (fx : ¬Near G h x) (fy : ¬Near G h y) :
    Agree G h x y := by
  intro f _ len
  exact ⟨fun ok => (fx ⟨f,len,ok⟩).elim,fun ok => (fy ⟨f,len,ok⟩).elim⟩

theorem lower_count (N : Network G q) (budget : t + max 2 q ≤ h)
    (D : Device V Q) (ok : Exact G D h) (xs : List (Mask V))
    (near : ∀ x ∈ xs, Near G t x) :
    distinctCount xs ≤ distinctCount (xs.map D.save) := by
  have le := distinctCount_le_of_fiber_imp xs (fun x => x) D.save (by
    intro x hx y _ eq
    apply singleton N budget (near x hx)
    intro f ne len
    rw [← ok x f ne len,eq,ok y f ne len])
  simpa using le

/- An off-line encoding also defines a transition on the same optional
state. Once far, all continuations within the remaining budget reject. -/
open Classical in
noncomputable def encode (G : Graph V) (h : Nat) (x : Mask V) : Option (Mask V) :=
  if Near G h x then some x else none

open Classical in
theorem far_cons {x : Mask V} (far : ¬ Near G (h+1) x) (v : V) :
    ¬ Near G h (Delta.flip x v) := by
  rintro ⟨f,bd,i⟩
  exact far ⟨v::f,by simp [bd],i⟩

open Classical in
theorem encode_correct (G : Graph V) (h : Nat) :
    Exact G (⟨encode G h,fun s f =>
      match s with
      | some x => Indep G (advance x f)
      | none => False⟩ : Device V (Option (Mask V))) h := by
  intro x f _ len
  by_cases nx : Near G h x
  · simp [encode,nx]
  · have bad : ¬ Indep G (advance x f) := fun yes => nx ⟨f,len,yes⟩
    simp [encode,nx,bad]


noncomputable def next (G : Graph V) (cap : Nat)
    (s : Option (Mask V)) (v : V) : Option (Mask V) :=
  s.bind (fun x => encode G cap (Delta.flip x v))

noncomputable def run (G : Graph V) (cap : Nat)
    (s : Option (Mask V)) (f : List V) : Option (Mask V) :=
  f.foldl (next G cap) s

def Output (G : Graph V) (s : Option (Mask V)) : Prop :=
  match s with
  | none => False
  | some x => Indep G x

def CorrectState (G : Graph V) (cap h : Nat) (s : Option (Mask V)) (x : Mask V) : Prop :=
  (s = some x ∧ Near G cap x) ∨ (s = none ∧ ¬Near G h x)

theorem start (G : Graph V) (cap : Nat) (x : Mask V) :
    CorrectState G cap cap (encode G cap x) x := by
  classical
  by_cases nx : Near G cap x <;> simp [CorrectState,encode,nx]

theorem step {cap : Nat} {x : Mask V} {s : Option (Mask V)}
    (ok : CorrectState G cap (h+1) s x) (budget : h ≤ cap) (v : V) :
    CorrectState G cap h (next G cap s v) (Delta.flip x v) := by
  classical
  rcases ok with ⟨rfl,_⟩|⟨rfl,far⟩
  · by_cases nx : Near G cap (Delta.flip x v)
    · exact Or.inl ⟨by simp [next,encode,nx],nx⟩
    · exact Or.inr ⟨by simp [next,encode,nx],fun ⟨f,len,yes⟩ =>
        nx ⟨f,Nat.le_trans len budget,yes⟩⟩
  · exact Or.inr ⟨rfl,far_cons far v⟩

theorem invariant {cap : Nat} {x : Mask V} {s : Option (Mask V)}
    (ok : CorrectState G cap h s x) (budget : h ≤ cap) (f : List V) (len : f.length ≤ h) :
    CorrectState G cap (h-f.length) (run G cap s f) (advance x f) := by
  induction f generalizing h s x with
  | nil => simpa [run,advance]
  | cons v f ih =>
    cases h with
    | zero => simp at len
    | succ h =>
      have small : h ≤ cap := by omega
      have one := step ok small v
      simpa [run,advance] using ih one small (by simpa using len)

theorem stream_correct (G : Graph V) (cap : Nat) (x : Mask V)
    (f : List V) (len : f.length ≤ cap) :
    Output G (run G cap (encode G cap x) f) ↔ Indep G (advance x f) := by
  obtain ⟨a,_⟩|⟨a,b⟩ := invariant (start G cap x) (Nat.le_refl _) f len
  · rw [a];rfl
  · rw [a]
    exact ⟨False.elim,fun yes => b ⟨[],Nat.zero_le _,yes⟩⟩


/- Distance to an independent set is exactly the minimum cover number of
the subgraph induced by currently selected vertices. -/
def Covered (G : Graph V) (x : Mask V) (S : List V) : Prop :=
  ∀ a b, G.edge a b → x a = true → x b = true → a ∈ S ∨ b ∈ S

theorem untouched (x : Mask V) (f : List V) (a : V) (ha : a ∉ f) :
    advance x f a = x a := by
  induction f generalizing x with
  | nil => rfl
  | cons v f ih =>
    have ne : a ≠ v := fun eq => ha (by simp [eq])
    have out : a ∉ f := fun m => ha (List.mem_cons_of_mem _ m)
    rw [advance,ih _ out]
    simp [Delta.flip,ne]

theorem cover_iff {x : Mask V} :
    Near G t x ↔ ∃ S : List V, S.Nodup ∧ S.length ≤ t ∧ Covered G x S := by
  constructor
  · rintro ⟨f,n,valid⟩
    refine ⟨distinctList f,nodup_distinctList f,Nat.le_trans (distinctCount_le_length f) n,?_⟩
    intro a b e xa xb
    by_cases ha : a ∈ f
    · exact Or.inl ((mem_distinctList a f).mpr ha)
    · by_cases hb : b ∈ f
      · exact Or.inr ((mem_distinctList b f).mpr hb)
      · exact (valid a b e ((untouched x f a ha).trans xa)
          ((untouched x f b hb).trans xb)).elim
  · rintro ⟨S,nd,n,cover⟩
    refine ⟨S.filter x,Nat.le_trans (List.length_filter_le _ _) n,?_⟩
    have keep : ∀ a, advance x (S.filter x) a = true → a ∉ S ∧ x a = true := by
      intro a h
      by_cases mem : a ∈ S
      · simp [flip_filter_apply S nd,mem] at h
      · exact ⟨mem,by simpa [flip_filter_apply S nd,mem] using h⟩
    intro a b e xa xb
    obtain ⟨ha,al⟩ := keep a xa
    obtain ⟨hb,bl⟩ := keep b xb
    exact (cover a b e al bl).elim ha hb


/- Full behavior rows. Mask the empty word and all words beyond the budget.
The clock is independent of the input. It selects the appropriate layer. -/
def row (G : Graph V) (h : Nat) (x : Mask V) (f : List V) : Prop :=
  f ≠ [] ∧ f.length ≤ h ∧ Indep G (advance x f)

theorem row_eq {x y : Mask V} :
    row G h x = row G h y ↔ Agree G h x y := by
  constructor
  · intro eq f ne small
    have e := congrFun eq f
    simpa [row, ne, small] using e
  · intro eq
    funext f
    apply propext
    exact ⟨fun ⟨n,l,p⟩ => ⟨n,l,(eq f n l).mp p⟩, fun ⟨n,l,p⟩ => ⟨n,l,(eq f n l).mpr p⟩⟩

theorem row_transition (x : Mask V) (v : V) (h : Nat) :
    (row G (h+1) x [v] ↔ Indep G (Delta.flip x v)) ∧
    (fun f => f ≠ [] ∧ row G (h+1) x (v::f)) = row G h (Delta.flip x v) := by
  constructor
  · simp [row,advance]
  · funext f
    simp [row,advance]

noncomputable def classes (G : Graph V) (h : Nat) (xs : List (Mask V)) : Nat :=
  distinctCount (xs.map (row G h))

theorem row_lower (D : Device V Q) (ok : Exact G D h) (xs : List (Mask V)) :
    classes G h xs ≤ distinctCount (xs.map D.save) := by
  apply distinctCount_le_of_fiber_imp xs (row G h) D.save
  intro x _ y _ eq
  apply row_eq.mpr
  intro f ne len
  rw [← ok x f ne len,eq,ok y f ne len]

open Classical in
noncomputable def volume (G : Graph V) (h : Nat) (xs : List (Mask V)) : Nat :=
  (xs.filter (fun x => decide (Near G h x))).length

open Classical in
theorem optional_count (G : Graph V) (h : Nat) (xs : List (Mask V)) (nd : xs.Nodup) :
    distinctCount (xs.map (encode G h)) =
    volume G h xs + if none ∈ xs.map (encode G h) then 1 else 0 := by
  induction xs with
  | nil => simp [volume]
  | cons x xs ih =>
    obtain ⟨out,tail⟩ := List.nodup_cons.mp nd
    have rest := ih tail
    by_cases near : Near G h x
    · have fresh : some x ∉ xs.map (encode G h) := by
        intro mem
        obtain ⟨y,hy,eq⟩ := List.mem_map.mp mem
        by_cases ny : Near G h y
        · have e : y = x := by simpa [encode,ny] using eq
          exact out (e ▸ hy)
        · simp [encode,ny] at eq
      have ex : encode G h x = some x := by simp [encode,near]
      have vol : volume G h (x::xs) = volume G h xs + 1 := by simp [volume,near]
      rw [List.map_cons,ex,distinctCount_cons,ite_eq_right fresh,rest,vol]
      simp [Nat.add_right_comm]
    · have ex : encode G h x = none := by simp [encode,near]
      have vol : volume G h (x::xs) = volume G h xs := by simp [volume,near]
      rw [List.map_cons,ex,distinctCount_cons,rest,vol]
      by_cases mem : none ∈ xs.map (encode G h) <;> simp [mem]

theorem volume_upper (G : Graph V) (h : Nat) (xs : List (Mask V)) (nd : xs.Nodup) :
    classes G h xs ≤ volume G h xs + 1 := by
  classical
  have upper := row_lower _ (encode_correct G h) xs
  change classes G h xs ≤ distinctCount (xs.map (encode G h)) at upper
  rw [optional_count G h xs nd] at upper
  split at upper <;> omega

theorem volume_lower (N : Network G q) (budget : t + max 2 q ≤ h)
    (xs : List (Mask V)) (nd : xs.Nodup) :
    volume G t xs + (if volume G t xs < xs.length then 1 else 0) ≤ classes G h xs := by
  classical
  have lower : distinctCount (xs.map (encode G t)) ≤ classes G h xs := by
    apply distinctCount_le_of_fiber_imp xs (encode G t) (row G h)
    intro x _ y _ eq
    by_cases near : Near G t x
    · rw [singleton N budget near (row_eq.mp eq)]
    by_cases ny : Near G t y
    · rw [singleton N budget ny (row_eq.mp eq.symm)]
    simp [encode,near,ny]
  rw [optional_count G t xs nd] at lower
  by_cases small : volume G t xs < xs.length
  · obtain ⟨x,hx,far⟩ := List.length_filter_lt_length_iff_exists.mp small
    have bad : ¬Near G t x := by simpa using far
    have zero : none ∈ xs.map (encode G t) := List.mem_map.mpr ⟨x,hx,by simp [encode,bad]⟩
    simpa [small,zero] using lower
  · simp [small]
    split at lower <;> omega

/-- The caller enumerates the input domain once. A half-volume tie still
forces strictly more than half as many classes at the larger budget. -/
theorem median_window (N : Network G q) (xs : List (Mask V)) (nd : xs.Nodup)
    (half mu : Nat) (pos : 0 < half) (size : xs.length = 2 * half)
    (median : half ≤ volume G mu xs)
    (first : ∀ h < mu, volume G h xs < half) :
    (∀ h < mu, classes G h xs ≤ half) ∧ half < classes G (mu + max 2 q) xs := by
  constructor
  · intro h early
    have hi := volume_upper G h xs nd
    have lt := first h early
    omega
  · have lo := volume_lower N (Nat.le_refl (mu + max 2 q)) xs nd
    split at lo <;> omega


/- A single transition table works without a free clock. At each step,
pick any representative of the current full-budget row, emit the one-flip
answer and store the full-budget row of the updated representative.
The remaining-budget row is preserved by induction, though the input
may have changed to a different representative of a coarser class. -/
open Classical in
noncomputable def representative (G : Graph V) (cap : Nat) (r : List V → Prop) : Mask V :=
  if p : ∃ x, row G cap x = r then Classical.choose p else fun _ => false

theorem representative_row (G : Graph V) (cap : Nat) (x : Mask V) :
    row G cap (representative G cap (row G cap x)) = row G cap x := by
  unfold representative
  split
  · rename_i p
    exact Classical.choose_spec p
  · rename_i bad
    exact (bad ⟨x,rfl⟩).elim

noncomputable def reuse (G : Graph V) (cap : Nat) (r : List V → Prop) (v : V) : List V → Prop :=
  row G cap (Delta.flip (representative G cap r) v)

noncomputable def reply (G : Graph V) (cap : Nat) : (List V → Prop) → List V → Prop
  | _, [] => False
  | r, v :: vs => if vs = [] then r [v] else reply G cap (reuse G cap r v) vs

/-- The output at a step depends on the old row and current index. The step
itself always restores a row in the original image, with a fixed cap. -/
theorem clockless_exact (G : Graph V) (cap : Nat) :
    Exact G (⟨row G cap, reply G cap⟩ : Device V (List V → Prop)) cap := by
  intro x f
  change f ≠ [] → f.length ≤ cap → (reply G cap (row G cap x) f ↔ Indep G (advance x f))
  induction f generalizing x with
  | nil => simp
  | cons v vs ih =>
    intro _ small
    rw [reply]
    split
    · rename_i last
      subst vs
      exact ⟨fun hs => hs.2.2,fun yes => ⟨by simp,small,yes⟩⟩
    · rename_i ne
      have agree := (row_eq.mp (representative_row G cap x)) (v::vs) (by simp) small
      have sub : vs.length ≤ cap := by simp at small; omega
      exact (ih (Delta.flip (representative G cap (row G cap x)) v) ne sub).trans agree

end Horizon
