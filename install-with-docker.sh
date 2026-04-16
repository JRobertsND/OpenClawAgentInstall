#!/bin/bash
set -euo pipefail

echo "========================================="
echo "  OpenClaw Agent Setup Script (Docker)"
echo "========================================="
echo ""

# 1. Prompt for agent name
read -p "Enter agent name: " AGENT_NAME_RAW
if [ -z "$AGENT_NAME_RAW" ]; then
  echo "Error: Agent name cannot be empty."
  exit 1
fi

# Sanitize agent name for usernames/container names
AGENT_NAME=$(echo "$AGENT_NAME_RAW" | tr '[:upper:]' '[:lower:]' | tr -cd 'a-z0-9-')
if [ -z "$AGENT_NAME" ]; then
  echo "Error: agent name must contain letters, numbers, or hyphens."
  exit 1
fi

echo ""
echo "Setting up agent: $AGENT_NAME"
echo ""

# 2. Create a dedicated docker user
DOCKER_USER="docker-$AGENT_NAME"
if id "$DOCKER_USER" &>/dev/null; then
  echo "User '$DOCKER_USER' already exists. Skipping creation."
else
  echo "Creating user '$DOCKER_USER'..."
  sudo useradd -m -s /bin/bash "$DOCKER_USER"
  echo "User '$DOCKER_USER' created."
fi

# 3. Install Docker (if not installed)
if ! command -v docker &>/dev/null; then
  echo "Installing Docker..."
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

  echo "Docker installed: $(docker --version)"
else
  echo "Docker already installed: $(docker --version)"
fi

# 4. Add docker user to docker group
sudo usermod -aG docker "$DOCKER_USER"
echo "User '$DOCKER_USER' added to docker group."

# 5. Create persistent workspace on host
WORKSPACE="/home/$DOCKER_USER/openclaw-workspace"
sudo -u "$DOCKER_USER" mkdir -p "$WORKSPACE"
echo "Host workspace created at $WORKSPACE"

# 6. Prompt for API key securely
echo ""
read -s -p "Enter your OpenRouter API key (or press Enter to skip): " API_KEY
echo ""

ENV_FILE="/home/$DOCKER_USER/openclaw.env"
if [ -n "$API_KEY" ]; then
  echo "Saving API key to $ENV_FILE"
  printf "OPENROUTER_API_KEY=%s\n" "$API_KEY" | sudo tee "$ENV_FILE" > /dev/null
  sudo chown "$DOCKER_USER:$DOCKER_USER" "$ENV_FILE"
  sudo chmod 600 "$ENV_FILE"
else
  echo "Skipping API key setup."
fi

# 7. Build a lightweight OpenClaw Docker image
echo ""
echo "Building OpenClaw Docker image..."

IMAGE_NAME="openclaw-agent-$AGENT_NAME"
DOCKERFILE_DIR=$(mktemp -d)
DOCKERFILE_PATH="$DOCKERFILE_DIR/Dockerfile"

cat > "$DOCKERFILE_PATH" << 'DOCKERFILE_CONTENT'
FROM node:22-slim

RUN apt-get update && apt-get install -y \
    git \
    ca-certificates \
    python3 \
    make \
    g++ \
 && rm -rf /var/lib/apt/lists/*

RUN npm install -g openclaw

RUN mkdir -p /root/.openclaw/workspace
WORKDIR /root/.openclaw/workspace

ENTRYPOINT ["openclaw"]
CMD ["start"]
DOCKERFILE_CONTENT

sudo docker build -t "$IMAGE_NAME" -f "$DOCKERFILE_PATH" "$DOCKERFILE_DIR"
rm -rf "$DOCKERFILE_DIR"

echo "Docker image built."

# 8. Run or replace the container
CONTAINER_NAME="openclaw-$AGENT_NAME"
echo ""
echo "Starting container '$CONTAINER_NAME'..."

if sudo docker ps -a --format '{{.Names}}' | grep -Fxq "$CONTAINER_NAME"; then
  echo "Container '$CONTAINER_NAME' already exists. Removing old container..."
  sudo docker rm -f "$CONTAINER_NAME"
fi

DOCKER_ARGS=(
  run -d
  --name "$CONTAINER_NAME"
  --restart unless-stopped
  -v "$WORKSPACE:/root/.openclaw/workspace"
)

if [ -f "$ENV_FILE" ]; then
  DOCKER_ARGS+=(--env-file "$ENV_FILE")
fi

DOCKER_ARGS+=("$IMAGE_NAME")

sudo docker "${DOCKER_ARGS[@]}"

echo ""
echo "========================================="
echo "  Setup Complete!"
echo "========================================="
echo "  Agent Name:     $AGENT_NAME"
echo "  Docker User:    $DOCKER_USER"
echo "  Container:      $CONTAINER_NAME"
echo "  Workspace:      $WORKSPACE"
echo "  Image:          $IMAGE_NAME"
echo ""
echo "  Useful commands:"
echo "    View logs:       sudo docker logs -f $CONTAINER_NAME"
echo "    Shell into:      sudo docker exec -it $CONTAINER_NAME bash"
echo "    Stop agent:      sudo docker stop $CONTAINER_NAME"
echo "    Restart agent:   sudo docker restart $CONTAINER_NAME"
echo "    Remove agent:    sudo docker rm -f $CONTAINER_NAME"
echo ""
echo "  Configure your agent:"
echo "    Edit files in $WORKSPACE"
echo "    (IDENTITY.md, SOUL.md, USER.md)"
echo "========================================="