# Sourced from ~/.bashrc by install/shell.sh. Keep shell tweaks that should
# live with this repo here, not in ~/.bashrc directly.

# Starship prompt. It shows just the path (plus git), never user@host.
if [[ $- == *i* ]] && [[ ${TERM:-} != "dumb" ]] && command -v starship &>/dev/null; then
  eval "$(starship init bash)"

  # Starship replaces PS1 and sets no terminal title, so Zellij panes show
  # "Pane #1". Emit the CWD as the title ourselves via PROMPT_COMMAND,
  # which "starship init" keeps.
  __pane_title() { printf '\033]0;%s\007' "${PWD/#$HOME/\~}"; }
  PROMPT_COMMAND="__pane_title${PROMPT_COMMAND:+; $PROMPT_COMMAND}"
fi

# Keep the laptop awake with the lid closed or idle until Ctrl+C.
# gnome-session-inhibit stops GNOME's idle suspend; systemd-inhibit stops lid suspend.
# Manual suspend and the low-battery action still work.
alias insomnia='echo "insomnia: lid close and idle will not suspend. Press Ctrl+C to stop." && gnome-session-inhibit --inhibit suspend --reason insomnia systemd-inhibit --what=handle-lid-switch --why=insomnia sleep infinity'
