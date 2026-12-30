"""Check the printed G01 table and G02 profile against finite replay data."""

import json
from math import isqrt
from pathlib import Path
import subprocess
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
EXP = ROOT / "research/exploratory/grid_width"
DATA = EXP / "expected"


def read(name):
    return (DATA / name).read_text(encoding="utf-8")


def fib(index):
    pair = (0, 1)
    for _ in range(index):
        pair = (pair[1], pair[0] + pair[1])
    return pair[0]


class WidthPrintTests(unittest.TestCase):
    def setUp(self):
        source = (ROOT / "paper/sections/10-grid-width.tex").read_text(encoding="utf-8")
        self.tex = "".join(source.split())
        self.data = json.loads(read("grid-widths.json"))

    def test_layer_table(self):
        lines = (read("threshold.txt") + read("threshold7.txt")).splitlines()
        records = [dict(token.split("=") for token in line.split()) for line in lines]
        self.assertEqual([int(r["side"]) for r in records], list(range(2, 8)))
        peaks, blocks = [], []
        for r in records:
            side = int(r["side"])
            if side == 2:
                self.assertEqual(r["feasible_at_threshold"], "true")
                result = next(f for f in self.data["families"] if f["h"] == f["w"] == 2)
                self.assertEqual(int(r["upper"]), result["optimum"])
                peaks.append(str(result["optimum"]))
                blocks.append("--")
            else:
                self.assertEqual(int(r["threshold"]), fib(side + 2))
                self.assertEqual(int(r["optimum"]), int(r["threshold"]) + 1)
                self.assertEqual(int(r["blocked_layer"]), r["orbits"].split(",").index("0"))
                peaks.append(r["optimum"])
                blocks.append(r["blocked_layer"])
        self.assertIn("Side&" + "&".join(r["side"] for r in records) + r"\\", self.tex)
        self.assertIn("Peak&" + "&".join(peaks) + r"\\", self.tex)
        self.assertIn("Firstemptylayer&" + "&".join(blocks) + r"\\", self.tex)

    def test_live_profile_including_empty_sides(self):
        shapes = {(f["h"], f["w"]) for f in self.data["families"]}
        self.assertEqual(len(shapes), 11)
        cuts = sum(2 ** (a * b) for a, b in shapes)
        self.assertEqual(cuts, self.data["total_cuts"])
        self.assertIn(rf"\({cuts}\)cuts", self.tex)
        for row in self.data["families"]:
            a, b = row["h"], row["w"]
            live = row["minima_live_by_size"]
            self.assertEqual(len(live), a * b + 1)
            self.assertEqual((live[0], live[-1]), (1, 1))
            for j, observed in enumerate(live):
                t = min(j, a * b - j)
                root = isqrt(t)
                k = min(a, root + (root * root < t))
                self.assertGreaterEqual(observed, min(fib(k + 2), 2 ** ((b + 1) // 2)))

    def test_disabled_assertions_and_implicit_rewrite_are_rejected(self):
        for args in (
            ("-O", "replay.py", "--check"),
            ("replay.py",),
            ("replay.py", "--check", "--write"),
        ):
            result = subprocess.run([sys.executable, *args], cwd=EXP, capture_output=True)
            self.assertEqual(result.returncode, 2)
            self.assertEqual(result.stdout, b"")


if __name__ == "__main__":
    unittest.main()
