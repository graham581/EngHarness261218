# Cost log

Every run costs money (ADR-001). Budget alert: AUD 450 for project `engharness-ple`,
emails at 50%, 90% and 100%. A budget only warns; it never stops spending.

## What bills

| Item | Bills when |
|---|---|
| Eval VM (`ple-eval`, e2-standard-8, Sydney) | Running. It stops itself after 30 idle minutes. |
| VM disk (300 GB pd-balanced) | Always, until the VM is deleted, even while stopped |
| Vertex AI model calls (all three ladder rungs and the judge) | Per token, from the Mac or the VM |
| Secret Manager (`hf-token`) | Negligible |

Check current prices in the Google Cloud console (Billing → Reports) rather than
trusting figures copied here.

## Logs

- `vm-sessions.csv`: appended by `ops/vm/vm.sh` on create, start, stop and delete.
  Auto-stops on idle are not logged here; `ops/vm/vm.sh status` shows the last stop.
- Per-run spend: add a row below after each eval run, from Billing → Reports.

| Date | Run (git tag) | Rung(s) | Tasks | VM hours | Spend (AUD) | Notes |
|---|---|---|---|---|---|---|
