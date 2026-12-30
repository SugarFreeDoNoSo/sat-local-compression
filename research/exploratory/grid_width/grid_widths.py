#!/usr/bin/env python3
"""Test every cut in the selected rectangles. Separate from the project optimizers."""

import json
from itertools import combinations
from math import isqrt

if not __debug__:
    raise SystemExit("Use Python with assertions.")


def fib(n):
    a, b = 0, 1
    for i in range(n):
        a, b = b, a + b
    return a


class Grid:
    def __init__(self, h, w):
        assert 2 <= h <= w
        self.h, self.w, self.n = h, w, h * w
        self.all = (1 << self.n) - 1
        self.r = [list(range(i * w, (i + 1) * w)) for i in range(h)]
        self.c = list(map(list, zip(*self.r)))
        self.adj = [0] * self.n
        self.edges = []
        for i, j in combinations(range(self.n), 2):
            if abs(i // w - j // w) + abs(i % w - j % w) == 1:
                self.adj[i] |= 1 << j
                self.adj[j] |= 1 << i
                self.edges.append((1 << i) | (1 << j))
        self.lines = self.r + self.c
        self.masks = [sum(1 << i for i in line) for line in self.lines]

    def live(self, s):
        front = [i for i, b in enumerate(self.adj) if s >> i & 1 and b & ~s]
        got = set()

        def visit(k, selected, forbidden):
            if k == len(front):
                got.add(forbidden & ~s)
                return
            i = front[k]
            visit(k + 1, selected, forbidden)
            if not self.adj[i] & selected:
                visit(k + 1, selected | 1 << i, forbidden | self.adj[i])

        visit(0, 0, 0)
        return got

    def brute(self, s):
        # Complete row functions as sets of accepting suffix assignments.
        rows = {}
        for x in range(self.all + 1):
            key = x & s
            out = rows.setdefault(key, set())
            if all(x & e != e for e in self.edges):
                out.add(x & ~s)
        return len({frozenset(v) for v in rows.values()})

    def check_cut_profile(self, s, live):
        # Read/unread monochromatic lines are treated symmetrically.
        pure_rows = [i for i, line in enumerate(self.masks[: self.h]) if s & line in (0, line)]
        pure_cols = [j for j, line in enumerate(self.masks[self.h :]) if s & line in (0, line)]
        rows, cols = self.h - len(pure_rows), self.w - len(pure_cols)
        t = min(s.bit_count(), self.n - s.bit_count())
        k = min(self.h, 1 + isqrt(t - 1) if t else 0)
        if pure_rows and pure_cols:
            assert t <= rows * cols
        assert k <= max(rows, cols)
        alternate = 1 << ((self.w + 1) // 2)
        assert len(live) >= min(fib(k + 2), alternate)
        if not pure_rows and not pure_cols:
            # A private witness per alternate column.
            selected = []
            for lane in self.c[::2]:
                x, y = next((i, j) for i, j in zip(lane, lane[1:]) if (s >> i ^ s >> j) & 1)
                selected.append((x, y) if s >> x & 1 else (y, x))
            assert len(live) >= alternate
            assert all(
                (self.adj[x] >> y & 1) == int(i == j)
                for i, (x, _) in enumerate(selected)
                for j, (_, y) in enumerate(selected)
            )
            assert all(not (self.adj[x] >> u & 1) for x, _ in selected for u, _ in selected)
            return
        if pure_rows and (not pure_cols or cols >= rows):
            index = pure_rows[0]
            lanes = self.c
        else:
            index = pure_cols[0]
            lanes = self.r
        chosen = []
        for lane in lanes:
            changes = [v for v in range(len(lane)) if (s >> lane[v] ^ s >> lane[index]) & 1]
            if not changes:
                continue
            pos = min(changes, key=lambda v: abs(v - index))
            x, y = lane[pos], lane[pos + 1 if pos < index else pos - 1]
            chosen.append((x, y) if s >> x & 1 else (y, x))
        assert len(chosen) >= k
        if pure_rows and pure_cols:
            assert len(chosen) == max(rows, cols)
        assert len(live) >= fib(len(chosen) + 2)
        for i, (x, y) in enumerate(chosen):
            assert (s >> x) & 1 and not (s >> y) & 1 and (self.adj[x] >> y) & 1
            for j, (u, v) in enumerate(chosen):
                if self.adj[x] >> u & 1:
                    assert abs(i - j) == 1
                if i != j and self.adj[u] >> y & 1:
                    assert abs(i - j) == 1 and not (self.adj[x] >> v & 1)

    def first_line(self, s, live):
        # Characterize read sets that can occur at the first completed line.
        ready = [i for i, m in enumerate(self.masks) if m & s == m]
        if not ready or len(ready) > 2:
            return None
        if len(ready) == 2 and not (self.masks[ready[0]] & self.masks[ready[1]]):
            return None
        h, w = self.h, self.w
        base = ready[0]
        cross = self.c if base < h else self.r
        index = base if base < h else base - h
        pairs = []
        for lane in cross:
            if all(s >> v & 1 for v in lane):
                continue
            j = min(
                (k for k, v in enumerate(lane) if not s >> v & 1), key=lambda k: abs(k - index)
            )
            i = j - 1 if j > index else j + 1
            a, b = lane[i], lane[j]
            assert s >> a & 1 and not s >> b & 1 and self.adj[a] >> b & 1
            pairs.append((a, b, abs(i - index)))
        k = len(pairs)
        assert k >= h - int(h == w and len(ready) == 2)
        for i, (a, b, ht) in enumerate(pairs):
            for j, (u, v, other) in enumerate(pairs):
                if self.adj[u] >> a & 1:
                    assert abs(i - j) == 1
                if i != j and self.adj[u] >> b & 1:
                    assert abs(i - j) == 1 and other == ht + 1
        sig = set()
        for mask in range(1 << k):
            if mask & (mask >> 1):
                continue
            blocked = 0
            selected = 0
            for j, (a, b, ht) in enumerate(pairs):
                if (mask >> j) & 1:
                    assert not (self.adj[a] & selected)
                    selected |= 1 << a
                    blocked |= self.adj[a]
            sig.add(blocked & ~s)
        assert len(sig) == fib(k + 2) and sig <= live
        return len(ready)

    def middle(self, s, live):
        if self.h != self.w or s.bit_count() != self.n // 2:
            return None
        h = self.h
        groups = []
        for lines in (self.r, self.c):
            edges = []
            for i, line in enumerate(lines):
                for a, b in zip(line, line[1:]):
                    if (s >> a ^ s >> b) & 1:
                        edges.append((i, a, b))
                        break
            groups.append(edges)
        mixed = max(groups, key=len)
        assert len(mixed) ** 2 >= self.n // 2
        pack = mixed[::2]
        q = len(pack)
        chosen = sum((1 << a) | (1 << b) for _, a, b in pack)
        assert sum(e & chosen == e for e in self.edges) == q
        assert len(live) >= 1 << q
        c = sum((e & s).bit_count() == 1 for e in self.edges)
        assert c >= h
        return q, c

    def exact(self):
        # Given an integer threshold w, retain every reachable read set.
        # A complete read set is reachable iff some ordering has peak <= w.
        widths = []
        live_min = [1 << self.n] * (self.n + 1)
        first = [0, 0]
        qmin = cmin = self.n + 1
        midcuts = 0
        for s in range(1 << self.n):
            live = self.live(s)
            self.check_cut_profile(s, live)
            count = len(live) + any(e & s == e for e in self.edges)
            widths.append(count)
            if self.n <= 9:
                assert count == self.brute(s)
            live_min[s.bit_count()] = min(live_min[s.bit_count()], len(live))
            k = self.first_line(s, live)
            if k:
                first[k - 1] += 1
            mid = self.middle(s, live)
            if mid:
                midcuts += 1
                qmin = min(qmin, mid[0])
                cmin = min(cmin, mid[1])
        # Row-major with the short side as lane count: walk down columns.
        path = [0]
        for line in self.c:
            for i in line:
                path.append(path[-1] | 1 << i)
        upper = max(widths[s] for s in path)
        assert upper == fib(self.h + 2) + 1

        def feasible(t):
            prev = {0}
            for k in range(self.n):
                nxt = set()
                for s in prev:
                    u = self.all ^ s
                    while u:
                        bit = u & -u
                        u -= bit
                        if widths[s | bit] <= t:
                            nxt.add(s | bit)
                if not nxt:
                    return False
                prev = nxt
            return True

        optimum = next(w for w in range(1, upper + 1) if feasible(w))
        assert optimum == (3 if self.h == self.w == 2 else fib(self.h + 2) + 1)
        return dict(
            h=self.h,
            w=self.w,
            cuts=1 << self.n,
            optimum=optimum,
            row_major=upper,
            first_line_single=first[0],
            first_line_simultaneous=first[1],
            minima_live_by_size=live_min,
            middle_count=midcuts,
            min_middle_matching_found=qmin if midcuts else None,
            min_middle_cut_edges=cmin if midcuts else None,
        )


def main():
    data = [
        Grid(a, b).exact()
        for a, b in [
            (2, 2),
            (2, 3),
            (2, 4),
            (2, 5),
            (2, 6),
            (2, 7),
            (2, 8),
            (3, 3),
            (3, 4),
            (3, 5),
            (4, 4),
        ]
    ]
    print(
        json.dumps(
            dict(
                total_cuts=sum(d["cuts"] for d in data),
                completed_line_cuts=sum(
                    d["first_line_single"] + d["first_line_simultaneous"] for d in data
                ),
                families=data,
            ),
            indent=2,
        )
    )


if __name__ == "__main__":
    main()
