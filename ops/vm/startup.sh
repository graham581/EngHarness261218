#!/usr/bin/env bash
# Startup script for the PLE eval VM (Debian 13, x86). GCE runs it as root on
# every boot. The first boot installs everything; every boot (re)installs the
# model proxy service and the idle auto-stop timer.
#
# Layout on the VM, all owned by user "ple":
#   /home/ple/ple                 google-research/ple kit
#   /home/ple/EngHarness261218    our entry
#   /home/ple/local.env           model proxy settings (VM-only key, never leaves the VM)
set -euo pipefail

RUN_USER=ple
HOME_DIR=/home/$RUN_USER
SETUP_MARK=/var/lib/ple-setup-done

metadata() {
  curl -fs -H "Metadata-Flavor: Google" \
    "http://metadata.google.internal/computeMetadata/v1/$1"
}

PROJECT=$(metadata project/project-id)
IDLE_LIMIT_MINUTES=$(metadata instance/attributes/idle-limit-minutes || echo 30)

as_user() { sudo -u "$RUN_USER" -H "$@"; }

first_boot_setup() {
  apt-get update
  apt-get install -y ca-certificates curl git python3

  # Docker Engine from Docker's own apt repository.
  install -m 0755 -d /etc/apt/keyrings
  curl -fsSL https://download.docker.com/linux/debian/gpg -o /etc/apt/keyrings/docker.asc
  local codename
  # shellcheck source=/dev/null
  codename=$(. /etc/os-release && echo "$VERSION_CODENAME")
  echo "deb [arch=amd64 signed-by=/etc/apt/keyrings/docker.asc]" \
    "https://download.docker.com/linux/debian $codename stable" \
    > /etc/apt/sources.list.d/docker.list
  apt-get update
  apt-get install -y docker-ce docker-ce-cli containerd.io \
    docker-buildx-plugin docker-compose-plugin

  id "$RUN_USER" >/dev/null 2>&1 || useradd -m -s /bin/bash -G docker "$RUN_USER"

  as_user bash -c 'curl -LsSf https://astral.sh/uv/install.sh | sh'
  as_user git clone https://github.com/google-research/ple.git "$HOME_DIR/ple"
  as_user git clone https://github.com/graham581/EngHarness261218.git \
    "$HOME_DIR/EngHarness261218"

  # Hugging Face token for the gated dev dataset, from Secret Manager.
  as_user mkdir -p "$HOME_DIR/.cache/huggingface"
  gcloud secrets versions access latest --secret=hf-token --project="$PROJECT" \
    > "$HOME_DIR/.cache/huggingface/token"
  chown "$RUN_USER:$RUN_USER" "$HOME_DIR/.cache/huggingface/token"
  chmod 600 "$HOME_DIR/.cache/huggingface/token"

  # Model proxy settings. The key is generated here and never leaves the VM.
  local key
  key=$(python3 -c 'import secrets; print(secrets.token_hex(24))')
  (
    umask 077
    cat > "$HOME_DIR/local.env" <<EOF
VERTEXAI_PROJECT=$PROJECT
MODEL_PROXY_KEY=$key
MODEL_PROXY_URL=http://localhost:4000
JUDGE_MODEL=gemini-4-argon
EOF
  )
  chown "$RUN_USER:$RUN_USER" "$HOME_DIR/local.env"

  touch "$SETUP_MARK"
}

install_services() {
  # Model proxy: serves the google-cloud models from Vertex AI, using the VM's
  # service account for credentials.
  cat > /etc/systemd/system/ple-model-proxy.service <<EOF
[Unit]
Description=PLE kit model proxy (LiteLLM -> Vertex AI)
After=network-online.target
Wants=network-online.target

[Service]
User=$RUN_USER
WorkingDirectory=$HOME_DIR/ple
EnvironmentFile=$HOME_DIR/local.env
Environment=PATH=$HOME_DIR/.local/bin:/usr/local/bin:/usr/bin:/bin
ExecStart=$HOME_DIR/ple/kit/model_proxy/start.sh
Restart=on-failure

[Install]
WantedBy=multi-user.target
EOF

  # Idle auto-stop. Copied out of the repo so the root-run script is not
  # writable by the ple user.
  install -m 0755 "$HOME_DIR/EngHarness261218/ops/idle_stop.py" /usr/local/sbin/idle-stop.py

  cat > /etc/systemd/system/idle-stop.service <<EOF
[Unit]
Description=Power off the eval VM after $IDLE_LIMIT_MINUTES idle minutes

[Service]
Type=oneshot
Environment=IDLE_LIMIT_MINUTES=$IDLE_LIMIT_MINUTES
ExecStart=/usr/bin/python3 /usr/local/sbin/idle-stop.py
EOF

  cat > /etc/systemd/system/idle-stop.timer <<'EOF'
[Unit]
Description=Check every 5 minutes whether the eval VM is idle

[Timer]
OnBootSec=5min
OnUnitActiveSec=5min

[Install]
WantedBy=timers.target
EOF

  systemctl daemon-reload
  systemctl enable --now ple-model-proxy.service idle-stop.timer
}

[[ -f $SETUP_MARK ]] || first_boot_setup
install_services
echo "ple startup: done (idle limit ${IDLE_LIMIT_MINUTES} min)"
