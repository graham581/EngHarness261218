# ADR-001: Cloud model ladder, Gemini 4 Argon submission, and a two-machine setup

- Status: accepted; decision 5 superseded by [ADR-002](002-drop-raspberry-pi-demo.md)
- Date: 2026-12-18
- Supersedes: the local-model plan in `HANDOVER-20261218-engstream-kickoff.md`
  (section 2 "Local-model hook", section 4, open items 4 and 5)

## Context

The kickoff plan had most development runs on a local model served from the Mac Mini, as
the channel's hook ("can a home machine compete with the cloud?"), with Claude Opus 5.5
as the likely submission model. Setup on 2026-12-18 changed the facts:

- **The Mac has 16 GB of memory, not the 24 GB planned.** Docker (Colima) gets 12 GB of
  it. The largest dev task needs about 16.25 GB, and a 20-30B local model would compete
  with Docker for the same memory.
- **The Mac is ARM; the task images are amd64.** The kit warns that emulation slows tasks
  and lowers scores on timed verifiers.
- **The rules require a Google-sponsored model for the submission anyway**
  (`docs/rules.md`: `artifacts/` must come from the declared `google-cloud/<id>` model).
  Local-model runs could never be submitted.
- **Claude Opus 5.5 is not available to us yet.** The new GCP project `engharness-ple`
  starts with an Opus quota of 0. Google refused the increase on 2026-12-18 ("new project,
  wait 48 h or build billing history"). The Gemini and Gemma models work straight away.
- The deadline (2027-01-05) leaves no slack to wait on quota decisions.

We still want what the local-model plan was after: a harness hardened by weak models,
because a weak model exposes missing structure (checklists, deterministic checks, budgets,
the maths engine) quickly and cheaply. But fixes for a weak model can also hold a strong
model back (rigid scripts, simplified prompts, small context), so the weak model cannot be
the judge of what to keep.

## Decision

1. **Cloud models only for development.** No local model server. All runs call the
   competition's models through `kit/model_proxy` (LiteLLM), backed by Vertex AI in
   project `engharness-ple`.
2. **A three-rung model ladder**, all Google-sponsored and all confirmed working on
   `engharness-ple` on 2026-12-18:

   | Rung | `model_api` | Use |
   |---|---|---|
   | Weak | `google-cloud/gemma-4-26b` | Stress test: finds missing structure cheaply |
   | Middle | `google-cloud/gemini-3.8-flash` | Fast, cheap iteration |
   | Strong | `google-cloud/gemini-4-argon` | **Submission model and referee** |

   A harness change is **kept only if it does not lower Argon's score** on the dev and
   holdout sets, whatever it does on the lower rungs. Ladder results are reported per
   rung. We do not pursue the Opus quota.
3. **Local grading uses Gemini 4 Argon as the judge** (`JUDGE_MODEL=gemini-4-argon` in
   `local.env`) for every rung, so scores across rungs are comparable. The leaderboard
   judges with Claude Opus 5.5, so local scores compare our own versions reliably but only
   approximate leaderboard scores.
4. **Two machines:**
   - **Mac Mini (ARM, 16 GB):** development, tests, `kit check`, single light-task smoke
     runs, and the model proxy for those runs.
   - **GCP x86 VM (about 8 vCPU / 32 GB, in `engharness-ple`):** full dev-set and holdout
     runs with native amd64 images. Started only for runs, stopped automatically when
     idle, and its spend logged in the repo. It runs its own model proxy, so no private
     link to the Mac is needed.
5. **One Raspberry Pi demonstration, outside development.** A small local model on a
   Raspberry Pi attempts the kit's smoke task (write `/app/hello.txt`, send `done`) as an
   `openai-compatible/<model>` local-only entry. It is channel content, not a development
   rung: it is never tuned for and never decides what the harness keeps. A real on-device
   model for the Pi waits for the RC phase, after the deadline.

## Consequences

- **Easier:** the weak rung surfaces structural gaps cheaply; Argon as referee stops
  weak-model fixes from hurting the submission. No local-model serving, no Tailscale link,
  no memory contention on the Mac. Full runs are native amd64.
- **Harder:** every run costs money (budget alert: AUD 450 at 50/90/100%), and the ladder
  multiplies runs, so lower rungs run on subsets unless a full run is justified. Local
  scores drift from the leaderboard because the judge differs. Argon is slow to answer
  (148 s for the `kit check` model stage), so time budgets matter more.
- **Channel:** "home machine versus the cloud" becomes "weak model versus strong model",
  measured on one harness, plus the one-off "can a Raspberry Pi do it?" video.
- **Revisit if:** Argon scores poorly on the baselines, or Opus quota arrives without
  effort. Either would need a new ADR superseding the submission choice in decision 2.
