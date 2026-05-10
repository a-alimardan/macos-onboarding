

> Automated macOS provisioning, app deployment, and security hardening for remote-first fintech teams.

---

## Overview

`onboarding.sh` is a production-grade Bash script that fully automates the setup of a new employee's MacBook. It was built with the operational realities of high-growth fintech companies in mind — where onboarding needs to be fast, repeatable, auditable, and secure from day one.

Rather than clicking through System Settings and manually installing apps, an IT admin (or the employee themselves) runs a single command and gets a fully configured, security-hardened machine in minutes.

---

## What It Does

The script runs five sequential modules:

### 1. 🔐 Admin Rights Check
Validates that the script is executed with `sudo`. Exits immediately with a clear error message if not — no silent failures.

### 2. 🍺 Homebrew Installation
Checks whether Homebrew is already present. If yes, runs `brew update`. If no, performs a fully non-interactive install. All Cask-based app installs depend on this step.

### 3. 📦 Core App Deployment
Installs the standard fintech toolset via Homebrew Cask:

| App | Purpose |
|-----|---------|
| Slack | Team communication |
| Zoom | Video conferencing |
| 1Password | Password & secrets management |
| Google Chrome | Primary browser |
| Visual Studio Code | Development environment |
| iTerm2 | Advanced terminal emulator |

Each app is checked before installation — already installed apps are skipped cleanly, no errors thrown.

### 4. 🛡️ Security Hardening
Applies macOS security baselines aligned with fintech compliance requirements:

- **FileVault** — Checks encryption status; enables full-disk encryption if off. Recovery key is saved to the log file for admin records.
- **Application Firewall** — Enables the macOS firewall and activates stealth mode (no ICMP ping responses).
- **Screen Lock** — Requires password immediately on wake. Display sleep set to 5 minutes via `pmset`.

### 5. ⚙️ System Optimization
Quality-of-life settings for engineering and IT environments:

- Disables Natural Scrolling (traditional scroll direction)
- Shows hidden files in Finder (essential for dotfile management)
- Enables Finder path bar
- Sets save/print dialogs to expanded mode by default

---

## Usage

```bash
# Clone the repo
git clone https://github.com/your-username/sardine-it-onboarding.git
cd sardine-it-onboarding

# Make executable and run with sudo
chmod +x onboarding.sh
sudo bash onboarding.sh
```

> ⚠️ **Important:** This script must be run with `sudo`. It uses elevated privileges for firewall configuration, FileVault, and display sleep settings.

---

## Logging

Every action is timestamped and logged to two places simultaneously:

- **Console** — Color-coded output (`INFO` / `WARN` / `ERROR` / `SUCCESS`)
- **Log file** — Plain text at `/tmp/onboarding_log.txt`

Example log output:
```
[2025-06-01 09:14:22] [INFO]    Homebrew is already installed. Skipping installation.
[2025-06-01 09:14:25] [SUCCESS] slack installed successfully.
[2025-06-01 09:14:51] [SUCCESS] FileVault is already enabled. ✓
[2025-06-01 09:14:52] [SUCCESS] Firewall enabled. ✓
[2025-06-01 09:14:53] [SUCCESS] Screen lock set: password required immediately on wake. ✓
```

---

## Compatibility

| Requirement | Detail |
|-------------|--------|
| OS | macOS 12 Monterey or later |
| Architecture | Intel & Apple Silicon (M1/M2/M3) |
| Privileges | `sudo` required |
| Dependencies | `curl` (pre-installed on macOS) |

---

## Relation to JAMF / MDM Workflows

This script is designed to **complement** Mobile Device Management platforms like JAMF Pro, not replace them. It's useful for:

- **Pre-enrollment bootstrap** — getting a machine ready before MDM enrollment completes
- **JAMF policy reference** — the same security settings applied here map directly to JAMF Configuration Profiles (FileVault enforcement, Firewall policy, passcode requirements)
- **Offline or MDM-exempt machines** — contractor laptops, vendor devices, or emergency setups

In a mature JAMF environment, these settings would be enforced via Configuration Profiles pushed from the JAMF server. This script achieves the same outcome via command line for environments in transition or for teams without full MDM coverage yet.

---

## Security Notes

- The script uses `set -euo pipefail` — it halts on any unexpected error
- All `defaults write` commands run as the original user (not root) to ensure settings apply to the correct user profile
- FileVault recovery keys are written to the log file — **secure or delete this file after onboarding**
- No credentials, API keys, or secrets are hardcoded anywhere in the script

---

## Roadmap

- [ ] SSH key generation and GitHub configuration
- [ ] Git global config setup (name, email, default branch)
- [ ] Node.js / Python / dev toolchain module
- [ ] Slack notification on completion (webhook)
- [ ] JAMF-compatible `.mobileconfig` profile export
- [ ] Support for `--dry-run` flag (preview changes without applying)

---

## Author

Built for IT Operations teams supporting remote-first, high-growth environments.  
Feedback, issues, and PRs are welcome.

---

*Script version: 1.0.0 | Tested on macOS Ventura & Sonoma*
