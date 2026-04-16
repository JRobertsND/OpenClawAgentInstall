# ```bash
# #!/bin/bash
# set -e

# echo "========================================="
# echo "  OpenClaw Agent Setup Script"
# echo "========================================="
# echo ""

# # 1. Prompt for agent name
# read -p "Enter agent name: " AGENT_NAME
# if [ -z "$AGENT_NAME" ]; then
#   echo "Error: Agent name cannot be empty."
#   exit 1
# fi

# echo ""
# echo "Setting up agent: $AGENT_NAME"
# echo ""

# # 2. Create a dedicated user for the agent
# AGENT_USER="openclaw-${AGENT_NAME,,}" # lowercase
# if id "$AGENT_USER" &>/dev/null; then
#   echo "User '$AGENT_USER' already exists. Skipping creation."
# else
#   echo "Creating user '$AGENT_USER'..."
#   sudo useradd -m -s /bin/bash "$AGENT_USER"
#   echo "User '$AGENT_USER' created."
# fi

# # 3. Install Node.js (if not installed)
# if ! command -v node &>/dev/null; then
#   echo "Installing Node.js..."
#   curl -fsSL https://deb.nodesource.com/setup_22.x | sudo -E bash -
#   sudo apt-get install -y nodejs
#   echo "Node.js installed: $(node -v)"
# else
#   echo "Node.js already installed: $(node -v)"
# fi

# # 4. Install OpenClaw globally (if not installed)
# if ! command -v openclaw &>/dev/null; then
#   echo "Installing OpenClaw..."
#   sudo npm install -g openclaw
#   echo "OpenClaw installed."
# else
#   echo "OpenClaw already installed."
# fi

# # 5. Set up workspace directory for the agent
# WORKSPACE="/home/$AGENT_USER/.openclaw/workspace"
# sudo -u "$AGENT_USER" mkdir -p "$WORKSPACE"
# echo "Workspace created at $WORKSPACE"

# # 6. Prompt for API key
# echo ""
# read -p "Enter your OpenRouter API key (or press Enter to skip for now): " API_KEY
# if [ -n "$API_KEY" ]; then
#   sudo -u "$AGENT_USER" bash -c "cat > /home/$AGENT_USER/.openclaw/.env << EOF
# OPENROUTER_API_KEY=$API_KEY
# EOF"
#   echo "API key saved."
# else
#   echo "Skipped. You can configure the API key later."
# fi

# # 7. Summary
# echo ""
# echo "========================================="
# echo "  Setup Complete!"
# echo "========================================="
# echo "  Agent Name:  $AGENT_NAME"
# echo "  User:        $AGENT_USER"
# echo "  Workspace:   $WORKSPACE"
# echo ""
# echo "  Next steps:"
# echo "    1. Switch to the agent user:  sudo su - $AGENT_USER"
# echo "    2. Start OpenClaw:            openclaw start"
# echo "    3. Configure your agent's IDENTITY.md, SOUL.md, USER.md"
# echo "========================================="
# ```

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