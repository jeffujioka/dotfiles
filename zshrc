#!/usr/bin/zsh

if [ -z "${XDG_CONFIG_HOME}" ]; then
	export XDG_CONFIG_HOME="$HOME/.config"
fi

# Set the directory we want to store zinit and plugins
ZINIT_HOME="${XDG_DATA_HOME:-${HOME}/.local/share}/zinit/zinit.git"

# Download Zinit, if it's not there yet
if [ ! -d "$ZINIT_HOME" ]; then
	mkdir -p "${ZINIT_HOME:h}"
	git clone https://github.com/zdharma-continuum/zinit.git "$ZINIT_HOME"
fi

# Source/Load zinit
source "${ZINIT_HOME}/zinit.zsh"

# Add in zsh plugins
zinit light zsh-users/zsh-completions
zinit light zsh-users/zsh-autosuggestions
zinit light Aloxaf/fzf-tab

# Add in snippets
zinit snippet OMZP::git
zinit snippet OMZP::sudo
zinit snippet OMZP::command-not-found

# Load completions — brew site-functions before compinit so brew-installed
# tools (gh, fd, rg, eza …) get tab-completion registered.
_brew_sf=""
for _b in /opt/homebrew/bin/brew /usr/local/bin/brew "$HOME/.homebrew/bin/brew"; do
	[[ -x "$_b" ]] && _brew_sf="${_b%/bin/brew}/share/zsh/site-functions" && break
