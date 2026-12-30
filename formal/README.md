# Lean evidence and its scope

This project formalizes both directions of manuscript Lemma L02
(`lem:residual`) and the exact midpoint-width statement of Proposition P03
(`prop:grouped`) in Lean **4.35.0**, using its bundled `Std` library.
D01 adds the information-theoretic state minimum for explicit flips, with
the correspondence under review. The project uses no external Lake packages.

## Reproduce

On Linux x86_64, install Python 3.11+, Make, and `zstd`, then run
from the repository root:

```sh
python3 scripts/setup_lean.py
make formal LAKE="$PWD/build/lean/lean-4.35.0-linux/bin/lake"
```

The installer downloads the official Lean release, checks the pinned byte count
and SHA256 in [toolchain.json](toolchain.json), and installs under `build/lean/`.
The archive is about 595 MB; the extracted toolchain needs about 3 GB.
`--archive /path/to/lean-4.35.0-linux.tar.zst` permits an offline installation
from an archive with the same digest. It does not install system software.

An existing matching toolchain can be used with `make formal LAKE=/path/to/lake`.
Both `lean-toolchain` files pin `leanprover/lean4:v4.35.0`; the verifier checks
the actual compiler version and source commit before building. `make verify`
also runs the research, manuscript, and LaTeX-log gates, and accepts the same
`LAKE` variable. The D02/D03 draft also uses GNU C++17 on Linux for its separate integer checks.
`make clean` removes `build/`, including a toolchain installed there; rerun
setup afterwards, or keep an external toolchain and pass its `LAKE` path.

The formal job in GitHub Actions performs the verified installation and uploads
`build/formal/` as a commit-specific artifact. Releases of the manuscript depend
on that job as well as the research and manuscript jobs. Local verification
does not establish that a remote run has succeeded.

## Statement and manuscript correspondence

All names below are in namespace `ResidualWidths`.

| Manuscript concept | Formal definition or theorem |
| --- | --- |
| Fixed input order | `Word = List Bool`; positions are the ordered variables |
| Every assignment to the first `k` variables | `allWords k`, with `mem_allWords_iff` and `length_allWords` |
| Deterministic diagram and state after a prefix | `Diagram`, `runFrom`, `run` |
| Correctness on all `n`-bit inputs | `CorrectAt D f n` |
| Suffix residual | `residual f p` |
| Number of different residuals | `residualCount f k` |
| Width of reachable states at cut `k` | `reachableWidth D k` |
| Equal states force equal residuals | `equal_state_equal_residual` |
| Every correct diagram has width at least the residual count | `residualCount_le_reachableWidth` |
| One diagram attains every cut simultaneously | `canonical_attains_all_cuts` |
| Both directions of L02 | `residual_width_characterization` |
| Initial and final cuts | `initial_width`, `initial_residual_count`, `terminal_residual_count` |

For each `n`, the function is arbitrary; no uniformity or efficient construction
across lengths is assumed. Every transition reads exactly the next input bit.
The transition receives the layer index, so the formalism permits different
transition maps at different layers and arbitrary merging. Any fixed variable
order is represented by listing the variables in that order. The theorem is
not an assertion that different orders give the same widths.

`f` is a total function on lists supported at length `n`: it returns false at
other lengths (`SupportedAt`). This is bookkeeping for a truth table whose
natural domain is exactly the `n`-bit words. Any such table has this extension
by `atLength_supported`, and `atLength_agrees` preserves every valid input.
For prefixes of length `k`, `residual_eq_iff_on_valid_suffix` proves that equality
of total residuals is exactly agreement on all valid unread suffixes;
`valid_suffix_length_iff` identifies their length as `n-k` when `k <= n`.
Thus invalid suffixes do not create extra residuals.

The common state carrier `Q` may be infinite. Width counts the **finite image of
all reachable prefixes**, rather than all of `Q`. `distinctList` has exact
membership and no duplicates; its length defines `distinctCount`.
`reachableWidth_le_prefixes` bounds each layer by `2^k`, and `reachable_step`
proves that every outgoing bit edge lands in the next reachable layer. Taking
disjoint copies of these finite images for layers `0,...,n`, retaining their
transitions and final outputs, gives the manuscript's finite layered diagram.
Conversely, layer-specific finite state types embed in a common carrier using
disjoint copies. No executable equality test on all functions is assumed.

The canonical diagram has residual functions as states. Its initial state is
`f`, a bit transition maps `r` to `s ↦ r(bit :: s)`, and its output is `r []`.
`run_canonical` identifies the reached state with the prefix residual. It is
one global diagram, correct on every full input and optimal at all cuts, rather
than a separately chosen diagram for each cut. The terminal count is the number
of Boolean outputs actually attained, so constant functions have final width
one; a two-state final layer is not assumed.

