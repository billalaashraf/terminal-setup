#!/usr/bin/env bash
#
# terminal-setup: installs iTerm2 or Ghostty and replicates a shared shell setup
# (Oh My Zsh + Powerlevel10k + plugins, Meslo Nerd Font, zoxide/eza/fzf, terminal theme).
#
# Usage:  ./install.sh [--terminal iterm2|ghostty] [--yes]
#
# Safe to re-run: existing files are backed up before being replaced, and
# already-installed tools are skipped.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="$SCRIPT_DIR/config"
TIMESTAMP="$(date +%Y%m%d-%H%M%S)"

OMZ_DIR="$HOME/.oh-my-zsh"
OMZ_CUSTOM="$OMZ_DIR/custom"

ITERM_PROFILE_GUID="7E1C3F2A-5B6D-4C8E-9F01-A2B3C4D5E6F7"

BREW_FORMULAE="zoxide eza fzf"
BREW_FONTS="font-meslo-lg-nerd-font"

# name|git url|destination under $OMZ_CUSTOM
OMZ_ADDONS="
powerlevel10k|https://github.com/romkatv/powerlevel10k.git|themes/powerlevel10k
zsh-autosuggestions|https://github.com/zsh-users/zsh-autosuggestions.git|plugins/zsh-autosuggestions
zsh-syntax-highlighting|https://github.com/zsh-users/zsh-syntax-highlighting.git|plugins/zsh-syntax-highlighting
"

# Terminals we can detect but do not configure: "App Name|bundle id"
OTHER_TERMINALS="
WezTerm|com.github.wez.wezterm
Alacritty|org.alacritty
kitty|net.kovidgoyal.kitty
Warp|dev.warp.Warp-Stable
Hyper|co.zeit.hyper
Tabby|org.tabby
Rio|com.raphaelamorim.rio
"

TERMINAL_CHOICE=""
ASSUME_YES=0

# ---------------------------------------------------------------------------
# Output helpers
# ---------------------------------------------------------------------------

if [[ -t 1 ]]; then
  C_BLUE=$'\033[1;34m'; C_GREEN=$'\033[1;32m'; C_YELLOW=$'\033[1;33m'; C_RED=$'\033[1;31m'; C_RESET=$'\033[0m'
else
  C_BLUE=""; C_GREEN=""; C_YELLOW=""; C_RED=""; C_RESET=""
fi

step() { printf '\n%s==>%s %s\n' "$C_BLUE" "$C_RESET" "$*"; }
ok()   { printf '  %s✓%s %s\n' "$C_GREEN" "$C_RESET" "$*"; }
warn() { printf '  %s!%s %s\n' "$C_YELLOW" "$C_RESET" "$*"; }
die()  { printf '%sError:%s %s\n' "$C_RED" "$C_RESET" "$*" >&2; exit 1; }

usage() {
  cat <<EOF
Usage: $(basename "$0") [options]

Options:
  -t, --terminal NAME   Terminal to install/configure: iterm2 or ghostty.
                        Skips the interactive question.
  -y, --yes             Don't prompt. If no supported terminal is installed
                        and --terminal is not given, Ghostty is installed.
  -h, --help            Show this help.
EOF
}

# Reads from the terminal directly so prompts still work if stdin is redirected.
ask() {
  local prompt="$1" reply
  printf '%s' "$prompt" >/dev/tty
  IFS= read -r reply </dev/tty || reply=""
  printf '%s' "$reply"
}

# ---------------------------------------------------------------------------
# Generic helpers
# ---------------------------------------------------------------------------

# Copies src to dest, backing up dest first if it exists and differs.
# Pass "quiet" as a third argument to only report backups.
install_file() {
  local src="$1" dest="$2" quiet="${3:-}"
  mkdir -p "$(dirname "$dest")"
  if [[ -e "$dest" ]]; then
    if cmp -s "$src" "$dest"; then
      ok "$dest is already up to date"
      return
    fi
    mv "$dest" "$dest.backup-$TIMESTAMP"
    warn "Backed up existing $dest -> $dest.backup-$TIMESTAMP"
  fi
  cp "$src" "$dest"
  [[ -n "$quiet" ]] || ok "Installed $dest"
}

