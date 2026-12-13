#!/usr/bin/env bash

log() {
	printf '\033[1;34m[INFO]\033[0m %s\n' "$1"
}

warn() {
	printf '\033[1;34m[WARN]\033[0m %s\n' "$1"
}

error() {
	printf '\033[1;34m[ERROR]\033[0m %s\n' "$1" >&2
	return 1
}

require_command() {
	if ! command -V "$1" >/dev/null 2>&1; then
		error "Required command not found: $1"
		return 1
	fi
}
