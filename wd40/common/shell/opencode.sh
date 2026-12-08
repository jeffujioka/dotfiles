#!/usr/bin/env bash
# wd40: occ - run opencode with every permission auto-approved (--auto)

# `--auto` approves every permission that is not explicitly denied.
# It is accepted by the TUI and by `opencode run`, after the subcommand.
occ() {
  case "${1:-}" in
    run)
      shift
      command opencode run --auto "$@"
      ;;
    *)
      command opencode --auto "$@"
      ;;
  esac
}
