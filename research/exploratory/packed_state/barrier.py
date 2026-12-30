#!/usr/bin/env python3
"""Exhaustive status/matching audit of the compact layout's batch rewrite.

This test isolates the barrier mechanism from grid geometry. Each synthetic
cell has two representative payloads per status. All possible old statuses,
all legal pairings, and every replacement of one to three cells by all possible
new statuses are enumerated for one to seven cells. An independent scalar
encoder specifies every expected bit, including any padding.
"""

import json
from itertools import combinations, permutations, product
from math import comb, factorial
from random import Random

import packed_grid as P

if not __debug__:
    raise SystemExit("Enable assertions")

LEGAL = [x for x in range(64) if all(x >> (2 * i) & 3 != 3 for i in range(3))]


def exercise(n):
    rng = Random(1498 + n)
    idx = tuple(range(1, n + 1))
    b = n.bit_length()
    q = 3 * b
    B = 6 * q
    # One synthetic row with a maximal tail. Metadata widths are deliberately
    # much smaller here than on real grids to make aliasing stress inexpensive.
    length = n * B + B - 1
    L = P.Layout(1)
    L.r, L.b, L.q, L.B, L.d, L.N = length, b, q, B, n, n
    offs = {i: 1 + (i - 1) * B for i in idx}
    sizes = {i: B + (B - 1 if i == n else 0) for i in idx}
    mask = (1 << (2 * b)) - 1
    payload = {}
    compact = {}
    for i, epoch, g in product(idx, (0, 1), (False, True)):
        if g:
            raw = coded = rng.getrandbits(sizes[i] - B) << B
            for lane in range(q):
                code = rng.randrange(27)
                x = LEGAL[code]
                for p in range(6):
                    raw |= ((x >> p) & 1) << (p * q + lane)
                for p in range(5):
                    coded |= ((code >> p) & 1) << ((p + 1) * q + lane)
            compact[i, raw] = coded
        else:
            # The low field can point to a real left address, without a mate.
            raw = (rng.getrandbits(sizes[i] - b) << b) | (1 + epoch % n)
        payload[i, epoch, g] = (raw, g)
    pad = (-1 - length) % 8

    def encode(k, values, pairs):
        state = int(k == 0) | (((1 << pad) - 1) << (1 + length))
        reverse = {v: u for u, v in pairs.items()}
        assert len(pairs) == len(reverse)
        for i in idx:
            raw, good = values[i]
            z = compact[i, raw] if good else raw
            if i <= k:
                assert good == (i not in pairs)
                z = (z & ~mask) | pairs.get(i, 0)
                if i == 1:
                    z |= k << b
            else:
                assert good == (i in reverse)
                if good:
                    u = reverse[i]
                    z |= u | ((values[u][0] & mask) << b)
            assert 0 <= z < 1 << sizes[i]
            state |= z << offs[i]
        return bytearray(state.to_bytes((1 + length + 7) // 8, "little"))

    def matchings(k, values, domain):
        ls = [i for i in idx if i in domain and i <= k and not values[i][1]]
        rs = [i for i in idx if i in domain and i > k and values[i][1]]
        assert len(ls) == len(rs)
        for perm in permutations(rs):
            yield dict(zip(ls, perm))

    updates = []
    for size in range(1, min(n, 3) + 1):
        for selected in combinations(idx, size):
            for flags in product((False, True), repeat=size):
                updates.append({i: payload[i, 1, g] for i, g in zip(selected, flags)})
    old_states = trials = 0
    moves = [0] * 7
    for flags in product((False, True), repeat=n):
        values = {i: payload[i, 0, g] for i, g in zip(idx, flags)}
        k = sum(flags)
        for pairs in matchings(k, values, idx):
            old_states += 1
            data = encode(k, values, pairs)
            assert L.barrier(data) == k
            assert all(L.read(data, i, k) == values[i] for i in idx)
            for diff in updates:
                new = values | diff
                K = sum(g for _, g in new.values())
                moves[K - k + 3] += 1
                T0 = set(diff) | {1} | {i for i in idx if (i <= k) != (i <= K)}
                T = T0.copy()
                outside = {}
                for u, v in pairs.items():
                    if u in T0 or v in T0:
                        T.update((u, v))
                    else:
                        outside[u] = v
                expected = encode(K, new, outside | next(matchings(K, new, T)))
                trial = data.copy()
                assert L.rewrite(trial, k, values.__getitem__, diff, None) == (K == n)
                assert trial == expected
                trials += 1
    assert old_states == sum(
        comb(k, t) * comb(n - k, t) * factorial(t)
        for k in range(n + 1)
        for t in range(min(k, n - k) + 1)
    )
    assert trials == old_states * sum(comb(n, t) * 2**t for t in range(1, 4))
    if n >= 3:
        assert all(moves)
    return dict(
        cells=n, status_vectors=1 << n, paired_states=old_states, rewrites=trials, moves=moves
    )


if __name__ == "__main__":
    rows = [exercise(n) for n in range(1, 8)]
    print(
        json.dumps(
            dict(
                cases=rows,
                paired_states=sum(x["paired_states"] for x in rows),
                rewrites=sum(x["rewrites"] for x in rows),
            ),
            indent=2,
            sort_keys=True,
        )
    )
