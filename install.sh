#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Konstantin Kruglov

set -euo pipefail

INSTALL_CUSTOM_ICON="${INSTALL_CUSTOM_ICON:-true}"

CONFIRM_SCRIPT="$HOME/.local/bin/ssh-agent-confirm"

RUN_DIR="$HOME/.local/run"
SHARE_DIR="$HOME/.local/share/ssh-agent"

ICON_FILE="$SHARE_DIR/icon.icns"
ICON_URL="https://raw.githubusercontent.com/k0st1an/ssh-agent-confirm/main/icon.icns"

AGENT_SOCKET="$RUN_DIR/ssh-agent.sock"
AGENT_LABEL="local.ssh-agent"
AGENT_PLIST="$HOME/Library/LaunchAgents/${AGENT_LABEL}.plist"
AGENT_DOMAIN="gui/$(id -u)"
AGENT_SERVICE="${AGENT_DOMAIN}/${AGENT_LABEL}"

umask 077

# Check operating system
if [[ "$(uname -s)" != "Darwin" ]]; then
    echo "Error: this script requires macOS." >&2
    exit 1
fi

if [[ "$(id -u)" -eq 0 ]]; then
    echo "Error: do not run this script as root." >&2
    exit 1
fi

# Validate configuration
case "$INSTALL_CUSTOM_ICON" in
    true|false) ;;
    *)
        echo "Error: INSTALL_CUSTOM_ICON must be true or false." >&2
        exit 1
        ;;
esac

# Create directories
mkdir -p \
    "$HOME/.local/bin" \
    "$RUN_DIR" \
    "$SHARE_DIR" \
    "$HOME/Library/LaunchAgents"

chmod 700 "$RUN_DIR"

# Install custom icon
if [[ "$INSTALL_CUSTOM_ICON" == "true" ]]; then
    echo "Downloading SSH Agent Confirm icon..."

    ICON_TMP="$(mktemp "$SHARE_DIR/icon.XXXXXX")"

    if /usr/bin/curl \
        --fail \
        --silent \
        --show-error \
        --location \
        --connect-timeout 10 \
        --max-time 30 \
        --retry 2 \
        --output "$ICON_TMP" \
        "$ICON_URL" &&
        [[ "$(head -c 4 "$ICON_TMP")" == "icns" ]]; then

        mv -f "$ICON_TMP" "$ICON_FILE"
        chmod 644 "$ICON_FILE"

        echo "Custom icon installed."
    else
        rm -f "$ICON_TMP" "$ICON_FILE"
        echo "Warning: icon download failed. Using Terminal icon."
    fi
else
    rm -f "$ICON_FILE"
    echo "Custom icon disabled. Using Terminal icon."
fi

# Create confirmation script
echo "Creating ssh-agent-confirm..."

cat > "$CONFIRM_SCRIPT" <<'EOF'
#!/bin/bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Konstantin Kruglov

ICON_FILE="$HOME/.local/share/ssh-agent/icon.icns"
FALLBACK_ICON="/System/Applications/Utilities/Terminal.app/Contents/Resources/Terminal.icns"

if [[ ! -r "$ICON_FILE" ]]; then
    ICON_FILE="$FALLBACK_ICON"
fi

/usr/bin/osascript - "$1" "$ICON_FILE" >/dev/null <<'APPLESCRIPT'
on run argv
    set promptText to item 1 of argv
    set dialogIcon to caution

    try
        set dialogIcon to POSIX file (item 2 of argv) as alias
    end try

    display dialog promptText ¬
        with title "SSH Agent Confirm" ¬
        buttons {"Deny", "Allow"} ¬
        default button "Deny" ¬
        cancel button "Deny" ¬
        with icon dialogIcon
end run
APPLESCRIPT
EOF

chmod 700 "$CONFIRM_SCRIPT"

# Stop existing LaunchAgent
if launchctl print "$AGENT_SERVICE" >/dev/null 2>&1; then
    echo "Stopping existing SSH Agent..."
    launchctl bootout "$AGENT_SERVICE"
fi

# Remove stale socket
if [[ -S "$AGENT_SOCKET" ]]; then
    rm -f "$AGENT_SOCKET"
fi

# Create LaunchAgent
echo "Creating LaunchAgent..."

cat > "$AGENT_PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN"
    "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>${AGENT_LABEL}</string>

    <key>ProgramArguments</key>
    <array>
        <string>/usr/bin/ssh-agent</string>
        <string>-D</string>
        <string>-a</string>
        <string>${AGENT_SOCKET}</string>
    </array>

    <key>EnvironmentVariables</key>
    <dict>
        <key>SSH_ASKPASS</key>
        <string>${CONFIRM_SCRIPT}</string>
        <key>SSH_ASKPASS_REQUIRE</key>
        <string>force</string>
    </dict>

    <key>RunAtLoad</key>
    <true/>

    <key>KeepAlive</key>
    <true/>
</dict>
</plist>
EOF

chmod 644 "$AGENT_PLIST"

# Validate LaunchAgent
plutil -lint "$AGENT_PLIST"

# Start SSH Agent
echo "Starting SSH Agent..."

launchctl enable "$AGENT_SERVICE"
launchctl bootstrap "$AGENT_DOMAIN" "$AGENT_PLIST"

# Wait for agent socket
for ((i = 0; i < 50; i++)); do
    [[ -S "$AGENT_SOCKET" ]] && break
    sleep 0.1
done

if [[ ! -S "$AGENT_SOCKET" ]]; then
    echo "Error: SSH Agent socket was not created." >&2
    exit 1
fi

# Verify agent connectivity
status=0
SSH_AUTH_SOCK="$AGENT_SOCKET" /usr/bin/ssh-add -l || status=$?

if [[ "$status" -gt 1 ]]; then
    echo "Error: cannot connect to SSH Agent." >&2
    exit 1
fi

# Print installation instructions
cat <<'EOF'

SSH Agent Confirm successfully installed.

Configure your shell:

  Zsh: ~/.zshenv
  Bash: ~/.bashrc

Add the following:

    if [[ -z "$SSH_CONNECTION" ]]; then
        export SSH_AUTH_SOCK="$HOME/.local/run/ssh-agent.sock"
    fi

For Bash, ensure ~/.bash_profile sources ~/.bashrc.

To activate the agent in your current shell:

    export SSH_AUTH_SOCK="$HOME/.local/run/ssh-agent.sock"

Documentation:
https://github.com/k0st1an/ssh-agent-confirm#readme

EOF
