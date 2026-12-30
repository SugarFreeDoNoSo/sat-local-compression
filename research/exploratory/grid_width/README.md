# Two grid-width proposals under review

Use a total layered diagram for the open rectangular grid predicate
that accepts independent sets. One selector is read at each step,
with a common fixed order for all inputs. Count a rejecting residual
in a layer whenever some prefix is already invalid. The live count
alone is the number of different unread-neighborhood unions arising
from independent read sets. There is no dynamic update promise here.

- **G01** proposes minimum peak width 3 at 2 by 2 and F_(a+2) + 1
  otherwise, with 2 ≤ a ≤ b and F_0 = 0, F_1 = 1.
- **G02** proposes at least min(F_(k+2), 2^ceil(b/2)) live signatures
  for every cut. Put k = min(a, ceil(sqrt(t))) with t the smaller
  color count. Either color can be the smaller one.

See the [proposed proofs](../../../paper/sections/10-grid-width.tex),
[formal boundaries](../../../formal/README.md) and
[prior work](../../../docs/literature.md). No novelty or general SAT
lower bound is claimed. Both proposals need independent review.

## Replay

From the repository root on Linux with Python 3.11+ and GNU C++17

```sh
make widths
python3 research/exploratory/grid_width/replay.py --check
```

These are the same check. Executables are compiled into a temporary
directory. The wrapper compares all five outputs byte for byte with
`expected/` after cross-checking the methods. The explicit option
`--write` replaces them and is used by `make experiments`.
Assertions are required. No Python dependencies or network access are
needed. On the initial verification one core took about 30 seconds.

## What is checked

1. [grid_widths.py](grid_widths.py) visits all 190,288 read sets on
   2 by 2 through 2 by 8, 3 by 3 through 3 by 5, and 4 by 4. It
   counts independent frontier signatures plus rejection, compares
   with full suffix truth tables at up to nine sites and searches
   over all orderings by subset reachability. It checks the G02
   construction and the first-completion counts on 60,668 eligible
   cuts. The field `row_major` denotes the sweep after orienting
   the short side along a line. In the stored arrays it traverses columns.
2. [rigidity.py](rigidity.py) builds minimal incompatible intervals in
   both directions on every fully mixed square through side four.
   It also checks the diagonal union count through 18, the arithmetic
   on 25,122 pairs, and 6,864 constructed diagonal extensions through
   side 12 (arm masks through side seven). The constructed cases
   use seed 19312. They do not exhaust those larger boards.
3. [mixed_square.cpp](mixed_square.cpp) independently scans all binary
   colorings on squares through side five. It searches directly for
   diagonal patterns and enumerates live signatures up to the target
   for every fully mixed cut, including 17,633,670 such cuts at side five.
   The four full diagonals or complements for each side 3 through 5
   show why a fully mixed cut alone cannot justify the peak bound.
4. [square_threshold.cpp](square_threshold.cpp) checks squares with sides
   2 through 7. It keeps orbits of reachable sets under just the eight
   grid symmetries, extending by one site and retaining widths within
   a fixed threshold. Any extension of a rotated set rotates back to
   an extension of its representative. Early stopping above the threshold
   is exact for this decision. A selected site adding no forbidden
   neighbor can be skipped, since omitting it permits all its possible
   continuations. The search records layer counts rather than a
   machine-checked proof object.

| Side | Sweep | Threshold tested | First empty layer | Minimum peak |
| --- | --- | --- | --- | --- |
| 2 | 4 | 3 | reachable | 3 |
| 3 | 6 | 5 | 4 | 6 |
| 4 | 9 | 8 | 7 | 9 |
| 5 | 14 | 13 | 11 | 14 |
| 6 | 22 | 21 | 15 | 22 |
| 7 | 35 | 34 | 21 | 35 |

For side two the C++ decision gives only an upper bound of three.
The full Python optimization supplies the lower bound. For sides three
through seven the obstruction one below the sweep and the sweep itself
bracket the exact integer optimum. This evidence stops at side seven.
Separately, [the Lean modules](../../../formal/README.md) prove the
ordered cut bound and the exact peak at 2 by 2 and for 2 ≤ a < b.
On larger squares the simultaneous-completion lower bound is still a
manuscript argument. All statements require independent review.
The layered count does not transfer to reduced OBDD size or unrestricted
circuits.
