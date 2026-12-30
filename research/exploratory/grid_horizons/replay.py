#!/usr/bin/env python3
"""Generate and independently check D02/D03 witnesses. Linux and GNU C++17."""

import argparse
import hashlib
import json
import resource
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
EXPECTED = HERE / "expected"
DIGESTS = {
    4: "487fcf353b1118f23287edf87db1364e602433c3d142bf92ba29988ad6858a84",
    10: "300f77ec8fdf37f37e9d3757d8ff72660b0cd6e67ead796cca9a5c7d7d92a6e7",
    11: "8ea34c892d1612ea9ebd3dabb23cdc83a681830b5a12945e2680eb345605c6b3",
}
OUTPUTS = (
    "sandwich.txt",
    "verified.txt",
    "controls.json",
    "profiles.json",
    "clockless.json",
    "horizons.json",
    "columns.json",
    "finite-strips.json",
)


def run(*args):
    """Keep stderr visible, preserve the first failing exit code."""
    return subprocess.run(args, check=True, stdout=subprocess.PIPE).stdout


def python(name, *args):
    return run(sys.executable, "-B", HERE / f"{name}.py", *args)


def compile_program(work, name):
    binary = work / name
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


def check_certificates(work, smoke):
    gen = compile_program(work, "sandwich")
    verify = compile_program(work, "verify_certificate")
    span = ("4", "4") if smoke else ("2", "11")
    print(f"Generating widths {span[0]}–{span[1]} from scratch", flush=True)
    (work / "sandwich.txt").write_bytes(run(gen, *span, "32", work / "cert"))
    certificates = {}
    for width, digest in DIGESTS.items():
        if smoke and width != 4:
            continue
        path = work / f"cert-{width}.txt"
        if hashlib.sha256(path.read_bytes()).hexdigest() != digest:
            raise ValueError(f"Certificate digest mismatch at width {width}")
        certificates[width] = path
    report = run(verify, certificates[4])
    if not smoke:
        report += run(verify, certificates[10], certificates[11])
    (work / "verified.txt").write_bytes(report)
    print(report.decode("ascii"), end="", flush=True)
    controls = python("negative_certificate", verify, certificates[4])
    (work / "controls.json").write_bytes(controls)
    print(
        f"Rejected {len(json.loads(controls)['mutants_rejected'])} mutated certificates",
        flush=True,
    )
    return certificates


def check_tables(work):
    for script, file, args in (
        ("profiles", "profiles.json", ()),
        ("clockless", "clockless.json", ()),
        ("horizons", "horizons.json", (work,)),
        ("column_bounds", "columns.json", (work,)),
        ("finite_strips", "finite-strips.json", ()),
    ):
        print(f"Regenerating {file}", flush=True)
        (work / file).write_bytes(python(script, *args))
    profiles = json.loads((work / "profiles.json").read_bytes())
    if (profiles["explicit_pair_tests"], profiles["corner_tilings"]) != (691384, 8192):
        raise ValueError("Changed witness coverage")
    finite = json.loads((work / "finite-strips.json").read_bytes())["squares"]
    case = next(r for r in finite if r["side"] == 64)
    if (case["lower_B"], case["upper_B"]) != (820, 884):
        raise ValueError("Changed finite B interval at side 64")
    print("64 x 64: 820 <= B <= 884, H = 2048", flush=True)


def compare(work, name):
    if (work / name).read_bytes() != (EXPECTED / name).read_bytes():
        raise ValueError(f"Reproduction mismatch in {name}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument(
        "--smoke", action="store_true", help="width four and negative controls only"
    )
    mode.add_argument(
        "--check", action="store_true", help="full verification with no tracked writes"
    )
    mode.add_argument(
        "--write", action="store_true", help="regenerate only the small expected files"
    )
    parser.add_argument(
        "--certificates", type=Path, help="retain generated certificates in a NEW directory"
    )
    args = parser.parse_args()
    if not __debug__:
        parser.error("Run without -O and PYTHONOPTIMIZE")
    if args.certificates and args.certificates.exists():
        parser.error("Choose a new certificate directory")
    resource.setrlimit(resource.RLIMIT_CORE, (0, 0))
    with tempfile.TemporaryDirectory(prefix="grid-horizon-") as temp:
        work = Path(temp)
        cert = check_certificates(work, args.smoke)
        if args.smoke:
            compare(work, "controls.json")
            if (work / "verified.txt").read_bytes() != (
                EXPECTED / "verified.txt"
            ).read_bytes().splitlines(keepends=True)[0]:
                raise ValueError("Width-four verification changed")
        else:
            check_tables(work)
            if args.write:
                EXPECTED.mkdir(exist_ok=True)
            for name in OUTPUTS:
                if args.write:
                    shutil.copyfile(work / name, EXPECTED / name)
                else:
                    compare(work, name)
        if args.certificates:
            args.certificates.mkdir()
            for path in cert.values():
                shutil.copyfile(path, args.certificates / path.name)
    print(
        "D02/D03 smoke test passed"
        if args.smoke
        else "D02/D03 witnesses regenerated"
        if args.write
        else "D02/D03 witnesses reproduced"
    )


if __name__ == "__main__":
    main()
