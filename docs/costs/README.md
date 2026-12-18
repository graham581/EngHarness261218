# Cost log

Every run costs money (ADR-001). Budget alert: AUD 450 for project `engharness-ple`,
emails at 50%, 90% and 100%. The budget itself only warns; the **kill switch disables
billing on the project at AUD 400 a month** (`ops/killswitch/`), with hours of lag.

## What bills

| Item | Bills when |
|---|---|
| Eval VM (`ple-eval`, e2-standard-8, Sydney) | Running. It stops itself after 30 idle minutes. |
| VM disk (300 GB pd-balanced) | Always, until the VM is deleted, even while stopped |
| Vertex AI model calls (all three ladder rungs and the judge) | Per token, from the Mac or the VM |
| Secret Manager (`hf-token`) | Negligible |
| Billing kill switch (function, topic) | Negligible; see `ops/killswitch/README.md` |

Check current prices in the Google Cloud console (Billing → Reports) rather than
trusting figures copied here.

## Logs

- `vm-sessions.csv`: appended by `ops/vm/vm.sh` on create, start, stop and delete.
  Auto-stops on idle are not logged here; `ops/vm/vm.sh status` shows the last stop.
- Per-run spend: add a row below after each eval run, from Billing → Reports.

| Date | Run (git tag) | Rung(s) | Tasks | VM hours | Spend (AUD) | Notes |
|---|---|---|---|---|---|---|
