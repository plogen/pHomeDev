#!/usr/bin/env bash
# setup-omarchy.sh — Idempotent, non-destructive setup of pHomeDev on Omarchy 4.x
# Safe to re-run on any fresh Omarchy install or different computer.
# Run from the root of the pHomeDev repo:
#   bash setup-omarchy.sh

set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}"
STAMP="$(date +%s)"

backup_file() {
  local target="$1"
  if [[ -e "$target" && ! -L "$target" ]]; then
    cp -a "$target" "${target}.bak.${STAMP}"
    echo "    Backed up $target -> ${target}.bak.${STAMP}"
  fi
}

link_file() {
  local src="$1"
  local dst="$2"
  mkdir -p "$(dirname "$dst")"
  if [[ -L "$dst" && "$(readlink -f "$dst")" == "$(readlink -f "$src")" ]]; then
    echo "    Already linked: $dst"
    return
  fi
  backup_file "$dst"
  ln -sfn "$src" "$dst"
  echo "    Linked: $dst -> $src"
}

echo "==> Checking required packages ..."
for pkg_cmd in "wezterm:wezterm" "nvim:neovim" "gh:github-cli"; do
  cmd="${pkg_cmd%%:*}"
  pkg="${pkg_cmd##*:}"
  if command -v "$cmd" >/dev/null 2>&1; then
    echo "    $cmd already installed."
  else
    echo "    Installing $pkg ..."
    if command -v omarchy >/dev/null 2>&1; then
      omarchy pkg add "$pkg"
    else
      sudo pacman -S --noconfirm "$pkg"
    fi
  fi
done

echo "==> Checking JetBrainsMono Nerd Font ..."
if fc-list : family | grep -i "JetBrainsMono" >/dev/null 2>&1; then
  echo "    JetBrainsMono Nerd Font already installed."
else
  FONT_DIR="$HOME/.local/share/fonts/JetBrainsMono"
  mkdir -p "$FONT_DIR"
  curl -fLo /tmp/JetBrainsMono.zip \
    https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.zip
  unzip -q -o /tmp/JetBrainsMono.zip -d "$FONT_DIR"
  rm -f /tmp/JetBrainsMono.zip
  fc-cache -fv
fi

echo "==> Linking WezTerm config (XDG path) ..."
link_file "$REPO/wezterm/wezterm.lua" "$CONFIG_DIR/wezterm/wezterm.lua"

echo "==> Installing Omarchy theme-set hook for WezTerm ..."
chmod +x "$REPO/omarchy/wezterm-theme-hook.sh"
if command -v omarchy >/dev/null 2>&1; then
  omarchy hook install theme-set "$REPO/omarchy/wezterm-theme-hook.sh"
else
  mkdir -p "$CONFIG_DIR/omarchy/hooks/theme-set.d"
  cp "$REPO/omarchy/wezterm-theme-hook.sh" "$CONFIG_DIR/omarchy/hooks/theme-set.d/wezterm-theme-hook.sh"
  chmod +x "$CONFIG_DIR/omarchy/hooks/theme-set.d/wezterm-theme-hook.sh"
fi
echo "    Syncing WezTerm to current Omarchy theme ..."
bash "$REPO/omarchy/wezterm-theme-hook.sh"

echo "==> Layering pHomeDev Neovim config onto Omarchy's ~/.config/nvim ..."
NVIM_DIR="$CONFIG_DIR/nvim"
mkdir -p "$NVIM_DIR/lua/config" "$NVIM_DIR/lua/plugins"

# Keep Omarchy's lazy.lua, remote_clipboard.lua, theme.lua, and omarchy-theme-hotreload.lua intact.
link_file "$REPO/nvim/lua/config/options.lua" "$NVIM_DIR/lua/config/phomedev_options.lua"

OPTIONS_FILE="$NVIM_DIR/lua/config/options.lua"
REQUIRE_LINE='require("config.phomedev_options")'
if [[ ! -f "$OPTIONS_FILE" ]]; then
  printf '%s\n' "$REQUIRE_LINE" > "$OPTIONS_FILE"
  echo "    Created $OPTIONS_FILE"