# Prints the path of an installed app by bundle id, or nothing.
find_app() {
  local app_name="$1" bundle_id="$2" dir path
  for dir in /Applications "$HOME/Applications"; do
    if [[ -d "$dir/$app_name.app" ]]; then
      printf '%s' "$dir/$app_name.app"
      return
    fi
  done
  # Ignore copies in the Trash or on mounted installer disk images.
  path="$(mdfind "kMDItemCFBundleIdentifier == '$bundle_id'" 2>/dev/null \
    | grep -v -e "^$HOME/.Trash/" -e "^/Volumes/" | head -n 1 || true)"
  printf '%s' "$path"
}

has_iterm2()  { [[ -n "$(find_app iTerm com.googlecode.iterm2)" ]]; }
has_ghostty() { [[ -n "$(find_app Ghostty com.mitchellh.ghostty)" ]]; }

# ---------------------------------------------------------------------------
# Steps
# ---------------------------------------------------------------------------

parse_args() {
  while [[ $# -gt 0 ]]; do
    case "$1" in
      -t|--terminal)
        [[ $# -ge 2 ]] || die "--terminal needs a value (iterm2 or ghostty)"
        TERMINAL_CHOICE="$(printf '%s' "$2" | tr '[:upper:]' '[:lower:]')"
        shift 2
        ;;
      -y|--yes) ASSUME_YES=1; shift ;;
      -h|--help) usage; exit 0 ;;
      *) usage; die "Unknown option: $1" ;;
    esac
  done
  case "$TERMINAL_CHOICE" in
    ""|iterm2|ghostty) ;;
    iterm) TERMINAL_CHOICE="iterm2" ;;
    *) die "Unsupported terminal '$TERMINAL_CHOICE'. Supported: iterm2, ghostty" ;;
  esac
}

preflight() {
  [[ "$(uname -s)" == "Darwin" ]] || die "This script only supports macOS."
  [[ "$EUID" -ne 0 ]] || die "Run this script as your normal user, not with sudo."
  [[ -d "$CONFIG_DIR" ]] || die "Missing $CONFIG_DIR. Run install.sh from inside the terminal-setup folder."
}

ensure_homebrew() {
  step "Homebrew"
  local brew_bin=""
  if command -v brew >/dev/null 2>&1; then
    brew_bin="$(command -v brew)"
  elif [[ -x /opt/homebrew/bin/brew ]]; then
    brew_bin=/opt/homebrew/bin/brew
  elif [[ -x /usr/local/bin/brew ]]; then
    brew_bin=/usr/local/bin/brew
  fi

  if [[ -z "$brew_bin" ]]; then
    warn "Homebrew not found. Installing it (you may be asked for your password)..."
    local brew_installer
    brew_installer="$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" \
      || die "Couldn't download the Homebrew installer. Check your internet connection and re-run."
    if [[ "$ASSUME_YES" -eq 1 ]]; then
      # Homebrew can't ask for a password in no-prompts mode, so get sudo access up front.
      sudo -v || die "Homebrew needs administrator access to install."
      NONINTERACTIVE=1 /bin/bash -c "$brew_installer"
    else
      /bin/bash -c "$brew_installer" </dev/tty
    fi
    if [[ -x /opt/homebrew/bin/brew ]]; then brew_bin=/opt/homebrew/bin/brew; else brew_bin=/usr/local/bin/brew; fi
    [[ -x "$brew_bin" ]] || die "Homebrew installation did not complete."
  fi

  eval "$("$brew_bin" shellenv)"
  ok "Homebrew available at $brew_bin"

  # Login shells need Homebrew on PATH; this is what Homebrew's own installer recommends.
  local shellenv_line="eval \"\$($brew_bin shellenv)\""
  if ! grep -qsF "$shellenv_line" "$HOME/.zprofile"; then
    printf '\n%s\n' "$shellenv_line" >>"$HOME/.zprofile"
    ok "Added Homebrew to ~/.zprofile"
  fi
}

# Apple's git ships with the Xcode Command Line Tools, which Homebrew installs.
ensure_git() {
  git --version >/dev/null 2>&1 \
    || die "git isn't available. Run 'xcode-select --install', then re-run this script."
}

brew_install() {
  local kind="$1"; shift
  local pkg
  for pkg in "$@"; do
    if brew list "--$kind" "$pkg" >/dev/null 2>&1; then
      ok "$pkg already installed"
    else
      brew install "--$kind" "$pkg"
      ok "Installed $pkg"
    fi
  done
}

