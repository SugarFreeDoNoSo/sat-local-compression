"""Fail-closed controls for the real Lean axiom-closure report parser."""

import json
from pathlib import Path
import re
import unittest

from scripts.check_formal import ALLOWED_AXIOMS, THEOREMS, parse_audit


def report(name, axioms=()):
    data = (f"'{name}' depends on axioms: [{', '.join(axioms)}]" if axioms
            else f"'{name}' does not depend on any axioms")
    return json.dumps({"severity": "information", "data": data})


class FormalAuditTests(unittest.TestCase):
    def test_complete_audit_accepts_only_declared_standard_axioms(self):
        text = "\n".join(report(name, sorted(ALLOWED_AXIOMS)) for name in sorted(THEOREMS))
        result = parse_audit(text)
        self.assertEqual(set(result), THEOREMS)
        self.assertTrue(all(set(axioms) == ALLOWED_AXIOMS for axioms in result.values()))

    def test_audit_source_and_expected_declarations_match(self):
        source = (Path(__file__).resolve().parents[1] / "formal/AxiomAudit.lean").read_text()
        declarations = re.findall(r"^#print axioms (\S+)$", source, re.M)
        self.assertEqual(len(declarations), len(set(declarations)))
        self.assertEqual(set(declarations), THEOREMS)
        self.assertIn("ResidualWidths.grouped_width_characterization", THEOREMS)
        self.assertIn("Delta.minimum_persistent_bits", THEOREMS)
        self.assertIn("Horizon.median_window", THEOREMS)
        self.assertIn("Horizon.clockless_exact", THEOREMS)
        self.assertIn("Marginal.marginal", THEOREMS)
        self.assertIn("Probe.dyadic", THEOREMS)
        self.assertIn("CutReview.graph_count", THEOREMS)
        self.assertIn("FibWidth.sparse_count", THEOREMS)
        self.assertIn("Square.core_bound", THEOREMS)
        self.assertIn("CutProfile.from_anchor", THEOREMS)
        self.assertIn("GridCut.all_cuts", THEOREMS)
        self.assertIn("GridCut.with_reject", THEOREMS)
        for name in ("OrderedCut.read_assignment", "OrderedCut.exact_ordered",
                     "OrderedCut.ordered_profile", "OrderedCut.attained", "FirstLine.nonsquare",
                     "GridSweep.upper", "GridSweep.sharp", "TwoSquare.sharp"):
            self.assertIn(name, THEOREMS)
        for name in ("Delta", "Horizon", "Marginal", "Probe",
                     "CutReview", "FibWidth", "Square", "CutProfile", "GridCut",
                     "OrderedCut", "FirstLine", "GridSweep", "TwoSquare"):
            module = Path(__file__).resolve().parents[1] / "formal" / "ResidualWidths" / f"{name}.lean"
            proofs = re.findall(r"^theorem (\w+)", module.read_text(), re.M)
            self.assertEqual({f"{name}.{theorem}" for theorem in proofs},
                             {t for t in THEOREMS if t.startswith(name + ".")})

    def test_partial_claims_reference_real_audited_declarations(self):
        root = Path(__file__).resolve().parents[1]
        register = json.loads((root / "research/claims.json").read_text(encoding="utf-8"))
        partial = {c["id"]: c for c in register["claims"] if "partial_evidence" in c}
        self.assertTrue({"D02", "D03", "S01", "L04", "G01", "G02"}.issubset(partial))
        for claim in partial.values():
            self.assertNotIn("formal_evidence", claim)
            expected = "expository-proved" if claim["id"] == "L04" else "proof-in-review"
            self.assertEqual(claim["status"], expected)
            evidence = claim["partial_evidence"]
            self.assertTrue(evidence["scope"].strip())
            self.assertTrue(evidence["theorems"])
            self.assertLessEqual(set(evidence["theorems"]), THEOREMS)
            source = (root / evidence["source"]).read_text(encoding="utf-8")
            for theorem in evidence["theorems"]:
                namespace, name = theorem.rsplit(".", 1)
                self.assertIn(f"namespace {namespace}\n", source)
                self.assertIn(f"theorem {name} ", source)

    def test_ordered_graph_evidence_is_audited_and_scoped(self):
        root = Path(__file__).resolve().parents[1]
        register = json.loads((root / "research/claims.json").read_text(encoding="utf-8"))
        expected = {
            "L04": {"OrderedCut"},
            "G01": {"FirstLine", "GridSweep", "TwoSquare"},
            "G02": {"OrderedCut"},
        }
        observed = {}
        for claim in register["claims"]:
            additions = claim.get("partial_evidence", {}).get("ordered_sources", [])
            if not additions:
                continue
            case = claim["id"]
            self.assertIn("L02", claim["depends_on"])
            observed[case] = set()
            for entry in additions:
                path = root / entry["source"]
                self.assertEqual(path.parent, root / "formal" / "ResidualWidths")
                self.assertEqual(path.suffix, ".lean")
                namespace = path.stem
                self.assertNotIn(namespace, observed[case])
                observed[case].add(namespace)
                source = path.read_text(encoding="utf-8")
                self.assertIn(f"namespace {namespace}\n", source)
                self.assertTrue(entry["theorems"])
                for theorem in entry["theorems"]:
                    self.assertIn(theorem, THEOREMS)
                    module, name = theorem.split(".")
                    self.assertEqual(module, namespace)
                    self.assertRegex(source, rf"(?m)^theorem {name}\b")
        self.assertEqual(observed, expected)

    def test_ordered_theorems_cannot_be_missing_or_untrusted(self):
        names = {"OrderedCut.ordered_profile", "GridSweep.sharp", "TwoSquare.sharp"}
        for name in names:
            rest = [report(n) for n in names - {name}]
            with self.subTest(name=name):
                with self.assertRaisesRegex(ValueError, "Missing declarations"):
                    parse_audit("\n".join(rest), names)
                with self.assertRaisesRegex(ValueError, "forbidden axioms"):
                    parse_audit("\n".join(rest + [report(name, ["sorryAx"])]), names)

    def test_missing_or_duplicate_declaration_is_rejected(self):
        with self.assertRaisesRegex(ValueError, "Missing declarations"):
            parse_audit("")
        name = next(iter(THEOREMS))
        with self.assertRaisesRegex(ValueError, "repeated declaration"):
            parse_audit(report(name) + "\n" + report(name))

    def test_forbidden_axioms_and_namespaced_lookalikes_are_rejected(self):
        name = next(iter(THEOREMS))
        for axiom in ("sorryAx", "fakeProof", "Untrusted.propext", "Untrusted.Quot.sound"):
            with self.subTest(axiom=axiom), self.assertRaisesRegex(ValueError, "forbidden axioms"):
                parse_audit(report(name, (axiom,)))

    def test_warnings_and_errors_are_not_success(self):
        for severity in ("warning", "error"):
            with self.subTest(severity=severity), self.assertRaisesRegex(ValueError, "Lean diagnostic"):
                parse_audit(json.dumps({"severity": severity, "data": "proof placeholder"}))

    def test_unknown_declaration_and_unexpected_message_are_rejected(self):
        with self.assertRaisesRegex(ValueError, "Unexpected or repeated declaration"):
            parse_audit(report("ResidualWidths.unlisted"))
        with self.assertRaisesRegex(ValueError, "Unexpected axiom-audit output"):
            parse_audit(json.dumps({"severity": "information", "data": "success"}))


if __name__ == "__main__":
    unittest.main()