elif grep -Fq "$REQUIRE_LINE" "$OPTIONS_FILE"; then
  echo "    $OPTIONS_FILE already loads phomedev_options."
else
  backup_file "$OPTIONS_FILE"
  printf '\n-- pHomeDev options (layered after Omarchy defaults)\n%s\n' "$REQUIRE_LINE" >> "$OPTIONS_FILE"
  echo "    Appended $REQUIRE_LINE to $OPTIONS_FILE"
fi

link_file "$REPO/nvim/lua/config/keymaps.lua" "$NVIM_DIR/lua/config/keymaps.lua"
link_file "$REPO/nvim/lua/plugins/completion.lua" "$NVIM_DIR/lua/plugins/completion.lua"
link_file "$REPO/nvim/lua/plugins/markdown.lua" "$NVIM_DIR/lua/plugins/markdown.lua"

echo "==> Configuring Hyprland terminal tag for org.wezfurlong.wezterm ..."
HYPR_FILE="$CONFIG_DIR/hypr/hyprland.lua"
TAG_LINE='o.window("org\\.wezfurlong\\.wezterm", { tag = "+terminal" })'
if [[ -f "$HYPR_FILE" ]]; then
  if grep -Fq "$TAG_LINE" "$HYPR_FILE"; then
    echo "    Hyprland terminal tag already present."
  else
    backup_file "$HYPR_FILE"
    printf '\n-- Tag WezTerm Wayland app-id as a terminal (pHomeDev)\n%s\n' "$TAG_LINE" >> "$HYPR_FILE"
    echo "    Added terminal tag to $HYPR_FILE"
  fi
fi

echo "==> Setting WezTerm as default terminal (with foot fallback) ..."
XDG_TERM_FILE="$CONFIG_DIR/xdg-terminals.list"
if [[ -f "$XDG_TERM_FILE" ]] && grep -q '^org\.wezfurlong\.wezterm\.desktop$' "$XDG_TERM_FILE"; then
  echo "    xdg-terminals.list already sets WezTerm as default."
else
  backup_file "$XDG_TERM_FILE"
  cat > "$XDG_TERM_FILE" <<'EOF'
# Terminal emulator preference order for xdg-terminal-exec
# The first found and valid terminal will be used
org.wezfurlong.wezterm.desktop
foot.desktop
EOF
  echo "    Updated $XDG_TERM_FILE"
fi
rm -f "${XDG_CACHE_HOME:-$HOME/.cache}/xdg-terminal-exec"

echo "==> Routing Antigravity (agy) launcher to foot (avoids WezTerm redraw bug) ..."
link_file "$REPO/omarchy/agy-in-foot.sh" "$HOME/.local/bin/agy-in-foot"
AGY_DESKTOP="${XDG_DATA_HOME:-$HOME/.local/share}/applications/omarchy-agent-agy.desktop"
if [[ -f "$AGY_DESKTOP" ]]; then
  if grep -q "^Exec=$HOME/.local/bin/agy-in-foot$" "$AGY_DESKTOP"; then
    echo "    omarchy-agent-agy.desktop already uses foot."
  else
    backup_file "$AGY_DESKTOP"
    sed -i "s|^Exec=.*|Exec=$HOME/.local/bin/agy-in-foot|" "$AGY_DESKTOP"
    echo "    Updated $AGY_DESKTOP to use $HOME/.local/bin/agy-in-foot"
  fi
fi

if command -v hyprctl >/dev/null 2>&1 && [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
  echo "==> Reloading Hyprland ..."
  hyprctl reload >/dev/null
fi

echo ""
echo "Done! Omarchy integrations (theme hot-reload, remote clipboard, foot fallback) were preserved."
echo "Run 'nvim' (or 'nvim --headless \"+Lazy! sync\" +qa') to install render-markdown.nvim."
