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

run_zsh() {
  local home="$1"
  local output="$2"
  shift 2
  env -i HOME="$home" USER="tester" LOGNAME="tester" SHELL=/bin/zsh TERM=xterm \
    PATH="/usr/bin:/bin:/usr/sbin:/sbin" \
    /bin/zsh -ic "$@" >"$output" 2>&1
}

[[ -f "$ZSHRC" ]] || fail "managed zshrc is missing"
zsh -n "$ZSHRC" || fail "managed zshrc has a syntax error"

if grep -Eq '/Users/[^[:space:]]+' "$ZSHRC"; then
  fail "managed zshrc contains a hardcoded /Users path"
fi

if grep -Eq 'google-cloud-sdk|Desktop/google-cloud-sdk' "$ZSHRC"; then
  fail "managed zshrc still references the removed Google Cloud SDK path"
fi

MISSING_HOME="$TEST_DIR/home-missing-tools"
mkdir -p "$MISSING_HOME"
cp "$ZSHRC" "$MISSING_HOME/.zshrc"
run_zsh "$MISSING_HOME" "$TEST_DIR/missing-tools.log" \
  'print -r -- "ANDROID_HOME=${ANDROID_HOME-unset}"; print -r -- "BUN_INSTALL=${BUN_INSTALL-unset}"; print -r -- "$PATH"' \
  || fail "managed zshrc should start when optional tools are absent"
if [[ -s "$TEST_DIR/missing-tools.log" ]] && grep -Ev '^(ANDROID_HOME=unset|BUN_INSTALL=unset|/)' "$TEST_DIR/missing-tools.log" >/dev/null; then
  cat "$TEST_DIR/missing-tools.log" >&2
  fail "managed zshrc printed unexpected output when optional tools are absent"
fi
grep -Fxq 'ANDROID_HOME=unset' "$TEST_DIR/missing-tools.log" \
  || fail "ANDROID_HOME should stay unset when the Android SDK is absent"
grep -Fxq 'BUN_INSTALL=unset' "$TEST_DIR/missing-tools.log" \
  || fail "BUN_INSTALL should stay unset when Bun is absent"
if grep -Eq 'Library/Android/sdk|\.bun/bin|\.local/bin' "$TEST_DIR/missing-tools.log"; then
  fail "PATH should not include absent optional tool directories"
fi

OMZ_HOME="$TEST_DIR/home-omz-only"
mkdir -p "$OMZ_HOME/.oh-my-zsh"
cat > "$OMZ_HOME/.oh-my-zsh/oh-my-zsh.sh" <<'EOF'
print -r -- "theme-missing:${ZSH_THEME-}"
print -r -- "plugins:${plugins[*]}"
EOF
cp "$ZSHRC" "$OMZ_HOME/.zshrc"
run_zsh "$OMZ_HOME" "$TEST_DIR/omz-only.log" 'exit' \
  || fail "managed zshrc should start when only Oh My Zsh is present"
grep -Fxq 'theme-missing:' "$TEST_DIR/omz-only.log" \
  || fail "Powerlevel10k should stay unset when the theme is absent"
grep -Fxq 'plugins:git' "$TEST_DIR/omz-only.log" \
  || fail "optional Oh My Zsh plugins should stay unloaded when absent"
if grep -Eq 'not found|no such file' "$TEST_DIR/omz-only.log"; then
  cat "$TEST_DIR/omz-only.log" >&2
  fail "Oh My Zsh-only startup printed missing theme or plugin warnings"
fi

PRESENT_HOME="$TEST_DIR/home-present-tools"
mkdir -p \
  "$PRESENT_HOME/.oh-my-zsh/custom/themes/powerlevel10k" \
  "$PRESENT_HOME/.oh-my-zsh/custom/plugins/zsh-autosuggestions" \
  "$PRESENT_HOME/.oh-my-zsh/custom/plugins/zsh-syntax-highlighting" \
  "$PRESENT_HOME/.local/bin" \
  "$PRESENT_HOME/Library/Android/sdk/platform-tools" \
  "$PRESENT_HOME/Library/Android/sdk/emulator" \
  "$PRESENT_HOME/.bun/bin"
