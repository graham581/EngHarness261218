# EngHarness: project rules for Claude

Python agent harness for the Kaggle competition **Physical-Engineering's Last Exam (PLE)**.
Deadline **2027-01-05 23:59 UTC**. Full background: `HANDOVER-20261218-engstream-kickoff.md`.
The journey is filmed for a YouTube channel, so the process is part of the product.

## Decisions in force

- Models: a cloud ladder via Vertex AI in GCP project `engharness-ple`: `gemma-4-26b` (weak),
  `gemini-3.8-flash` (middle), **`gemini-4-argon` (submission and referee)**. Keep a change
  only if it does not lower Argon's score. See `docs/adr/001-cloud-models-and-two-machine-setup.md`.
- The harness is a design assistant. It never purchases anything.
- **The model never does arithmetic.** The maths engine computes every number, with units
  and a source.
- No custom PCBs, so no KiCad. Licence: Apache-2.0. GPL tools are installed at build time,
  never vendored.

## Layout

```
serve.py, taskbridge.py   kit starter (from google-research/ple plan-verify), not yet refactored
submission.yaml           entry declaration; requirements.txt is what the kit installs
src/engharness/           layered package, top to bottom:
  protocol/ -> orchestration/ -> roles/ -> tools/ -> maths/
tests/                    mirrors src/engharness/ (and ops/)
ops/                      eval VM: idle_stop.py, vm/vm.sh, vm/startup.sh; costs in docs/costs/
docs/adr/                 decisions        docs/mistakes/   mistakes log
docs/diagrams/            Mermaid/PlantUML, versioned with the code
```

A layer imports only layers below it. `lint-imports` enforces this in CI.

## Commands

```
uv sync                              install everything, including dev tools
uv run pytest                        tests (add --cov for coverage)
uv run ruff check && uv run ruff format --check
uv run pyright                       strict type checks
uv run lint-imports                  layering contract
```

The competition kit is cloned at `/Users/forgeos/code/scratch/ple`. Run kit commands from there:
`uv run python -m kit check ../EngHarness261218 --env-file ../local.env`.
`/Users/forgeos/code/scratch/local.env` holds the model proxy key: never commit it,
never print it. The proxy is started with `kit/model_proxy/start.sh`.

## How we work

1. **TDD always.** No production code without a failing test, and the failing test is
   committed on its own first. Graham writes or approves the test; Claude writes the code.
2. Golden values in unit tests cite their source (textbook, standard, worked example).
3. Use Hypothesis for invariants (unit consistency, volume >= 0, conservation).
4. Branch per change, small PRs, conventional commits.
5. **Git/CLI steps for Graham are task cards with full step-by-step commands**, each with
   a check that it worked. When Graham says he is busy, Claude may run them itself.
6. Never deploy, purchase, or run destructive commands without Graham's explicit OK.
7. Mistakes are content: log them in `docs/mistakes/`, never tidy them away. Each one
   that code can catch becomes a regression test before the fix.
8. Show full absolute paths when naming files to Graham.
9. Keep this file under 100 lines. Add a rule only after a real mistake
   ("one mistake, one rule").

## Competition fair-play rules (breaking these can disqualify the entry)

- No hard-coded answers and no detecting specific tasks, dev tasks included.
- The harness never reads graders, reference files, or its own `artifacts/`.
- No web search or external APIs at task time; only the model endpoint is reachable.
- `artifacts/` is only ever written by `eval/run.py`. Never edit it by hand.
- Never log, store or share hidden test-task prompts.

## Runtime limits to design for

Serve container: 2 CPUs, 4 GB RAM, read-only root, 1 GB `/tmp`, linux/amd64, WebSocket on
`$PORT` within 120 s. Task container has no network, so maths/CAD tools run in our serve
container. Bundle <= 2 GiB packed. Up to 6 h per task.
