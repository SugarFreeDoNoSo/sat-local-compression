# Exploratory checkpoint: cached grid queries with explicit edits

Baseline: SAT Local Compression at `2c220618fedfd1f5bfaf8889ad96325cf1de83be`.
This W03 experiment is the source of the manuscript draft’s finite counts
(E03). It does not constitute independent human review.

## Model and invariant

For a fixed square grid of side length r, a selector vector y has m = r² bits.
The associated incidence formula is satisfiable exactly when no edge has both
endpoints selected (W03). This experiment receives an initial vector and then
a stream of **explicit vertex flips**. It can retain mutable state between
requests and index selectors by vertex. It does not have to discover differences
between arbitrary input vectors.

Maintain C = sum of y[u] y[v] over grid edges. If vertex v flips from b to 1−b,
the only changed terms are incident to v, so

    C_new = C_old + (1 - 2*b) * sum(y[u] for u adjacent to v).

This gives the exact decision C_new = 0. Initialization uses Θ(m) edge
checks for r ≥ 2; each flip checks at most four edges and costs O(1) in a
word-RAM with a word large enough for the indices and counter. It keeps Θ(m)
bits plus a logarithmic-sized counter and dimensions. This implementation
stores selectors as a bytearray (one byte per selector, object overhead
excluded). This is persistent query state, **not** an OBDD size or a sublinear
representation. The manuscript's formula encoding length n and full table
length N = 2^n are distinct from m. No bound for standalone SAT queries, general
circuits, or Gap-MCSP follows.

## Reproduce

From this directory, with Python 3.11+ and no extra packages:

```sh
python3 -m unittest discover -s . -v
python3 grid_delta.py > /tmp/sat-grid-delta-replay.csv
diff -u results.csv /tmp/sat-grid-delta-replay.csv
```

Run `python3 grid_delta.py --write` to regenerate the committed default CSV.
Custom traces are available on stdout only. At the repository root,
`make experiments` regenerates E01, E02, the matching certificates and E03.

The tests replay the default CLI and check the CSV and manuscript table.
An independent oracle enumerates selected
coordinate pairs and checks Manhattan distance one. Tests cover all 530 states
on grids with sides 1–3 and all 4,674 outgoing single-bit flips (and reversals),
and a mixed 1,500-edit trace. The three-by-three regression repeats all 4,608
changes for each of 12 input representations, including multibyte arrays,
strided memory views and single-pass iterables. The constructor validates and
copies the same logical elements, even when an element spans several bytes. The workloads compare exact conflict counts and
decisions to full scanning, and decisions to early-exit scanning, at every one of the 24,000 workload edits.

## Result and interpretation

The full-scan control counts every edge in two passes, horizontal then vertical.
The early-exit control uses the same order but stops on the first violation.
Both operate on the same materialized vector, updated between queries. The
cache's total includes its initial scan. The totals count edge checks. The per-edit win columns compare only update and early-exit checks, excluding setup. There are no time or memory measurements. The selector byte count excludes object overhead.

| Side 64, 2,000 explicit edits (seed 20261130) | Full scan | Early exit | Cache, including setup |
|---|---:|---:|---:|
| Checkerboard-side edits, all decisions true | 16,128,000 | 16,128,000 | 15,953 |
| Boundary trace, 1,000 true and 1,000 false | 16,128,000 | 12,096,000 | 14,997 |
| Uniform random initial bits and edits, all decisions false in this run | 16,128,000 | 6,206 | 15,947 |

For side at least two, the boundary workload alternates pairs of negative and positive decisions, starting negative. Other even-parity edits can introduce extra conflicts with the odd selector. A one-vertex grid has no boundary edge and always accepts. The cache is
attractive when exact repeated decisions rarely produce early conflicts and edits are known. Dense negative queries can make a simple
early-exit scan cheaper, so the result does not support replacing it
unconditionally. The next useful test is a crossover study varying conflict location, edit
batch size and number of queries, with initialization, actual latency and
process memory reported separately. For arbitrary full snapshots,
charge the cost of finding the edits or use a from-scratch evaluator.
