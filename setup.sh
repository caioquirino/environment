#!/usr/bin/env bash
# First-time setup for a new machine. Installs what it can, and for the steps
# only a human can do, explains them and waits until they really work.
# Safe to re-run: finished steps are skipped.
#
#   ./setup.sh          run the setup
#   ./setup.sh --check  only report what is done and what is missing
set -euo pipefail

REPO="git@github.com:caioquirino/environment.git"
OP_TEST_REF="op://Private/Github OS/public key"

CHECK_ONLY=false
case "${1:-}" in
"") ;;
--check) CHECK_ONLY=true ;;
*) echo "usage: $0 [--check]" >&2; exit 2 ;;
esac

step() { printf '\n\033[1m==> %s\033[0m\n' "$*"; }
ok() { printf '  \033[32mok\033[0m    %s\n' "$*"; }
todo() { printf '  \033[33mtodo\033[0m  %s\n' "$*"; }
die() { printf '\033[31merror:\033[0m %s\n' "$*" >&2; exit 1; }
have() { command -v "$1" >/dev/null 2>&1; }

# manual <description> <check function> <instructions>
# Shows the instructions until the check passes.
manual() {
  local answer
  if "$2"; then ok "$1"; return; fi
  todo "$1"
  printf '%s\n' "$3"
  $CHECK_ONLY && return
  while true; do
    read -rp "  Press Enter when done, or q to quit: " answer || die "no input, stopping"
    [ "$answer" != q ] || exit 1
    if "$2"; then ok "$1"; return; fi
    todo "Not working yet. Check the steps above and try again."
  done
}

# --- Platform ---------------------------------------------------------------
PLATFORM=""
SSH_ADD=ssh-add
case "$(uname -s)" in
Darwin)
  PLATFORM=macos
  export SSH_AUTH_SOCK="$HOME/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock"
  ;;
Linux)
  distro=$(. /etc/os-release && echo " ${ID:-} ${ID_LIKE:-} ")
  case "$distro" in *" arch "*) ;; *) die "only Arch-based distros are supported" ;; esac
  if uname -r | grep -qi microsoft; then
    # 1Password runs on Windows, so its ssh agent is reached through ssh.exe
    PLATFORM=wsl
    SSH_ADD=ssh-add.exe
    export GIT_SSH_COMMAND=ssh.exe
  else
    PLATFORM=arch
    export SSH_AUTH_SOCK="$HOME/.1password/agent.sock"
  fi
  ;;
*) die "unsupported OS" ;;
esac

# --- Checks -----------------------------------------------------------------
op_cmd() { if have op; then op "$@"; else op.exe "$@"; fi; }
has_op_account() { [ -n "$(op_cmd account list 2>/dev/null </dev/null)" ]; }
can_read_secret() { op_cmd read "$OP_TEST_REF" >/dev/null; }
has_ssh_key() { "$SSH_ADD" -l >/dev/null 2>&1; }

# --- 1. Packages ------------------------------------------------------------
install_yay() {
  sudo pacman -S --needed --noconfirm git base-devel
  # CachyOS and friends package yay; plain Arch has to build it
  if pacman -Si yay >/dev/null 2>&1; then
    sudo pacman -S --needed --noconfirm yay
    return
  fi
  local build
  build=$(mktemp -d)
  git clone https://aur.archlinux.org/yay.git "$build/yay"
  (cd "$build/yay" && makepkg -si --noconfirm)
  rm -rf "$build"
}

install_brew() {
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
}

load_brew() {
  local b
  for b in /opt/homebrew/bin/brew /usr/local/bin/brew; do
    if [ -x "$b" ]; then eval "$("$b" shellenv)"; return; fi
  done
}

step "1/5 Packages"
[ "$PLATFORM" != macos ] || load_brew
missing=()
for cmd in git chezmoi; do have "$cmd" || missing+=("$cmd"); done
case "$PLATFORM" in
arch)
  have 1password || missing+=(1password)
  have op || missing+=(1password-cli)
  ;;
macos)
  [ -d /Applications/1Password.app ] || missing+=(1password)
  have op || missing+=(1password-cli)
  ;;