## P03: grouped-order disjointness correspondence

The additional source is [Disjointness.lean](ResidualWidths/Disjointness.lean).
For each natural `m`, `groupedDisjointness m` is a Boolean function supported
at length `m + m`. Its first `m` bits encode the positive unit clauses and its
last `m` bits encode the negative unit clauses. The recursive `disjointBits`
predicate checks `not (a_i and b_i)` at every corresponding pair. Unequal
lengths are rejected; the theorem `groupedDisjointness_append` proves that the
supported extension agrees exactly with this predicate on every valid pair of
`m`-bit words. Thus no extra answer is introduced by the total-list convention.
This is the manuscript's incidence encoding, not a general SAT bit encoding.

| Manuscript P03 step | Formal theorem |
| --- | --- |
| All-zero suffix is compatible with any prefix | `disjointBits_zero_right` |
| Different prefixes have different disjointness-answer functions | `disjointBits_left_injective` |
| Fixed-length support and valid grouped-input semantics | `groupedDisjointness_supported`, `groupedDisjointness_append` |
| Different midpoint prefixes induce different residuals | `grouped_residual_injective` |
| Every `m`-bit prefix occurs exactly once | `nodup_allWords`, with existing `length_allWords` |
| Exactly `2^m` midpoint residuals | `grouped_residual_count` |
| Every correct grouped-order diagram needs that width | `grouped_width_lower_bound` |
| Lower bound and one correct diagram attaining it | `grouped_width_characterization` |

The injectivity proof uses the same distinguishing-suffix mechanism as the
manuscript. A suffix with its first bit true and all remaining bits false
recovers the first prefix bit. False-leading suffixes reduce equality of answer
functions to equality for the remaining coordinates, and induction recovers the
whole prefix. This proves injectivity on all `m`-bit prefixes, not just finite
tested examples. The count uses their duplicate-free enumeration and the
existing cardinality `2^m`, rather than assuming the desired number of residuals.
L02 then supplies the lower bound and canonical attainability simultaneously.

Every natural `m` is covered, including `m = 0`: the empty pair is accepted,
there is one residual, and `2^0 = 1` is the width of the initial/terminal layer.
The fixed order is all positive selectors followed by all negative selectors.
Nothing here formalizes P04's different interleaved order, the graph/grid
arguments, arbitrary SAT encodings, general circuits, or the open Q01 target.

## Verification evidence and trust

`scripts/check_formal.py` builds with warnings treated as errors, then invokes
Lean on [AxiomAudit.lean](AxiomAudit.lean). It requires an axiom-closure report for
every listed theorem, prints fully qualified names, and permits only the
standard logical axioms `propext`, `Classical.choice`, and `Quot.sound`.
It rejects `sorryAx`, custom axioms, warnings, errors, missing reports, and a
mismatched compiler. Fully qualified printing prevents a namespaced custom
axiom from masquerading as an allowed short name.

The evidence is regenerated under `build/formal/`: `toolchain.log`, `build.log`,
`axioms.jsonl`, and `verification.json`. It relies on the pinned Lean compiler,
kernel, bundled library artifacts, and the usual platform/toolchain trust.
The release archive is checked against its pinned digest; this is not a claim
of a reproducible source bootstrap or an axiom-free foundation.

Local validation on October 20, 2026: `make verify` passed with the pinned
compiler, 18 audited theorem closures, nine Python tests, 16 registered claims,
seven references, deterministic data, and a clean nine-page PDF. The changed
scope and reproducibility pages were visually inspected. Temporary Lean control
fixtures confirmed rejection of custom axioms, a namespaced `propext`, direct
`sorry`, and both custom axioms and `sorry` hidden behind opaque helpers.
The warning gate also rejected `sorry` with a nonzero compiler exit code.
These control fixtures test the verification guard; they are not the L02 proof.

Wave 09 local validation on October 23, 2026: the pinned compiler verified
P03 and its L02 dependency with **27 audited theorem closures**. The nine new
closures cover the P03 predicates, correspondence, injectivity, exact count, and
width characterization. The earlier 18-closure report above is historical.
That historical report covers L02 and P03.

## D01 and the exact scope of the stream model

[Delta.lean](ResidualWidths/Delta.lean) adds 18 audited declarations to the
previous 27. The report in `build/formal/verification.json` identifies L02,
P03 and D01. D01 remains a proof under review. The agent-assisted Lean proof
does not count as independent review of the manuscript.

