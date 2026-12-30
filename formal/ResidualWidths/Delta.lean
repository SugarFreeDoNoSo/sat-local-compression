import ResidualWidths.Disjointness

/-!
D01, proof under review. A deterministic exact device must remember every non-isolated selector.
This file uses only Std and the project's enumerator of Boolean words.
It models the *last* answer after each nonempty list of explicit vertex flips.
In particular the proof never assumes a query without a flip.
-/
open ResidualWidths
namespace Delta

variable {V : Type} [DecidableEq V]

abbrev Mask (V : Type) := V → Bool

structure Graph (V : Type) where
  edge : V → V → Prop
  symm : ∀ {u v}, edge u v → edge v u
  loopless : ∀ v, ¬ edge v v

def Graph.Active (G : Graph V) (v : V) : Prop := ∃ u, G.edge v u

def Indep (G : Graph V) (x : Mask V) : Prop :=
  ∀ a b, G.edge a b → x a = true → x b = true → False

def plus (x p : Mask V) : Mask V := fun v => x v ^^ p v

def Period (G : Graph V) (p : Mask V) : Prop :=
  ∀ x, Indep G x ↔ Indep G (plus x p)

def Same (G : Graph V) (x y : Mask V) : Prop :=
  ∀ v, G.Active v → x v = y v

omit [DecidableEq V] in
theorem same_answer {G : Graph V} {x y : Mask V} (h : Same G x y) :
    Indep G x ↔ Indep G y := by
  constructor
  · intro hx a b e ha hb
    exact hx a b e ((h a ⟨b,e⟩).trans ha) ((h b ⟨a,G.symm e⟩).trans hb)
  · intro hy a b e ha hb
    exact hy a b e ((h a ⟨b,e⟩).symm.trans ha) ((h b ⟨a,G.symm e⟩).symm.trans hb)

theorem period_iff (G : Graph V) (p : Mask V) :
    Period G p ↔ ∀ v, G.Active v → p v = false := by
  constructor
  · intro h v hv
    rcases hv with ⟨u,e⟩
    have hp : Indep G p := by
      have hz : Indep G (fun _ => false) := by simp [Indep]
      have eq : plus (fun _ => false) p = p := by funext v; simp [plus]
      rw [← eq]
      exact (h _).mp hz
    cases he : p v with
    | false => rfl
    | true =>
      have hu : p u = false := by
        cases hpu : p u with
        | false => rfl
        | true => exact (hp v u e he hpu).elim
      let t : Mask V := fun a => decide (a = u)
      have ht : Indep G t := by
        intro a b hab ha hb
        simp [t] at ha hb
        rw [ha,hb] at hab
        exact G.loopless u hab
      have hne : v ≠ u := fun eq => G.loopless u (eq ▸ e)
      exact ((h t).mp ht v u e (by simp [plus,t,hne,he]) (by simp [plus,t,hu])).elim
  · intro h x
    apply same_answer
    intro v hv
    simp [plus,h v hv]

def flip (x : Mask V) (v : V) : Mask V := fun a => if a = v then !(x a) else x a

def advance (x : Mask V) : List V → Mask V
  | [] => x
  | v :: vs => advance (flip x v) vs

theorem flip_twice (x : Mask V) (v : V) : flip (flip x v) v = x := by
  funext a
  by_cases h : a = v <;> simp [flip,h]

theorem advance_translate (x p : Mask V) (vs : List V) :
    advance (plus x p) vs = plus (advance x vs) p := by
  induction vs generalizing x with
  | nil => rfl
  | cons v vs ih =>
    have eq : flip (plus x p) v = plus (flip x v) p := by
      funext a
      by_cases h : a = v
      · subst a
        cases hx : x v <;> cases hp : p v <;> simp [plus,flip,hx,hp]
      · simp [plus,flip,h]
    rw [advance,eq,ih,advance]

theorem flip_filter_apply (vs : List V) (nd : vs.Nodup) (x p : Mask V) (a : V) :
    advance x (vs.filter p) a = if a ∈ vs then x a ^^ p a else x a := by
  induction vs generalizing x with
  | nil => simp [advance]
  | cons v vs ih =>
    rcases List.nodup_cons.mp nd with ⟨out,tail⟩
    by_cases h : a = v
    · subst a
      cases he : p v <;> simp [List.filter,he,advance,ih tail,flip,out]
    · cases he : p v <;> simp [List.filter,he,advance,ih tail,flip,h]

theorem reach (vs : List V) (nd : vs.Nodup) (covers : ∀ v, v ∈ vs)
    (a : V) (x t : Mask V) :
    ∃ edits : List V, edits ≠ [] ∧ edits.length ≤ max 2 vs.length ∧ advance x edits = t := by
  let p := plus x t
  have mov : advance x (vs.filter p) = t := by
    funext v
    rw [flip_filter_apply vs nd,ite_eq_left (covers v)]
    simp [p,plus]
  by_cases empty : vs.filter p = []
  · rw [empty] at mov
    exact ⟨[a,a],by simp,Nat.le_max_left _ _,by simpa [advance,flip_twice] using mov⟩
  · exact ⟨vs.filter p,empty,Nat.le_trans (List.length_filter_le p vs) (Nat.le_max_right _ _),mov⟩

