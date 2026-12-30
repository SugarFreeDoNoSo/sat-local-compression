"""Finite D01 checks for labelled simple graphs with zero through six vertices."""

import argparse
from itertools import combinations
import json
from pathlib import Path

OUTPUT = Path(__file__).resolve().parents[1] / "data/xor_periods.json"


def graphs(m):
    possible = [1 << u | 1 << v for u, v in combinations(range(m), 2)]
    for bits in range(1 << len(possible)):
        yield tuple(edge for j, edge in enumerate(possible) if bits >> j & 1)


def separator(edges, x, y):
    """Return a common nonempty distinguishing continuation, or None."""
    difference = x ^ y
    touching = next((edge for edge in edges if edge & difference), None)
    if touching is None:
        return None
    if any(edge & difference == edge for edge in edges):
        target = 0
    else:
        # Exactly one endpoint of this edge lies outside the difference.
        target = touching & ~difference
    mask = x ^ target
    return [v for v in range(mask.bit_length()) if mask >> v & 1] or [0, 0]


def check_size(m):
    count = pairs = periods = distinct = 0
    for edges in graphs(m):
        count += 1
        active = 0
        for edge in edges:
            active |= edge
        truth = [all(x & edge != edge for edge in edges) for x in range(1 << m)]
        accepted = [x for x, valid in enumerate(truth) if valid]
        # Encode the full row by the bit set of all accepted XOR shifts.
        rows = {sum(1 << (x ^ z) for z in accepted) for x in range(1 << m)}
        if len(rows) != 1 << active.bit_count():
            raise ValueError(f"Row count mismatch for {m=}, {edges=}")
        distinct += len(rows)
        for p in range(1 << m):
            pairs += 1
            observed = all(value == truth[x ^ p] for x, value in enumerate(truth))
            if observed != (p & active == 0):
                raise ValueError(f"Period mismatch for {m=}, {edges=}, {p=}")
            periods += observed
            if not observed:
                # Check the constructed list by actually applying its indices.
                # The state 0 against p includes the neutral double flip case.
                left, right = 0, p
                edits = separator(edges, left, right)
                if not edits or len(edits) > max(2, m):
                    raise ValueError("Invalid distinguishing sequence")
                for v in edits:
                    left ^= 1 << v
                    right ^= 1 << v
                if truth[left] == truth[right]:
                    raise ValueError(f"Invalid witness for {m=}, {edges=}, {p=}")
    return dict(vertices=m, graphs=count, pairs=pairs, periods=periods,
                distinct_rows=distinct)


def results():
    cases = [check_size(m) for m in range(7)]

    def totals(k):
        return {field: sum(row[field] for row in cases[:k + 1])
                for field in ("graphs", "pairs", "periods", "distinct_rows")}

    return {"simple_graphs": cases, "through_five": totals(5), "through_six": totals(6)}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="reject drift without writing")
    args = parser.parse_args()
    result = results()
    text = json.dumps(result, indent=2) + "\n"
    if args.check:
        if OUTPUT.read_bytes() != text.encode():
            raise SystemExit("The D01 finite results differ from data/xor_periods.json")
    else:
        OUTPUT.write_bytes(text.encode())
    print("D01 finite checks", result["through_six"])


if __name__ == "__main__":
    main()
