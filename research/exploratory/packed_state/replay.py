#!/usr/bin/env python3
"""Reproduce the S01 simulation and proof-oriented finite checks."""

import argparse
import json
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
EXPECTED = HERE / "expected"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--check", action="store_true")
    mode.add_argument("--write", action="store_true")
    args = parser.parse_args()
    if not __debug__:
        parser.error("Enable assertions")
    results = {}
    for script, output in (
        ("probes", "probes"),
        ("barrier", "barrier"),
        ("packed_cases", "packed"),
    ):
        result = subprocess.run(
            [sys.executable, "-B", HERE / f"{script}.py"], check=True, stdout=subprocess.PIPE
        )
        results[output] = result.stdout
    stats = json.loads(results["packed"])
    pairs = json.loads(results["barrier"])
    assert stats["large_flips"] == 82339 and stats["tiny_flips"] == 4674
    assert sum(row["tables"] for row in json.loads(results["probes"])) == 65814
    assert pairs["rewrites"] == 111824
    for key, data in results.items():
        path = EXPECTED / f"{key}.json"
        if args.write:
            EXPECTED.mkdir(exist_ok=True)
            path.write_bytes(data)
        elif path.read_bytes() != data:
            raise ValueError(f"S01 replay differs from {path.name}")
    print(
        "S01 small flips",
        stats["tiny_flips"],
        "recoded flips",
        stats["large_flips"],
        "witnesses",
        stats["witnesses"],
        "segment audits",
        stats["segments_audited"],
        "synthetic rewrites",
        pairs["rewrites"],
    )


if __name__ == "__main__":
    main()
