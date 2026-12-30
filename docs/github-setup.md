# GitHub setup

Target: https://github.com/SugarFreeDoNoSo/sat-local-compression

This public repository hosts the working manuscript and its reproducible
research sources. Start from a fresh clone:

```sh
git clone https://github.com/SugarFreeDoNoSo/sat-local-compression.git
cd sat-local-compression
make verify
```

Install the dependencies listed in `docs/toolchain.md` before running
`make verify`. Read `AGENTS.md` and `docs/codex-handoff.md` before continuing
the research with an agent.

With an authenticated GitHub CLI, the issue-seeding command is idempotent:

```sh
python3 scripts/seed_issues.py
gh run list --repo SugarFreeDoNoSo/sat-local-compression
```

On pull requests and pushes to `work/grid-delta-exploration`, review all three
checks, including the full-history review pin check, the TeX log and the Lean
axiom audit. Inspect a local build of the PDF. Only a push or manual run on
`main` uploads the manuscript artifact and runs the gated Release job.
Keep mathematical changes on focused branches with independent review pending.

The initial backlog has six issues. Publication on a preprint service or
submission to a journal is outside this repository bootstrap.