done
[[ -d "$_brew_sf" ]] && fpath=("$_brew_sf" $fpath)
unset _brew_sf _b
fpath=(~/.zsh_completions.d $fpath)
# Full compinit (rebuild + security audit) at most once a day; otherwise
# trust the cached dump. Force a rebuild with `zcomp_rebuild` (wd40).
autoload -Uz compinit
_zcd=(${ZDOTDIR:-$HOME}/.zcompdump(N.mh-24))
if ((${#_zcd})); then
	compinit -C
else
	compinit
	touch "${ZDOTDIR:-$HOME}/.zcompdump"
fi
unset _zcd

zinit cdreplay -q

# Keybindings
bindkey -e
bindkey '^p' history-search-backward
bindkey '^n' history-search-forward
bindkey '^[w' kill-region

# ctrl+l: clear screen AND scrollback (\e[3J), like the `clear` alias
clear-screen-and-scrollback() {
	zle clear-screen
	print -n '\e[3J'
	zle redisplay
}
zle -N clear-screen-and-scrollback
bindkey '^l' clear-screen-and-scrollback

# History
HISTSIZE=10000
HISTFILE=~/.zsh_history
SAVEHIST=$HISTSIZE
setopt append_history
unsetopt share_history inc_append_history
setopt hist_expire_dups_first
setopt hist_find_no_dups
setopt hist_ignore_all_dups
setopt hist_ignore_space
setopt hist_save_no_dups

# Completion styling
zstyle ':fzf-tab:*' popup-min-size 80 12
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}'
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"
zstyle ':completion:*' menu no
# zstyle ':completion:*' menu select
zstyle ':fzf-tab:complete:cd:*' fzf-preview 'ls --color $realpath'
zstyle ':fzf-tab:complete:__zoxide_z:*' fzf-preview 'ls --color $realpath'

bindkey "^[[1;5C" forward-word
bindkey "^[[1;5D" backward-word

# PATH priority (highest → lowest): .local/bin > .scripts > asdf shims > Homebrew > cargo
# Each block PREPENDs — the LAST one to run ends up at the FRONT of PATH.

# cargo — lowest priority (Rust toolchain, manual use)
export CARGO_HOME="${XDG_CONFIG_HOME}/cargo"
export RUSTUP_HOME="${XDG_CONFIG_HOME}/rustup"
CARGO_ENV="${CARGO_HOME}/env"
if [ -f "${CARGO_ENV}" ]; then
	source "${CARGO_ENV}"
elif [ -d "${CARGO_HOME}/bin" ]; then
	if [[ ! "$PATH" == *"${CARGO_HOME}/bin"* ]]; then
		export PATH="${CARGO_HOME}/bin:${PATH}"
	fi
fi

# Homebrew. Static equivalent of `brew shellenv` (saves a fork);
# site-functions is already on fpath from the completions block above.
if [[ "$OSTYPE" == darwin* ]] && [[ -x /opt/homebrew/bin/brew ]]; then
	export HOMEBREW_PREFIX="/opt/homebrew"
elif [[ "$OSTYPE" == linux* ]] && [[ -x "$HOME/.homebrew/bin/brew" ]]; then
	export HOMEBREW_PREFIX="$HOME/.homebrew"
fi
if [[ -n $HOMEBREW_PREFIX ]]; then
	export HOMEBREW_CELLAR="$HOMEBREW_PREFIX/Cellar"
	export HOMEBREW_REPOSITORY="$HOMEBREW_PREFIX"
	path=("$HOMEBREW_PREFIX/bin" "$HOMEBREW_PREFIX/sbin" $path)
	[[ -n ${MANPATH-} ]] && export MANPATH=":${MANPATH#:}"
	export INFOPATH="$HOMEBREW_PREFIX/share/info:${INFOPATH:-}"
fi

# VIMRUNTIME — fix for user homebrew vim compiled with system linuxbrew fallback path
if [[ -d "$HOME/.homebrew/share/vim/vim92" ]]; then
	export VIMRUNTIME="$HOME/.homebrew/share/vim/vim92"
fi

typeset -gU path PATH

# .scripts — above Homebrew
path=("$HOME/.scripts" $path)

# Orca CLI (`orca`, `orca-ide`) — must beat /usr/bin/orca (GNOME screen reader)
[[ -d "$HOME/.orca/cli/bin" ]] && path=("$HOME/.orca/cli/bin" $path)

# .asdf shims — above .scripts
path=("$HOME/.asdf/shims" $path)

# .local/sbin + .local/bin — always first in PATH.
# Login shells (kitty, every herdr pane) re-run path_helper via /etc/zprofile,
# which rebuilds PATH with system dirs first and appends the inherited PATH.
# Guard-based prepends ([[ ! $PATH == *dir* ]]) then skip, so these dirs
# never reached the front. Force them to the front on every shell start.
# `path` is zsh's array tied to PATH; typeset -U also drops duplicates
# (fixes the accumulated brew/docker dups from nested logins).
path=("${HOME}/.local/sbin" "${HOME}/.local/bin" "${HOME}/.bun/bin" "${path[@]}")

# TMPDIR, HOMEBREW_TEMP, JAVA_TOOL_OPTIONS → zprofile
# (sourced at login by both bash and zsh so daemons inherit them)
if [ -z "$TMPDIR" ]; then
	source "${ZDOTDIR:-$HOME}/.zprofile"
fi

unsetopt pathdirs

# Secrets (API tokens, etc.) live outside this repo, in ~/.zsh_secrets,
# so they never end up in a public dotfiles history. sourced only if present.
if [ -r "$HOME/.zsh_secrets" ]; then
	source "$HOME/.zsh_secrets"
fi

# Keep the terminal title meaningful: shell name when idle, command name when running.
autoload -Uz add-zsh-hook
_set_title_precmd() { printf '\e]0;%s\a' "${SHELL:t}"; }
_set_title_preexec() { printf '\e]0;%s\a' "${1%% *}"; }
add-zsh-hook precmd _set_title_precmd
add-zsh-hook preexec _set_title_preexec

# The banner below is for people. A shell that omp, opencode, claude or codex starts, such as omp's own `!` command, runs
# this file too; its parent process tells, and the banner stays off so it never reaches the agent's context.
_quiet_banner=0
[[ ${$(ps -o comm= -p $PPID 2>/dev/null):t} == (omp|opencode|claude|codex) ]] && _quiet_banner=1

if [[ -o interactive ]]; then
	((_quiet_banner)) || ! command -v senna &>/dev/null || senna banner

	((_quiet_banner)) || echo "setting up..."

	if command -v starship &>/dev/null; then
		((_quiet_banner)) || echo "   starship"
		export STARSHIP_CONFIG="${XDG_CONFIG_HOME}/starship/config.toml"
		eval "$(starship init zsh)"
	fi

	if [[ -L "${XDG_CONFIG_HOME}/fzf/fzf.zsh" || -f "${XDG_CONFIG_HOME}/fzf/fzf.zsh" ]]; then
		((_quiet_banner)) || echo "   fzf"
		source "${XDG_CONFIG_HOME}/fzf/fzf.zsh"
	fi

	if command -v tv &>/dev/null; then
		((_quiet_banner)) || echo "   television"
		eval "$(tv init zsh)"
	fi

	if command -v zoxide &>/dev/null; then
		((_quiet_banner)) || echo "  󰆤 zoxide"
		eval "$(zoxide init --cmd cd zsh)"
	fi
fi
unset _quiet_banner

# added by wd40 install.sh
if [ -r "$HOME/.config/wd40/wd40rc" ]; then
	. "$HOME/.config/wd40/wd40rc"
fi
export KUBECONFIG="$HOME/.kube/config"

[ -f "$HOME/.local/bin/env" ] && . "$HOME/.local/bin/env"

# fnm
FNM_PATH="$HOME/.local/share/fnm"
if [ -d "$FNM_PATH" ]; then
	export PATH="$FNM_PATH:$PATH"
	eval "$(fnm env --shell zsh)"
fi

# Must load last: it wraps every ZLE widget defined before it.
zinit light zsh-users/zsh-syntax-highlighting

export EDITOR=vim

# bun completions
[ -s "$HOME/.bun/_bun" ] && source "$HOME/.bun/_bun"
