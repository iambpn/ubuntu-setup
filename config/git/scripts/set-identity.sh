#!/bin/bash

# Copy one saved identity value into the current repository's git config.
# install/git.sh saves the values in config/git/identity (git-ignored).
# The git aliases config-setup-name and config-setup-email run this script.
#
# Usage: set-identity.sh <key>
#   key - git config key to copy, such as user.name or user.email
#
# Exits with 1 if the key is not saved. Outside a repository, git refuses to
# write the value and the script exits with git's error code.

set -euo pipefail

key="$1"
script_path="$(readlink -f "${BASH_SOURCE[0]}")"
git_config_dir="$(dirname "$(dirname "$script_path")")"
identity_file="$git_config_dir/identity"

if ! value="$(git config --file "$identity_file" "$key")"; then
  echo "No $key saved in $identity_file. Run install/git.sh first." >&2
  exit 1
fi

git config "$key" "$value"
echo "Set $key = $value in this repository."
