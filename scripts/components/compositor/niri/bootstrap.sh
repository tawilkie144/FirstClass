#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

if [[ -z "${REPO_ROOT:-}" ]]; then
	printf 'REPO_ROOT is not set; run the repository install.sh instead.\n' >&2
	exit 1
fi

source "$REPO_ROOT/scripts/lib/common.sh"

if [[ -z "${FIRSTCLASS_INSTALL_STATE_DIR:-}" ]]; then
	error "Installation state was not provided by the root install.sh."
	exit 1
fi

SELECTION_FILE="$FIRSTCLASS_INSTALL_STATE_DIR/selections/niri"
if [[ ! -f "$SELECTION_FILE" ]]; then
	warn "No Niri optional selection found; skipping optional bootstrapping."
	exit 0
fi

IFS= read -r SELECTED_OPTIONAL < "$SELECTION_FILE"

mapfile -t OPTIONAL_BOOTSTRAPS < <(
	find "$SCRIPT_DIR" \
		-mindepth 2 \
		-type f \
		-name "optional-bootstrap.sh" \
		-print |
	LC_ALL=C sort
)

OPTIONAL_NAMES=()
for BOOTSTRAP in "${OPTIONAL_BOOTSTRAPS[@]}"; do
	OPTIONAL_NAMES+=("$(basename -- "$(dirname -- "$BOOTSTRAP")")")
done

SELECTED_BOOTSTRAP=""
if [[ "$SELECTED_OPTIONAL" != "skip" ]]; then
	for INDEX in "${!OPTIONAL_NAMES[@]}"; do
		if [[ "${OPTIONAL_NAMES[$INDEX]}" == "$SELECTED_OPTIONAL" ]]; then
			SELECTED_BOOTSTRAP="${OPTIONAL_BOOTSTRAPS[$INDEX]}"
			break
		fi
	done

	if [[ -z "$SELECTED_BOOTSTRAP" ]]; then
		error "No optional bootstrap found for Niri selection: $SELECTED_OPTIONAL"
		exit 1
	fi
fi

BAR_SERVICE_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"
BAR_SERVICES=()
if [[ -d "$BAR_SERVICE_DIR" ]]; then
	mapfile -t BAR_SERVICES < <(
		find "$BAR_SERVICE_DIR" \
			-maxdepth 1 \
			-type f \
			-name "firstclass-*-bar.service" \
			-printf '%f\n' |
		LC_ALL=C sort
	)
fi

SELECTED_SERVICE=""
if [[ "$SELECTED_OPTIONAL" != "skip" ]]; then
	EXPECTED_SERVICE="firstclass-${SELECTED_OPTIONAL}-bar.service"

	for SERVICE in "${BAR_SERVICES[@]}"; do
		if [[ "$SERVICE" == "$EXPECTED_SERVICE" ]]; then
			SELECTED_SERVICE="$SERVICE"
			break
		fi
	done

	if [[ -z "$SELECTED_SERVICE" ]]; then
		error "No systemd bar service found for Niri selection: $SELECTED_OPTIONAL"
		exit 1
	fi
fi

require_command systemctl
systemctl --user daemon-reload

disable_bar_service() {
	local service="$1"

	if systemctl --user is-active --quiet "$service"; then
		systemctl --user stop "$service"
	fi

	if systemctl --user is-enabled --quiet "$service"; then
		systemctl --user disable "$service"
	fi
}

for SERVICE in "${BAR_SERVICES[@]}"; do
	if [[ "$SERVICE" != "$SELECTED_SERVICE" ]]; then
		disable_bar_service "$SERVICE"
	fi
done

if [[ -n "$SELECTED_BOOTSTRAP" ]]; then
	log "Bootstrapping selected Niri component: $SELECTED_OPTIONAL"
	REPO_ROOT="$REPO_ROOT" bash "$SELECTED_BOOTSTRAP"
else
	log "No Niri optional component selected; disabled FirstClass bar services."
fi
