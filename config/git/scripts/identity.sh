#!/bin/bash

# Set the git name and email of the current repository from the SSH key that
# its remote uses. Also manage the saved name and email of each key in an
# interactive menu.
#
# The names and emails live in config/git/identity (git-ignored), with one
# section for each SSH key file name:
#   [identity "id_ed25519_work"]
#       name = Your Name
#       email = you@example.com
#
# The git aliases config-setup and config-identity run this script.
#
# Usage:
#   identity.sh setup  set user.name and user.email in this repository
#   identity.sh        open the menu to add, change, or remove identities

set -euo pipefail

script_path="$(readlink -f "${BASH_SOURCE[0]}")"
git_config_dir="$(dirname "$(dirname "$script_path")")"
identity_file="$git_config_dir/identity"

# Print each argument as one line on stderr, then exit with 1.
#   $@ - message lines
die() {
  printf '%s\n' "$@" >&2
  exit 1
}

# Print the usage text on stderr.
print_usage() {
  cat >&2 <<'EOF'
Usage:
  git config-setup     Set the name and email in this repository from its SSH key.
  git config-identity  Add, change, or remove the name and email for each SSH key.
EOF
}

# Print the SSH key file name for a key argument: the name without its
# directory and without a .pub ending.
#   $1 - key file name or path
key_name() {
  local key_file_name
  key_file_name="$(basename "$1")"
  echo "${key_file_name%.pub}"
}

# Print the file name of each SSH private key in ~/.ssh, one per line. A file
# counts as a private key if a .pub file with the same name exists.
ssh_key_files() {
  local public_key

  for public_key in "$HOME"/.ssh/*.pub; do
    if [[ -f ${public_key%.pub} ]]; then
      key_name "$public_key"
    fi
  done
}

# Print the file name of each SSH key that has a saved name, one per line.
saved_keys() {
  local setting key

  while read -r setting; do
    key="${setting#identity.}"
    echo "${key%.name}"
  done < <(git config --file "$identity_file" --name-only --get-regexp '^identity\..*\.name$' 2>/dev/null || true)
}

# Print one saved value of an SSH key, or nothing if it is not saved.
#   $1 - SSH key file name
#   $2 - value name: name or email
saved_value() {
  git config --file "$identity_file" "identity.$1.$2" 2>/dev/null || true
}

# Print the saved name and email of an SSH key as "Name <email>", or nothing
# if no name is saved.
#   $1 - SSH key file name
saved_identity() {
  local name email

  name="$(saved_value "$1" name)"
  email="$(saved_value "$1" email)"
  if [[ -n $name ]]; then
    echo "$name <$email>"
  fi
}

# Print one line for each saved SSH key with its name and email.
list_identities() {
  local keys=() key identity

  mapfile -t keys < <(saved_keys)
  if ((${#keys[@]} == 0)); then
    echo "No identities are saved yet."
    return 0
  fi

  echo "Saved identities:"
  for key in "${keys[@]}"; do
    identity="$(saved_identity "$key")"
    echo "  $key: $identity"
  done
}

# Ask the user to pick an SSH key from ~/.ssh, or to type a key name. Prints
# the chosen key file name on stdout. The menu and questions go to stderr.
# Returns 1 if the user goes back or ends the input.
choose_key_to_save() {
  local keys=() labels=() key identity choice choice_number

  mapfile -t keys < <(ssh_key_files | sort)
  for key in "${keys[@]}"; do
    identity="$(saved_identity "$key")"
    labels+=("$key - ${identity:-not saved}")
  done
  labels+=("Type another key name" "Back")

  PS3="Choose an SSH key: "
  select choice in "${labels[@]}"; do
    if [[ -z $choice ]]; then
      continue
    fi

    # 10# reads input such as 08 as a decimal number.
    choice_number=$((10#$REPLY))
    if ((choice_number <= ${#keys[@]})); then
      echo "${keys[choice_number - 1]}"
      return 0
    fi

    if [[ $choice == "Back" ]]; then
      return 1
    fi

    read -rp "SSH key file name: " key || return 1
    if [[ -z $key ]]; then
      return 1
    fi
    key_name "$key"
    return 0
  done

  return 1
}

# Ask for an SSH key, then for its name and email, and save them. Enter keeps
# the saved value. Saves nothing if the name or the email stays empty.
add_or_change_identity() {
  local key current_name current_email name email

  key="$(choose_key_to_save)" || return 0
  current_name="$(saved_value "$key" name)"
  current_email="$(saved_value "$key" email)"

  read -rp "Name${current_name:+ [$current_name]}: " name || return 0
  name="${name:-$current_name}"
  read -rp "Email${current_email:+ [$current_email]}: " email || return 0
  email="${email:-$current_email}"

  if [[ -z $name || -z $email ]]; then
    echo "The name and the email are both required. Nothing was saved."
    return 0
  fi

  git config --file "$identity_file" "identity.$key.name" "$name"
  git config --file "$identity_file" "identity.$key.email" "$email"
  echo "Saved $name <$email> for SSH key $key."
}

# Ask the user to pick a saved SSH key, then delete its name and email.
remove_saved_identity() {
  local keys=() choice

  mapfile -t keys < <(saved_keys)
  if ((${#keys[@]} == 0)); then
    echo "No identities are saved, so there is nothing to remove."
    return 0
  fi

  PS3="Choose the SSH key to remove: "
  select choice in "${keys[@]}" "Back"; do
    if [[ -z $choice ]]; then
      continue
    fi
    if [[ $choice == "Back" ]]; then
      return 0
    fi

    git config --file "$identity_file" --remove-section "identity.$choice"
    echo "Removed the identity for SSH key $choice."
    return 0
  done

  # The input ended (Ctrl+D). Go back to the main menu.
  echo
}

# Show the saved identities and a menu of actions. Repeats until the user
# quits or ends the input. Exits with 1 if stdin is not a terminal.
manage_identities() {
  local action

  if [[ ! -t 0 ]]; then
    die "git config-identity asks questions, so run it in a terminal."
  fi

  while true; do
    echo
    list_identities
    echo

    action=""
    PS3="Choose an action: "
    select action in "Add or change an identity" "Remove an identity" "Quit"; do
      if [[ -n $action ]]; then
        break
      fi
    done

    case "$action" in
      "Add or change an identity") add_or_change_identity ;;
      "Remove an identity") remove_saved_identity ;;
      "Quit") return 0 ;;
      *)
        # The input ended (Ctrl+D).
        echo
        return 0
        ;;
    esac
  done
}

# Print the URL of the repository's origin remote, or of its first remote if
# there is no origin. Git applies any url.*.insteadOf rewrites to the URL.
# Exits with 1 if the repository has no remote.
remote_url() {
  local remote

  if git remote get-url origin 2>/dev/null; then
    return 0
  fi

  remote="$(git remote | head -n1)"
  if [[ -z $remote ]]; then
    die "This repository has no remote. Add one, then run git config-setup again."
  fi
  git remote get-url "$remote"
}

# Print the SSH host name in a remote URL, as the URL writes it, such as
# work.github.com. ~/.ssh/config matches its Host entries against this name.
# Prints nothing for a URL that does not use SSH, such as an https URL.
#   $1 - remote URL
ssh_host_from_url() {
  local url="$1" host

  case "$url" in
    ssh://* | git+ssh://* | ssh+git://*)
      host="${url#*://}"   # [user@]host[:port]/path
      host="${host%%/*}"   # [user@]host[:port]
      host="${host#*@}"    # host[:port]
      echo "${host%:*}"
      ;;
    *://*)
      ;;
    *:*)
      # scp-style [user@]host:path. Git treats a colon after a slash as a
      # local path, such as ./dir:name.
      host="${url%%:*}"
      if [[ $host != */* ]]; then
        echo "${host#*@}"
      fi
      ;;
  esac
}

