
set -euo pipefail

# ─── Constants ────────────────────────────────────────────────────────────────
LOG_FILE="/tmp/onboarding_log.txt"
APPS=(slack zoom 1password google-chrome visual-studio-code iterm2)

# ─── Colors ───────────────────────────────────────────────────────────────────
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
BOLD='\033[1m'
RESET='\033[0m'

# =============================================================================
# UTILITY: Logging
# =============================================================================
# Writes timestamped messages to both stdout and the log file.
# Usage: log <level> <message>
#   level: INFO | WARN | ERROR | SUCCESS
# =============================================================================
log() {
  local level="$1"
  local message="$2"
  local timestamp
  timestamp="$(date '+%Y-%m-%d %H:%M:%S')"
  local entry="[${timestamp}] [${level}] ${message}"

  # Write plain text to log file
  echo "${entry}" >> "${LOG_FILE}"

  # Write colorized output to console
  case "${level}" in
    INFO)    echo -e "${CYAN}${entry}${RESET}" ;;
    WARN)    echo -e "${YELLOW}${entry}${RESET}" ;;
    ERROR)   echo -e "${RED}${entry}${RESET}" ;;
    SUCCESS) echo -e "${GREEN}${entry}${RESET}" ;;
    *)       echo "${entry}" ;;
  esac
}

section() {
  local title="$1"
  local line="────────────────────────────────────────────"
  echo ""
  echo -e "${BOLD}${CYAN}${line}${RESET}"
  echo -e "${BOLD}${CYAN}  ▶  ${title}${RESET}"
  echo -e "${BOLD}${CYAN}${line}${RESET}"
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] [SECTION] ${title}" >> "${LOG_FILE}"
}

# =============================================================================
# MODULE 1: Admin Rights Check
# =============================================================================
# Ensures the script is running with elevated sudo privileges.
# Fintech compliance requires admin-level access for security hardening steps.
# =============================================================================
check_admin_rights() {
  section "Checking Admin Rights"

  if [[ "${EUID}" -ne 0 ]]; then
    log ERROR "This script must be run with sudo. Please re-run: sudo bash $0"
    exit 1
  fi

  log SUCCESS "Running as root — admin rights confirmed."

  # Capture the original (non-root) user for user-context commands
  ORIGINAL_USER="${SUDO_USER:-$(logname 2>/dev/null || echo '')}"
  if [[ -z "${ORIGINAL_USER}" ]]; then
    log WARN "Could not determine original user. Some user-level settings may be skipped."
  else
    log INFO "Original user detected: ${ORIGINAL_USER}"
  fi
}

# =============================================================================
# MODULE 2: Install Homebrew
# =============================================================================
# Homebrew is the macOS package manager powering all subsequent app installs.
# If already installed, this step is safely skipped.
# =============================================================================
install_homebrew() {
  section "Installing Homebrew"

  if command -v brew &>/dev/null; then
    log INFO "Homebrew is already installed at: $(command -v brew). Skipping installation."
    log INFO "Updating Homebrew to ensure latest formulas..."
    sudo -u "${ORIGINAL_USER}" brew update >> "${LOG_FILE}" 2>&1 && \
      log SUCCESS "Homebrew updated successfully." || \
      log WARN "Homebrew update encountered a non-fatal issue. Continuing."
    return
  fi

  log INFO "Homebrew not found. Installing now (this may take a few minutes)..."

  # Run install as the original user to avoid Homebrew's root-check
  NONINTERACTIVE=1 sudo -u "${ORIGINAL_USER}" \
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" \
    >> "${LOG_FILE}" 2>&1

  log SUCCESS "Homebrew installed successfully."
}

# =============================================================================
# MODULE 3: Install Core Apps via Brew Cask
# =============================================================================
# Installs the standard fintech toolset:
#   - Slack     : Team communication
#   - Zoom      : Video conferencing
#   - 1Password : Password & secrets management (security-critical)
#   - Chrome    : Primary browser
#   - VS Code   : Development environment
#   - iTerm2    : Advanced terminal emulator
#
# Each app is checked before installation to avoid redundant operations.
# =============================================================================
install_core_apps() {
  section "Installing Core Applications"

  for app in "${APPS[@]}"; do
    if sudo -u "${ORIGINAL_USER}" brew list --cask "${app}" &>/dev/null; then
      log INFO "⏭  ${app} is already installed. Skipping."
    else
      log INFO "📦  Installing ${app}..."
      if sudo -u "${ORIGINAL_USER}" brew install --cask "${app}" >> "${LOG_FILE}" 2>&1; then
        log SUCCESS "✅  ${app} installed successfully."
      else
        log WARN "⚠️  ${app} installation encountered an issue. Check the log for details."
      fi
    fi
  done
}

