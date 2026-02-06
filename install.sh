#!/bin/bash

if [ "$EUID" -ne 0 ]; then
  echo "Please run as root"
  exit 1
fi

SCRIPT_PATH="/usr/local/bin/pam_push_approve.sh"
CONFIG_PATH="/etc/pam_push_approve.conf"

# Install Dependencies (Arch/Debian/Fedora detection)
if command -v pacman &> /dev/null; then
    pacman -S --noconfirm jq curl
elif command -v apt-get &> /dev/null; then
    apt-get update && apt-get install -y jq curl
elif command -v dnf &> /dev/null; then
    dnf install -y jq curl
fi

# Copy Script
cp pam_push_approve.sh "$SCRIPT_PATH"
chmod 755 "$SCRIPT_PATH"

# Setup Config
if [ ! -f "$CONFIG_PATH" ]; then
    if [ -f "config.env" ]; then
        cp config.env "$CONFIG_PATH"
    else
        echo "No config.env found. Copying example."
        cp config.env.example "$CONFIG_PATH"
        echo "⚠️  PLEASE EDIT $CONFIG_PATH with your Bot Token!"
    fi
    chmod 600 "$CONFIG_PATH" # Secure it!
fi

# Configure PAM
PAM_FILE="/etc/pam.d/sudo"
if grep -q "pam_push_approve.sh" "$PAM_FILE"; then
    echo "PAM module already configured."
else
    # Insert at the top of the file to run first
    # Using pam_exec.so. expose_authtok=1 is optional but useful if we wanted to process passwords
    sed -i '1i auth required pam_exec.so stdout /usr/local/bin/pam_push_approve.sh' "$PAM_FILE"
    echo "Configured $PAM_FILE"
fi

echo "Installation Complete."
echo "1. Create a NEW Telegram Bot via @BotFather"
echo "2. Get your Chat ID via @userinfobot"
echo "3. Edit $CONFIG_PATH"