# Print the file name of the SSH private key that ssh uses for a host. The
# key comes from the IdentityFile settings that `ssh -G` reports for the
# host. If several apply, this picks the first existing file, which ssh
# tries first. Prints nothing if no key file exists.
#   $1 - SSH host name, as the remote URL writes it
ssh_key_for_host() {
  local host="$1" setting key_path

  while read -r setting; do
    key_path="${setting#identityfile }"
    key_path="${key_path/#\~/$HOME}"
    if [[ -f $key_path ]]; then
      key_name "$key_path"
      return 0
    fi
  done < <(ssh -G "$host" 2>/dev/null | grep '^identityfile ')
}

# Set user.name and user.email in the current repository's config to the
# values saved for the SSH key of the repository's remote. Exits with 1 if
# the remote does not use SSH, if ssh finds no key file, or if no values are
# saved for the key.
setup_repository() {
  local url host key name email

  git rev-parse --git-dir >/dev/null
  url="$(remote_url)"

  host="$(ssh_host_from_url "$url")"
  if [[ -z $host ]]; then
    die "The remote $url does not use SSH, so no SSH key selects the identity." \
      "Set the identity by hand with git config user.name and git config user.email."
  fi

  key="$(ssh_key_for_host "$host")"
  if [[ -z $key ]]; then
    die "ssh finds no key file for host $host." \
      "Add an IdentityFile for $host in ~/.ssh/config."
  fi

  name="$(saved_value "$key" name)"
  email="$(saved_value "$key" email)"
  if [[ -z $name || -z $email ]]; then
    die "No name and email are saved for SSH key $key (host $host)." \
      "Run git config-identity to save them, then run git config-setup again."
  fi

  git config user.name "$name"
  git config user.email "$email"
  echo "Set user.name = $name and user.email = $email in this repository (SSH key $key)."
}

case "${1:-}" in
  setup) setup_repository ;;
  "") manage_identities ;;
  *)
    print_usage
    exit 1
    ;;
esac