# =============================================================================
# MODULE 4: Security Hardening
# =============================================================================
# Applies macOS security baselines aligned with fintech compliance standards:
#
#   FileVault  : Full-disk encryption — protects data if hardware is lost/stolen
#   Firewall   : Blocks unsolicited inbound network connections
#   Screen Lock: Requires password after 5-minute idle (reduces unauthorized access risk)
# =============================================================================
security_hardening() {
  section "Security Hardening"

  # --- FileVault (Full-Disk Encryption) ---
  log INFO "Checking FileVault (full-disk encryption) status..."
  local fv_status
  fv_status="$(fdesetup status 2>&1)"

  if echo "${fv_status}" | grep -q "FileVault is On"; then
    log SUCCESS "FileVault is already enabled. ✓"
  else
    log WARN "FileVault is NOT enabled. Enabling now..."
    # Enable FileVault; output contains the recovery key — redirect to log for admin
    fdesetup enable >> "${LOG_FILE}" 2>&1 && \
      log SUCCESS "FileVault enabled. Recovery key saved to ${LOG_FILE}. Store it securely!" || \
      log WARN "FileVault could not be enabled automatically. Enable manually via System Settings → Privacy & Security."
  fi

  # --- Application Firewall ---
  log INFO "Enabling macOS Application Firewall..."
  /usr/libexec/ApplicationFirewall/socketfilterfw --setglobalstate on >> "${LOG_FILE}" 2>&1 && \
    log SUCCESS "Firewall enabled. ✓" || \
    log WARN "Firewall could not be enabled. Please enable manually."

  # Enable stealth mode (do not respond to ICMP probes)
  /usr/libexec/ApplicationFirewall/socketfilterfw --setstealthmode on >> "${LOG_FILE}" 2>&1 && \
    log INFO "Stealth mode enabled (no ICMP ping responses)." || \
    log WARN "Stealth mode could not be set."

  # --- Screen Lock Timeout (5 minutes) ---
  log INFO "Setting screen lock password requirement to immediately after sleep/screensaver..."
  # Require password immediately after screen saver begins or sleep
  if [[ -n "${ORIGINAL_USER}" ]]; then
    sudo -u "${ORIGINAL_USER}" defaults write com.apple.screensaver \
      askForPassword -int 1 >> "${LOG_FILE}" 2>&1
    sudo -u "${ORIGINAL_USER}" defaults write com.apple.screensaver \
      askForPasswordDelay -int 0 >> "${LOG_FILE}" 2>&1
    log SUCCESS "Screen lock set: password required immediately on wake. ✓"

    # Set display sleep to 5 minutes via pmset
    pmset -a displaysleep 5 >> "${LOG_FILE}" 2>&1 && \
      log SUCCESS "Display sleep timeout set to 5 minutes. ✓" || \
      log WARN "Could not set display sleep timeout via pmset."
  else
    log WARN "Skipping screen lock config — original user unknown."
  fi
}

# =============================================================================
# MODULE 5: System Optimization
# =============================================================================
# Applies quality-of-life settings for a professional engineering environment:
#
#   Natural Scrolling : Disabled (traditional scrolling direction — team preference)
#   Hidden Files      : Shown in Finder (essential for developers working with dotfiles)
# =============================================================================
system_optimization() {
  section "System Optimization"

  if [[ -z "${ORIGINAL_USER}" ]]; then
    log WARN "Cannot apply user-level optimizations — original user unknown. Skipping."
    return
  fi

  # --- Disable Natural Scrolling ---
  log INFO "Disabling 'Natural Scrolling' (setting traditional scroll direction)..."
  sudo -u "${ORIGINAL_USER}" defaults write NSGlobalDomain \
    com.apple.swipescrolldirection -bool false >> "${LOG_FILE}" 2>&1 && \
    log SUCCESS "Natural scrolling disabled. ✓" || \
    log WARN "Could not change scroll direction setting."

  # --- Show Hidden Files in Finder ---
  log INFO "Enabling hidden files visibility in Finder..."
  sudo -u "${ORIGINAL_USER}" defaults write com.apple.finder \
    AppleShowAllFiles -bool true >> "${LOG_FILE}" 2>&1 && \
    log SUCCESS "Hidden files will now be visible in Finder. ✓" || \
    log WARN "Could not update Finder hidden files setting."

  # --- Restart Finder to apply changes ---
  log INFO "Restarting Finder to apply settings..."
  sudo -u "${ORIGINAL_USER}" killall Finder 2>/dev/null || true
  log INFO "Finder restarted."

  # --- Bonus: Expand save panel by default ---
  log INFO "Setting expanded save/print dialogs as default..."
  sudo -u "${ORIGINAL_USER}" defaults write NSGlobalDomain NSNavPanelExpandedStateForSaveMode -bool true
  sudo -u "${ORIGINAL_USER}" defaults write NSGlobalDomain PMPrintingExpandedStateForPrint -bool true
  log SUCCESS "Save/print dialogs set to expanded mode. ✓"

  # --- Bonus: Show path bar in Finder ---
  sudo -u "${ORIGINAL_USER}" defaults write com.apple.finder ShowPathbar -bool true
  log SUCCESS "Finder path bar enabled. ✓"
}

# =============================================================================
# FINAL REPORT: Summary
# =============================================================================
# Prints a completion summary and the log file location.
# =============================================================================
print_summary() {
  echo ""
  echo -e "${BOLD}${GREEN}"
  echo "  ╔══════════════════════════════════════════════╗"
  echo "  ║       ✅  ONBOARDING COMPLETE  ✅            ║"
  echo "  ╚══════════════════════════════════════════════╝"
  echo -e "${RESET}"
  log INFO "Onboarding script completed successfully."
  log INFO "Full log available at: ${LOG_FILE}"
  echo ""
  echo -e "${YELLOW}  ⚠  IMPORTANT NEXT STEPS:${RESET}"
  echo "  1. Restart your Mac to apply all security settings."
  echo "  2. If FileVault was just enabled, save your recovery key securely."
  echo "  3. Sign in to 1Password and configure your vault."
  echo "  4. Log in to Slack and accept your workspace invite."
  echo ""
}

# =============================================================================
# ENTRY POINT
# =============================================================================
main() {
  # Initialize log file
  mkdir -p "$(dirname "${LOG_FILE}")"
  echo "=====================================================" >  "${LOG_FILE}"
  echo " Sardine IT Onboarding — $(date '+%Y-%m-%d %H:%M:%S')" >> "${LOG_FILE}"
  echo "=====================================================" >> "${LOG_FILE}"

  check_admin_rights
  install_homebrew
  install_core_apps
  security_hardening
  system_optimization
  print_summary
}

main "$@"
