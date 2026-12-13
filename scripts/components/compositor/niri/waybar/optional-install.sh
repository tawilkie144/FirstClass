#!/usr/bin/env bash
set -Eeuo pipefail

if [[ -z "${REPO_ROOT:-}" ]]; then
	printf 'REPO_ROOT is not set; run the repository install.sh instead.\n' >&2
	exit 1
fi

source "$REPO_ROOT/scripts/lib/common.sh"

if [[ "$EUID" -eq 0 ]]; then
	error "Do not run this installer as root."
	exit 1
fi

require_command pacman
require_command sudo

log "Installing Waybar..."
sudo pacman -S --needed waybar