All the following names are in namespace `Delta`. The graph is symmetric
and loopless. The lists A and I together enumerate the vertices once, with A
exactly the vertices that have a neighbor. This permits an empty enumeration.
Vertex equality is decidable. Truth is expressed by propositions.

| Step | Declaration and contract |
| --- | --- |
| Periods | `period_iff` identifies the translations preserving every answer. |
| Reachability | `reach` gives a nonempty list of length at most max(2,m) when a vertex exists. A double flip represents the zero shift. |
| Lower bound | `Device` may answer the last query from the whole continuation. `equal_save`, `state_count` and `bit_bound` use exactness for all such lists up to max(2,m). A witness of disagreement provides the vertex needed by `reach`. |
| Upper bound | `compact_step` and `online_invariant` show that a step operating on the saved word produces the new active word. `online_exact` proves correctness after every nonempty prefix. |
| Minimum | `minimum_persistent_bits` realizes m − i and excludes every smaller fixed length, charging the initial and every later word. |

No empty-list answer is assumed. The lower bound permits arbitrary state
decoders, including a whole-list decoder. Any deterministic online machine
induces one by folding its transition function. A finite state alphabet of at
most 2^b elements can always be relabeled by words of length b.

The graph, ordering of active coordinates and output rule are fixed. The
formal definition uses mathematical functions and carries no RAM time bound.
It does not cover input-dependent external storage, randomized answers, the
L05 implementation, or a constant-time recoding. No T01, P04, grid width
or general SAT lower bound follows. W01 still requires human review.

## D02 and D03 have partial Lean evidence

The report distinguishes fully targeted statements in `claims` from modules
in `partial_evidence`. Both D02 and D03 are proofs in review. Their complete
statements are **not** verified by Lean.

* [Horizon.lean](ResidualWidths/Horizon.lean) uses the same graph and flip
  primitives as D01. A `Network` exhaustively lists the neighbors, bounds
  each degree by q and assumes no isolates. The proof uses max(2,q).
  `Near` includes the empty list when measuring distance. `Agree` requires
  equal final answers only on nonempty lists up to the horizon.
* `cover_iff` identifies distance with the least number of vertices meeting
  every originally occupied edge. `local_pair` gives the short separating
  list on independent masks. `singleton` separates every near mask and
  `far_equivalence` proves the common rejecting row. `stream_correct`
  verifies the near-mask encoding with an absorbing rejection state.
* `row_transition` recovers one answer and the next row. `row_lower` bounds
  any exact saved state. `optional_count`, `volume_lower` and `volume_upper`
  count images on any duplicate-free input list. For `median_window`, supply
  the list of all masks exactly once, its positive half-size and the first
  median witness. The proof charges one more class when there is an exterior
  mask, including a tie at half the volume.
* `representative_row` and `clockless_exact` recover the same upper bound
  without a clock. `reuse` always stores a row in the full-budget image.
  `reply` expresses the final output of a run. Its only test on the remaining
  list specifies which emitted answer to read. At every step the physical
  transducer emits r[v] and updates by `reuse`, independently of the horizon
  remaining. The tables can be arbitrarily large, with no memory access or
  time guarantee.
* [Marginal.lean](ResidualWidths/Marginal.lean) states the bipartite marginal
  inequality for four given optimum values. Use each vertex once on its
  side. `CoverSize` defines a cover value as the occupied count minus the best
  independent count. The proof compares a union and an intersection on each
  side. The external existence and interpretation of those optima are part
  of the mathematical correspondence.
* The rectangle tilings, initial enumeration and median existence, conversion
  of row counts to bits, concentration, strip comparison, certificate
  arithmetic and C++/Python programs all require separate review. In
  particular no numerical interval is certified by Lean.

## S01 has partial Lean evidence

[Probe.lean](ResidualWidths/Probe.lean) defines an ordinary binary
decision tree on a duplicate-free list U of positions that may vary.
For the intended application take U to list all m memory positions and
the initially fixed list x to be empty. `dyadic` proves that if maximum
depth is at most h, the accepted count is divisible by 2^(m−h), with
natural subtraction. `volume_bound` and `odd_full` give its size and
odd-count consequences. Adaptive reads and repeated positions are allowed.

The conversion from a word-RAM update to probes, the bijection from D01
or D02, the grid matching estimate, the packed realization and its time
and space bounds are arguments in the manuscript. None of them is
established by the decision-tree module. S01 remains a proof under review.

## L04, G01 and G02 include partial Lean results

The graph counting step in L04 now has formal support without a change
to its expository status. The proposed peak and cut bounds G01 and G02
remain under review.