/-- Even an arbitrary deterministic decoder of the whole continuation suffices.
Any Mealy machine induces such a decoder by running from its stored state. -/
structure Device (V Q : Type) where
  save : Mask V → Q
  answer : Q → List V → Prop

def Exact (G : Graph V) (D : Device V Q) (limit : Nat) : Prop :=
  ∀ x edits, edits ≠ [] → edits.length ≤ limit →
    (D.answer (D.save x) edits ↔ Indep G (advance x edits))

theorem equal_save {G : Graph V} {D : Device V Q}
    (vs : List V) (nd : vs.Nodup) (covers : ∀ v, v ∈ vs)
    (ok : Exact G D (max 2 vs.length)) {x y : Mask V}
    (same : D.save x = D.save y) : Same G x y := by
  intro v hv
  let p := plus x y
  have per : Period G p := by
    intro t
    obtain ⟨edits,ne,bound,mov⟩ := reach vs nd covers v x t
    have h := ok x edits ne bound
    have k := ok y edits ne bound
    have py : plus x p = y := by funext a; simp [p,plus]
    rw [same,mov] at h
    have movy : advance y edits = plus t p := by
      calc
        _ = advance (plus x p) edits := by rw [py]
        _ = plus t p := by rw [advance_translate,mov]
    rw [movy] at k
    exact h.symm.trans k
  have hp := (period_iff G p).mp per v hv
  simpa [p,plus] using hp


/-- Turn a list of selector bits into an assignment, defaulting to false. -/
def put : List V → Word → Mask V
  | a::as, b::bs => fun v => if v = a then b else put as bs v
  | _, _ => fun _ => false

theorem encode_put (A : List V) (nd : A.Nodup) (w : Word) (hw : w.length = A.length) :
    A.map (put A w) = w := by
  induction A generalizing w with
  | nil => simp at hw; simp [hw]
  | cons v vs ih =>
    cases w with
    | nil => simp at hw
    | cons b bs =>
      rcases List.nodup_cons.mp nd with ⟨out,tail⟩
      have eq : vs.map (put (v::vs) (b::bs)) = vs.map (put vs bs) := by
        apply List.map_congr_left
        intro a ha
        have hne : a ≠ v := by intro e; exact out (e ▸ ha)
        simp [put,hne]
      rw [List.map_cons,eq,ih tail bs (by simpa using hw)]
      simp [put]

theorem all_words_count (k : Nat) : distinctCount (allWords k) = 2^k := by
  have simple : ∀ (l : List Word), l.Nodup → distinctCount l = l.length := by
    intro l hn
    induction l with
    | nil => rfl
    | cons a tail ih =>
      rcases List.nodup_cons.mp hn with ⟨absent,rest⟩
      simp [distinctCount_cons,absent,ih rest]
  rw [simple _ (nodup_allWords k),length_allWords]

/-- Any list A of distinct non-isolated vertices forces 2^|A| distinct
initial memories. The mask over all the other vertices is fixed to zero. -/
theorem state_count {G : Graph V} {D : Device V Q}
    (vs : List V) (nd : vs.Nodup) (covers : ∀ v, v ∈ vs)
    (ok : Exact G D (max 2 vs.length))
    (A : List V) (na : A.Nodup) (active : ∀ a ∈ A, G.Active a) :
    2^A.length ≤ distinctCount ((allWords A.length).map (fun w => D.save (put A w))) := by
  rw [← all_words_count]
  have lower := distinctCount_le_of_fiber_imp (allWords A.length) (fun w => w)
    (fun w => D.save (put A w)) (by
      intro x hx y hy h
      have eq := equal_save vs nd covers ok h
      have same : A.map (put A x) = A.map (put A y) :=
        List.map_congr_left (fun v hv => eq v (active v hv))
      rw [encode_put A na _ (mem_allWords_iff.mp hx),
          encode_put A na _ (mem_allWords_iff.mp hy)] at same
      exact same)
  simpa using lower

theorem bit_bound {G : Graph V} {D : Device V Word}
    (vs : List V) (nd : vs.Nodup) (covers : ∀ v, v ∈ vs)
    (ok : Exact G D (max 2 vs.length))
    (A : List V) (na : A.Nodup) (active : ∀ a ∈ A, G.Active a)
    (b : Nat) (storage : ∀ x, (D.save x).length = b) :
    A.length ≤ b := by
  apply (Nat.pow_le_pow_iff_right (by decide : 1 < 2)).mp
  apply Nat.le_trans (state_count vs nd covers ok A na active)
  rw [← length_allWords b]
  apply List.Nodup.length_le_of_subset (nodup_distinctList _)
  intro w hw
  rcases List.mem_map.mp ((mem_distinctList _ _).mp hw) with ⟨x,_,rfl⟩
  exact mem_allWords_iff.mpr (storage _)

