#!/usr/bin/env python3
"""Exact optimal bit-depth by truth-table weight for a single question."""

import json

if not __debug__:
    raise SystemExit("Enable assertions")


def variable_cost():
    # Minimize the *one-query* decision-tree depth over all Boolean truth
    # tables of up to four bits. No common encoding for multiple queries is
    # postulated. Group the exact minima by the number of accepted inputs.
    from functools import lru_cache

    @lru_cache(None)
    def depth(m, f):
        if not f or f == (1 << (1 << m)) - 1:
            return 0
        best = m
        for i in range(m):
            left = right = 0
            for w in range(1 << (m - 1)):
                j = w + (w & ~((1 << i) - 1))
                left |= ((f >> j) & 1) << w
                right |= ((f >> (j + (1 << i))) & 1) << w
            best = min(best, 1 + max(depth(m - 1, left), depth(m - 1, right)))
        return best

    result = []
    for m in range(5):
        total = 1 << m
        minima = [m + 1] * (total + 1)
        for f in range(1 << total):
            cnt = f.bit_count()
            d = depth(m, f)
            assert cnt % (1 << (m - d)) == 0
            minima[cnt] = min(minima[cnt], d)
        for cnt, d in enumerate(minima):
            assert d == (m - ((cnt & -cnt).bit_length() - 1) if cnt else 0)
        result.append(dict(m=m, tables=1 << total, best_by_count=minima))
    return result


if __name__ == "__main__":
    print(json.dumps(variable_cost(), indent=2, sort_keys=True))
