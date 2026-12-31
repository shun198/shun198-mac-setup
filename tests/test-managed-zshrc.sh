#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ZSHRC="$ROOT_DIR/dotfiles/.zshrc"
TEST_DIR="$(mktemp -d "${TMPDIR:-/tmp}/mac-setup-zshrc.XXXXXX")"
trap 'rm -rf "$TEST_DIR"' EXIT

fail() {
  printf 'FAIL: %s\n' "$1" >&2
  exit 1
}

[[ -f "$ZSHRC" ]] || fail "managed zshrc is missing"

zsh -n "$ZSHRC" || fail "managed zshrc has a syntax error"

if grep -Eq '/Users/[^[:space:]]+' "$ZSHRC"; then
  fail "managed zshrc contains a hardcoded /Users path"
fi

if grep -Eq 'google-cloud-sdk|Desktop/google-cloud-sdk' "$ZSHRC"; then
  fail "managed zshrc still references the removed Google Cloud SDK path"
fi

grep -Fq 'ANDROID_HOME="$HOME/Library/Android/sdk"' "$ZSHRC" \
  || fail "ANDROID_HOME should use \$HOME"

grep -Fq 'BUN_INSTALL="$HOME/.bun"' "$ZSHRC" \
  || fail "BUN_INSTALL should use \$HOME"

grep -Fq 'typeset -U path PATH' "$ZSHRC" \
  || fail "PATH should stay unique"

HOME="$TEST_DIR/home-missing-tools"
mkdir -p "$HOME"
cp "$ZSHRC" "$HOME/.zshrc"
if ! env -i HOME="$HOME" USER="tester" LOGNAME="tester" SHELL=/bin/zsh TERM=xterm \
  PATH="/usr/bin:/bin:/usr/sbin:/sbin" \
  /bin/zsh -ic 'exit' >"$TEST_DIR/missing-tools.log" 2>&1; then
  cat "$TEST_DIR/missing-tools.log" >&2
  fail "managed zshrc should start when optional tools are absent"
fi

HOME="$TEST_DIR/home-install"
mkdir -p "$HOME"
printf 'old zshrc\n' > "$HOME/.zshrc"
HOME="$HOME" bash "$ROOT_DIR/scripts/install-zshrc.sh" >"$TEST_DIR/install.log"
cmp -s "$ZSHRC" "$HOME/.zshrc" || fail "install-zshrc.sh did not install the managed zshrc"
compgen -G "$HOME/.zshrc.backup.*" >/dev/null || fail "install-zshrc.sh did not back up the previous zshrc"

printf 'managed zshrc test passed\n'
