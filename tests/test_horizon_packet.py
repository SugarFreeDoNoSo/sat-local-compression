"""Compare D02/D03 printed numbers with the replayed small files."""

import json
import unittest
from pathlib import Path

from scripts.check_formal import THEOREMS

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "research/exploratory/grid_horizons/expected"


def read(name):
    return (DATA / name).read_text(encoding="utf-8")


def fields(line):
    return dict(token.split("=") for token in line.split())


class HorizonPrintTests(unittest.TestCase):
    def setUp(self):
        source = (ROOT / "paper/sections/08-horizons.tex").read_text(encoding="utf-8")
        self.tex = "".join(source.split())
        claims = json.loads((ROOT / "research/claims.json").read_text(encoding="utf-8"))["claims"]
        self.claims = {c["id"]: c for c in claims}

    def test_claim_boundaries(self):
        for name in ("D02", "D03"):
            claim = self.claims[name]
            self.assertEqual(claim["status"], "proof-in-review")
            self.assertNotIn("formal_evidence", claim)
            evidence = claim["partial_evidence"]
            self.assertTrue((ROOT / evidence["source"]).is_file())
            self.assertTrue(evidence["scope"])
            self.assertTrue(evidence["theorems"])
            self.assertLessEqual(set(evidence["theorems"]), THEOREMS)

    def test_strip_rows_and_subtraction(self):
        self.assertIn(r"\(k\ge2\)interiorcolumns", self.tex)
        self.assertIn(r"\(2^{-(1+j)}\)", self.tex)
        self.assertIn(r"\(1/8\)inthatphase", self.tex)
        data = {}
        for line in read("sandwich.txt").splitlines():
            rec = fields(line)
            key = int(rec["width"]), int(rec["right"])
            self.assertNotIn(key, data)
            data[key] = rec
        self.assertEqual(set(data), {(w, r) for w in range(2, 12) for r in (-1, 0, 1)})
        for width in (10, 11):
            p, q = data[width, 0], data[width, 1]
            self.assertEqual(p["states"], q["states"])
            line = rf"{width}&{int(p['states']):,}&\([{p['lo']},{p['hi']}]\)&\([{q['lo']},{q['hi']}]\)"
            self.assertIn(line, self.tex)
        report = fields(read("verified.txt").splitlines()[-1])
        lo, hi, den = map(
            int, (report["cover_density_lower"], report["upper"], report["denominator"])
        )
        self.assertEqual(den, 2**33)
        for result, r, left, right in ((lo, 1, "lo", "hi"), (hi, 0, "hi", "lo")):
            a, b = data[11, r][left], data[10, r][right]
            self.assertEqual(result, int(a) - int(b))
            self.assertIn(f"{a}-{b}", self.tex)
            self.assertIn(rf"\frac{{{result}}}{{{den}}}", self.tex)
        self.assertIn(f"[{lo},{hi}] / {den}", self.claims["D03"]["statement"])

    def test_finite_and_exact_rows(self):
        finite = json.loads(read("finite-strips.json"))["squares"]
        rec = next(x for x in finite if x["side"] == 64)

        def decimal(key):
            q, r = divmod(rec[key], 10**6)
            return f"{q}.{r:06d}"

        self.assertIn(
            decimal("lower_floor_1e6") + r"\le\mathbbE\tau\le" + decimal("upper_ceil_1e6"),
            self.tex,
        )
        self.assertIn(rf"{rec['lower_B']}\leB_{{64}}\le{rec['upper_B']}", self.tex)
        self.assertIn(f"H_{{64}}={64 * 64 // 2}", self.tex)
        records = json.loads(read("horizons.json"))["cases"]
        for shape in ([2, 2], [2, 3]):
            row = next(x for x in records if x["shape"] == shape)
            self.assertIn(",".join(map(str, row["classes"])), self.tex)
