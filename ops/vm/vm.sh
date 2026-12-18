#!/usr/bin/env bash
# Manage the PLE eval VM on Google Cloud.
#
#   ops/vm/vm.sh setup    one-off: service account, its roles, HF token secret
#   ops/vm/vm.sh create   create the VM (asks first; it starts billing)
#   ops/vm/vm.sh start    start a stopped VM
#   ops/vm/vm.sh stop     stop it now (it also stops itself when idle)
#   ops/vm/vm.sh ssh      log in as the "ple" user
#   ops/vm/vm.sh status   state, last start and last stop
#   ops/vm/vm.sh delete   delete the VM and its disk (asks first)
#
# Settings can be overridden with environment variables, e.g.
#   MACHINE=e2-standard-16 ops/vm/vm.sh create
# create, start, stop and delete are appended to docs/costs/vm-sessions.csv.
set -euo pipefail

PROJECT=${PROJECT:-engharness-ple}
ZONE=${ZONE:-australia-southeast1-b}
NAME=${NAME:-ple-eval}
MACHINE=${MACHINE:-e2-standard-8}
DISK_GB=${DISK_GB:-300}
IDLE_LIMIT_MINUTES=${IDLE_LIMIT_MINUTES:-30}
HF_TOKEN_FILE=${HF_TOKEN_FILE:-$HOME/.cache/huggingface/token}

SA_NAME=ple-runner
SA="$SA_NAME@$PROJECT.iam.gserviceaccount.com"
HERE=$(cd "$(dirname "$0")" && pwd)
COST_LOG="$HERE/../../docs/costs/vm-sessions.csv"

gc() { gcloud --project "$PROJECT" "$@"; }

log_session() {
  printf '%s,%s,%s,%s,%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$1" "$NAME" "$MACHINE" "$ZONE" \
    >> "$COST_LOG"
}

confirm() {
  read -r -p "$1 Type yes to continue: " answer
  [[ $answer == yes ]] || { echo "Cancelled."; exit 1; }
}

cmd_setup() {
  gc iam service-accounts describe "$SA" >/dev/null 2>&1 \
    || gc iam service-accounts create "$SA_NAME" --display-name="PLE eval runner"
  gc projects add-iam-policy-binding "$PROJECT" --member="serviceAccount:$SA" \
    --role=roles/aiplatform.user --condition=None >/dev/null
  if ! gc secrets describe hf-token >/dev/null 2>&1; then
    [[ -s $HF_TOKEN_FILE ]] || { echo "No Hugging Face token at $HF_TOKEN_FILE"; exit 1; }
    gc secrets create hf-token --replication-policy=automatic --data-file="$HF_TOKEN_FILE"
  fi
  gc secrets add-iam-policy-binding hf-token --member="serviceAccount:$SA" \
    --role=roles/secretmanager.secretAccessor >/dev/null
  echo "Setup done: $SA can call Vertex AI and read the hf-token secret."
}

cmd_create() {
  confirm "Create $NAME ($MACHINE, ${DISK_GB} GB disk) in $ZONE? It bills while running, and the disk bills until deleted."
  gc compute instances create "$NAME" \
    --zone="$ZONE" \
    --machine-type="$MACHINE" \
    --image-family=debian-13 --image-project=debian-cloud \
    --boot-disk-size="${DISK_GB}GB" --boot-disk-type=pd-balanced \
    --service-account="$SA" --scopes=cloud-platform \
    --shielded-secure-boot \
    --metadata="idle-limit-minutes=$IDLE_LIMIT_MINUTES" \
    --metadata-from-file=startup-script="$HERE/startup.sh"
  log_session create
  echo "First boot installs Docker, uv and the repos: allow about 5 minutes."
  echo "Watch it with: gcloud --project $PROJECT compute instances get-serial-port-output $NAME --zone $ZONE | grep startup-script"
}

cmd_start() { gc compute instances start "$NAME" --zone="$ZONE"; log_session start; }
cmd_stop() { gc compute instances stop "$NAME" --zone="$ZONE"; log_session stop; }
cmd_ssh() { gc compute ssh "$NAME" --zone="$ZONE" -- -t 'sudo -iu ple'; }

cmd_status() {
  gc compute instances describe "$NAME" --zone="$ZONE" \
    --format="table(name,status,machineType.basename(),lastStartTimestamp,lastStopTimestamp)"
}

cmd_delete() {
  confirm "Delete $NAME and its disk? Everything on it is lost."
  gc compute instances delete "$NAME" --zone="$ZONE" --quiet
  log_session delete
}

case "${1:-}" in
  setup | create | start | stop | ssh | status | delete) "cmd_$1" ;;
  *) sed -n '2,15p' "$0"; exit 1 ;;
esac
