#!/usr/bin/env bash
set -Eeuo pipefail

if [[ -z "${REPO_ROOT:-}" ]]; then
	printf 'REPO_ROOT is not set; run the repository install.sh instead.\n' >&2
	exit 1
fi

source "$REPO_ROOT/scripts/lib/common.sh"

SERVICE="firstclass-waybar-bar.service"

require_command systemctl
systemctl --user enable "$SERVICE"

if systemctl --user is-active --quiet niri.service; then
	systemctl --user start "$SERVICE"
fi
