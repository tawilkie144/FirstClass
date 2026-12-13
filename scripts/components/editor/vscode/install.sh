
#!/usr/bin/env bash

set -Eeuo pipefail

if [[ -z "${REPO_ROOT:-}" ]]; then
	printf 'REPO_ROOT is not set; run the repository install.sh instead.\n' >&2
	exit 1
fi

source "$REPO_ROOT/scripts/lib/common.sh"

# ==========================================
# Configuration
# ==========================================

# Supported values:
#   skip
#   oss
#   microsoft
#
# If unset, the user is prompted.

VSCODE_VARIANT="${VSCODE_VARIANT:-}"

# ==========================================
# Selection
# ==========================================

if [[ -z "$VSCODE_VARIANT" ]]; then
    if [[ -t 0 ]]; then
        echo
        echo "Visual Studio Code Installation"
        echo "--------------------------------"
        echo "1) Skip installation"
        echo "2) Code - OSS (Arch repository)"
        echo "3) Microsoft Visual Studio Code (AUR)"
        echo

        read -r -p "Choose an option [1]: " CHOICE

        case "$CHOICE" in
            ""|1) VSCODE_VARIANT="skip" ;;
            2)    VSCODE_VARIANT="oss" ;;
            3)    VSCODE_VARIANT="microsoft" ;;
            *)
                error "Invalid selection."
                exit 1
                ;;
        esac
    else
        VSCODE_VARIANT="skip"
    fi
fi

# ==========================================
# Validate selection
# ==========================================

case "$VSCODE_VARIANT" in
    skip)
        log "Skipping Visual Studio Code."
        exit 0
        ;;
    oss|microsoft)
        ;;
    *)
        error "Invalid VSCODE_VARIANT: $VSCODE_VARIANT"
        exit 1
        ;;
esac

if [[ "$EUID" -eq 0 ]]; then
    error "Do not run this installer as root."
    exit 1
fi

require_command pacman
require_command sudo

# ==========================================
# Check existing installations
# ==========================================

if pacman -Q code &>/dev/null &&
   [[ "$VSCODE_VARIANT" == "microsoft" ]]; then
    error "Code - OSS is already installed. Remove it before switching editions."
    exit 1
fi

if pacman -Q visual-studio-code-bin &>/dev/null &&
   [[ "$VSCODE_VARIANT" == "oss" ]]; then
    error "Microsoft VS Code is already installed. Remove it before switching editions."
    exit 1
fi

# ==========================================
# Install Code - OSS
# ==========================================

if [[ "$VSCODE_VARIANT" == "oss" ]]; then
    if pacman -Q code &>/dev/null; then
        log "Code - OSS is already installed."
    else
        log "Installing Code - OSS..."
        sudo pacman -S --needed code
    fi
fi

# ==========================================
# Install Microsoft VS Code
# ==========================================

if [[ "$VSCODE_VARIANT" == "microsoft" ]]; then
    if pacman -Q visual-studio-code-bin &>/dev/null; then
        log "Microsoft VS Code is already installed."
        exit 0
    fi

    AUR_HELPER=""

    if command -v yay &>/dev/null; then
        AUR_HELPER="yay"
    elif command -v paru &>/dev/null; then
        AUR_HELPER="paru"
    else
        error "No supported AUR helper found. Install yay or paru first."
        exit 1
    fi

    log "Installing Microsoft VS Code using $AUR_HELPER..."

    "$AUR_HELPER" -S --needed visual-studio-code-bin
fi

log "Visual Studio Code installation complete."