esac

if [ ${#missing[@]} -eq 0 ]; then
  ok "everything needed is installed"
elif $CHECK_ONLY; then
  todo "will install: ${missing[*]}"
elif [ "$PLATFORM" = macos ]; then
  have brew || { install_brew; load_brew; }
  brew install "${missing[@]}"
else
  have yay || install_yay
  case " ${missing[*]} " in
  *" 1password"*)
    # The AUR packages verify downloads against 1Password's signing key
    curl -fsSL https://downloads.1password.com/linux/keys/1password.asc | gpg --import
    ;;
  esac
  yay -S --needed --noconfirm "${missing[@]}"
fi

# --- 2. 1Password CLI -------------------------------------------------------
step "2/5 1Password CLI"
if [ "$PLATFORM" = wsl ]; then
  unlock="Windows Hello"
  first="  0. On Windows, install both: winget install AgileBits.1Password AgileBits.1Password.CLI"
else
  unlock="system authentication (Touch ID on macOS)"
  first="  0. If the app is not running, start 1Password."
fi
manual "CLI is connected to the 1Password app" has_op_account "$first
  1. Sign in to your account and unlock the app.
  2. Open Settings > Security and turn on unlocking with $unlock.
  3. Open Settings > Developer and turn on \"Integrate with 1Password CLI\"."

if $CHECK_ONLY; then
  echo "        (reading a secret is not tested here, it would ask for approval)"
elif has_op_account; then
  echo "  1Password may now ask you to authorize this terminal. Approve it."
  manual "CLI can read the secrets the dotfiles need" can_read_secret \
    "  1. Unlock 1Password and approve the prompt when it appears.
  2. Make sure the vault \"Private\" has an item \"Github OS\" with the
     fields: username, public key, npmAuthToken."
fi

# --- 3. SSH agent -----------------------------------------------------------
step "3/5 1Password SSH agent"
manual "SSH agent is running and has a key" has_ssh_key \
  "  1. In 1Password, open Settings > Developer and turn on the SSH agent.
  2. If it offers to edit ~/.ssh/config, you can skip that: chezmoi writes it.
  3. Make sure the SSH key \"Github OS\" is in the vault \"Private\"."

# --- 4. Dotfiles repo -------------------------------------------------------
step "4/5 Dotfiles repo"
source_dir="$HOME/.local/share/chezmoi"
if [ -d "$source_dir/.git" ]; then
  ok "already cloned in $source_dir"
  # Regenerates the config; only asks for values it does not have yet
  $CHECK_ONLY || chezmoi init
elif $CHECK_ONLY; then
  todo "will clone $REPO"
else
  echo "  Approve the SSH key prompt from 1Password if it appears."
  chezmoi init "$REPO"
fi

# --- 5. Apply ---------------------------------------------------------------
step "5/5 Apply"
if $CHECK_ONLY; then
  echo "  Run ./setup.sh without --check to apply the dotfiles."
  exit 0
fi

# Column 2 is what apply would do: M means an existing file gets overwritten
pending=$(chezmoi status --exclude=scripts)
changed=$(printf '%s\n' "$pending" | sed -n 's/^.M //p')
if [ -n "$changed" ]; then
  backup="$HOME/.local/state/dotfiles-backup/$(date +%Y%m%d-%H%M%S)"
  echo "  These existing files will be overwritten:"
  while IFS= read -r file; do
    [ -f "$HOME/$file" ] || continue
    (umask 077 && mkdir -p "$backup/$(dirname "$file")")
    cp -p "$HOME/$file" "$backup/$file"
    echo "    ~/$file"
  done <<<"$changed"
  echo "  Copies saved in $backup"
fi

echo "  Applying also runs the install scripts: they use sudo, install packages"
echo "  and may change your login shell to zsh."
read -rp "  Apply now? [y/N] " answer || answer=n
case "$answer" in
[yY]*) chezmoi apply ;;
*) echo "  Stopped. Run 'chezmoi apply' when you are ready."; exit 0 ;;
esac

step "Done"
echo "  Log out and back in so the new shell and group changes take effect."
