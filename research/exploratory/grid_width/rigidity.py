#!/usr/bin/env python3
"""Construct and check the two obstructions in the square-grid width argument.

All cells are read (1) or unread (0). Columns increase to the right. A
"crossing" means a change between adjacent cells in one row (or column).
Independent, standalone, deterministic checks. No SAT solver required.
"""

import json
import random
from itertools import product

from grid_widths import Grid, fib

if not __debug__:
    raise SystemExit("Run with assertions.")


def transitions(line):
    return [(j, line[j]) for j in range(len(line) - 1) if line[j] != line[j + 1]]


def compatible(p, q):
    return p[0] != q[0] or p[1] == q[1]


def choice(lists):
    prev = {p: [p] for p in lists[0]}
    for row in lists[1:]:
        found = {}
        for u in row:
            for v, path in prev.items():
                if compatible(u, v):
                    found[u] = path + [u]
                    break
        prev = found
    return next(iter(prev.values()), None)


def obstruction(lists):
    n = len(lists)
    assert all(lists) and choice(lists) is None
    for size in range(2, n + 1):
        for lo in range(n - size + 1):
            part = lists[lo : lo + size]
            if choice(part) is not None:
                continue
            assert [len(row) for row in part] == [1] + [2] * (size - 2) + [1]
            # The previous choice forces the opposite crossing in the next
            # row to be discarded. Every last choice is thereby lost.
            p = part[0][0]
            forced = [p[0]]
            for i, row in enumerate(part[1:], 1):
                q = (p[0], 1 - p[1])
                assert q in row
                rest = [x for x in row if x != q]
                if not rest:
                    assert i == size - 1
                else:
                    assert len(rest) == 1
                    (p,) = rest
                    forced.append(p[0])
            return lo, size, forced
    raise AssertionError


def normalize(a):
    """After reflections the distinguished bits of the core are on the diagonal."""
    n = len(a)
    I, k, c = obstruction(list(map(transitions, a)))
    J, h, b = obstruction(list(map(transitions, zip(*a))))
    assert (
        k == h
        and sorted(c) == list(range(J, J + k - 1))
        and sorted(b) == list(range(I, I + k - 1))
    )
    if c[0] != J:
        a = [row[::-1] for row in a]
        J = n - J - k
    x = a[I][J]
    for i, j in product(range(n), repeat=2):
        if I <= i < I + k or J <= j < J + k:
            u = max(0, min(i - I, k - 1))
            v = max(0, min(j - J, k - 1))
            assert a[i][j] == (x if u == v else 1 - x)
    return a, I, J, k


def diagonal(k):
    d = [1, 1, 2]
    while len(d) <= k:
        d.append(2 * d[-1] - d[-2] + d[-3])
    return d[k]


def diagonal_direct(k):
    words = set()
    for s in range(1 << k):
        words.add((s | s >> 1) & ((1 << max(k - 1, 0)) - 1))
    unions = {s | s << 1 for s in range(1 << max(k - 1, 0))}
    assert len(words) == len(unions) == diagonal(k)


def expressions(k, d):
    assert k >= 2 and d >= 1
    estimate = diagonal(k) + 2 * diagonal(k - 1) + (fib(d + 2) ** 2 - 3) * diagonal(k - 2)
    assert estimate >= fib(k + d + 2)
    return estimate


def words(length):
    return [u for u in range(1 << length) if not u & (u >> 1)]


