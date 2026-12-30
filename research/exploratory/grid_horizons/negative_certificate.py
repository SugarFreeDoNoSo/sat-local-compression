#!/usr/bin/env python3
"""Require the checker to reject intentionally corrupted copies of cert-4."""

import json
import resource
import signal
import subprocess
import sys
import tempfile
from pathlib import Path

if not __debug__:
    raise SystemExit("Enable assertions")
resource.setrlimit(resource.RLIMIT_CORE, (0, 0))
exe = Path(sys.argv[1]).resolve()
source = Path(sys.argv[2])
data = source.read_text().splitlines()
assert data[0] == "4 11 8 4294967296"
checked = []
with tempfile.TemporaryDirectory() as tmp:
    copy = Path(tmp, "copy.txt")

    def trial(what, rows, succeeds=False):
        copy.write_text("\n".join(rows) + "\n")
        child = subprocess.run([exe, copy], capture_output=True, text=True)
        if succeeds:
            assert child.returncode == 0 and "verified=true" in child.stdout
        else:
            assert child.returncode == -signal.SIGABRT and not child.stdout, child
            checked.append(what)

    trial("positive control", data, True)
    rows = data[:]
    values = rows[1].split()
    values[0] = values[1] = "0"
    rows[1] = " ".join(values)
    trial("wrong interval", rows)
    rows = data[:]
    values = rows[2].split()
    values[2] = "0"
    rows[2] = " ".join(values)
    trial("wrong potential at the zero state", rows)
    rows = data[:-1]
    rows[0] = rows[0].replace("4 11 ", "4 10 ")
    trial("not closed under transitions", rows)
    trial("duplicate key", data[:-1] + [data[3]])
    trial("missing zero state", [data[0].replace("4 11 ", "4 10 "), data[1]] + data[3:])
    trial("truncated certificate", data[:-1])
    trial("trailing field", data + ["unexpected"])
print(json.dumps({"accepted_control": True, "mutants_rejected": checked}, indent=2))
