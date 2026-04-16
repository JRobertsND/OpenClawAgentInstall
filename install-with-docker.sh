#!/bin/bash
set -euo pipefail

read -p "Enter agent name: " AGENT_NAME_RAW
if [ -z "$AGENT_NAME_RAW" ]; then
  echo "Error: Agent name cannot be empty."
  exit 1
fi

AGENT_NAME=$(echo "$AGENT_NAME_RAW" | tr '[:upper:]' '[:lower:]' | tr -cd 'a-z0-9-')
if [ -z "$AGENT_NAME" ]; then
  echo "Error: invalid agent name."
  exit 1
fi

DOCKER_USER="docker-$AGENT_NAME"
CONTAINER_NAME="openclaw-$AGENT_NAME"
IMAGE_NAME="openclaw-agent-$AGENT_NAME"
WORKSPACE="/home/$DOCKER_USER/openclaw-workspace"

if ! id "$DOCKER_USER" >/dev/null 2>&1; then
  sudo useradd -m -s /bin/bash "$DOCKER_USER"
fi

if ! command -v docker >/dev/null 2>&1; then
  sudo apt-get update
  sudo apt-get install -y ca-certificates curl gnupg
  sudo install -m 0755 -d /etc/apt/keyrings
  curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
  sudo chmod a+r /etc/apt/keyrings/docker.gpg
  echo \
    "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu \
    $(. /etc/os-release && echo "$VERSION_CODENAME") stable" | \
    sudo tee /etc/apt/sources.list.d/docker.list > /dev/null
  sudo apt-get update
  sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin
fi

sudo usermod -aG docker "$DOCKER_USER"
sudo -u "$DOCKER_USER" mkdir -p "$WORKSPACE"

read -s -p "Enter your OpenRouter API key (or press Enter to skip): " API_KEY
echo

ENVFILE=""
if [ -n "$API_KEY" ]; then
  ENVFILE="/home/$DOCKER_USER/openclaw.env"
  printf 'OPENROUTER_API_KEY=%s\n' "$API_KEY" | sudo tee "$ENVFILE" >/dev/null
  sudo chown "$DOCKER_USER:$DOCKER_USER" "$ENVFILE"
  sudo chmod 600 "$ENVFILE"
fi

TMPDIR=$(mktemp -d)
cat > "$TMPDIR/Dockerfile" <<'EOF'
FROM node:22-slim
RUN npm install -g openclaw
RUN mkdir -p /root/.openclaw/workspace
WORKDIR /root/.openclaw/workspace
ENTRYPOINT ["openclaw"]
CMD ["start"]
EOF

sudo docker build -t "$IMAGE_NAME" "$TMPDIR"
rm -rf "$TMPDIR"

if sudo docker ps -a --format '{{.Names}}' | grep -Fxq "$CONTAINER_NAME"; then
  sudo docker rm -f "$CONTAINER_NAME"
fi

DOCKER_ARGS=(
  run -d
  --name "$CONTAINER_NAME"
  --restart unless-stopped
  -v "$WORKSPACE:/root/.openclaw/workspace"
)

if [ -n "$ENVFILE" ]; then
  DOCKER_ARGS+=(--env-file "$ENVFILE")
fi

DOCKER_ARGS+=("$IMAGE_NAME")

sudo docker "${DOCKER_ARGS[@]}"