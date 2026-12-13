#!/usr/bin/env bash
set -Eeuo pipefail

if [[ -z "${REPO_ROOT:-}" ]]; then
	printf 'REPO_ROOT is not set; run the repository install.sh instead.\n' >&2
	exit 1
fi

source "$REPO_ROOT/scripts/lib/common.sh"

log "Configuring Zsh..."

require_command zsh
require_command chsh
require_command getent

mkdir -p "$HOME/logs/zsh"

ZSH_PATH="$(command -v zsh)"
CURRENT_SHELL="$(getent passwd "$USER" | cut -d: -f7)"

OH_MY_ZSH_DIR="$HOME/.oh-my-zsh"

log "Installing Oh My ZSH..."

if [[ -d "$OH_MY_ZSH_DIR" ]]; then
	log "Oh My ZSH already installed."
else
	require_command git

	git clone --depth=1 \
		https://github.com/ohmyzsh/ohmyzsh.git \
		"$OH_MY_ZSH_DIR"
fi

if [[ "$CURRENT_SHELL" != "$ZSH_PATH" ]]; then
	if [[ -t 0 ]]; then
		read -r -p "Set Zsh as your default shell? [Y/n] " ANSWER

		if [[ "$ANSWER" =~ ^[Nn]$ ]]; then
			log "Leaving current default shell unchanged."
		else
			chsh -s "$ZSH_PATH"
		fi
	fi
else
	log "Zsh is already your default shell."
fi

OH_MY_ZSH_THEME_REPO=""

if [[ -n "$OH_MY_ZSH_THEME_REPO" ]];  then
	log "Installing custom Oh My Zsh theme..."

	THEME_DIR="$OH_MY_ZSH_DIR/custom/themes"

	git clone "$OH_MY_ZSH_THEME_REPO" "$THEME_DIR/custom-theme"
fi

log "Zsh configuration complete."
