local wezterm = require("wezterm")
local config = wezterm.config_builder()

-- ─── Environment ─────────────────────────────────────────────────────────────
-- Work around WezTerm dropping CSI ; r (\e[;r), which breaks scroll margins in
-- Antigravity CLI (agy) on both Windows and Linux.
config.set_environment_variables = {
  AGY_CLI_DISABLE_ESCAPE_SEQUENCE_OPTIMIZATIONS = "1",
}

-- ─── Shell ───────────────────────────────────────────────────────────────────
-- Use PowerShell as default shell on Windows (enables cd across drives, better scripting)
if wezterm.target_triple:find("windows") then
  config.default_prog = { "pwsh.exe", "-NoLogo" }
end

-- ─── Wayland / Hyprland ──────────────────────────────────────────────────────
if wezterm.target_triple:find("linux") then
  config.enable_wayland = true
  config.window_decorations = "NONE"
end

-- ─── Appearance ──────────────────────────────────────────────────────────────
local omarchy_theme_path = wezterm.config_dir .. "/omarchy-theme.lua"
local omarchy_ok, omarchy_colors = pcall(dofile, omarchy_theme_path)
if omarchy_ok and type(omarchy_colors) == "table" then
  config.colors = omarchy_colors
  wezterm.add_to_config_reload_watch_list(omarchy_theme_path)
else
  config.color_scheme = "Catppuccin Mocha"
end
config.font = wezterm.font("JetBrains Mono", { weight = "Regular" })
config.font_size = 13.0
config.window_background_opacity = 0.97
config.enable_tab_bar = true
config.use_fancy_tab_bar = false
config.tab_bar_at_bottom = true
config.hide_tab_bar_if_only_one_tab = false

-- ─── Window ──────────────────────────────────────────────────────────────────
config.window_padding = { left = 8, right = 8, top = 6, bottom = 6 }
config.adjust_window_size_when_changing_font_size = false
-- Only set an initial grid size off Linux; tiling WMs (Hyprland) size the
-- window themselves and forcing 220x50 can race with initial PTY sizing.
if not wezterm.target_triple:find("linux") then
  config.initial_cols = 220
  config.initial_rows = 50
end

-- ─── Keys ────────────────────────────────────────────────────────────────────
-- Leader key: CTRL+A (like tmux)
config.leader = { key = "a", mods = "CTRL", timeout_milliseconds = 1500 }

config.keys = {
  -- ── Splits ──
  { key = "|", mods = "LEADER",       action = wezterm.action.SplitHorizontal({ domain = "CurrentPaneDomain" }) },
  { key = "-", mods = "LEADER",       action = wezterm.action.SplitVertical({ domain = "CurrentPaneDomain" }) },
  { key = "x", mods = "LEADER",       action = wezterm.action.CloseCurrentPane({ confirm = false }) },

  -- ── Pane navigation (LEADER + hjkl) ──
  { key = "h", mods = "LEADER",       action = wezterm.action.ActivatePaneDirection("Left") },
  { key = "j", mods = "LEADER",       action = wezterm.action.ActivatePaneDirection("Down") },
  { key = "k", mods = "LEADER",       action = wezterm.action.ActivatePaneDirection("Up") },
  { key = "l", mods = "LEADER",       action = wezterm.action.ActivatePaneDirection("Right") },

  -- ── Pane resize (LEADER + arrow keys) ──
  { key = "LeftArrow",  mods = "LEADER", action = wezterm.action.AdjustPaneSize({ "Left", 5 }) },
  { key = "DownArrow",  mods = "LEADER", action = wezterm.action.AdjustPaneSize({ "Down", 5 }) },
  { key = "UpArrow",    mods = "LEADER", action = wezterm.action.AdjustPaneSize({ "Up", 5 }) },
  { key = "RightArrow", mods = "LEADER", action = wezterm.action.AdjustPaneSize({ "Right", 5 }) },

  -- ── Tabs ──
  { key = "c", mods = "LEADER",       action = wezterm.action.SpawnTab("CurrentPaneDomain") },
  { key = "n", mods = "LEADER",       action = wezterm.action.ActivateTabRelative(1) },
  { key = "p", mods = "LEADER",       action = wezterm.action.ActivateTabRelative(-1) },
  { key = "w", mods = "LEADER",       action = wezterm.action.ShowTabNavigator },

  -- ── Copy / Paste ──
  { key = "c", mods = "CTRL|SHIFT",   action = wezterm.action.CopyTo("Clipboard") },
  { key = "v", mods = "CTRL|SHIFT",   action = wezterm.action.PasteFrom("Clipboard") },

  -- ── Search ──
  { key = "f", mods = "CTRL|SHIFT",   action = wezterm.action.Search({ CaseInSensitiveString = "" }) },

  -- ── Zoom active pane ──
  { key = "z", mods = "LEADER",       action = wezterm.action.TogglePaneZoomState },

  -- ── Rename tab ──
  {
    key = "r", mods = "LEADER",
    action = wezterm.action.PromptInputLine({
      description = "Rename tab:",
      action = wezterm.action_callback(function(window, _, line)
        if line then window:active_tab():set_title(line) end
      end),
    }),
  },
}

-- ─── Mouse ───────────────────────────────────────────────────────────────────
config.mouse_bindings = {
  { event = { Up = { streak = 1, button = "Left" } }, mods = "CTRL",
    action = wezterm.action.OpenLinkAtMouseCursor },
}

return config
