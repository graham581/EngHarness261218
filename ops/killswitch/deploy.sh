#!/usr/bin/env bash
# Deploy the billing kill switch for project engharness-ple. Safe to re-run.
#
#   ops/killswitch/deploy.sh            deploy live (disables billing at the cap)
#   DRY_RUN=true ops/killswitch/deploy.sh   deploy in dry-run (only logs)
#   ops/killswitch/deploy.sh test       publish a fake over-cap notification
#
# Budget -> Pub/Sub topic "budget-alerts" -> function "billing-killswitch"
#   -> unlinks the project's billing account once monthly cost >= CAP.
set -euo pipefail

PROJECT=${PROJECT:-engharness-ple}
REGION=${REGION:-australia-southeast1}
BILLING_ACCOUNT=${BILLING_ACCOUNT:-01201D-755E77-26A882}
BUDGET_NAME=${BUDGET_NAME:-EngHarness PLE budget}
CAP=${CAP:-400}
CAP_CURRENCY=${CAP_CURRENCY:-AUD}
DRY_RUN=${DRY_RUN:-false}

TOPIC="budget-alerts"
FUNCTION="billing-killswitch"
SA_NAME="billing-killswitch"
SA="$SA_NAME@$PROJECT.iam.gserviceaccount.com"
BUILD_SA_NAME="function-builder"
BUILD_SA="$BUILD_SA_NAME@$PROJECT.iam.gserviceaccount.com"
HERE=$(cd "$(dirname "$0")" && pwd)

gc() { gcloud --project "$PROJECT" "$@"; }

if [[ ${1:-} == test ]]; then
  payload=$(printf '{"budgetDisplayName":"%s (TEST)","costAmount":%s,"currencyCode":"%s"}' \
    "$BUDGET_NAME" "$((CAP + 1))" "$CAP_CURRENCY")
  gc pubsub topics publish "$TOPIC" --message="$payload"
  echo "Published a fake over-cap message. Read the result with:"
  echo "  gcloud --project $PROJECT functions logs read $FUNCTION --region $REGION --limit 10"
  exit 0
fi

gc services enable cloudfunctions.googleapis.com run.googleapis.com eventarc.googleapis.com \
  pubsub.googleapis.com cloudbuild.googleapis.com artifactregistry.googleapis.com \
  cloudbilling.googleapis.com cloudresourcemanager.googleapis.com

gc pubsub topics describe "$TOPIC" >/dev/null 2>&1 || gc pubsub topics create "$TOPIC"

gc iam service-accounts describe "$SA" >/dev/null 2>&1 \
  || gc iam service-accounts create "$SA_NAME" --display-name="Billing kill switch"
# Unlinking billing from this project only. Run Invoker and Event Receiver let
# the Pub/Sub trigger call the function as this account.
for role in roles/billing.projectManager roles/run.invoker roles/eventarc.eventReceiver; do
  gc projects add-iam-policy-binding "$PROJECT" --member="serviceAccount:$SA" \
    --role="$role" --condition=None >/dev/null
done

# New projects give Cloud Build no default build rights, so the function is built
# by its own account holding only the builder role.
gc iam service-accounts describe "$BUILD_SA" >/dev/null 2>&1 \
  || gc iam service-accounts create "$BUILD_SA_NAME" --display-name="Cloud Functions builder"
gc projects add-iam-policy-binding "$PROJECT" --member="serviceAccount:$BUILD_SA" \
  --role=roles/cloudbuild.builds.builder --condition=None >/dev/null

gc functions deploy "$FUNCTION" \
  --gen2 --runtime=python312 --region="$REGION" \
  --source="$HERE" --entry-point=on_budget_message \
  --trigger-topic="$TOPIC" \
  --service-account="$SA" --trigger-service-account="$SA" \
  --build-service-account="projects/$PROJECT/serviceAccounts/$BUILD_SA" \
  --max-instances=1 --memory=256Mi \
  --set-env-vars="PROJECT_ID=$PROJECT,CAP=$CAP,CAP_CURRENCY=$CAP_CURRENCY,DRY_RUN=$DRY_RUN"

budget=$(gcloud billing budgets list --billing-account="$BILLING_ACCOUNT" \
  --billing-project="$PROJECT" --filter="displayName='$BUDGET_NAME'" --format="value(name)")
[[ -n $budget ]] || { echo "Budget '$BUDGET_NAME' not found"; exit 1; }
topic_path="projects/$PROJECT/topics/$TOPIC"
linked=$(gcloud billing budgets describe "$budget" --billing-project="$PROJECT" \
  --format="value(notificationsRule.pubsubTopic)")
if [[ $linked != "$topic_path" ]]; then
  # Linking lets Google's billing account publish to the topic. If the org's
  # domain restricted sharing blocks it, see ops/killswitch/README.md.
  gcloud billing budgets update "$budget" --billing-project="$PROJECT" \
    --notifications-rule-pubsub-topic="$topic_path" >/dev/null
fi

echo "Kill switch deployed: cap $CAP $CAP_CURRENCY, dry run: $DRY_RUN."
