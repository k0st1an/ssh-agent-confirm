# SSH Agent Confirm

Native OpenSSH agent for macOS with graphical confirmation of SSH key usage.

## Features

- Native macOS `ssh-agent`.
- Automatic startup via LaunchAgent.
- Graphical confirmation for SSH signatures.
- Optional custom dialog icon with Terminal icon fallback.
- No default key expiration.
- No external dependencies or root privileges.
- SIP remains enabled.

## Installation

### Quick installation

```bash
curl -fsSL https://raw.githubusercontent.com/k0st1an/ssh-agent-confirm/main/install.sh | bash
```

### Manual installation

```bash
git clone https://github.com/k0st1an/ssh-agent-confirm.git
cd ssh-agent-confirm

chmod +x install.sh
./install.sh
```

### Installation without custom icon

```bash
curl -fsSL https://raw.githubusercontent.com/k0st1an/ssh-agent-confirm/main/install.sh | INSTALL_CUSTOM_ICON=false bash
```

Or, when running the script locally:

```bash
INSTALL_CUSTOM_ICON=false ./install.sh
```

### Installation options

| Variable | Default | Description |
|---|---|---|
| `INSTALL_CUSTOM_ICON` | `true` | Download and install the custom dialog icon. Set to `false` to use the native Terminal icon. |

If the custom icon download fails, the native Terminal icon is used automatically.

Disabling custom icon installation removes the custom icon at the current installation path.

## Configuration

### Zsh

Add the following to `~/.zshenv`:

```bash
if [[ -z "$SSH_CONNECTION" ]]; then
    export SSH_AUTH_SOCK="$HOME/.local/run/ssh-agent.sock"
fi
```

### Bash

Add the following to `~/.bashrc`:

```bash
if [[ -z "$SSH_CONNECTION" ]]; then
    export SSH_AUTH_SOCK="$HOME/.local/run/ssh-agent.sock"
fi
```

Make sure `~/.bash_profile` sources `~/.bashrc`:

```bash
[[ -f ~/.bashrc ]] && source ~/.bashrc
```

### Activate the agent

Restart your shell to apply the configuration, or activate the agent in your current shell:

```bash
export SSH_AUTH_SOCK="$HOME/.local/run/ssh-agent.sock"
```

The `SSH_CONNECTION` check prevents the shell configuration from overriding a forwarded SSH agent socket in remote SSH sessions.

### SSH client configuration (optional)

Add to `~/.ssh/config`:

```ssh-config
Host *
    AddKeysToAgent confirm
    UseKeychain no
```

This enables automatic key loading with confirmation when SSH reads a private key from disk.

Confirmation applies to subsequent signatures made through the agent, not the initial key authentication when SSH reads a private key directly.

## Usage

### Add SSH keys

Add a specific key with confirmation:

```bash
ssh-add -c ~/.ssh/id_ed25519
```

Add all default keys with confirmation:

```bash
ssh-add -c
```

Always use the `-c` option when adding keys manually to require confirmation.

Keys have no default expiration time and remain loaded until removed or until the agent stops.

### Manage SSH keys

List loaded keys:

```bash
ssh-add -l
```

Remove a specific key:

```bash
ssh-add -d ~/.ssh/id_ed25519
```

Remove all keys:

```bash
ssh-add -D
```

### Test key confirmation

Test a loaded key by performing a signature operation:

```bash
ssh-add -T ~/.ssh/id_ed25519.pub
```

### Preview the confirmation dialog

You can preview the graphical confirmation dialog without performing an SSH signature:

```bash
~/.local/bin/ssh-agent-confirm "Confirm SSH key usage?"
```

The dialog provides two options:

- **Allow** — approve the request.
- **Deny** — reject the request.

Deny is the default button. Pressing Escape also rejects the request.

## Service management

### Status

```bash
launchctl print gui/$(id -u)/local.ssh-agent
```

### Restart

```bash
launchctl kickstart -k gui/$(id -u)/local.ssh-agent
```

### Stop

```bash
launchctl bootout gui/$(id -u)/local.ssh-agent
```

### Start

```bash
launchctl bootstrap gui/$(id -u) \
    ~/Library/LaunchAgents/local.ssh-agent.plist
```

Restarting, stopping, or reinstalling the agent clears all loaded keys.

## Custom icon

The custom dialog icon is downloaded during installation by default.

### Replace the custom icon

You can replace it with any compatible `.icns` file:

```bash
cp custom.icns ~/.local/share/ssh-agent/icon.icns
```

### Remove the custom icon

To restore the native Terminal icon:

```bash
rm -f ~/.local/share/ssh-agent/icon.icns
```

### Fallback icon

The native Terminal icon is located at:

```text
/System/Applications/Utilities/Terminal.app/Contents/Resources/Terminal.icns
```

If neither icon is available, the dialog uses the standard macOS caution icon.

No agent restart is required when replacing or removing the custom icon.

## File locations

| Component | Path |
|---|---|
| Confirmation script | `~/.local/bin/ssh-agent-confirm` |
| Agent socket | `~/.local/run/ssh-agent.sock` |
| Custom icon | `~/.local/share/ssh-agent/icon.icns` |
| LaunchAgent | `~/Library/LaunchAgents/local.ssh-agent.plist` |

## Notes

- The default macOS SSH agent remains untouched.
- The custom agent runs under the current user.
- Confirmation requires user interaction, not a password or Touch ID.
- Only keys loaded with the confirmation constraint require approval.
- Confirmation does not apply to private keys used directly by the SSH client.
- Shell and SSH configuration files are not modified automatically.
- Reinstalling the project restarts the agent and clears all loaded keys.

## License

This project is licensed under the [MIT License](LICENSE).

Copyright (c) 2026 Konstantin Kruglov.
