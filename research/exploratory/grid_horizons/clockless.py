#!/usr/bin/env python3
"""Exercise time-independent transitions on complete finite behavior rows."""

import json
from itertools import product

if not __debug__:
    raise SystemExit("Enable assertions")


def exercise(n, table, cap):
    # Tabulate all nonempty continuation words. The first n columns are
    # the singleton words. Repetitions, including cancellations, are allowed.
    words = [w for k in range(1, cap + 1) for w in product(range(n), repeat=k)]
    masks = range(1 << n)

    def answer(x, w):
        for v in w:
            x ^= 1 << v
        return (table >> x) & 1

    rows = [tuple(answer(x, w) for w in words) for x in masks]
    trials = drift = 0
    for order in (masks, reversed(masks)):
        representative = {rows[x]: x for x in order}
        # Neither the row size nor this table changes during a run.
        step = {
            (r, v): (r[v], rows[x ^ (1 << v)])
            for r, x in representative.items()
            for v in range(n)
        }
        for x in masks:
            for w in words:
                state = rows[x]
                actual = x
                for v in w:
                    value, state = step[state, v]
                    actual ^= 1 << v
                    assert value == (table >> actual) & 1
                    trials += 1
                    # The full-budget row can differ. Only agreement for
                    # the remaining budget is needed by the induction.
                    drift += int(state != rows[actual])
    return len(representative), trials, drift


def main():
    tables = trials = drift = 0
    for n in range(4):
        for table in range(1 << (1 << n)):
            tables += 1
            for cap in range(1, max(2, n) + 1):
                _, a, b = exercise(n, table, cap)
                trials += a
                drift += b
    assert tables == 278 and drift > 0
    cases = []
    for a, b in ((2, 2), (2, 3), (3, 2)):
        n = a * b
        edges = [
            (i, j)
            for i in range(n)
            for j in range(i)
            if abs(i // b - j // b) + abs(i % b - j % b) == 1
        ]
        table = sum(
            1 << x for x in range(1 << n) if all(not (x >> i & x >> j & 1) for i, j in edges)
        )
        classes = []
        for cap in range(1, (n + 1) // 2 + 1):
            size, t, d = exercise(n, table, cap)
            classes.append(size)
            trials += t
            drift += d
        cases.append(dict(rows=a, cols=b, classes=classes))
    assert cases[0]["classes"] == [12, 16]
    assert cases[1]["classes"] == cases[2]["classes"] == [23, 60, 64]
    print(
        json.dumps(
            dict(
                truth_tables=tables,
                checked_outputs=trials,
                different_next_rows=drift,
                rectangles=cases,
            ),
            indent=2,
        )
    )


if __name__ == "__main__":
    main()
