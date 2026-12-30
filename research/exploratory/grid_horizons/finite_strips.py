#!/usr/bin/env python3
"""Exact finite-height strip bounds, without floating-point probabilities."""

import json
from collections import defaultdict
from fractions import Fraction as F
from itertools import product
from math import ceil, floor, isqrt

from horizons import board

if not __debug__:
    raise SystemExit("Enable assertions")
HEIGHTS = (2, 4, 6, 8, 16, 32, 64, 128)


def strips(w):
    # Retain every submask of the row with no adjacent bits. Explicitly
    # enumerate the two exterior Bernoulli bits, even for an absent halo.
    R = 1 << w
    masks = [z for z in range(R) if not z & (z >> 1)]
    feasible = [[i for i, v in enumerate(masks) if not v & ~z] for z in range(R)]
    weights = []
    for color in (-1, 0, 1):
        both = []
        for phase in (0, 1):
            freq = [0] * R
            for extended in range(4 * R):
                x = (extended >> 1) & (R - 1)
                if phase and extended & 1:
                    x &= ~1
                if color == (phase + w) % 2 and extended & (R << 1):
                    x &= ~(R >> 1)
                freq[x] += 1
            assert sum(freq) == 4 * R
            both.append(freq)
        weights.append(both)
    # Build a single closed graph with six multiplicity vectors. No
    # certificates or asymptotic potentials are required for this calculation.
    empty = bytes(len(masks))
    ids = {empty: 0}
    queue = [empty]
    graph = []
    for state in queue:
        potential = [v.bit_count() - a for v, a in zip(masks, state)]
        best = [max(potential[i] for i in feasible[z]) for z in range(R)]
        dest = []
        for z in range(R):
            key = bytes(best[z] - best[z & ~p] for p in masks)
            if key not in ids:
                ids[key] = len(ids)
                queue.append(key)
            dest.append(ids[key])
        row = []
        for c in range(3):
            pair = []
            for phase in (0, 1):
                weight = weights[c][phase]
                counts = defaultdict(int)
                for j, x in zip(dest, weight):
                    counts[j] += x
                pair.append((sum(a * b for a, b in zip(best, weight)), tuple(counts.items())))
            row.append(pair)
        graph.append(row)
    out = {}
    for c in range(3):
        v = [0] * len(graph)
        denom = 1
        # Even heights have a phase-1 final row. Grow the computation
        # backwards, alternating phases 1,0,1,0. All numerators are exact.
        for height in range(1, max(HEIGHTS) + 1):
            nxt = []
            for row in graph:
                gain, ns = row[c][height % 2]
                nxt.append(gain * denom + sum(a * v[i] for i, a in ns))
            v = nxt
            denom *= 4 * R
            if height in HEIGHTS:
                out[height, w, c - 1] = F(height * w, 2) - F(v[0], denom)
    return out, len(graph)


def direct(h, w, halo=None):
    # Includes the original two exterior columns in the graph, not a
    # conditional deletion. Only called on small independent cross-checks.
    cells = list(product(range(h), range(w)))
    if halo is not None:
        cells.extend((i, -1) for i in range(h) if (i - 1) % 2 == 0)
        if halo >= 0:
            cells.extend((i, w) for i in range(h) if (i + w) % 2 == halo)
    g = board(cells)
    return F(sum(g.tau(x) for x in range(1 << g.n)), 1 << g.n)


def bound(data, h, w, k):
    assert w >= k + 2 and h % 2 == 0
    U = data[h, k + 1, -1]

    def endpoint(c):
        shift = data[h, k, c]
        return 2 * U - shift + (w - k - 2) * (data[h, k + 1, c] - shift)

    return endpoint(1), endpoint(0)


def ceil_sqrt(f):
    # A rational ceiling to a millionth. Check both adjacent inequalities.
    scale = 10**6
    n = isqrt(f.numerator * scale * scale // f.denominator)
    if F(n, scale) ** 2 < f:
        n += 1
    assert F(n - 1, scale) ** 2 < f <= F(n, scale) ** 2
    return F(n, scale)


def output(h, k, lo, hi):
    rad = ceil_sqrt(hi)
    L = max(1, ceil(lo - rad))
    U = min(h * h // 2, floor(hi + rad) + 4)
    assert L <= U
    return dict(
        side=h,
        k=k,
        mean_lower=str(lo),
        mean_upper=str(hi),
        lower_floor_1e6=floor(lo * 10**6),
        upper_ceil_1e6=ceil(hi * 10**6),
        radius_ceiling_1e6=int(rad * 10**6),
        lower_B=L,
        upper_B=U,
    )


def check_one_column():
    """At width one both exterior leaves may face the same interior site."""
    # Phase one has two such permitted positions for like-colored boundaries.
    # Only one of the eight equally likely three-bit rows is available.
    available = sum(x and not left and not right for left, x, right in product(range(2), repeat=3))
    assert F(available, 8) == F(1, 8)
    table, _ = strips(1)
    assert table[2, 1, 0] == F(7, 16)
    for h in (2, 4, 6):
        for color in (-1, 0, 1):
            assert direct(h, 1, color) == table[h, 1, color]


def main():
    check_one_column()
    data = {}
    states = []
    for width in range(2, 9):
        table, n = strips(width)
        data.update(table)
        states.append([width, n])
    halos = 0
    for h, w in [(2, w) for w in range(2, 9)] + [(4, 2), (4, 3), (4, 4), (6, 2)]:
        for c in (-1, 0, 1):
            assert direct(h, w, c) == data[h, w, c]
            halos += 1
    direct_tests = 0
    for h, w in [(2, w) for w in range(4, 11)] + [(4, 4), (4, 5)]:
        expected = direct(h, w)
        last = (0, h * w)
        for k in range(2, min(7, w - 2) + 1):
            lo, hi = bound(data, h, w, k)
            assert last[0] <= lo <= expected <= hi <= last[1]
            last = lo, hi
            direct_tests += 1
    rows = []
    for h in HEIGHTS[1:]:
        last = (0, h * h)
        for k in range(2, min(7, h - 2) + 1):
            lo, hi = bound(data, h, h, k)
            assert last[0] <= lo <= hi <= last[1]
            last = lo, hi
        rows.append(output(h, k, *last))
    print(
        json.dumps(
            dict(
                halo_controls=halos,
                whole_board_controls=direct_tests,
                states=states,
                squares=rows,
            ),
            indent=2,
            sort_keys=True,
        )
    )


if __name__ == "__main__":
    main()