choose_terminal() {
  step "Terminal"

  if [[ -n "$TERMINAL_CHOICE" ]]; then
    ok "Using --terminal $TERMINAL_CHOICE"
    return
  fi

  # A supported terminal is already installed: configure it (or both).
  if has_iterm2 && has_ghostty; then
    ok "Found iTerm2 and Ghostty. Both will be configured."
    TERMINAL_CHOICE="both"
    return
  elif has_iterm2; then
    ok "Found iTerm2: $(find_app iTerm com.googlecode.iterm2)"
    TERMINAL_CHOICE="iterm2"
    return
  elif has_ghostty; then
    ok "Found Ghostty: $(find_app Ghostty com.mitchellh.ghostty)"
    TERMINAL_CHOICE="ghostty"
    return
  fi

  local name bundle found_other=""
  while IFS='|' read -r name bundle; do
    [[ -n "$name" ]] || continue
    if [[ -n "$(find_app "$name" "$bundle")" ]]; then
      found_other="$found_other $name"
    fi
  done <<<"$OTHER_TERMINALS"

  if [[ -n "$found_other" ]]; then
    warn "Found:$found_other. Only iTerm2 and Ghostty are supported, so those settings won't be applied."
  else
    warn "No custom terminal found (only Apple Terminal)."
  fi

  if [[ "$ASSUME_YES" -eq 1 ]]; then
    TERMINAL_CHOICE="ghostty"
    ok "--yes given: installing Ghostty"
    return
  fi

  local reply
  while :; do
    printf '\n  Which terminal would you like to install?\n' >/dev/tty
    printf '    1) iTerm2\n    2) Ghostty\n    3) Skip (set up the shell only)\n' >/dev/tty
    reply="$(ask '  Choose [1-3]: ')"
    case "$reply" in
      1) TERMINAL_CHOICE="iterm2"; break ;;
      2) TERMINAL_CHOICE="ghostty"; break ;;
      3) TERMINAL_CHOICE="none"; break ;;
      *) warn "Please enter 1, 2 or 3." ;;
    esac
  done
}

install_terminal() {
  case "$TERMINAL_CHOICE" in
    iterm2)  has_iterm2  || { step "Installing iTerm2";  brew install --cask iterm2; } ;;
    ghostty) has_ghostty || { step "Installing Ghostty"; brew install --cask ghostty; } ;;
  esac
}

install_packages() {
  step "Command-line tools"
  # shellcheck disable=SC2086
  brew_install formula $BREW_FORMULAE

  step "Fonts"
  # shellcheck disable=SC2086
  brew_install cask $BREW_FONTS
}

install_oh_my_zsh() {
  step "Oh My Zsh"
  if [[ -f "$OMZ_DIR/oh-my-zsh.sh" ]]; then
    ok "Already installed at $OMZ_DIR"
  else
    # A folder without oh-my-zsh.sh is a broken install; the installer refuses
    # to run over an existing folder, so move it aside first.
    if [[ -e "$OMZ_DIR" ]]; then
      mv "$OMZ_DIR" "$OMZ_DIR.backup-$TIMESTAMP"
      warn "Moved incomplete $OMZ_DIR -> $OMZ_DIR.backup-$TIMESTAMP"
    fi
    local omz_installer
    omz_installer="$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" \
      || die "Couldn't download the Oh My Zsh installer. Check your internet connection and re-run."
    # ZSH: install location; set explicitly so an inherited $ZSH can't redirect it.
    # RUNZSH/CHSH: don't start a new shell or change it mid-script.
    # KEEP_ZSHRC: we install our own ~/.zshrc below.
    ZSH="$OMZ_DIR" RUNZSH=no CHSH=no KEEP_ZSHRC=yes sh -c "$omz_installer"
    [[ -f "$OMZ_DIR/oh-my-zsh.sh" ]] || die "Oh My Zsh installation did not complete."
    ok "Installed Oh My Zsh"
  fi

  step "Oh My Zsh theme and plugins"
  local name url dest
  while IFS='|' read -r name url dest; do
    [[ -n "$name" ]] || continue
    dest="$OMZ_CUSTOM/$dest"
    if [[ -d "$dest/.git" ]]; then
      if git -C "$dest" pull --quiet --ff-only; then
        ok "$name is up to date"
      else
        warn "Could not update $name; keeping the current version"
      fi
    else
      if [[ -e "$dest" ]]; then
        mv "$dest" "$dest.backup-$TIMESTAMP"
        warn "Backed up existing $dest -> $dest.backup-$TIMESTAMP"
      fi
      git clone --quiet --depth=1 "$url" "$dest" \
        || die "Couldn't download $name. Check your internet connection and re-run."
      ok "Installed $name"
    fi
  done <<<"$OMZ_ADDONS"
}

