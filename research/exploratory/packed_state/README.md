# Packed square-grid state under explicit flips

S01 is a proposal awaiting independent review. The [research appendix](../../../paper/sections/09-packed.tex)
states the word operations, accessible bits and reduction to a decision
tree. The [Lean note](../../../formal/README.md) gives the exact scope
of the divisibility proof. Hagerup's matched barrier and earlier work on
initializable arrays are discussed in [the literature notes](../../../docs/literature.md).

## Contract

The fixed side r is passed externally. The persistent object is exactly
a packed `bytearray` of ceil((r²+1)/8) bytes, with at most seven ignored
high padding bits. The Python object's allocator, interpreter and execution
time are outside the logical word-RAM claim. The simulator rebuilds layout
information from r on every call. Optional test statistics never feed the
state transition. There is no cache of the original input or lookup table
whose size grows with the grid.

Only states from `initialize`, `zeros`, successful flips or exact copies of
those bytes for the same side are supported. This is an internal encoding.
There is no guarantee for corrupt states. The public mutator rejects a
multibyte array, a view or an immutable object, even at matching element
count. Initialization consumes exactly r² integer or Boolean bits. A flip
uses a zero-based row-major integer index. A witness is an occupied edge
given by its two row-major indices, or `None`.

```python
from research.exploratory.packed_state import packed_grid as packed

r = 306
state = packed.initialize(r, (int(i == 0) for i in range(r*r)))
assert packed.flip(r, state, 1) is False
assert packed.witness(r, state) == (0, 1)
state = bytearray(bytes(state))
assert packed.flip(r, state, 0) is True
assert packed.witness(r, state) is None
```

Small sides use a scan when r is below 18 times the bit length of r².
This finite exception makes constants large. In the recoded regime an
accepted segment still carries compressed nonzero data. Mutual pointers
distinguish real matches from plausible addresses in an arbitrary raw word.

## Tests and reproduction

From the repository root with Python 3.11 or later, run

```sh
python3 -m unittest discover -s research/exploratory/packed_state -v
make packed
```

The first command checks domains, restarts, padding and the 305/306 boundary.
The second compares all three expected reports byte for byte. Use
`python3 research/exploratory/packed_state/replay.py --write` to regenerate
the reports. Reassess pins and claim scope after any intentional change.

- `packed_cases.py` tests 4,674 flips across all masks through side three,
  then 82,339 flips with fixed seed 20261230 on sides 306, 307, 684, 685
  and 1200. These include transitions into and out of the zero barrier,
  false address candidates, all five edge layouts, restarts, both directions
  across boundaries, and comparisons against independent row masks.
- `barrier.py` enumerates status vectors through seven synthetic cells,
  every allowed matching and every update to one, two or three statuses.
  It compares with a scalar encoder and uses two sample payloads per cell
  and status. This exercises 111,824 rewrites. It does not enumerate all
  possible payloads.
- `probes.py` minimizes ordinary decision-tree depth on all 65,814 truth
  tables through four bits, grouped by the number of positive inputs.
  The one-question optimum does not supply one common dynamic encoding.

Finite tests do not establish a word-RAM upper bound. In particular, no
conversion to a fixed-position grid cache, general circuit lower bound or
real-time Python guarantee is claimed.