| File | Statement reached by the kernel | Boundary |
| --- | --- | --- |
| [CutReview.lean](ResidualWidths/CutReview.lean) | `graph_count` counts distinct independent suffix predicates via live forbidden sets plus one rejection exactly when the prefix has an edge. | Prefix and suffix have disjoint carriers. Supply every prefix mask. The ordered-word module below supplies the masks and relates the two carriers to the graph clauses. |
| [FibWidth.lean](ResidualWidths/FibWidth.lean) | `sparse_count` gives the assignment count F_(n+2), and `lane_bound` attains it under ranked interactions. | The sparse family is constructed recursively. The caller supplies the correspondence to the chosen crossing endpoints. |
| [Square.lean](ResidualWidths/Square.lean) | `compatibility_bound` removes the need to supply ranks when signals travel between adjacent indices with no reciprocal pair. `core_bound` proves the numerical inequality with l = k−2 and p = d−1. | The diagonal sequence is defined by recurrence. This is independent of proving that a geometric obstruction realizes that sequence. |
| [CutProfile.lean](ResidualWidths/CutProfile.lean) | `minority_product` bounds the smaller color class by the mixed-line product. `anchor_crossing` and `no_reversal` orient the crossings. `compatible_live` and `private_live` extend the selected masks by zeros and bound the number of live signatures. | Abstract cut with explicit crossing and interaction hypotheses. |
| [GridCut.lean](ResidualWidths/GridCut.lean) | `all_cuts` proves the G02 signature bound for every coloring of an open rectangle with 2 ≤ a ≤ b. `board_nodup`, `board_full` and `prefixes_full` discharge the enumeration hypotheses. `with_reject` includes the exact dead-state term for the residual predicates. | Coordinates have type `Fin a × Fin b`. No frontier regularity is assumed. The move to an ordered graph-selector diagram is proved below. |

### From graph clauses to word diagrams

The following statements extend the partial evidence for L04, G01 and G02.
All proposals remain under review. The formal interpretation is a graph
with a fixed negative binary clause on every edge. One input bit per vertex
indicates whether its positive unit clause is present. The graph is external.
A list free of duplicates and containing every vertex is a selector order.
Words off its prescribed length are rejected. The state carrier can be
infinite, as in L02. Only reachable states at each layer are counted.

1. [OrderedCut.lean](ResidualWidths/OrderedCut.lean) defines `Formula`,
   quantifying an assignment satisfying the negative clauses and selected
   positive units. `read_assignment` proves the correspondence. At a split
   A ++ B, `interpretation` separates internal and crossing edges.
   `left_full` and `right_full` supply arbitrary masks, including the
   unique mask of an empty side. `residual_iff` handles wrong-length suffixes.
   `exact_ordered` then applies L04 to the actual word residuals.
   `ordered_profile` applies G02 and L02 to every correct diagram at every
   cut, including rejection when reachable. `attained` gives one canonical
   diagram attaining **the residual count** at every cut. The G02 lower
   bound need not equal that count.
2. [FirstLine.lean](ResidualWidths/FirstLine.lean) locates the first prefix
   completing a whole row or column. A completed line gives a rejecting
   residual. If a row completes, at most one column can complete at that
   step, leaving at least b−1 mixed columns. Otherwise all rows are mixed.
   `lower` proves a peak of at least F_(min(a,b−1)+2) + 1. The sharper
   `step_bound` also allows a full a crossings on squares when the two
   directions do not finish together. `nonsquare` takes 2 ≤ a < b.
3. [GridSweep.lean](ResidualWidths/GridSweep.lean) uses an explicit
   column-major permutation. The last read site in each row is its only
   possible source of an unread edge. If two consecutive such sites are
   selected, they straddle the seam. The lower one can be omitted because
   the upper one blocks the same unread site and cannot be omitted itself.
   `visible` and `transfers` prove this rule. `code_sound` uses a single
   rejection symbol or a sparse word of length a. `upper` supplies one
   canonical diagram bounded at every layer. `sharp` combines the two
   quantifiers of the minimax statement for **2 ≤ a < b**.
4. [TwoSquare.lean](ResidualWidths/TwoSquare.lean) proves `sharp` for
   **a = b = 2**. The three-state diagram reads opposite corners first.
   The kernel checks its four-bit truth table by ordinary `decide`.
   The matching lower bound uses `FirstLine.lower` for every order.

For a square of side r ≥ 3 the unconditional formal bounds above are
F_(r+1) + 1 through F_(r+2) + 1. The simultaneous-completion argument,
forced diagonal and exterior attachments used to close this gap remain
outside Lean. The finite searches are separate checks. Neither a parser
for conventional CNF bitstrings nor a transfer to unrestricted SAT,
general circuits, early-terminating diagrams or dynamic updates is part
of these formal statements.
