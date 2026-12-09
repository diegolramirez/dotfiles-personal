# dotfiles-personal

Personal profile overlay repository for [`dotfiles`](https://github.com/diegolramirez/dotfiles), cloned automatically to `~/Developer/dotfiles/dotfiles-personal` (symlinked at `~/.config/dotfiles-overlay`) by `chezmoi` on `diegolramirez@laplace-mac` and personal Linux hosts.

## Contents
- `Brewfile` — Personal CLI tools and casks (`gh`, `exiftool`, `uv`, `pyenv`, `libpq`, `antigravity-cli`, `claude-code`).
- `zsh/` — Personal shell helpers (`libpq` on `PATH`).
- `git/` — Personal Git author identity (`Diego Ramírez-Milano <diegolramirezmilano@gmail.com>`).
- `ssh/` — Personal GitHub and homelab (`laplace-paris`) SSH host definitions.
- `vscode/` — Personal VS Code overlay (personal `cSpell.userWords`).
- `claude/` — Personal Claude Code model/effort preferences and instructions.
- `t3/` — Personal T3 Code provider configuration (`antigravity`, `claudeAgent`, `codex` disabled).
- `skills/` — Personal cross-agent `SKILL.md` skills.
- `macos/` — Explicit opt-in macOS hardening scripts and profiles (never auto-run by `chezmoi apply`):
  - `macos/enable-firewall.sh` — Enables the macOS Application Firewall and stealth mode (`sudo`, supports `--status`, `--dry-run`, `--disable`).
  - `macos/install-telemetry-launchagent.sh` — Installs a user-domain LaunchAgent (`~/Library/LaunchAgents/local.dotfiles.telemetry-env.plist`) and named helper (`~/.local/bin/dotfiles-telemetry-env`, no `sudo`) setting telemetry opt-out variables in the macOS GUI session via `launchctl setenv` (supports `--status`, `--dry-run`, `--uninstall`).
  - `macos/libredns-noads-doh.mobileconfig` — System-scoped (`PayloadScope: System`) macOS Encrypted DNS (DoH) profile for LibreDNS No Ads (`https://doh.libredns.gr/noads`, bootstrap `116.202.176.26`); open and install via **System Settings → General → Device Management** (machine-wide across all accounts). Includes `OnDemandRules` to automatically pause DoH whenever a CGNAT (`100.*`) VPN DNS resolver is active and resume otherwise.