theorem advance_same {G : Graph V} (edits : List V) {x y : Mask V}
    (h : Same G x y) : Same G (advance x edits) (advance y edits) := by
  induction edits generalizing x y with
  | nil => exact h
  | cons v vs ih =>
    apply ih
    intro a ha
    simp [flip,h a ha]

/-- Save the active bits. Decoding is extensional; no RAM cost is claimed. -/
def compact (G : Graph V) (A : List V) : Device V Word where
  save := fun x => A.map x
  answer := fun w edits => Indep G (advance (put A w) edits)

theorem put_correct (A : List V) (na : A.Nodup) (x : Mask V) :
    ∀ a ∈ A, put A (A.map x) a = x a := by
  induction A with
  | nil => simp
  | cons v vs ih =>
    intro a ha
    rcases List.nodup_cons.mp na with ⟨_,nd⟩
    by_cases h : a = v
    · simp [put,h]
    · have ha' := (List.mem_cons.mp ha).resolve_left h
      simp [put,h,ih nd a ha']

theorem compact_exact (G : Graph V) (A : List V) (na : A.Nodup)
    (contains : ∀ a, G.Active a → a ∈ A) (limit : Nat) :
    Exact G (compact G A) limit ∧ ∀ x, ((compact G A).save x).length = A.length := by
  constructor
  · intro x edits _ _
    apply same_answer
    apply advance_same
    intro a ha
    exact put_correct A na x a (contains a ha)
  · intro x; simp [compact]

theorem compact_step (A : List V) (na : A.Nodup) (x : Mask V) (v : V) :
    A.map (flip (put A (A.map x)) v) = A.map (flip x v) := by
  apply List.map_congr_left
  intro a ha
  simp [flip,put_correct A na x a ha]

/-- A time-unbounded online evaluator. The output is a predicate on the
current state. A finite output table is sufficient on all reachable words. -/
structure Online (V : Type) where
  save : Mask V → Word
  step : Word → V → Word
  accepts : Word → Prop

def Online.run (M : Online V) (q : Word) (edits : List V) : Word :=
  edits.foldl M.step q

def Online.decoder (M : Online V) : Device V Word where
  save := M.save
  answer := fun q edits => M.accepts (M.run q edits)

/-- Charge the same bit budget on initialization and after every prefix.
Every nonempty prefix must be answered. No zero-edit answer is required. -/
def Realizes (G : Graph V) (bits : Nat) : Prop :=
  ∃ M : Online V, (∀ limit, Exact G M.decoder limit) ∧
    ∀ x edits, (M.run (M.save x) edits).length = bits

def online (G : Graph V) (A : List V) : Online V where
  save := fun x => A.map x
  step := fun w v => A.map (flip (put A w) v)
  accepts := fun w => Indep G (put A w)

theorem online_invariant (G : Graph V) (A : List V) (nd : A.Nodup)
    (x : Mask V) (edits : List V) :
    (online G A).run ((online G A).save x) edits = A.map (advance x edits) := by
  induction edits generalizing x with
  | nil => rfl
  | cons v vs ih =>
    change (online G A).run (A.map (flip (put A (A.map x)) v)) vs = _
    rw [compact_step A nd]
    exact ih (flip x v)

theorem online_exact (G : Graph V) (A : List V) (nd : A.Nodup)
    (contains : ∀ v, G.Active v → v ∈ A) : Realizes G A.length := by
  refine ⟨online G A, ?_, ?_⟩
  · intro limit x edits _ _
    change Indep G (put A ((online G A).run ((online G A).save x) edits)) ↔ _
    rw [online_invariant G A nd]
    apply same_answer
    intro v active
    exact put_correct A nd _ v (contains v active)
  · intro x edits
    rw [online_invariant G A nd, List.length_map]

/-- A and I enumerate the nonisolated and isolated vertices, respectively.
The disjoint exhaustive enumeration also handles an empty graph. -/
theorem minimum_persistent_bits (G : Graph V) (A I : List V)
    (nd : (A ++ I).Nodup) (all : ∀ v, v ∈ A ++ I)
    (active : ∀ v, v ∈ A ↔ G.Active v) :
    let m := (A ++ I).length
    let i := I.length
    Realizes G (m - i) ∧ ∀ b, Realizes G b → m - i ≤ b := by
  have na : A.Nodup := (List.nodup_append.mp nd).1
  simp only [List.length_append, Nat.add_sub_cancel_right]
  refine ⟨online_exact G A na (fun v => (active v).mpr), ?_⟩
  rintro b ⟨M, ok, size⟩
  apply bit_bound (D := M.decoder) (A ++ I) nd all (ok _) A na
    (fun v hv => (active v).mp hv) b
  intro x
  exact size x []

end Delta
