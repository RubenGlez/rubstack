#!/usr/bin/env bash
# Make an encrypted .rubstack/ readable and safe to write in this clone
# (skills/_shared/doc-store.md, "Unlock before use"). Does nothing in a repo
# without .doctier.yml, and is safe to re-run. Exits 1 when the docs stay locked.
#
# In a cloud session RUBSTACK_DOCTIER_KEY holds a passphrase-less ed25519
# private key, base64 encoded, that was granted with `doctier grant` in the
# repos it may read. Locally it is unset and doctier uses the user's own key.
set -uo pipefail

die() { echo "rubstack: $1" >&2; exit 1; }

cd "$(git rev-parse --show-toplevel 2>/dev/null)" 2>/dev/null || die "not in a git repository."
[ -f .doctier.yml ] || exit 0

# doctier's default key path, so later git commands find it with no variable set.
key_file="$HOME/.ssh/id_ed25519"
if [ -n "${RUBSTACK_DOCTIER_KEY:-}" ] && [ -z "${DOCTIER_SSH_KEY:-}${DOCTIER_IDENTITY:-}" ] && [ ! -e "$key_file" ]; then
  mkdir -p "$HOME/.ssh" && chmod 700 "$HOME/.ssh"
  if ! (umask 077 && printf '%s' "$RUBSTACK_DOCTIER_KEY" | base64 -d > "$key_file" 2>/dev/null) \
     || ! grep -q 'PRIVATE KEY' "$key_file"; then
    rm -f "$key_file"
    die "RUBSTACK_DOCTIER_KEY is not a base64-encoded private key; .rubstack/ stays encrypted."
  fi
fi

export PATH="$PATH:$HOME/.local/bin"
if ! command -v doctier >/dev/null 2>&1 && [ -n "${RUBSTACK_DOCTIER_KEY:-}" ]; then
  # The installer asks api.github.com for the latest release, which a cloud
  # session's proxy refuses; the tag list over git is reachable.
  version=$(git ls-remote --tags --refs https://github.com/RubenGlez/doctier 2>/dev/null \
    | sed -n 's|.*refs/tags/v||p' | sort -V | tail -1)
  curl -fsSL --max-time 30 https://raw.githubusercontent.com/RubenGlez/doctier/main/install.sh \
    | DOCTIER_VERSION="$version" sh >/dev/null 2>&1
fi
command -v doctier >/dev/null 2>&1 \
  || die "doctier is not installed; .rubstack/ stays encrypted. Install it (in the cloud, from the environment's setup script): curl -fsSL https://raw.githubusercontent.com/RubenGlez/doctier/main/install.sh | sh"

# The filter lives in .git/config, so a fresh clone needs init.
git config --get-regexp '^filter\.doctier\.' >/dev/null 2>&1 \
  || doctier init >/dev/null || die "doctier init failed; do not commit .rubstack/ until it passes."
doctier unlock || die "doctier unlock failed. Is this machine's key granted in this repo? (doctier grant \"<public key>\")"
