# Billing kill switch

Budget "EngHarness PLE budget" → Pub/Sub topic `budget-alerts` → Cloud Run function
`billing-killswitch` (australia-southeast1). When the month's cost reaches **AUD 400**,
the function unlinks the billing account from `engharness-ple`, which stops everything
paid in the project: the VM and all model calls. Other projects are not affected.

- Deploy or update: `ops/killswitch/deploy.sh` (`DRY_RUN=true` to only log).
- Test: deploy with `DRY_RUN=true`, then `ops/killswitch/deploy.sh test`. **Never run
  `test` against the live function: it really disables billing.**
- Logs: `gcloud --project engharness-ple functions logs read billing-killswitch --region australia-southeast1`

## Limits

- Google's cost data lags by hours (sometimes about a day), so spend can overshoot the cap.
- The cap is per calendar month, because budgets count per month.
- After it trips: re-link billing in the console (Billing → Account management →
  link the project). Resources may be deleted if billing stays off for long.

## Linking the budget under domain restricted sharing

The forgeos.tech organisation only allows its own Workspace members in IAM policies,
and linking a budget to a topic grants publish rights to Google's
`billing-budget-alert@system.gserviceaccount.com`. It was linked on 2026-12-18 with a
project-level exception that was on for under two minutes:

1. `gcloud org-policies set-policy` with `allowAll: true` for
   `iam.allowedPolicyMemberDomains` on `projects/engharness-ple`.
2. `gcloud billing budgets update ... --notifications-rule-pubsub-topic=...`
   (retry: the exception takes a minute or two to apply).
3. `gcloud org-policies delete iam.allowedPolicyMemberDomains --project=engharness-ple`.

The publish grant stays after step 3. Repeat only if the topic is ever recreated.
