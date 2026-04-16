#!/bin/bash
set -euo pipefail

echo "========================================="
echo "  OpenClaw Agent Setup Script"
echo "========================================="
echo ""

if [ "$(id -u)" -ne 0 ]; then
  echo "Please run this script as root: sudo bash install.sh"
  exit 1
fi

read -p "Enter agent name: " AGENT_NAME_RAW
if [ -z "$AGENT_NAME_RAW" ]; then
  echo "Error: Agent name cannot be empty."
  exit 1
fi

AGENT_NAME=$(echo "$AGENT_NAME_RAW" | tr '[:upper:]' '[:lower:]' | tr -cd 'a-z0-9-')
if [ -z "$AGENT_NAME" ]; then
  echo "Error: agent name must contain only letters, numbers, or hyphens."
  exit 1
fi

AGENT_USER="openclaw-$AGENT_NAME"

echo ""
echo "Setting up agent: $AGENT_NAME"
echo ""

apt-get update
apt-get install -y curl ca-certificates sudo

if id "$AGENT_USER" >/dev/null 2>&1; then
  echo "User '$AGENT_USER' already exists. Skipping creation."
else
  useradd -m -s /bin/bash "$AGENT_USER"
  echo "User '$AGENT_USER' created."
fi

if ! command -v node >/dev/null 2>&1; then
  echo "Installing Node.js..."
  curl -fsSL https://deb.nodesource.com/setup_22.x | bash -
  apt-get install -y nodejs
fi

echo "Node version: $(node -v)"
echo "npm version: $(npm -v)"

if ! command -v openclaw >/dev/null 2>&1; then
  echo "Installing OpenClaw..."
  npm install -g openclaw
fi

if ! command -v openclaw >/dev/null 2>&1; then
  echo "Error: openclaw command not found after install."
  exit 1
fi

WORKSPACE="/home/$AGENT_USER/.openclaw/workspace"
sudo -u "$AGENT_USER" mkdir -p "$WORKSPACE"

echo ""
read -s -p "Enter your OpenRouter API key (or press Enter to skip for now): " API_KEY
echo ""

if [ -n "$API_KEY" ]; then
  install -d -m 700 -o "$AGENT_USER" -g "$AGENT_USER" "/home/$AGENT_USER/.openclaw"
  cat > "/home/$AGENT_USER/.openclaw/.env" <<EOF
OPENROUTER_API_KEY=$API_KEY
EOF
  chown "$AGENT_USER:$AGENT_USER" "/home/$AGENT_USER/.openclaw/.env"
  chmod 600 "/home/$AGENT_USER/.openclaw/.env"
fi

echo ""
echo "Setup complete."
echo "Run:"
echo "  sudo su - $AGENT_USER"
echo "  command -v openclaw"
echo "  openclaw start"