install_dotfiles() {
  step "Shell configuration"
  install_file "$CONFIG_DIR/zshrc" "$HOME/.zshrc"
  install_file "$CONFIG_DIR/p10k.zsh" "$HOME/.p10k.zsh"
}

ensure_zsh_default() {
  step "Default shell"
  local current
  current="$(dscl . -read "/Users/${USER:-$(id -un)}" UserShell 2>/dev/null | awk '{print $2}')"
  if [[ "$current" == */zsh ]]; then
    ok "Default shell is already zsh"
  else
    warn "Default shell is $current. Changing it to /bin/zsh (you may be asked for your password)..."
    chsh -s /bin/zsh </dev/tty
    ok "Default shell set to /bin/zsh"
  fi
}

configure_ghostty() {
  step "Configuring Ghostty"
  local xdg_dir="${XDG_CONFIG_HOME:-$HOME/.config}/ghostty"
  local mac_dir="$HOME/Library/Application Support/com.mitchellh.ghostty"
  local f theme dest changed=0

  install_file "$CONFIG_DIR/ghostty/config" "$xdg_dir/config"

  for theme in "$CONFIG_DIR/ghostty/themes/"*; do
    dest="$xdg_dir/themes/$(basename "$theme")"
    if ! cmp -s "$theme" "$dest"; then
      install_file "$theme" "$dest" quiet
      changed=$((changed + 1))
    fi
  done
  if [[ "$changed" -eq 0 ]]; then
    ok "Themes in $xdg_dir/themes are already up to date"
  else
    ok "Installed $changed theme(s) into $xdg_dir/themes"
  fi

  # Ghostty also reads these files, and the macOS one is loaded last, so any
  # settings in them would silently override ours. Move them aside.
  for f in "$xdg_dir/config.ghostty" "$mac_dir/config.ghostty" "$mac_dir/config"; do
    if [[ -f "$f" ]] && grep -qvE '^[[:space:]]*(#|$)' "$f"; then
      mv "$f" "$f.backup-$TIMESTAMP"
      warn "Moved overriding config $f -> $f.backup-$TIMESTAMP"
    fi
  done
}

configure_iterm2() {
  step "Configuring iTerm2"
  local profiles_dir="$HOME/Library/Application Support/iTerm2/DynamicProfiles"

  install_file "$CONFIG_DIR/iterm2/terminal-setup.json" "$profiles_dir/terminal-setup.json"

  if pgrep -xq iTerm2; then
    warn "iTerm2 is running. Quit it (Cmd+Q) and re-run this script so the profile can be made the default,"
    warn "or choose it yourself: iTerm2 > Settings > Profiles > 'Terminal Setup' > Other Actions > Set as Default."
    return
  fi
  defaults write com.googlecode.iterm2 "Default Bookmark Guid" -string "$ITERM_PROFILE_GUID"
  ok "Set 'Terminal Setup' as the default iTerm2 profile"
}

configure_terminals() {
  case "$TERMINAL_CHOICE" in
    iterm2)  configure_iterm2 ;;
    ghostty) configure_ghostty ;;
    both)    configure_iterm2; configure_ghostty ;;
    none)    step "Terminal"; warn "Skipped terminal install and configuration" ;;
  esac
}

summary() {
  step "Done"
  case "$TERMINAL_CHOICE" in
    iterm2)  ok "Open iTerm2 to start using your new setup:  open -a iTerm" ;;
    ghostty) ok "Open Ghostty to start using your new setup:  open -a Ghostty" ;;
    both)    ok "Open iTerm2 or Ghostty to start using your new setup" ;;
    none)    ok "Open a new terminal window to start using your new setup" ;;
  esac
  ok "Tabs that were already open keep the old shell setup; open a new tab or window."
  case "$TERMINAL_CHOICE" in
    ghostty|both) ok "Ghostty was already open? Press Cmd+Shift+, in it to reload its settings." ;;
  esac
  ok "Prompt not quite right? Run 'p10k configure' to re-run the Powerlevel10k wizard."
  ok "Put machine-specific settings in ~/.zshrc.local; it is loaded automatically."
}

main() {
  parse_args "$@"
  preflight
  ensure_homebrew
  ensure_git
  choose_terminal
  install_terminal
  install_packages
  install_oh_my_zsh
  install_dotfiles
  ensure_zsh_default
  configure_terminals
  summary
}

main "$@"
