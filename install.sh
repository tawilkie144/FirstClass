#!/usr/bin/env bash
set -Eeuo pipefail

# =============================================================================
# Setup
# =============================================================================

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

source "$REPO_ROOT/scripts/lib/common.sh"

log "Installing FirstClass"

if [[ "$EUID" -eq 0 ]]; then
	error "Do not run this installer as root."
	exit 1
fi

source /etc/os-release

DISTRO_ID="${ID:-}"
DISTRO_ID_LIKE="${ID_LIKE:-}"

if [[ "$DISTRO_ID" != "arch" &&
      "$DISTRO_ID" != "archlinux" &&
      "$DISTRO_ID_LIKE" != *"arch"* ]]; then
	error "Only intended to be used on Arch-based distributions currently"
	exit 1
fi

require_command pacman
require_command sudo

# =============================================================================
# Install base packages
# =============================================================================

PACKAGE_FILE="$REPO_ROOT/packages/base.txt"

if [[ -f "$PACKAGE_FILE" ]]; then
	mapfile -t PACKAGES < <(
		grep -Ev '^[[:space:]]*(#|$)' "$PACKAGE_FILE"
	)

	if (( ${#PACKAGES[@]} > 0 )); then
		log "Installing base packages..."
		sudo pacman -S --needed "${PACKAGES[@]}"
	fi
fi

# =============================================================================
# Temporary installation state
# =============================================================================

STATE_PARENT="${XDG_RUNTIME_DIR:-${TMPDIR:-/tmp}}"
INSTALL_STATE_DIR="$(mktemp -d "$STATE_PARENT/firstclass-install.XXXXXX")"

cleanup_install_state() {
	rm -rf -- "$INSTALL_STATE_DIR"
}

trap cleanup_install_state EXIT

# =============================================================================
# Discover and Install Components
# =============================================================================

COMPONENT_DIR="$REPO_ROOT/scripts/components"

log "Discovering component installers..."

mapfile -t COMPONENT_INSTALLERS < <(
	find "$COMPONENT_DIR" \
		-type f \
		-name "install.sh" \
		-print |
	sort
)

if (( ${#COMPONENT_INSTALLERS[@]} == 0 )); then
	warn "No component installers found."
else
	log "FOUND ${#COMPONENT_INSTALLERS[@]} component installer(s)."

	for INSTALLER in "${COMPONENT_INSTALLERS[@]}"; do
		COMPONENT_NAME="${INSTALLER#"$COMPONENT_DIR"/}"
		COMPONENT_NAME="${COMPONENT_NAME%/install.sh}"

		log "Installing component: $COMPONENT_NAME"

		if ! REPO_ROOT="$REPO_ROOT" \
			FIRSTCLASS_INSTALL_STATE_DIR="$INSTALL_STATE_DIR" \
			bash "$INSTALLER"; then
			error "Component installation failed: $COMPONENT_NAME"
			exit 1
		fi
	done
fi

# =============================================================================
# Deploy dotfiles
# =============================================================================

log "Applying dotfiles..."

require_command chezmoi

CHEZMOI_SOURCE_PARENT="${XDG_DATA_HOME:-$HOME/.local/share}"
CHEZMOI_SOURCE_DIR="$CHEZMOI_SOURCE_PARENT/chezmoi"

if [[ -L "$CHEZMOI_SOURCE_DIR" ]]; then
	if [[ "$(readlink -f -- "$CHEZMOI_SOURCE_DIR")" != "$(readlink -f -- "$REPO_ROOT")" ]]; then
		error "Chezmoi source path is already linked elsewhere: $CHEZMOI_SOURCE_DIR"
		exit 1
	fi
elif [[ -e "$CHEZMOI_SOURCE_DIR" ]]; then
	if [[ -d "$CHEZMOI_SOURCE_DIR" ]] &&
		[[ -z "$(find "$CHEZMOI_SOURCE_DIR" -mindepth 1 -maxdepth 1 -print -quit)" ]]; then
		if ! rmdir -- "$CHEZMOI_SOURCE_DIR"; then
			error "Could not remove empty chezmoi source path: $CHEZMOI_SOURCE_DIR"
			exit 1
		fi
	else
		error "Chezmoi source path already exists: $CHEZMOI_SOURCE_DIR; move it aside before linking this checkout as the chezmoi source."
		exit 1
	fi
fi

if [[ ! -e "$CHEZMOI_SOURCE_DIR" && ! -L "$CHEZMOI_SOURCE_DIR" ]]; then
	mkdir -p -- "$CHEZMOI_SOURCE_PARENT"
	ln -s -- "$REPO_ROOT" "$CHEZMOI_SOURCE_DIR"
	log "Linked chezmoi source to $REPO_ROOT"
fi

if ! EXPECTED_CHEZMOI_SOURCE="$(chezmoi --source "$REPO_ROOT" source-path)" ||
	! CONFIGURED_CHEZMOI_SOURCE="$(chezmoi source-path)"; then
	error "Could not determine the configured chezmoi source path."
	exit 1
fi

if [[ "$(readlink -f -- "$EXPECTED_CHEZMOI_SOURCE")" != "$(readlink -f -- "$CONFIGURED_CHEZMOI_SOURCE")" ]]; then
	error "Chezmoi is configured to use a different source path: $CONFIGURED_CHEZMOI_SOURCE"
	exit 1
fi

chezmoi apply

# =============================================================================
# Bootstrapping
# =============================================================================

log "Discovering component bootstrap scripts..."

mapfile -t COMPONENT_BOOTSTRAPS < <(
	find "$COMPONENT_DIR" \
		-type f \
		-name "bootstrap.sh" \
		-print |
	LC_ALL=C sort
)

if (( ${#COMPONENT_BOOTSTRAPS[@]} == 0 )); then
	warn "No component bootstrap scripts found."
else
	log "Found ${#COMPONENT_BOOTSTRAPS[@]} component bootstrap script(s)."

	for BOOTSTRAP in "${COMPONENT_BOOTSTRAPS[@]}"; do
		COMPONENT_NAME="${BOOTSTRAP#"$COMPONENT_DIR"/}"
		COMPONENT_NAME="${COMPONENT_NAME%/bootstrap.sh}"

		log "Bootstrapping component: $COMPONENT_NAME"

		if ! REPO_ROOT="$REPO_ROOT" \
			FIRSTCLASS_INSTALL_STATE_DIR="$INSTALL_STATE_DIR" \
			bash "$BOOTSTRAP"; then
			error "Component bootstrapping failed: $COMPONENT_NAME"
			exit 1
		fi
	done
fi

log "FirstClass installed!"
