# Primary-source reading notes

Checked on 2026-09-29. Original statements and proofs remain authoritative.

| BibTeX key | Primary source | Scope |
| --- | --- | --- |
| AroraBarak2009 | [Author-hosted materials](https://theory.cs.princeton.edu/complexity/) | Advice and circuit conventions |
| AllenderEtAl2006 | [Power from Random Strings](https://doi.org/10.1137/050628994) | Resource-bounded descriptions and circuit connections |
| Bryant1986 | [Author publication list](https://www.cs.cmu.edu/~bryant/pubs.html) | Ordered decision-diagram background |
| ChapmanWilliams2015 | [Author manuscript](https://people.csail.mit.edu/rrw/itcs-single-column.pdf) | Theorem 1.1: specialized properties for SAT solvers |
| OliveiraPichSanthanam2021 | [Published article](https://theoryofcomputing.org/articles/v017a011/) | Theorem 1.4: Gap-MCSP magnification |
| KabanetsKolokolova2026 | [ECCC revision 1](https://eccc.weizmann.ac.il/report/2025/089/) | Conditional chain-rule characterizations |

Parameter checkpoints:

- Chapman-Williams requires specialized solver/checking behavior.
- Oliveira-Pich-Santhanam uses full-table length N, general circuits, and every
  sufficiently small constant beta. Retain both promise thresholds.
- Kabanets-Kolokolova's direct equivalence with P = NP additionally assumes the
  stated NP-hardness hypothesis; retain time slack and sublinear error.

[Allender and van Melkebeek's clarification](https://people.cs.rutgers.edu/~allender/papers/clarification.pdf)
is relevant to the circuit-size conventions in W02. No exact local-L/KT
identity is asserted in the present draft.

## W02 source audit — October 20, 2026

The W02 comparison checks the following primary author files. Page numbers in
this paragraph refer to the author manuscript, not to verified journal layout.

- [Power from Random Strings, author PDF](https://people.cs.rutgers.edu/~allender/papers/KT.pdf),
  dated October 17, 2005: Proposition 5 and Definition 6 (pp. 7–8),
  Definitions 8–10 (pp. 8–9), and Theorem 11 (p. 10).
  SHA256: `71343970c18cc01db2eaa6f603d4c47de669e19935650dd798a13777252ffba8`.
- [A Comment Regarding KT and Circuit Size](https://people.cs.rutgers.edu/~allender/papers/clarification.pdf),
  p. 1; no publication date is printed on this note.
  SHA256: `5af94af02de9c7a1ec119cfba0a7fb57a50385228101c49d8381db010a937186`.

The source definitions use indexed symbol-distinguishing acceptance, including
the end position, and random access to finite description/condition oracles.
Its Definition 9 is an indexed fixed-budget K^t convention; a whole-output
K^t convention must be distinguished explicitly. Proposition 5 specifies
efficient simulation overhead, rather than computability alone.

The clarification requires circuit size to count input gates plus connections
and acknowledges missing treatment of out-of-range positions in the earlier
proof discussion. A gate-only comparison or an exact local-L/KT identity is
not justified by those sources. The publisher PDF returned HTTP 403 during
this audit; no journal-specific page locators are inferred from the author PDF.

## W04 source audit — October 23, 2026

The published Oliveira–Pich–Santhanam PDF was checked for Section 1.2 (p. 4),
Theorem 1.4 (p. 6), Definition 2.4 (p. 11), and the proof in Section 4.1
(pp. 17–18). SHA256:
`81b1ff4ede5180dc88f99c8a4856cfde623f6fefb5b99ef9f5526899bf43ab4a`.

The exact NO promise is circuit complexity **strictly greater** than the upper
threshold. The introduction's informal wording does not replace the definition.
The theorem uses fixed-basis fan-in-two general circuits, counting gates, and
the full table length `N = 2^n`. A common epsilon must work for every sufficiently
small fixed beta. See the [applicability audit](w04-transfer-audit.md) for the
promise, resource contract, and explicit missing reduction. No transfer is
established.

## Additional primary sources for P05 and L05

Kazuyoshi Hayase, [On Relationship Between a Monotone Function and the Set of its Prime Implicants in OBDD Size](https://www.kurims.kyoto-u.ac.jp/~kyodo/kokyuroku/contents/pdf/0950-1.pdf#page=6),
RIMS Kokyuroku 950 (1996), pp. 1–7. Figure 2 and Lemmas 3.1–3.4
on p. 6 already consider the complement of the independent-set
predicate on the open square mesh, an arbitrary half-size prefix,
and Fibonacci counts from disjoint paths. Complementing the final
answer is a bijection of residuals. The argument there gives the same
asymptotic scale in the side length as P05. Its constants come from
a different extraction argument. That passage does not assert an exact
minimum of the maximum layered width.

Alex Fukunaga, [Efficient Implementations of SAT Local Search](https://www.satisfiability.org/SAT04/programme/106.pdf),
SAT 2004, Sections 2 and 3, discusses maintaining the unsatisfied
clauses and updating clauses containing the flipped variable.
In L05 the workload supplies an index. The predicate being maintained
is a fixed conjunction of negative binary clauses of degree at most four.
This argument does not include the cost of choosing a search move.

## Additional graph reference for L04

Igor Razgon, [Classification of OBDD Size for Monotone 2-CNFs](https://doi.org/10.4230/LIPIcs.IPEC.2021.25),
IPEC 2021, Definition 4 and Lemma 6, identifies the live residuals by
unions of neighborhoods of independent sets. Discard irrelevant isolated
vertices before using the paper's graph convention. Complement all remaining selectors
when moving from his positive clauses to our negative ones. Add the single
dead state for inconsistent prefixes under the layered convention.
Definition 8 removes edges within the unread side for upper induced matchings.

## W06 metadata check — October 23, 2026

The [publication preparation dossier](w06-publication-preparation.md) records
primary/editorial metadata checks for all seven bibliography entries. These
checks do not complete a novelty assessment or human mathematical review.

The original six-entry table above predates the graph extension. Its additional
source is Bova and Slivovsky, [On Compiling Structured CNFs to OBDDs](https://link.springer.com/article/10.1007/s00224-016-9715-z),
Theory of Computing Systems 61(2), 637–655 (2017), DOI
`10.1007/s00224-016-9715-z`. The editorial page distinguishes online publication
on October 26, 2016 from the 2017 print issue. Section 4/Theorem 19 supplies
stronger expander-based background; the grid example claims no novelty.

The dossier also distinguishes author-PDF dates from conference/journal dates,
the print and digital book dates, and ECCC's original report from Revision 1.
The source's actual article/revision record takes precedence over stale or
incomplete machine-readable metadata. No unverified theorem-page locator or
publication date is supplied for the undated Allender–van Melkebeek clarification.

## D01 and one-way communication

[Montanaro and Osborne, Proposition 1](https://arxiv.org/pdf/0909.3392#page=7)
count distinct rows of the XOR communication matrix via the dimension over
the binary field of the Fourier support. In the sign convention of
[O'Donnell, Proposition 2.21](https://www.cs.cmu.edu/~odonnell/papers/Analysis-of-Boolean-Functions-by-Ryan-ODonnell.pdf#page=48),
singleton coefficients of monotone functions equal their influences.
Changing only the output sign preserves the support. Every relevant
coordinate of a monotone predicate therefore contributes its basis vector.
Independence from any remaining coordinate makes all coefficients involving
it vanish, by pairing inputs differing in that coordinate.

In the explicit-flip model the first party sends its initialized state.
The second party can implement every XOR mask using flips, with a repeated
index for the zero mask when a vertex exists. The graph proof additionally
supplies an online realization and a concrete distinguishing continuation.
The dimension argument requires monotonicity for the inference from
relevance. Parity on two or more bits depends on every coordinate but has
only two distinct rows. D01 is presented as a consequence under review.

## Bounded flip sequences and diluted lattices

D02 concerns a single transducer correct up to a fixed horizon from every
initial mask. [Moore (1956), p. 136](https://www.cs.cmu.edu/~cdm/resources/Moore1956-gedanken-experiments.pdf#page=9)
describes distinguishability by experiments. Here the first observable
output follows the first input. A different continuation may be used for
each pair. Reset access, one preset word identifying all states and adaptive
identification of an unknown initial state are different tasks. The appendix
proves the time-independent representative construction directly.

For D03, [Bhola et al. (2022)](https://arxiv.org/abs/2007.04974)
analyze maximum matchings of site-diluted bipartite lattices, with emphasis
on the Dulmage–Mendelsohn decomposition. We use the matching size on the
whole occupied subgraph, independent fair occupancy and free boundaries.
The comparison is background. No numerical interval is imported from them.
[Steele (1986)](https://doi.org/10.1214/aos/1176349952) is a reference
for the nonsymmetric Efron–Stein variance bound. The binary variance
argument and the matching argument are supplied in the appendix.

These comparisons do not establish novelty. Finite-horizon automata,
induced random subgraphs, strip transfers, and bounds for stochastic
matching quantities merit further literature review before submission.

## One additional bit with recoding

[Hagerup, An Optimal Choice Dictionary](https://arxiv.org/pdf/1711.00808#page=2),
Theorem 1.2, gives an externally sized choice dictionary with one extra bit.
Sections 3 and 4.1 explain matching across a barrier and storing its position.
[Katoh and Goto, In-Place Initializable Arrays](https://arxiv.org/abs/1709.08900)
develop related one-extra-bit representations for a different operation set.

S01 adapts the barrier. A good segment can contain nonzero selectors and
its prefix must be encoded and recovered. Several partners may change on
one flip. Arbitrary-input initialization takes linear time. Neither source
is cited as a theorem about this grid predicate. Review the packing, bounded
set rewrite and RAM model independently. The lower bound here uses the
number of accepting memories under one fixed flip and the D01 bijection.
No priority claim is made.

## Layer width, path counts and G01/G02

David Bergman, Andre A. Cire, Willem-Jan van Hoeve and John N. Hooker,
[Variable Ordering for the Application of BDDs to the Maximum Independent Set Problem](https://www.andrew.cmu.edu/user/vanhoeve/papers/VariableOrderingIS.pdf#page=8),
[CPAIOR 2012, pp. 34–49](https://doi.org/10.1007/978-3-642-29828-8_3).
Theorem 5 gives an order on any graph with layer width
bounded by F_(j+1) at layer j. Check the removal of infeasible paths
and the indexing of the first layer on pp. 4–5. Substitution of
the shorter side for the layer number is not justified by that result.

[Hayase, p. 6](https://www.kurims.kyoto-u.ac.jp/~kyodo/kokyuroku/contents/pdf/0950-1.pdf#page=6)
is a closer precedent on the grid itself. His output complement
leaves the number of residual functions unchanged. The optimizations
in G01 and G02 differ. G01 asks for the smallest peak along an
entire chain of prefix sets, while G02 gives a lower bound for
each individual cut using the minority size. The live part of both
uses the trace count of [Razgon, Definition 4 and Lemma 6](https://doi.org/10.4230/LIPIcs.IPEC.2021.25).
The repository makes no priority claim. A search for exact
width under other BDD conventions remains an independent review task.
