# ADR-001: Cloud models only, Gemini 4 Argon, and a two-machine setup

- Status: proposed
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
  wait 48 h or build billing history"). The Gemini models work straight away.
- The deadline (2027-01-05) leaves no slack to wait on quota decisions.

## Decision

1. **Cloud models only.** No local model server. All runs call the competition's models
   through `kit/model_proxy` (LiteLLM), backed by Vertex AI in project `engharness-ple`.
2. **Submit with `google-cloud/gemini-4-argon`, and use it for all development.**
   We do not pursue the Opus quota or an Opus-versus-Argon comparison.
3. **Local grading uses Gemini 4 Argon as the judge** (`JUDGE_MODEL=gemini-4-argon` in
   `local.env`). The leaderboard judges with Claude Opus 5.5, so local scores compare our
   own versions reliably but only approximate leaderboard scores.
4. **Two machines:**
   - **Mac Mini (ARM, 16 GB):** development, tests, `kit check`, single light-task smoke
     runs, and the model proxy for those runs.
   - **GCP x86 VM (about 8 vCPU / 32 GB, in `engharness-ple`):** full dev-set and holdout
     runs with native amd64 images. Started only for runs, stopped automatically when
     idle, and its spend logged in the repo. It runs its own model proxy, so no private
     link to the Mac is needed.

## Consequences

- **Easier:** one model everywhere, so dev scores reflect the submission. No local-model
  tuning, no Tailscale link, no memory contention on the Mac. Full runs are native amd64.
- **Harder:** every run costs money (budget alert: AUD 450 at 50/90/100%). Local scores
  drift from the leaderboard because the judge differs. Argon is slow to answer (148 s for
  the `kit check` model stage), so time budgets matter more.
- **Channel:** the "home machine versus the cloud" hook is gone. The story becomes the
  harness engineering itself, measured on one model.
- **Revisit if:** Argon scores poorly on the baselines, or Opus quota arrives without
  effort. Either would need a new ADR superseding decision 2.
