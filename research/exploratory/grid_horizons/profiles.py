#!/usr/bin/env python3
"""Independent direct XOR rows and explicit witnesses for rectangles."""

import json
from itertools import combinations

if not __debug__:
    raise SystemExit("Enable assertions")


def grid(a, b):
    return [
        (i, j)
        for i, j in combinations(range(a * b), 2)
        if abs(i // b - j // b) + abs(i % b - j % b) == 1
    ]


def exact_profiles(a, b):
    # Build the XOR rows once. A zero shift requires two equal post-init flips.
    m = a * b
    n = 1 << m
    edges = [(1 << u) | (1 << v) for u, v in grid(a, b)]
    good = [x for x in range(n) if all(x & e != e for e in edges)]
    rows = [sum(1 << (x ^ y) for y in good) for x in range(n)]
    h = (m + 1) // 2
    profiles = [1]
    for r in range(1, h + 1):
        mask = sum(1 << k for k in range(n) if (k.bit_count() or 2) <= r)
        profiles.append(len({z & mask for z in rows}))
    assert profiles[-2] < n == profiles[-1]
    x = n - 1 - (1 | 2 | 1 << b)
    # The two rows differ in a bit iff the corresponding common continuation separates.
    different = rows[x] ^ rows[x ^ 1]
    first = min(k.bit_count() or 2 for k in range(n) if (different >> k) & 1)
    assert first == h
    return dict(
        rows=a,
        cols=b,
        horizon=h,
        corner_distance=first,
        classes_by_horizon=profiles,
        bits_by_horizon=[(k - 1).bit_length() for k in profiles],
        all_unordered_pairs=n * (n - 1) // 2,
    )


def corner_matching(a, b, along_row):
    # Match the rest after excluding a 2x2 corner, and in odd area one more
    # forced site. Coordinates are transposed if the exposed neighbor is below.
    if not along_row:
        a, b = b, a
    force = {(1, 1)}
    removed = {(0, 0), (0, 1), (1, 0), (1, 1)}
    pairs = []
    if a * b % 2 == 0:
        pairs.extend(((0, j), (1, j)) for j in range(2, b))
        if b % 2 == 0:
            pairs.extend(((i, j), (i, j + 1)) for i in range(2, a) for j in range(0, b, 2))
        else:
            pairs.extend(((i, j), (i + 1, j)) for i in range(2, a, 2) for j in range(b))
    else:
        force.add((0, 2))
        removed.add((0, 2))
        pairs.extend(((0, j), (0, j + 1)) for j in range(3, b, 2))
        pairs.extend(((1, j), (2, j)) for j in range(2, b))
        pairs.append(((2, 0), (2, 1)))
        pairs.extend(((i, j), (i + 1, j)) for i in range(3, a, 2) for j in range(b))
    assert all(abs(i - k) + abs(j - l) == 1 for (i, j), (k, l) in pairs)
    used = [v for pair in pairs for v in pair]
    assert len(set(used)) == len(used)
    assert set(used) == {(i, j) for i in range(a) for j in range(b)} - removed
    assert all(abs(u) + abs(v - 1) == 1 for u, v in force)
    assert len(pairs) + len(force) + 1 == (a * b + 1) // 2


def separator(a, b, x, y):
    v = ((x ^ y) & -(x ^ y)).bit_length() - 1
    if (x >> v) & 1:
        x, y = y, x

    def color(j):
        return (j // b + j % b) % 2

    u = v - 1 if v % b else v + 1
    z = sum(1 << j for j in range(a * b) if color(j) == color(v) and (x >> j) & 1)
    if not y & (1 << u):
        z |= 1 << u
    flips = [j for j in range(a * b) if z >> j & 1] or [0, 0]
    return flips


def verify_upper(a, b):
    e = grid(a, b)

    def ok(x):
        return all(not ((x >> i) & (x >> j) & 1) for i, j in e)

    n = 1 << (a * b)
    for x, y in combinations(range(n), 2):
        f = separator(a, b, x, y)
        assert 1 <= len(f) <= (a * b + 1) // 2
        z = 0
        for i in f:
            z ^= 1 << i
        assert ok(x ^ z) != ok(y ^ z)
    return n * (n - 1) // 2


def main():
    profiles = [exact_profiles(a, b) for a in range(2, 5) for b in range(a, 8) if a * b <= 14]
    examples = sum(
        verify_upper(a, b) for a, b in [(2, 2), (2, 3), (3, 2), (2, 4), (3, 3), (2, 5)]
    )
    for a in range(2, 66):
        for b in range(2, 66):
            for horizontal in (False, True):
                corner_matching(a, b, horizontal)
    print(
        json.dumps(
            dict(rectangles=profiles, explicit_pair_tests=examples, corner_tilings=2 * 64**2),
            indent=2,
        )
    )


if __name__ == "__main__":
    main()
