# Local Descriptions of SAT Truth Tables

An English-language mathematical research workspace for studying the trade-off
between description length and exact local evaluation time for SAT truth tables.

**Unreleased research draft based on v0.1.1.** The main exposition is
accompanied by proposals under review.
It does not prove P != NP or a new general circuit lower bound.
Independent mathematical review is pending.

## Start here

- [Manuscript source](paper/main.tex) and [paper guide](paper/README.md).
- [Claim register](research/claims.json): status, dependencies, and scope.
- [Research plan](docs/research-plan.md) and [backlog](research/backlog.json).
- [Execution waves](docs/execution-waves.md), [detailed roadmap](docs/roadmap.md),
  and [live tracking issue](https://github.com/SugarFreeDoNoSo/sat-local-compression/issues/9).
- [Literature notes](docs/literature.md).
- [Gap-MCSP applicability audit](docs/w04-transfer-audit.md): exact promises,
  reduction direction, resource accounting, and the missing transfer.
- [Lean formalizations of L02, P03 and D01](formal/README.md): the residual-width
  characterization, exact grouped-disjointness midpoint width `2^m` and
  the minimum logical memory for explicit flips.
- [Contribution rules](CONTRIBUTING.md) and [review checklist](docs/review-checklist.md).
- [Independent-review request](docs/independent-review-packet.md): pinned source
  snapshot, all 23 claims, scope-specific questions, and a findings-return guide.
  Preparation is not independent human review.
- [Publication plan](PUBLICATION.md) and [citation metadata](CITATION.cff).
- [Publication preparation](docs/w06-publication-preparation.md): contribution
  scope, source/version checks and remaining review and author decisions.
- [Initial validation record](docs/validation.md).
- [Codex research handoff](docs/codex-handoff.md).

The main definition is

$$
L^U_t(T_n)=\min\{|d|:\ \forall x\in\{0,1\}^n,\
U(d,x)=T_n[x]\text{ within }t(n)\text{ steps}\}.
$$

Here n is the query length; the full table has N = 2^n bits.
A description may depend on n but must answer every query of that length.
Its construction cost is excluded. Interpretation and access costs are included.

The initial paper gives self-contained expository proofs of the standard
equivalence between polynomial descriptions with polynomial query time and
polynomial advice. It also contains counting and self-reduction observations
and ordered decision-diagram examples. An explicit grid-incidence SAT family has
layered width at least 2^(r/64) for every order of its r^2 selector bits, for
even r >= 2, while its general circuit size remains linear. This is an
expository result in a specified representation, with no claimed transfer to
general SAT circuits or novelty.

The graph experiment finds an optimal order exactly using a subset dynamic
program. Its finite data cover five named graphs with at most nine selector
bits. See [the graph data guide](data/README.md) and
[the W03 scope and verification note](docs/w03-restricted-model.md).

The [grid update experiment](research/exploratory/grid_delta/README.md)
uses a different model. After one initial scan, the evaluator receives
the index to flip and checks at most four incident edges (L05).
The three E03 workloads count examined edges, including cache setup.
They supply no general latency comparison.

[D01](paper/sections/05d-xor.tex) is a **proof under review**. Exact
deterministic responses to arbitrary explicit flips on a fixed simple graph
require one logical bit per nonisolated vertex when all state is charged.
The upper bound may rescan. See the [formal contract](formal/README.md)
and [antecedents](docs/literature.md). No priority claim is intended.

The [bounded-flip appendix](paper/sections/08-horizons.tex) contains D02
and D03, both **proofs under review**. It distinguishes full logical
memory from separation of every pair and presents proposed numerical
bounds. See [the certificate protocol](research/exploratory/grid_horizons/README.md)
and [partial formal coverage](formal/README.md).

[S01](paper/sections/09-packed.tex) is a separate **proof under review**.
It proposes m + 1 logical bits for constant-time flips after recoding,
with a specified word RAM, an externally known side and no access to
padding. See the [simulator contract](research/exploratory/packed_state/README.md).
Only its decision-tree ingredient has Lean evidence.

[G01 and G02](paper/sections/10-grid-width.tex) are **proofs under review**
on fixed-order layered width for open grids. The proposed minimum
peak is F_(a+2) + 1 for shorter side a ≥ 2, except at 2 by 2 where
it is three. The [finite checks](research/exploratory/grid_width/README.md)
reach square side seven. Lean connects the fixed graph clauses to ordered
selector words, proves the profile bound at all cuts, and checks the peak
for non-square rectangles and the 2-by-2 exception. The remaining lower
bound for simultaneous first completion in larger squares is a manuscript
argument. See the [formal scope](formal/README.md). Human review is pending.

## Reproduce

Requirements include Python 3.11 or later, Make, GNU C++17 on Linux,
latexmk, pdfLaTeX, BibTeX and the
LaTeX packages listed in [toolchain notes](docs/toolchain.md).
No third-party Python packages are required.
The full verification also requires pinned Lean 4.35.0 (bundled `Std`, no
Mathlib); [formal setup and theorem correspondence](formal/README.md).

On Ubuntu/Debian:

```sh
sudo apt-get install latexmk texlive-latex-extra texlive-fonts-recommended lmodern
sudo apt-get install zstd g++
python3 scripts/setup_lean.py
```

From the repository root:

```sh
make check       # tests, metadata and experiments including full strip checks
make widths      # G01/G02 finite cuts and threshold searches
make packed      # S01 full packed-grid simulation and small probes
make horizons    # just the D02/D03 replay, about 1 GiB RAM recommended
python3 scripts/check_review_packet.py --verify-git  # requires the source commit in Git
make pdf         # build/paper/main.pdf
make formal LAKE="$PWD/build/lean/lean-4.35.0-linux/bin/lake"
make verify LAKE="$PWD/build/lean/lean-4.35.0-linux/bin/lake" # all gates
make experiments # regenerate the committed finite tables
```

GitHub Actions runs the research checks, checks the pinned Git source, verifies
L02, P03, D01 and selected L04/D02/D03/S01/G01/G02 lemmas in Lean,
and compiles the manuscript on every pull request and on
pushes to `main` or `work/grid-delta-exploration`. Only a push or manual run on
`main` can upload the PDF. After all three jobs succeed on `main`, it also publishes
`main.pdf` in a [GitHub Release](https://github.com/SugarFreeDoNoSo/sat-local-compression/releases)
with a `manuscript-<commit SHA>` tag. Manual runs on `main` publish a Release
as well; rerunning the same commit replaces its PDF asset. Release assets are
not subject to the 30-day Actions artifact retention period.
A successful local build is not evidence that remote CI has run.

## Layout

| Directory | Purpose |
| --- | --- |
| paper/ | LaTeX manuscript and BibTeX sources |
| research/ | Claim register and initial issue backlog |
| docs/ | Research, review, literature, and toolchain notes |
| experiments/ | Exact finite residual-function experiments |
| formal/ | Pinned Lean proofs and manuscript correspondence for L02, P03, D01 and partial results |
| tests/ | Independent finite consistency checks |
| data/ | Reproducible CSV and LaTeX table |
| scripts/ | Metadata and build-log validation |
| .github/ | CI and review/issue templates |

## Working method

Use an issue for each proposed statement, proof gap, or experiment.
Change one coherent claim per branch. Pull requests identify the model,
assumptions, dependencies, and evidence. Keep conjectures labeled as conjectures
until a complete proof is reviewed. Finite tests do not establish asymptotic
lower bounds. See [CONTRIBUTING.md](CONTRIBUTING.md).

## Authorship and publication

Project author: Matías Donoso Quiroga. Initial drafting and code were assisted
by OpenAI ChatGPT/Codex. L02, P03 and D01 have Lean evidence. Independent human review
is pending. No venue, affiliation, or DOI is claimed. Public hosting and
scholarly submission are separate steps.

No additional reuse license has been selected yet. See [RIGHTS.md](RIGHTS.md).
The author can choose manuscript and software licenses before a tagged release.
