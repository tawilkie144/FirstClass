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

if [[ "$EUID" -eq 0 ]]; then
	error "Do not run this installer as root."
	exit 1
fi

mapfile -t OPTIONAL_INSTALLERS < <(
	find "$SCRIPT_DIR" \
		-mindepth 2 \
		-type f \
		-name "optional-install.sh" \
		-print |
	LC_ALL=C sort |
	sed -n '1,10p'
)

OPTIONAL_NAMES=()
for INSTALLER in "${OPTIONAL_INSTALLERS[@]}"; do
	OPTIONAL_NAMES+=("$(basename -- "$(dirname -- "$INSTALLER")")")
done

BAR_CHOICE="${NIRI_BAR:-}"

if [[ -z "$BAR_CHOICE" ]]; then
	if [[ -t 0 ]]; then
		echo
		echo "Niri bar"
		echo "--------"

		for INDEX in "${!OPTIONAL_INSTALLERS[@]}"; do
			printf '%d) %s\n' "$((INDEX + 1))" "${OPTIONAL_NAMES[$INDEX]}"
		done

		SKIP_CHOICE=$((${#OPTIONAL_INSTALLERS[@]} + 1))
		printf '%d) Skip\n\n' "$SKIP_CHOICE"
		read -r -p "Choose an option [1]: " CHOICE
		CHOICE="${CHOICE:-1}"

		if [[ "$CHOICE" == "$SKIP_CHOICE" ]]; then
			BAR_CHOICE="skip"
		elif [[ "$CHOICE" =~ ^[0-9]+$ ]] &&
		     (( CHOICE >= 1 && CHOICE <= ${#OPTIONAL_INSTALLERS[@]} )); then
			BAR_CHOICE="${OPTIONAL_NAMES[$((CHOICE - 1))]}"
		else
			error "Invalid selection."
			exit 1
		fi
	else
		BAR_CHOICE="skip"
	fi
fi

if [[ "$BAR_CHOICE" != "skip" ]]; then
	SELECTED_INSTALLER=""

	for INDEX in "${!OPTIONAL_NAMES[@]}"; do
		if [[ "${OPTIONAL_NAMES[$INDEX]}" == "$BAR_CHOICE" ]]; then
			SELECTED_INSTALLER="${OPTIONAL_INSTALLERS[$INDEX]}"
			break
		fi
	done

	if [[ -z "$SELECTED_INSTALLER" ]]; then
		error "Unknown NIRI_BAR option: $BAR_CHOICE"
		exit 1
	fi

	log "Installing optional Niri component: $BAR_CHOICE"
	REPO_ROOT="$REPO_ROOT" bash "$SELECTED_INSTALLER"
else
	log "Skipping bar installation."
fi

SELECTION_DIR="$FIRSTCLASS_INSTALL_STATE_DIR/selections"
mkdir -p "$SELECTION_DIR"
printf '%s\n' "$BAR_CHOICE" > "$SELECTION_DIR/niri"

log "Niri optional selection saved for this install run: $BAR_CHOICE"