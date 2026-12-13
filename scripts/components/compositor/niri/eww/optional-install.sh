#!/usr/bin/env bash
set -Eeuo pipefail

if [[ -z "${REPO_ROOT:-}" ]]; then
	printf 'REPO_ROOT is not set; run the repository install.sh instead.\n' >&2
	exit 1
fi

source "$REPO_ROOT/scripts/lib/common.sh"

export PATH="$HOME/.cargo/bin:$HOME/.local/bin:$PATH"

if [[ "$EUID" -eq 0 ]]; then
	error "Do not run this installer as root."
	exit 1
fi

require_command cargo
require_command rustc
require_command git
require_command pacman
require_command sudo

log "Installing Eww build dependencies..."
sudo pacman -S --needed \
	gtk3 \
	gtk-layer-shell \
	pango \
	gdk-pixbuf2 \
	libdbusmenu-gtk3 \
	cairo \
	glib2 \
	gcc-libs \
	glibc \
	pkgconf

SOURCE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/firstclass/eww"

if [[ -d "$SOURCE_DIR/.git" ]]; then
	log "Reusing Eww source at $SOURCE_DIR"
elif [[ -e "$SOURCE_DIR" ]]; then
	error "Eww source path exists but is not a Git checkout: $SOURCE_DIR"
	exit 1
else
	mkdir -p "$(dirname -- "$SOURCE_DIR")"
	log "Cloning Eww source..."
	git clone --depth=1 https://github.com/elkowar/eww.git "$SOURCE_DIR"
fi

log "Building Eww for Wayland..."
(
	cd -- "$SOURCE_DIR"
	cargo build --release --no-default-features --features=wayland
)

install -Dm755 "$SOURCE_DIR/target/release/eww" "$HOME/.local/bin/eww"

log "Eww installed to $HOME/.local/bin/eww"
