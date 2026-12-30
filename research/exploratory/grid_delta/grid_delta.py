"""Measure grid checks on a stream of explicit one-bit edits."""
import argparse
import csv
import io
from math import isqrt
from pathlib import Path
import random
import sys


def side(bits):
    """Reject malformed or empty square binary grids."""
    r = isqrt(len(bits))
    if (r == 0 or len(bits) != r * r
            or any(type(x) not in (int, bool) or x not in (0, 1) for x in bits)):
        raise ValueError("expected a nonempty square binary grid")
    return r


def scan(bits, r):
    """Two full passes; return (number of bad edges, edge checks)."""
    bad = 0
    for i in range(r * r):
        if i % r != r - 1:
            bad += bits[i] & bits[i + 1]
    for i in range(r * (r - 1)):
        bad += bits[i] & bits[i + r]
    return bad, 2 * r * (r - 1)


def early_exit(bits, r):
    """Two-pass decision baseline that stops at its first conflicting edge."""
    checks = 0
    for i in range(r * r):
        if i % r != r - 1:
            checks += 1
            if bits[i] & bits[i + 1]:
                return False, checks
    for i in range(r * (r - 1)):
        checks += 1
        if bits[i] & bits[i + r]:
            return False, checks
    return True, checks


class CachedGrid:
    """Retain the current selectors and the number of violated edges."""
    def __init__(self, bits):
        # Snapshot the logical elements once. bytearray(buffer) would copy
        # raw machine bytes, e.g. four bytes for each array('I') selector.
        values = tuple(bits)
        self.r = side(values)
        self._bits = bytearray(values)
        self.bad, self.setup_checks = scan(self._bits, self.r)

    def flip(self, i):
        """Return (decision, neighboring edge checks) after flipping index i."""
        r, bits = self.r, self._bits
        if type(i) is not int or not 0 <= i < len(bits):
            raise ValueError("flip index is outside the grid")
        row, col = divmod(i, r)
        neighbors = []
        if col:
            neighbors.append(i - 1)
        if col + 1 < r:
            neighbors.append(i + 1)
        if row:
            neighbors.append(i - r)
        if row + 1 < r:
            neighbors.append(i + r)
        old = bits[i]
        self.bad += (1 - 2 * old) * sum(bits[j] for j in neighbors)
        bits[i] = 1 - old
        return self.bad == 0, len(neighbors)


def run(r, edits, seed, scenario):
    if type(r) is not int or r < 1 or type(edits) is not int or edits < 0:
        raise ValueError("expected a positive side and a nonnegative edit count")
    rng = random.Random(seed)
    if scenario == "random":
        bits = bytearray(rng.randrange(2) for _ in range(r * r))
        queries = [rng.randrange(r * r) for _ in range(edits)]
    elif scenario in ("independent", "boundary"):
        # Only this parity is active initially, except for deliberate edits below.
        bits = bytearray(r * r)
        allowed = [i for i in range(r * r) if sum(divmod(i, r)) % 2 == 0]
        if scenario == "boundary" and r > 1:
            # Keep the bottom-right selector active. Flip its odd-parity
            # horizontal neighbor every second edit; other edits stay even.
            pinned = r * r - 1
            bits[pinned] = 1
            allowed.remove(pinned)
            queries = [pinned - 1 if step % 2 == 0 else rng.choice(allowed)
                       for step in range(edits)]
        else:
            queries = [rng.choice(allowed) for _ in range(edits)]
    else:
        raise ValueError("unknown workload")
    cache = CachedGrid(bits)
    full = early = updates = accepted = 0
    cache_wins = early_wins = ties = 0
    for i in queries:
        bits[i] ^= 1
        expected_bad, full_checks = scan(bits, r)
        early_ok, early_checks = early_exit(bits, r)
        cached_ok, update_checks = cache.flip(i)
        if (cache.bad != expected_bad or cached_ok != (expected_bad == 0)
                or cached_ok != early_ok):
            raise RuntimeError("cache or decision baseline disagrees")
        full += full_checks
        early += early_checks
        updates += update_checks
        accepted += cached_ok
        cache_wins += update_checks < early_checks
        early_wins += early_checks < update_checks
        ties += update_checks == early_checks
    return dict(scenario=scenario, side=r, edits=edits, seed=seed,
                accepted=accepted, scan_edges=full, early_edges=early,
                cache_setup_edges=cache.setup_checks, cache_update_edges=updates,
                cache_total_edges=cache.setup_checks + updates,
                cache_wins=cache_wins, early_wins=early_wins, ties=ties,
                cache_selector_bytes=len(cache._bits))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--sides", nargs="+", type=int, default=[8, 16, 32, 64])
    parser.add_argument("--edits", type=int, default=2000)
    parser.add_argument("--seed", type=int, default=20261130)
    parser.add_argument("--write", action="store_true",
                        help="regenerate the committed CSV from the default workloads")
    args = parser.parse_args()
    if args.write and any(getattr(args, name) != parser.get_default(name)
                          for name in ("sides", "edits", "seed")):
        parser.error("--write requires the default workloads")
    if any(not 1 <= r <= 128 for r in args.sides) or not 1 <= args.edits <= 10000:
        parser.error("sides must be 1–128 and edits must be 1–10000")
    rows = [run(r, args.edits, args.seed, scenario) for r in args.sides
            for scenario in ("independent", "boundary", "random")]
    output = io.StringIO() if args.write else sys.stdout
    writer = csv.DictWriter(output, fieldnames=rows[0], lineterminator="\n")
    writer.writeheader()
    writer.writerows(rows)
    if args.write:
        Path(__file__).with_name('results.csv').write_bytes(output.getvalue().encode('utf-8'))


if __name__ == "__main__":
    main()
