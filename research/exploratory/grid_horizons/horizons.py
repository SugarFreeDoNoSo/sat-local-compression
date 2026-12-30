#!/usr/bin/env python3
"""Independent finite-state refinement, vertex-cover balls and strip spot checks."""

import json
import sys
from fractions import Fraction
from functools import cache
from itertools import product
from pathlib import Path

if not __debug__:
    raise SystemExit("Do not disable assertions.")


class Graph:
    def __init__(self, vertices, edges):
        self.n = len(vertices)
        ind = {v: i for i, v in enumerate(vertices)}
        self.adj = [0] * self.n
        for a, b in edges:
            i, j = ind[a], ind[b]
            self.adj[i] |= 1 << j
            self.adj[j] |= 1 << i
        self.edges = {
            ((1 << i) | (1 << j))
            for i in range(self.n)
            for j in range(self.n)
            if self.adj[i] >> j & 1
        }

        @cache
        def tau(x):
            z = x
            while z:
                v = z & -z
                z ^= v
                neighbors = self.adj[v.bit_length() - 1] & x
                if neighbors:
                    w = neighbors & -neighbors
                    return 1 + min(tau(x ^ v), tau(x ^ w))
            return 0

        self.tau = tau


def board(cells):
    s = set(cells)
    return Graph(
        cells, ((a, b) for a in cells for b in [(a[0] + 1, a[1]), (a[0], a[1] + 1)] if b in s)
    )


def submasks(x):
    s = x
    while True:
        yield s
        if s == 0:
            return
        s = (s - 1) & x


def verify_horizons(a, b, old):
    g = board(list(product(range(a), range(b))))
    n = a * b
    m = 1 << n
    tau = [g.tau(x) for x in range(m)]
    counts = [tau.count(k) for k in range(max(tau) + 1)]
    volumes = [sum(counts[: i + 1]) for i in range(max(tau) + 1)]
    assert all(i * counts[i] <= (n - i + 1) * counts[i - 1] for i in range(1, len(counts)))
    mu = next(i for i, t in enumerate(volumes) if 2 * t >= m)
    d = max(z.bit_count() for z in g.adj)
    q = max(d, 2)
    prev = [0] * m
    k = [1]
    for h in range(1, (n + 1) // 2 + 1):
        # Deterministic transducer refinement, not a direct comparison of XOR rows.
        by_tuple = {}
        cur = []
        freq = []
        for x in range(m):
            vec = []
            for j in range(n):
                y = x ^ (1 << j)
                vec.append(2 * prev[y] + int(tau[y] == 0))
            cid = by_tuple.setdefault(tuple(vec), len(by_tuple))
            if cid == len(freq):
                freq.append(0)
            freq[cid] += 1
            cur.append(cid)
        k.append(len(freq))
        assert k[-1] <= min(m, volumes[min(h, len(volumes) - 1)] + 1)
        assert all(t > h - q or freq[cur[x]] == 1 for x, t in enumerate(tau))
        assert len({cur[x] for x, t in enumerate(tau) if t > h}) <= 1
        if h == 1:
            union = set()
            for x in range(m):
                if tau[x] == 0:
                    u = 0
                    for j in range(n):
                        if x >> j & 1:
                            u |= g.adj[j]
                    union.add(u)
            # In rectangles with both dimensions >= 2 there is no universal
            # vertex. Every vertex is the center of an induced length-two path.
            assert k[-1] == len(union) + n + len(g.edges) + 1
        prev = cur
    assert k[-2] < m and k[-1] == m
    if (a, b) in old:
        assert k == old[a, b]
    bstar = next(i for i, c in enumerate(k) if c > m // 2)
    assert mu <= bstar <= mu + q
    # A decoder sees only a copy of a saved state, plus the continuation.
    tests = 0
    for x in range(m):
        if tau[x]:
            continue
        for v, adj in enumerate(g.adj):
            u = (adj & -adj).bit_length() - 1
            cand = [(1 << u) | s for s in submasks(g.adj[u] ^ (1 << v))]
            assert all(1 <= c.bit_count() <= d for c in cand)
            assert any(tau[x ^ c] == 0 for c in cand) == (x >> v & 1 == 0)
            tests += 1
            if v >= b:
                t = v - b
                other = g.adj[t] ^ (1 << v)
                assert other < 1 << v
                assert (tau[x ^ ((1 << t) | (x & other))] == 0) == (x >> v & 1 == 0)
    return dict(
        shape=[a, b],
        independent=counts[0],
        distance_histogram=counts,
        median=mu,
        classes=k,
        first_full_bits=bstar,
        all_distinct=len(k) - 1,
        local_decoders=tests,
    )


def compare_extremal(row, col):
    cells = list(product(range(row), range(col)))
    g = board(cells)
    first = sum(1 << i for i, (a, b) in enumerate(cells) if (a + b) % 2 == 0)
    tested = 0
    # For each absent vertex v, add/remove one more vertex. The marginal of
    # v decreases on the same side of the bipartition and increases across it.
    for x in range(1 << len(cells)):
        rest = [1 << i for i in range(len(cells)) if not (x >> i & 1)]
        for j, v in enumerate(rest):
            for w in rest[j + 1 :]:
                delta = g.tau(x | w | v) + g.tau(x) - g.tau(x | w) - g.tau(x | v)
                if bool(first & v) == bool(first & w):
                    assert delta <= 0
                else:
                    assert delta >= 0
                tested += 1
    return tested


def finite2(k, right):
    core = list(product(range(2), range(k)))
    halo = [(1, -1)]
    if right >= 0:
        halo.append(((right - k) % 2, k))
    g = board(core + halo)
    # Enumerate original masks, explicitly retaining the halo vertices and
    # their edges. No row DP or use of adjusted Bernoulli probabilities.
    number = 1 << g.n
    avg = Fraction(sum(g.tau(x) for x in range(number)), number)
    return k - avg


def verify_sums(path):
    samples = 0
    bounds = {}
    for line in path.read_text().splitlines():
        row = {key: int(value) for key, value in (p.split("=") for p in line.split())}
        k, r = row["width"], row["right"]
        bounds[k, r] = [Fraction(row[z], row["den"]) for z in ("lo", "hi")]
        if k <= 7:
            assert finite2(k, r) == Fraction(2 * row["finite2ind"], row["den"])
            samples += 1
    intervals = []
    for k in range(2, 11):
        now = bounds[k + 1, -1]
        prev = bounds[k, -1]
        same = bounds[k, 0]
        opposite = bounds[k, 1]
        lo = now[0] - prev[1] + same[0] - opposite[1]
        hi = now[1] - prev[0] + opposite[1] - same[0]
        assert lo <= hi
        intervals.append([k, str(lo), str(hi), float(lo), float(hi)])
    assert intervals[-1][1:3] == ["223997351/1073741824", "898083055/4294967296"]
    return dict(two_row_ghost_cases=samples, intervals=intervals)


def main():
    ev = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parent / "expected"
    old = {
        (r["rows"], r["cols"]): r["classes_by_horizon"]
        for r in json.loads((ev / "profiles.json").read_text())["rectangles"]
    }
    cases = [verify_horizons(a, b, old) for a in range(2, 5) for b in range(a, 9) if a * b <= 16]
    print(
        json.dumps(
            dict(
                cases=cases,
                independent_decoding_tests=sum(c["local_decoders"] for c in cases),
                pairwise_cover_checks=compare_extremal(4, 4),
                certificates=verify_sums(ev / "sandwich.txt"),
            ),
            indent=2,
        )
    )


if __name__ == "__main__":
    main()
