# HANDOVER 2026-12-18: EngStream kickoff (Windows laptop → Mac Mini)

> **Read this first, Claude-on-the-Mac.** This is the full context for a new project, planned on the Windows laptop on 18 Dec 2026. The laptop's Claude memory does not travel, so everything decided so far is in this file. Start at "Your first session on the Mac" near the bottom.

---

## 1. The project in one paragraph

Graham is entering the Kaggle competition **"Google - Agent Harness on Physical-Engineering's Last Exam" (PLE)** with an open-source **Python agent harness**, documenting the whole journey as **~2-minute diary/educational videos** on a **new solo YouTube channel**. George joins later as a collaborator. After the competition, the same harness becomes a **design assistant** for a series of RC builds: **RC car → RC jet boat → RC sail boat → RC submarine**. They're built from off-the-shelf parts, Raspberry Pi controllers and PVC-pipe structures, with 10 km+ control-link experiments, showing what fails as well as what works. The project is also a **portfolio piece**: it has to visibly demonstrate skills employers want.

**Deadline: 5 January 2027** (the community says 23:59 UTC; the official site is ple-bench.com). **18 days from planning day.**

## 2. Decisions already made (don't re-litigate)

| Topic | Decision |
|---|---|
| Harness role | **Design assistant only.** It runs on the computer, never on the vehicles. It drafts designs, calcs, BOMs and test plans, and checks test results. |
| Language | **Python** |
| Channel | New **solo** channel, separate from GeorgeYT (so GeorgeYT's Made-for-Kids rules do not apply). George joins later. |
| Budget | GCP spend for dev runs is **approved** (expect tens to a few hundred $). |
| Local-model hook | Most dev runs use a **local model**. It's a self-imposed restriction and the channel's hook: "can a home machine compete with the cloud?" Final submitted artifacts **must** come from a Google-sponsored model. |
| Machines | **Mac Mini M6, 12-core CPU / 12-core GPU, 24 GB unified, 512 GB = main workstation + local model server.** **GCP x86 VM = full eval runner.** The Windows laptop (RTX 3050 6 GB, 15 GB RAM) is retired from the project. |
| Architecture guide | The five components of **Harness Engineering: The Complete Guide** (Huashu, the "Orange Book"): github.com/alchaincyf/harness-engineering-orange-book, English PDF v260411. |
| Maths | The model **never does arithmetic in its head.** A typed maths engine does all the numbers. Geometry/3D, physics and circuit simulation are emphasised. |
| Circuits | **No custom PCBs, ever.** Off-the-shelf modules only, so **no KiCad**. Use **PySpice + ngspice**, **SKiDL** (in the competition bundle) and **WireViz** (RC phase wiring diagrams). |
| CAD | **OpenCascade through build123d/CadQuery**: yes. |
| Purchasing | The harness **never buys**. It drafts carts and order lists; Graham approves and pays. Enforced in code. |
| Dev process | **TDD in Python.** Plan → diagram → test → code → auto-generated as-built diagram. |
| CLI/git work | **Hand to Graham as task cards** (he types fast on camera, which is part of the channel's flair). Claude verifies afterwards, read-only. |
| Footage | **Always real, never sped up.** Mistakes are prized content. Log them; don't hide them. |

## 3. The competition: verified facts

Sources: the official kit **github.com/google-research/ple** (README, `docs/rules.md`, `kit/README.md`, `eval/README.md`, `eval/dev_set.yaml`, `docs/local-models.md`), read 18 Dec 2026.

- **What you build:** a harness, i.e. a WebSocket server (`serve.py`) that drives a model through engineering tasks. Python starter: `sample_submissions/plan-verify` (also `minimal`, `custom-openai`, `local-model`, `pi-opus`, `hermes-opus`, `agy-gemini`, `node-protocol`). The protocol library is `sample_submissions/taskbridge.py`.
- **Tasks:** 85 total, **29 public dev** (Hugging Face gated dataset `google/physical-engineerings-last-exam`) and **56 hidden test**. Each runs in an isolated container, **up to 6 h**. Deliverables are calc packages, design reviews, drawings, memos, IFC models and `solution.py` files.
- **Grading:** 0–1 per task, using `checks` (automated), `rubric` (LLM judge, **Claude Opus 5.5**) or `checks-judge`. The design-objective tasks score `s = 0.4p + 0.6·G·O'`: `p` is the fraction of constraints met, `G` = 0 if any hard safety/feasibility constraint fails (capping the item at 0.4), and `O'` is the normalised objective vs a naive baseline. The run score is the mean over tasks; a crash, timeout or protocol error counts as that task's result.
- **Harness tools inside a task:** run a shell command, read/write files, HTTP to local services, and call the task's **MCP servers** (documents, spreadsheets, email, CAD).
- **Model:** `model_api: google-cloud/<id>` in `submission.yaml`, one of **11 Google-sponsored models** (`kit models` lists them; e.g. `google-cloud/claude-opus-5-5`). Locally, the `kit/model_proxy` is billed to our GCP project. **Local-only** entries can use `openai-compatible/<model>` (Ollama/vLLM/llama.cpp) via `--model-base-url`, but `kit check` will never report them ready to submit.
- **Entry:** a single commit of a **public GitHub repo** containing `submission.yaml`, the harness, and `artifacts/` **exported by `eval/run.py`** from a run of the submitted harness + declared model, plus a Kaggle Writeup. The repo must be the **root of its own git repo**. Licence: community repos say Apache-2.0 or MIT; we use Apache-2.0 regardless.
- **Fair play (hard rules):**
  - No hard-coding answers or detecting specific tasks, dev included.
  - The harness must never read graders, reference files or its own `artifacts/`.
  - **No web search or external APIs at task time.** The egress proxy only reaches the model host, and provider-side tools are rejected.
  - Never hand-edit `artifacts/`.
  - Never log, store or share hidden test prompts.
- **Build/serve limits:**
  - `install` runs at build time **with internet**, 30 min. Everything goes under `/opt/harness`, because `apt-get` packages don't carry over (use pip wheels or micromamba/conda-forge).
  - Bundle ≤ 2 GiB packed / 8 GiB unpacked; repo + history ≤ 1 GiB; no Git LFS.
  - **Serve container: 2 CPUs, 4 GB RAM, read-only root, 1 GB `/tmp`, 1 GB `$HOME`, linux/amd64.** It must accept a WebSocket on `$PORT` within 120 s.
  - **Task container: no network.** That means our maths/CAD tools run in **our serve container**, and results are written into the task container through the protocol.
- **Local eval needs:** Docker with ~6 CPUs / **16.25 GB** for the largest task (one task at a time on 8 CPUs); the 12 "world" rubric tasks have ~17 GB images. Harbor 0.20.0 + websockets, uv. A judge: the Opus proxy is recommended so scores match the leaderboard.
- **Commands:** `uv run python -m kit check <entry>` (prints "ready to submit" when everything passes), `kit validate`, `kit build`, `kit up`, `kit artifacts`, `kit models`, `uv run python eval/run.py <entry> --env-file local.env [--tasks a,b] [--trials N]`, `eval/run.py --regrade <run>`.

### Dev task list (29) and the hidden mix we infer from it

| Discipline | Total | In dev | **Hidden** |
|---|--:|--:|--:|
| Structural | 10 | 4 | **6** |
| Civil | 18 | 9 | **9** |
| Electrical | 27 | 9 | **18** |
| Mechanical | 30 | 7 | **23** |

41 of the 56 hidden tasks are electrical or mechanical, so build those skill packs first. The task IDs leak numbered series: structural `task5/6/7`, electrical `task8/12/17` and mechanical `task3/5` are in dev, so the other numbers are likely hidden. MEP routing comes in seeded variants (`seed000_d000`, `seed005_d100`). Typical deliverables the README lists that dev doesn't cover: gravity load checks, member/connection checks, seismic design basis, drawing revisions, bearing capacity, grading & drainage, temporary works, fee positions, energization checks, plan-review responses, drawing records, cooling & controls, equipment equivalency, storage-tank service life.

## 4. Where the work happens

- **Mac Mini (main):** coding with Claude Code, the local model server (Ollama or LM Studio/MLX, ~20B tool-calling model such as gpt-oss-20b or a Qwen3 MoE ~30B-A3B at 4-bit) behind the kit's Caddy auth gate, and quick single-task smoke runs.
- **GCP x86 VM (online, ~8 vCPU / 32 GB, started only for runs):** full dev and holdout runs. Task images are **amd64**, so on Apple silicon Docker emulates them, which the kit warns slows tasks and lowers timed scores. 24 GB can't hold the Docker slot and a model at once anyway.
- VM → Mac model over a **Tailscale** private link (`--model-base-url http://<mac>:8090/v1`; the kit allows private addresses through this flag). Opus runs go via `kit/model_proxy`.
- The VM is scripted (startup script, auto-stop when idle), and there's a **cost log** in the repo.

## 5. Harness architecture: the Orange Book's five components applied to PLE

1. **Instructions, "a map, not a manual":** each role prompt ≤ ~100 lines. Domain knowledge lives in **skill packs** (electrical, mechanical, civil, structural) loaded only when the task needs them.
2. **Constraints, enforced in code, not prompts:**
   - a deliverable-path allow-list parsed from the task;
   - tool-call and time budgets per stage;
   - blocked dangerous commands;
   - a guaranteed `done` before the 6 h limit or on cancel.
3. **Feedback, an independent evaluator:**
   - A **contract** (the deliverable checklist) is agreed before work starts.
   - Deterministic checks run first: files exist, units consistent, every number **recomputed** by the maths engine.
   - Then a **fresh-context verifier** gives PASS or a gap list, with at most 2 fix rounds.
4. **Memory:**
   - An in-task **progress ledger** file that survives context compaction or a reset.
   - A cross-run **"one mistake, one rule"** lessons file built from traces, kept only if it holds on the holdout set (beware of overfitting to dev).
5. **Orchestration:** planner → worker → verifier, with a **reasoning sandwich** (high effort to plan and verify, lower to execute) where the model allows it.

**Subtraction as a method:** start minimal. Add a component only when a trace shows the failure, and run an **ablation** for each component. Anything that doesn't earn score is deleted. The same five components govern our own dev setup: a short project CLAUDE.md, hooks, CI and ADRs.

## 6. Maths engine (typed MCP tool server)

The model chooses the formula; the engine computes. Every result carries **units + provenance** into the evidence ledger, and the verifier recomputes every number in a deliverable.

- **Foundation:** Pint (units), SymPy (symbolic maths, with shown working for calc packages), NumPy/SciPy.
- **Geometry/3D:** build123d or CadQuery (OpenCascade → STEP/STL, booleans, clashes), trimesh (volume, mass, CoG), shapely (2D), IfcOpenShell (IFC; the `data-center-site-model` dev task).
- **Physics:** PyNite (frame FEA), PyBullet/MuJoCo (rigid body, RC phase), our own hull module (displacement, metacentric height).
- **Circuits/power:** pandapower (load flow, voltage drop, cable sizing; the `lv-cable-sizing` and `mv-conveyance-study` dev tasks), PySpice + ngspice, SKiDL (netlists + ERC), lcapy (shows working). Our own RF link-budget module (Friis, Fresnel zone, earth curvature) comes in the RC phase.
- **Build now (scores PLE points):** Pint, SymPy, SciPy, pandapower, PyNite, IfcOpenShell, build123d, SKiDL, PySpice.
- **After the deadline:** trimesh hull, PyBullet, RF module, WireViz.
- Everything must fit the 2 GiB bundle and run in 4 GB RAM. ngspice comes via conda-forge/micromamba under `/opt/harness`. GPL tools are installed at build time, **never vendored** into our Apache-2.0 repo.

## 7. Parts & purchasing assistant

- **Pipeline:** requirement from the maths engine → filter the catalogue by spec → **compatibility rules in code** (voltage/current headroom, connectors, PVC OD/ID fit, weight/buoyancy budget, Pi GPIO/power limits) → rank by cost, stock and lead time → BOM → **draft cart (never purchase)**.
- **Data:** a local catalogue in SQLite/YAML with **dated price snapshots**. Supplier adapters (e.g. Nexar/Octopart, DigiKey, Mouser, local hobby stores) sit behind one interface and are faked in tests.
- **Extras:** a PVC **cut-list optimiser** (cutting-stock problem), spares/offcut allowance, cost roll-up, and an **inventory** so failed prototypes donate parts.
- **PLE overlap:** priced takeoffs, estimates and LCC (`data-hall-device-takeoff`, `engineers-estimate-check`, `heat-rejection-life-cycle-cost`) run **offline from task-provided data**.
- **Open:** Graham's country and usual suppliers.

## 8. Development process (visible on camera and in the repo)

- **For each feature:**
  1. A one-page design note and a hand-drawn **"to-be" diagram**.
  2. A failing test.
  3. Code until it passes.
  4. Refactor.
  5. An auto-generated **"as-built" diagram** (pyreverse/py2puml for classes, pydeps for modules).
  The video compares **planned vs built**.
- **Test layers:**
  - unit tests against **textbook worked examples** (golden values with the reference cited);
  - **Hypothesis** property tests (unit invariants, volume ≥ 0, conservation);
  - a **scripted fake model**, so the orchestration loop is deterministic and offline;
  - protocol **contract tests**;
  - **replay tests** from recorded traces;
  - the dev + holdout **eval** as the outermost acceptance test, with a score-regression gate.
- **Tooling:** uv, pytest + coverage, Hypothesis, ruff, pyright, pre-commit, GitHub Actions. **import-linter** enforces the layering (protocol → orchestration → roles → tools → maths engine).
- **Workflow:** an issue per change → short branch → small PR (template: what/why/test evidence) → green CI → merge. Conventional commits, a CHANGELOG, a **git tag per experiment** so scores map to code, and ADRs for decisions.
- **AI pairing:** Graham writes or approves the failing test, Claude writes the code, Graham reviews the diff.

## 9. Diagrams (Mermaid/PlantUML in `docs/diagrams/`, versioned with the code)

- **System:** C4 context + container, UML deployment, end-to-end task sequence.
- **Instructions:** mind map (map → skill packs), skill-loading flowchart, context-budget stacked bar.
- **Constraints:** tool-call guard flowchart, budget state machine, layered onion (prompt → code → sandbox).
- **Feedback:** swimlane activity diagram (worker / checks / verifier + fix loop), contract sequence, fishbone for failures.
- **Memory:** class diagram (ledger, lessons), context-reset sequence, lesson-lifecycle flowchart.
- **Orchestration:** run state machine (recon → plan → work → check → fix → done/abort), time-budget Gantt, role hand-off sequence, before/after architecture.
- **Evaluation:** experiment flowchart, score-over-time line chart, per-task × version heatmap.

## 10. On-camera flair and mistakes

- **Task cards for CLI/git** (detail in section 13). Overlays: KeyCastr + a live WPM counter, plus a monkeytype score in the channel intro.
- **Skill displays:**
  - keyboard-only flow;
  - interactive git (`add -p`, `rebase -i`, **`git bisect` to find which experiment broke the score**, reflog rescues);
  - estimate before the engine;
  - catching the AI's bug before the tests do;
  - datasheet speed-reads;
  - whiteboard sketches;
  - workshop craft (RC phase);
  - "beat the agent" timed challenges.
- **Mistakes as content:**
  - An OBS chapter-marker hotkey the moment something breaks.
  - `docs/mistakes/NNN-slug.md` entries: what → why → fix → rule/test added → video timestamp.
  - Every mistake becomes a regression test first.
  - Failed experiments keep their tag and revert commit, never squashed.
  - A "Mistake of the week" segment.

## 11. Timeline (must-haves first)

| Days | Work | Video |
|---|---|---|
| D1–2 | Setup: Mac toolchain, **new public repo** skeleton with CI, pre-commit and the first failing test, GCP project + budget alert, model proxy, HF access, `plan-verify` starter, `kit check`, GCP VM script, Tailscale | V1 "What is PLE and why we're entering" |
| D3–4 | Baselines: Opus on all 29; local model on the light subset; score/trace tracker | V2 "Our first score (and it's bad)" |
| D4–6 | Predict 20 hidden tasks (≈2 structural / 3 civil / 7 elec / 8 mech); build **8 as a holdout set** we never tune on | V3 "Guessing the secret exam" |
| D6–11 | Five components, one per video, each with its ablation; maths engine core built test-first alongside | V4–V8 |
| D12–15 | Iterate and subtract: worst-5 tasks; keep a change only if dev **and** holdout hold | V9 "Experiments that failed" |
| D16–18 | Final Opus dev run → `artifacts/`, `kit check` → ready to submit, push, Writeup; 2 days of buffer | V10 "We submitted" |

**Cut first if late:** blog post, replay-tool UI, reasoning sandwich, local-model polish.

**Video format (~2 min):** hook (10 s) → today's goal → one concept explained → what we tried → result/score → what's next.

## 12. Open items to resolve early

1. Exact submission mechanics and dates: to be announced on **ple-bench.com**. Check it on day 1.
2. `docs/protocol.md`: binary file and frame-size limits for writing CAD/IFC outputs from the serve container into the task container.
3. Which Python libraries are already in the task images, versus what we bundle.
4. Which of the 11 sponsored models to submit with (`kit models`). Likely `claude-opus-5-5`; decide after baselines.
5. Choice of local model on the Mac (a shoot-out of 2–3 models on 5 light tasks is planned as video content).
6. Graham's country and usual parts suppliers (for the RC phase).
7. Repo layout: the competition entry **must be the root of its own public repo** (e.g. `github.com/graham581/<name>`), not inside the GeorgeYT repo.

## 13. Working rules for Claude on the Mac

- **Task cards, not commands.** For git, GitHub or CLI steps, give Graham a card: **goal → expected result → hint level**. L1 = intent only (**default**), L2 = plus tool names, L3 = the full command, only if he asks or is stuck. Afterwards, verify read-only (`git log`, `gh pr view`, CI status). Prefer tasks that show depth.
- **TDD always:** no production code without a failing test first, and the test is committed first.
- **The maths engine computes, the model never does.** Every number has units and a source.
- **Never purchase anything, and never run deploys or destructive commands without Graham's explicit OK.**
- **Mistakes are content:** log them; don't tidy them away.
- **Show full absolute paths** when naming files to Graham.
- Keep the project CLAUDE.md under ~100 lines. Add a rule only when a real mistake happened ("one mistake, one rule").

## 14. Your first session on the Mac (Phase 0)

The steps below are task cards for Graham unless marked "Claude".

1. **Card (L1):** install Homebrew, Docker Desktop, uv, gcloud, gh, Tailscale, Ollama, and KeyCastr.
2. **Card (L1):** request access to the HF dataset `google/physical-engineerings-last-exam` and create a read token.
3. **Card (L1):** create a GCP project with billing and a **budget alert**; run `gcloud auth application-default login`.
4. **Card (L1):** clone `google-research/ple`. Create a **new public GitHub repo** for the entry (Apache-2.0), seeded from `sample_submissions/plan-verify`.
5. **Claude:** draft the project CLAUDE.md (≤100 lines), the repo skeleton (`src/` layered packages, `tests/`, `docs/diagrams/`, `docs/adr/`, `docs/mistakes/`), pyproject with ruff/pyright/pytest/Hypothesis, pre-commit, the GitHub Actions workflow, and the **first failing test** (e.g. Pint unit consistency in the maths engine).
6. **Card (L2):** start the model proxy, create `local.env` outside the repo, run `kit check` on the entry, and record the result for Video 1.
7. **Claude:** write ADR-001 (two-machine architecture) and the first C4 context diagram.
8. Then Phase 1 baselines (section 11).

---

*Planned with Claude Code (Opus 5.5) on the Windows laptop, 18 Dec 2026. Source references: github.com/google-research/ple · ple-bench.com · kaggle.com/competitions/physical-engineerings-last-exam · github.com/alchaincyf/harness-engineering-orange-book.*
