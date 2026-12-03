#!/bin/bash

# Global git config, plus delta for its diff pager.
#   config/git/config -> ~/.gitconfig
# delta: https://github.com/dandavison/delta

set -eEo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# --- delta -----------------------------------------------------------
# config/git/config sets `core.pager = delta`, so git diff/log/show break
# without it. Prefer apt (git-delta); fall back to the GitHub release .deb
# for releases where apt does not carry it.
if ! command -v delta &>/dev/null; then
  echo "Installing delta..."
  sudo apt-get update -y
  if ! sudo apt-get install -y git-delta; then
    url="$(curl -fsSL https://api.github.com/repos/dandavison/delta/releases/latest \
      | grep -oP '"browser_download_url":\s*"\K[^"]*' \
      | grep '_amd64\.deb$' | grep -v musl | head -n1)"
    tmp="$(mktemp -d)"
    curl -fsSL -o "$tmp/git-delta.deb" "$url"
    sudo apt-get install -y "$tmp/git-delta.deb"
    rm -rf "$tmp"
  fi
fi

# --- config --------------------------------------------------------
# Link to ~/.gitconfig, not ~/.config/git/config: git ignores the latter
# when ~/.gitconfig exists. Back up any real file already there.
src="$REPO_DIR/config/git/config"
dst="$HOME/.gitconfig"
if [[ -e $dst && ! -L $dst ]]; then
  echo "Backing up existing $dst -> $dst.bak"
  mv "$dst" "$dst.bak"
fi
ln -snf "$src" "$dst"
echo "Linked $dst -> $src"

# Use one global hook directory so worktree creation can copy a repository's
# local .env without adding the hook separately to every repository.
hooks_src="$REPO_DIR/config/git/hooks"
hooks_dst="$HOME/.config/git/hooks"
mkdir -p "$(dirname "$hooks_dst")"
if [[ -e $hooks_dst && ! -L $hooks_dst ]]; then
  echo "Backing up existing $hooks_dst -> $hooks_dst.bak"
  mv "$hooks_dst" "$hooks_dst.bak"
fi
ln -snf "$hooks_src" "$hooks_dst"
echo "Linked $hooks_dst -> $hooks_src"

# The config-setup-* aliases in config/git/config run these scripts from
# ~/.config/git/scripts, the same fixed path style as the hooks above.
CONFIG_HOME="$HOME/.config"
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"  # link_config
link_config "git/scripts" "git/scripts"

# --- identity ------------------------------------------------------
# Save the name and email in a git-ignored file in this repo. They are not
# set globally. The config-setup-* aliases copy them into each repository.
identity_file="$REPO_DIR/config/git/identity"

# Ask for one identity value and save it in $identity_file. Does nothing if
# the file already has the value. Prints the manual command and skips the
# question if there is no terminal, or if the user enters nothing.
#   $1 - git config key, such as user.name
#   $2 - label shown in the question, such as "Git user name"
ask_identity_value() {
  local key="$1" label="$2" value

  if git config --file "$identity_file" "$key" >/dev/null; then
    return 0
  fi

  if [[ -t 0 ]]; then
    # Ctrl+D makes read fail. Treat it as an empty answer, not a script error.
    read -rp "$label: " value || true
  fi

  if [[ -z ${value:-} ]]; then
    echo "Skipped $label. Save it later with:"
    echo "  git config --file $identity_file $key \"...\""
    return 0
  fi

  git config --file "$identity_file" "$key" "$value"
}

ask_identity_value user.name "Git user name"
ask_identity_value user.email "Git user email"

echo "Git config linked. In each repository, set your identity with:"
echo "  git config-setup-name && git config-setup-email"
