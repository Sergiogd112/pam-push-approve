# PAM Push Approve

A simple, secure PAM module hook to require Telegram push approval for `sudo` commands.

## How it works

It uses `pam_exec` to trigger a script when `sudo` is invoked.
1. Script sends a notification to your Telegram with an [Approve] / [Deny] button.
2. Script pauses and polls for the response.
3. If approved, `sudo` proceeds. If denied or timeout, `sudo` fails.

## Prerequisites

- A Linux system with `sudo` and `PAM` (Arch, Ubuntu, Fedora, etc.)
- `curl` and `jq` installed.
- A Telegram Bot Token and your Chat ID.

## Installation

```bash
./install.sh
```

## Security

- **Fail Safe:** If the script crashes or network fails, it defaults to **DENY** (secure).
- **Audit:** Logs all attempts to syslog.