cat > "$PRESENT_HOME/.oh-my-zsh/oh-my-zsh.sh" <<'EOF'
print -r -- "theme:${ZSH_THEME-}"
print -r -- "plugins:${plugins[*]}"
EOF
printf 'LOADED_P10K=1\n' > "$PRESENT_HOME/.p10k.zsh"
printf 'LOADED_LOCAL_ENV=1\n' > "$PRESENT_HOME/.local/bin/env"
printf 'LOADED_BUN_COMPLETIONS=1\n' > "$PRESENT_HOME/.bun/_bun"
cp "$ZSHRC" "$PRESENT_HOME/.zshrc"
run_zsh "$PRESENT_HOME" "$TEST_DIR/present-tools.log" \
  'print -r -- "ANDROID_HOME=$ANDROID_HOME"; print -r -- "BUN_INSTALL=$BUN_INSTALL"; print -r -- "LOADED_P10K=${LOADED_P10K-0}"; print -r -- "LOADED_LOCAL_ENV=${LOADED_LOCAL_ENV-0}"; print -r -- "LOADED_BUN_COMPLETIONS=${LOADED_BUN_COMPLETIONS-0}"; print -r -- "$PATH"' \
  || fail "managed zshrc should start when optional tools are present"
grep -Fxq "theme:powerlevel10k/powerlevel10k" "$TEST_DIR/present-tools.log" \
  || fail "Powerlevel10k should load when the theme is present"
grep -Fxq "plugins:git zsh-autosuggestions zsh-syntax-highlighting" "$TEST_DIR/present-tools.log" \
  || fail "optional plugins should load when present"
grep -Fxq "ANDROID_HOME=$PRESENT_HOME/Library/Android/sdk" "$TEST_DIR/present-tools.log" \
  || fail "ANDROID_HOME should expand from HOME when the SDK is present"
grep -Fxq "BUN_INSTALL=$PRESENT_HOME/.bun" "$TEST_DIR/present-tools.log" \
  || fail "BUN_INSTALL should expand from HOME when Bun is present"
grep -Fxq 'LOADED_P10K=1' "$TEST_DIR/present-tools.log" || fail ".p10k.zsh was not sourced"
grep -Fxq 'LOADED_LOCAL_ENV=1' "$TEST_DIR/present-tools.log" || fail ".local/bin/env was not sourced"
grep -Fxq 'LOADED_BUN_COMPLETIONS=1' "$TEST_DIR/present-tools.log" || fail "Bun completions were not sourced"
present_path="$(tail -n 1 "$TEST_DIR/present-tools.log")"
[[ "$present_path" == *"$PRESENT_HOME/.bun/bin"* ]] || fail "Bun bin was not added to PATH"
[[ "$present_path" == *"$PRESENT_HOME/Library/Android/sdk/platform-tools"* ]] || fail "Android platform-tools was not added to PATH"
[[ "$present_path" == *"$PRESENT_HOME/Library/Android/sdk/emulator"* ]] || fail "Android emulator was not added to PATH"
[[ "$present_path" == *"$PRESENT_HOME/.local/bin"* ]] || fail ".local/bin was not added to PATH"
printf '%s\n' "$present_path" | tr ':' '\n' | awk 'NF{c[$0]++} END{for (p in c) if (c[p]>1) exit 1}' \
  || fail "PATH contains duplicate entries"

INSTALL_HOME="$TEST_DIR/home-install"
mkdir -p "$INSTALL_HOME"
printf 'old zshrc\n' > "$INSTALL_HOME/.zshrc"
HOME="$INSTALL_HOME" bash "$ROOT_DIR/scripts/install-zshrc.sh" >"$TEST_DIR/install.log"
cmp -s "$ZSHRC" "$INSTALL_HOME/.zshrc" || fail "install-zshrc.sh did not install the managed zshrc"
backup_file="$(printf '%s\n' "$INSTALL_HOME"/.zshrc.backup.*)"
[[ -f "$backup_file" ]] || fail "install-zshrc.sh did not back up the previous zshrc"
grep -Fxq 'old zshrc' "$backup_file" || fail "backup content did not match the previous zshrc"
HOME="$INSTALL_HOME" bash "$ROOT_DIR/scripts/install-zshrc.sh" >"$TEST_DIR/install-again.log"
backup_count="$(printf '%s\n' "$INSTALL_HOME"/.zshrc.backup.* | wc -l | tr -d ' ')"
[[ "$backup_count" == "1" ]] || fail "reinstall created an extra backup"

printf 'managed zshrc test passed\n'
