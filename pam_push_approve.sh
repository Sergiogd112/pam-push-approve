#!/bin/bash

# Configuration
CONFIG_FILE="/etc/pam_push_approve.conf"
if [ -f "$CONFIG_FILE" ]; then
    source "$CONFIG_FILE"
else
    echo "Config file not found: $CONFIG_FILE"
    exit 1
fi

# Requirements
if ! command -v jq &> /dev/null; then
    echo "Error: jq is required but not installed."
    exit 1
fi

# PAM Environment Variables
# PAM_USER, PAM_RHOST, PAM_SERVICE, PAM_TTY are available
USER=$PAM_USER
SERVICE=$PAM_SERVICE

# Only trigger for specific users (optional whitelist in config)
if [ -n "$TARGET_USERS" ]; then
    if [[ ! " ${TARGET_USERS[@]} " =~ " ${USER} " ]]; then
        exit 0 # Skip checks for non-targeted users
    fi
fi

# Generate unique ID
REQUEST_ID=$(tr -dc A-Za-z0-9 </dev/urandom | head -c 8)
HOSTNAME=$(hostname)

# Message Text
TEXT="🔐 *Sudo Request*
User: \`$USER\`
Host: \`$HOSTNAME\`
Service: \`$SERVICE\`
ID: \`$REQUEST_ID\`"

# Keyboard (Inline Buttons)
KEYBOARD='{"inline_keyboard":[[{"text":"✅ Approve","callback_data":"approve:'"$REQUEST_ID"'"},{"text":"❌ Deny","callback_data":"deny:'"$REQUEST_ID"'"}]]}'

# Send Notification
RESPONSE=$(curl -s -X POST "https://api.telegram.org/bot$BOT_TOKEN/sendMessage" \
    -d chat_id="$CHAT_ID" \
    -d text="$TEXT" \
    -d parse_mode="Markdown" \
    -d reply_markup="$KEYBOARD")

if [[ $(echo "$RESPONSE" | jq '.ok') != "true" ]]; then
    echo "Failed to send Telegram notification."
    exit 1
fi

echo "Waiting for approval..."

# Polling Loop
TIMEOUT=60
START_TIME=$(date +%s)

# Get initial offset
OFFSET=$(curl -s "https://api.telegram.org/bot$BOT_TOKEN/getUpdates?limit=1" | jq '.result[-1].update_id // 0' 2>/dev/null)
OFFSET=$((OFFSET + 1))

while true; do
    CURRENT_TIME=$(date +%s)
    ELAPSED=$((CURRENT_TIME - START_TIME))
    
    if [ $ELAPSED -ge $TIMEOUT ]; then
        echo "Timeout waiting for approval."
        exit 1
    fi

    # Poll updates
    UPDATES=$(curl -s "https://api.telegram.org/bot$BOT_TOKEN/getUpdates?offset=$OFFSET&timeout=10")
    
    # Check for callbacks
    CALLBACKS=$(echo "$UPDATES" | jq -r '.result[] | select(.callback_query != null) | .callback_query.data')
    
    for DATA in $CALLBACKS; do
        ACTION=$(echo "$DATA" | cut -d':' -f1)
        ID=$(echo "$DATA" | cut -d':' -f2)
        
        if [ "$ID" == "$REQUEST_ID" ]; then
            if [ "$ACTION" == "approve" ]; then
                # Acknowledge the callback
                CB_ID=$(echo "$UPDATES" | jq -r ".result[] | select(.callback_query.data == \"$DATA\") | .callback_query.id")
                curl -s -X POST "https://api.telegram.org/bot$BOT_TOKEN/answerCallbackQuery" -d callback_query_id="$CB_ID" -d text="Approved" > /dev/null
                exit 0
            elif [ "$ACTION" == "deny" ]; then
                # Acknowledge
                CB_ID=$(echo "$UPDATES" | jq -r ".result[] | select(.callback_query.data == \"$DATA\") | .callback_query.id")
                curl -s -X POST "https://api.telegram.org/bot$BOT_TOKEN/answerCallbackQuery" -d callback_query_id="$CB_ID" -d text="Denied" > /dev/null
                exit 1
            fi
        fi
    done
    
    # Update offset
    LAST_ID=$(echo "$UPDATES" | jq '.result[-1].update_id // 0')
    if [ "$LAST_ID" -ne "0" ]; then
        OFFSET=$((LAST_ID + 1))
    fi
    
    sleep 1
done