def check_arms(a, I, J, k, g):
    n = len(a)

    # Top, bottom, left and right. Each pair is in the order read, unread.
    def orient(v, w):
        i, j = divmod(v, n)
        l, t = divmod(w, n)
        assert a[i][j] != a[l][t]
        return (v, w) if a[i][j] else (w, v)

    def horizontal(rows, j):
        return [orient(i * n + j, i * n + j + 1) for i in rows]

    def vertical(cols, i):
        return [orient(i * n + j, (i + 1) * n + j) for j in cols]

    arms = [
        horizontal(range(I), J),
        horizontal(range(I + k, n), J + k - 2),
        vertical(range(J), I),
        vertical(range(J + k, n), I + k - 2),
    ]

    def smaller(lo, hi):
        return [n * (I + i) + J + j for i, j in product(range(lo, hi), repeat=2)]

    allcore = smaller(0, k)
    arm_marker = 0
    for aidx, arm in enumerate(arms):
        for ridx, (r, u) in enumerate(arm):
            arm_marker |= 1 << u
            assert g.adj[r] >> u & 1
            assert not any(g.adj[v] >> u & 1 and a[v // n][v % n] for v in allcore)
            for bidx, other in enumerate(arms):
                for lidx, (v, w) in enumerate(other):
                    assert (g.adj[r] >> w & 1) == int((aidx, ridx) == (bidx, lidx))
                    assert (g.adj[r] >> v & 1) == int(aidx == bidx and abs(ridx - lidx) == 1)
    choices = list(map(lambda arm: words(len(arm)), arms))
    seen = set()
    total = 0
    for masks in product(*choices):
        chosen = [t for t, m in enumerate(masks) if m]
        if len(chosen) == 0:
            inner = allcore
            l = k
        elif len(chosen) == 1:
            inner = smaller(1, k) if chosen[0] in (0, 2) else smaller(0, k - 1)
            l = k - 1
        else:
            inner = smaller(1, k - 1)
            l = k - 2
        blocking = 0
        for idx, m in enumerate(masks):
            for j, (v, w) in enumerate(arms[idx]):
                if m >> j & 1:
                    assert not any(g.adj[v] >> z & 1 for z in inner)
                    blocking |= g.adj[v]
        assert blocking & arm_marker not in seen
        seen.add(blocking & arm_marker)
        total += diagonal(l)
    if k < n:
        assert len(seen) >= fib(n - k + 2) ** 2
        assert total >= expressions(k, n - k)
    return total


def exhaustive(n):
    g = Grid(n, n)
    mixed = rigid = small = full = 0
    minima = {}
    for s in range(1 << (n * n)):
        if any((s & m) in (0, m) for m in g.masks):
            continue
        mixed += 1
        a = [[s >> (i * n + j) & 1 for j in range(n)] for i in range(n)]
        by_row = [transitions(row) for row in a]
        by_col = [transitions(col) for col in zip(*a)]
        if choice(by_row) is None and choice(by_col) is None:
            rigid += 1
            A, I, J, k = normalize(a)
            expected = check_arms(A, I, J, k, g)
            if k == n:
                full += 1
        else:
            k = 0
            expected = fib(n + 2)
        live = len(g.live(s))
        assert live >= expected
        minima[k] = min(live, minima.get(k, live))
        if live < fib(n + 2):
            assert k == n
            small += 1
    return dict(
        side=n,
        all_cuts=1 << (n * n),
        all_mixed=mixed,
        obstructed_both=rigid,
        min_live_by_core_zero_if_compatible=minima,
        full_diagonals=full,
        live_below_fibonacci=small,
    )


def synthetic(maxn):
    rnd = random.Random(19312)
    count = 0
    for n in range(2, maxn + 1):
        g = Grid(n, n)
        for k in range(2, n + 1):
            for I, J, x, reflect in product(
                range(n - k + 1), range(n - k + 1), range(2), range(2)
            ):
                a = [[rnd.getrandbits(1) for _ in range(n)] for _ in range(n)]
                for i in range(n):
                    for j in range(n):
                        if I <= i < I + k or J <= j < J + k:
                            u = max(0, min(i - I, k - 1))
                            v = max(0, min(j - J, k - 1))
                            a[i][j] = x if u == v else 1 - x
                if reflect:
                    a = [row[::-1] for row in a]
                A, P, Q, h = normalize(a)
                assert h == k
                if n <= 7:
                    check_arms(A, P, Q, h, g)
                count += 1
    return count


def main():
    for k in range(19):
        diagonal_direct(k)
    for k, d in product(range(2, 160), range(1, 160)):
        expressions(k, d)
    results = [exhaustive(n) for n in range(2, 5)]
    print(
        json.dumps(
            dict(
                exhaustive=results,
                diagonal_direct_through=18,
                inequality_pairs=158 * 159,
                synthetic_through=12,
                synthetic=synthetic(12),
                arm_masks_checked_through=7,
                diagonal_counts=[diagonal(k) for k in range(13)],
            ),
            indent=2,
        )
    )


if __name__ == "__main__":
    main()
