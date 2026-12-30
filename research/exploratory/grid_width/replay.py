#!/usr/bin/env python3
"""Verify both small-grid methods and the finite threshold decisions."""

import argparse
import json
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
EXPECTED = HERE / "expected"


def run(*args):
    return subprocess.run(args, check=True, stdout=subprocess.PIPE).stdout


def cpp(temp, name):
    binary = Path(temp) / name
    run(
        "g++",
        "-std=c++17",
        "-O3",
        "-Wall",
        "-Wextra",
        "-pedantic",
        HERE / f"{name}.cpp",
        "-o",
        binary,
    )
    return binary


def regenerate():
    out = {}
    for prog, key in (("grid_widths", "grid-widths"), ("rigidity", "rigidity")):
        print(f"Checking {prog}", flush=True)
        out[key + ".json"] = run(sys.executable, "-B", HERE / (prog + ".py"))
    print("Checking mixed squares and threshold reachability", flush=True)
    with tempfile.TemporaryDirectory(prefix="grid-width-") as temp:
        mixed = cpp(temp, "mixed_square")
        threshold = cpp(temp, "square_threshold")
        for lo, hi in (("1", "2"), ("3", "2"), ("2", "8"), ("3x", "3"), ("9" * 40, "7")):
            invalid = subprocess.run([threshold, lo, hi], capture_output=True)
            assert invalid.returncode == 2 and not invalid.stdout
        out["mixed.txt"] = run(mixed)
        out["threshold.txt"] = run(threshold, "2", "6")
        out["threshold7.txt"] = run(threshold, "7", "7")
    return out


def compare_methods(results):
    grid = json.loads(results["grid-widths.json"])
    assert grid["total_cuts"] == 190288
    assert grid["completed_line_cuts"] == 60668
    shapes = {(z["h"], z["w"]): z for z in grid["families"]}
    assert len(shapes) == 11
    peaks = [3, 6, 9, 14, 22, 35]
    blocked = [None, 4, 7, 11, 15, 21]
    lines = (results["threshold.txt"] + results["threshold7.txt"]).decode("ascii").splitlines()
    assert len(lines) == len(peaks)
    for n, line in enumerate(lines, 2):
        data = dict(v.split("=") for v in line.split())
        assert int(data["side"]) == n
        optimum = int(data.get("optimum", data.get("upper")))
        assert optimum == peaks[n - 2]
        if n <= 4:
            assert optimum == shapes[n, n]["optimum"]
        if n == 2:
            assert data["feasible_at_threshold"] == "true" and int(data["row_major"]) == 4
        else:
            sizes = list(map(int, data["orbits"].split(",")))
            assert len(sizes) == int(data["blocked_layer"]) + 1
            assert len(sizes) - 1 == blocked[n - 2] and all(sizes[:-1]) and not sizes[-1]
            assert int(data["row_major"]) == optimum == int(data["threshold"]) + 1
    checks = json.loads(results["rigidity.json"])
    rows = results["mixed.txt"].decode("ascii").splitlines()
    assert len(rows) == 4
    for n, line in enumerate(rows, 2):
        data = dict(v.split("=") for v in line.split())
        assert int(data["side"]) == n and data["dfs_checked"] == data["mixed"]
        if n <= 4:
            record = checks["exhaustive"][n - 2]
            assert int(data["mixed"]) == record["all_mixed"]
            assert int(data["both_obstructed"]) == record["obstructed_both"]
    return grid["total_cuts"], peaks


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--check", action="store_true")
    mode.add_argument("--write", action="store_true")
    args = parser.parse_args()
    if not __debug__:
        parser.error("Enable assertions")
    results = regenerate()
    cuts, peaks = compare_methods(results)
    for name, data in results.items():
        path = EXPECTED / name
        if args.write:
            EXPECTED.mkdir(exist_ok=True)
            path.write_bytes(data)
        elif data != path.read_bytes():
            raise ValueError(f"Width replay mismatch in {name}")
    print("G01/G02 finite checks", cuts, "cuts, peak widths for square sides 2..7", peaks)


if __name__ == "__main__":
    main()
