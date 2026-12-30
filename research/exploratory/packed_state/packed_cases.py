#!/usr/bin/env python3
"""Black-box flips and independent audits of every packed segment."""

import json
import random
from itertools import combinations

import packed_grid as P

if not __debug__:
    raise SystemExit("Enable assertions")


def lane_checks():
    legal = [x for x in range(64) if all((x >> (2 * i)) & 3 != 3 for i in range(3))]
    assert len(legal) == 27
    cases = 0
    for b in (1, 3, 8, 17, 22):
        q = 3 * b
        for shift in range(27):
            x = sum(
                ((legal[(shift + i) % 27] >> p) & 1) << (p * q + i)
                for p in range(6)
                for i in range(q)
            )
            tail = ((1 << (18 * b - 1)) - 1) << (18 * b)
            coded = P.transcode(x | tail, b, True)
            assert coded & ((1 << (3 * b)) - 1) == 0
            assert P.transcode(coded | ((1 << (3 * b)) - 1), b, False) == x | tail
            cases += 1
    return cases


def tiny():
    cases = 0
    for r in range(1, 4):
        pairs = [
            (v, u)
            for v, u in combinations(range(r * r), 2)
            if abs(v // r - u // r) + abs(v % r - u % r) == 1
        ]
        for x in range(1 << (r * r)):
            a = P.initialize(r, [(x >> i) & 1 for i in range(r * r)])
            for v in range(r * r):
                y = x ^ (1 << v)
                yes = all(not ((y >> i) & (y >> j) & 1) for i, j in pairs)
                b = a.copy()
                assert P.flip(r, b, v) == yes
                witness = P.witness(r, b)
                assert (witness is None) == yes
                if not yes:
                    assert witness in pairs and all(y >> i & 1 for i in witness)
                cases += 1
    return cases


def grid_trials(r, seed):
    rng = random.Random(seed + r)
    L = P.Layout(r)
    assert L.d
    stats = dict(
        side=r,
        segments=L.N,
        segment_width=L.B,
        segments_per_row=L.d,
        extra_tail=r % L.B,
        flips=0,
        witnesses=0,
        edge_forms=dict(vertical=0, seam=0, tail=0, cross_lane=0, within_lane=0),
        barrier_moves=[0] * 7,
        entered_zero=0,
        left_zero=0,
        max_cells_rewritten=0,
        matched_updates=0,
        full_audits=0,
        segments_audited=0,
        spurious_candidates=0,
        matched_pairs_audited=0,
    )
    data = P.zeros(r)
    rows = [0] * r
    bad = 0

    # The reference uses ordinary row masks with no packing transformation.
    def flip(v):
        nonlocal bad
        i, j = divmod(v, r)
        x = rows[i]
        ones = (
            ((x >> (j + 1)) & 1)
            + (0 if j == 0 else ((x >> (j - 1)) & 1))
            + (0 if i == 0 else (rows[i - 1] >> j) & 1)
            + (0 if i + 1 == r else (rows[i + 1] >> j) & 1)
        )
        bad += (1 - 2 * ((x >> j) & 1)) * ones
        rows[i] ^= 1 << j
        assert P.flip(r, data, v, stats) == (bad == 0)
        stats["flips"] += 1
        edge = P.witness(r, data)
        assert (edge is None) == (bad == 0)
        if edge is not None:
            a, b = edge
            assert 0 <= a < b < r * r and abs(a // r - b // r) + abs(a % r - b % r) == 1
            assert all(rows[u // r] >> (u % r) & 1 for u in edge)
            stats["witnesses"] += 1
            tag = (
                "vertical"
                if b - a == r
                else (
                    "seam"
                    if b % r and (b % r) % L.B == 0 and b % r < L.d * L.B
                    else (
                        "tail"
                        if b % r >= L.d * L.B
                        else ("cross_lane" if b % r % 6 == 0 else "within_lane")
                    )
                )
            )
            stats["edge_forms"][tag] += 1

    def audit():
        assert len(data) == (r * r + 8) // 8
        assert (
            sum((z & (z >> 1)).bit_count() for z in rows)
            + sum((a & b).bit_count() for a, b in zip(rows, rows[1:]))
            == bad
        )
        stats["full_audits"] += 1
        # No layout or state from the previous query is required.
        k = L.barrier(data)
        total = 0
        for i in range(1, L.N + 1):
            row, col = divmod(i - 1, L.d)
            base = col * L.B
            width = r - base if col == L.d - 1 else L.B
            word = (rows[row] >> base) & ((1 << width) - 1)
            horiz = word & (rows[row] >> (base + 1))
            vert = word & (rows[row + 1] >> base) if row + 1 < r else 0
            good = (horiz | vert) == 0
            value, actual = L.read(data, i, k)
            assert actual == good, (i, k, r)
            if value or word:
                # Recover the cell by separately transposing each active position.
                got = 0
                x = value
                while x:
                    h = x & -x
                    t = h.bit_length() - 1
                    if t < L.B:
                        plane, lane = divmod(t, L.q)
                        t = 6 * lane + plane
                    got |= 1 << t
                    x ^= h
                assert got == word, (i, k, r)
            if i <= k and not good:
                stats["matched_pairs_audited"] += 1
            if i > k and not good and 1 <= L.header(data, i) <= k:
                stats["spurious_candidates"] += 1
                assert L.mate(data, i, k) == 0
            total += int(good)
            stats["segments_audited"] += 1
        assert total == k and (k == L.N) == (bad == 0)

    audit()
    # Fill the padding with ones, then retain it. It must never encode history.
    pad = (-1 - r * r) % 8
    padmask = ((1 << pad) - 1) << (8 - pad)
    data[-1] |= padmask
    assert L.barrier(data) == L.N
    # A raw right cell may contain a left address with no reverse pointer.
    pos = (r - 1) * r + (L.d - 1) * L.B
    for t in (pos, pos + 1):
        flip(t)
    audit()
    for t in (pos + 1, pos):
        flip(t)
    assert stats["spurious_candidates"] > 0
    # One flip can invalidate three distinct segments at a boundary.
    if L.d >= 2:
        v = r + L.B
        for nei in ([v - r, v - 1, v + 1], [v - r, v - 1]):
            for t in nei:
                flip(t)
            assert bad == 0
            flip(v)
            assert L.barrier(data) == L.N - len(nei)
            audit()
            flip(v)
            for t in reversed(nei):
                flip(t)
            assert bad == 0
    # Isolate the four horizontal layouts and a vertical violation.
    edges = [(0, 1), (5, 6), (1, 1 + r)]
    if L.d >= 2:
        edges.append((L.B - 1, L.B))
    if r > L.d * L.B:
        edges.append((L.d * L.B - 1, L.d * L.B))
    for a, b in edges:
        flip(a)
        flip(b)
        assert P.witness(r, data) == (a, b)
        flip(b)
        flip(a)
    # Evict every compact cell, then restore them in a different order.
    anchors = [i * r + j * L.B + d for i in range(r) for j in range(L.d) for d in (0, 1)]
    rng.shuffle(anchors)
    for v in anchors:
        flip(v)
    assert L.barrier(data) == 0
    audit()
    rng.shuffle(anchors)
    for j, v in enumerate(anchors):
        flip(v)
        if j in [0, len(anchors) // 2]:
            audit()
    assert L.barrier(data) == L.N
    audit()

    # Enter, leave and re-enter dense configurations at seam and tail positions.
    border = {0, 1, 2, 4, 5, 6, 7, r - 2, r - 1}
    for i in range(1, L.d + 1):
        border.update(v for v in range(i * L.B - 3, i * L.B + 4) if 0 <= v < r)
    border = sorted(border)
    trajectory = [j for j in range(0, r, 2)] + [r + j for j in range(1, r, 2)]
    for n in range(4800):
        row = rng.choice([0, 1, r - 2, r - 1, rng.randrange(r), rng.randrange(r)])
        col = rng.choice(border) if n % 3 else rng.randrange(r)
        trajectory.append(row * r + col)
    for j, v in enumerate(trajectory):
        flip(v)
        if j == r - 1:
            assert bad == 0
        if j == r - 1 or (j + 1) % 1000 == 0:
            audit()
    audit()
    # Continue from precisely these bytes with a fresh temporary layout.
    data = bytearray(bytes(data))
    L = P.Layout(r)
    for j, v in enumerate(reversed(trajectory)):
        flip(v)
        if (j + 1) % 1500 == 0:
            audit()
    audit()
    assert not any(rows) and not bad
    assert data[-1] & padmask == padmask
    data[-1] &= 255 - padmask
    assert data == P.zeros(r)
    assert stats["entered_zero"] and stats["left_zero"]
    assert all(stats["barrier_moves"][1:-1]) if L.d >= 2 else stats["barrier_moves"][3]
    if L.d >= 2:
        assert all(stats["barrier_moves"])
    assert stats["matched_pairs_audited"] > 0
    # Include the public initializer with a one-pass iterable.
    indices = {0, 1, r + 4, r * r - 1, r * r - r - 1}
    data = P.initialize(r, (int(i in indices) for i in range(r * r)))
    for v in indices:
        i, j = divmod(v, r)
        rows[i] |= 1 << j
    bad = sum((z & (z >> 1)).bit_count() for z in rows) + sum(
        (a & b).bit_count() for a, b in zip(rows, rows[1:])
    )
    audit()
    for v in sorted(indices):
        flip(v)
    assert not bad and data == P.zeros(r)
    assert sum(stats["barrier_moves"]) == stats["flips"]
    return stats


def main():
    seed = 20261230
    report = dict(
        seed=seed,
        lane_round_trips=lane_checks(),
        tiny_flips=tiny(),
        grids=[grid_trials(r, seed) for r in (306, 307, 684, 685, 1200)],
    )
    report["large_flips"] = sum(g["flips"] for g in report["grids"])
    report["witnesses"] = sum(g["witnesses"] for g in report["grids"])
    report["segments_audited"] = sum(g["segments_audited"] for g in report["grids"])
    print(json.dumps(report, sort_keys=True, indent=2))


if __name__ == "__main__":
    main()
