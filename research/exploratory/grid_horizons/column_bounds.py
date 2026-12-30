#!/usr/bin/env python3
"""Check the all-first-color exposure and compute finite integer envelopes."""

import json
import sys
from fractions import Fraction
from math import ceil, floor
from pathlib import Path

if not __debug__:
    raise SystemExit("Enable assertions")


def check(h, w):
    assert h >= 2 and not h % 2 and w >= 4
    m = h * w
    adjacency = []
    for u in range(m):
        i, j = divmod(u, w)
        adjacency.append(sum(1 << v for v in range(m) if abs(i - v // w) + abs(j - v % w) == 1))
    # Matching recurrence allows an unmatched vertex. Cover recurrence
    # branches on either endpoint of a fixed live edge. Compare for every mask.
    size = 1 << m
    mm = bytearray(size)
    cover = bytearray(size)
    for x in range(1, size):
        v = x & -x
        neighbors = x & adjacency[v.bit_length() - 1]
        y = x ^ v
        z = mm[y]
        if neighbors:
            cover[x] = 1 + min(cover[y], cover[x ^ (neighbors & -neighbors)])
        else:
            cover[x] = cover[y]
        while neighbors:
            u = neighbors & -neighbors
            z = max(z, 1 + mm[y ^ u])
            neighbors ^= u
        mm[x] = z
    assert mm == cover
    A = sum(1 << v for v in range(m) if (v % w + v // w) % 2 == 0)
    B = (size - 1) ^ A
    C = [sum(1 << (j + i * w) for i in range(h)) for j in range(w)]
    # Full board before adding the B vertices of column c.
    rows = []
    tests = 0
    for c in range(2, w - 1):
        before = A | (B & sum(C[:c]))
        after = before | C[c]
        exact = [mm[x & after] - mm[x & before] for x in range(size)]
        prevLo = prevHi = None
        for k in range(1, c):
            core = sum(C[c - k : c])
            # Strip values before and after the change, omitting the isolated
            # columns. The only varying choice is the left halo color.
            halo = C[c - k - 1]
            leftB = halo & B
            leftA = halo & A
            pre = core | (C[c] & A)
            post = core | C[c] | (C[c + 1] & A)
            l0, l1 = pre | leftB, post | leftB
            u0, u1 = pre | leftA, post | leftA
            low = [mm[x & l1] - mm[x & l0] for x in range(size)]
            high = [mm[x & u1] - mm[x & u0] for x in range(size)]
            # Check that removing precisely the indicated isolated vertices
            # leaves cover number unchanged. These comparisons are pointwise.
            early = sum(C[: c - k])
            for y, z in [
                (before & ~(early & A), l0),
                (after & ~(early & A), l1),
                (before & ~(early & B), u0),
                (after & ~(early & B), u1),
            ]:
                assert z & ~y == 0
                omitted = y & ~z
                while omitted:
                    v = omitted & -omitted
                    assert adjacency[v.bit_length() - 1] & y == 0
                    omitted ^= v
            if prevLo is None:
                assert all(a <= t <= b for a, t, b in zip(low, exact, high))
            else:
                assert all(
                    l <= a <= t <= b <= u
                    for l, a, t, b, u in zip(prevLo, low, exact, high, prevHi)
                )
            prevLo, prevHi = low, high

            # Check each expected slope by a separate direct enumeration of
            # the four halo strips, now in canonical colors and columns.
            def strip(j, left):
                shape = (C[0] & left) | sum(C[1 : j + 1]) | (C[j + 1] & A)
                count = 0
                x = shape
                while x:
                    count += mm[x]
                    x = (x - 1) & shape
                return Fraction(count, h * (1 << shape.bit_count()))

            lo = strip(k + 1, B) - strip(k, B)
            hi = strip(k + 1, A) - strip(k, A)
            assert lo == Fraction(sum(low), h * size) and hi == Fraction(sum(high), h * size)
            rows.append([c, k, str(lo), str(Fraction(sum(exact), h * size)), str(hi)])
            tests += size
    return dict(height=h, width=w, masks=size, pointwise_margins=tests, checks=rows)


def envelope(path):
    vals = {}
    for line in (path / "sandwich.txt").read_text().splitlines():
        row = {k: int(v) for k, v in [z.split("=") for z in line.split()]}
        vals[row["width"], row["right"]] = row["lo"], row["hi"]
        assert row["den"] == 1 << 33
    old = []
    new = []
    g = 1 << 33
    for k in range(2, 11):
        u, U = vals[k, -1]
        v, V = vals[k + 1, -1]
        p, P = vals[k, 0]
        q, Q = vals[k, 1]
        a, A = vals[k + 1, 0]
        b, B = vals[k + 1, 1]
        old.append([v - U + p - Q, V - u + Q - p])
        low, high = b - Q, A - p
        assert 0 < low <= high < g
        assert old[-1][0] <= low and high <= old[-1][1]
        if new:
            assert new[-1][0] <= low <= high <= new[-1][1]
        new.append([low, high])
    assert new[-1] == [1793586917, 1794557874]
    # 1 + 18/25 + (18/25)^2/2 + (18/25)^3/6 > 2, so 3/5
    # is a rigorous replacement for sqrt(ln(2)/2).
    t = Fraction(18, 25)
    assert 1 + t + t * t / 2 + t * t * t / 6 > 2
    lo, hi = (Fraction(z, g) for z in new[-1])
    finite = []
    for r in (2, 3, 4, 8, 16, 32, 64, 128, 256, 512, 1024, 10_000, 1_000_000):
        lower = max(1, ceil(lo * r * r - Fraction(11 * r, 10)))
        upper = min((r * r + 1) // 2, floor(hi * r * r + Fraction(3 * r, 5)) + 4)
        assert lower <= upper
        finite.append(dict(side=r, lower_B=lower, upper_B=upper))
    return dict(denominator=g, first_width=2, old=old, all_first_color=new, finite=finite)


def main():
    root = (
        Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parent / "expected"
    )
    cases = [check(*shape) for shape in [(2, 8), (4, 4), (4, 5)]]
    print(
        json.dumps(
            dict(
                cases=cases,
                masks=sum(a["masks"] for a in cases),
                comparisons=sum(a["pointwise_margins"] for a in cases),
                bounds=envelope(root),
            ),
            indent=2,
            sort_keys=True,
        )
    )


if __name__ == "__main__":
    main()
