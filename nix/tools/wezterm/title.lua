local wezterm = require("wezterm")

local tab_bar_background = "#0b0e14"
local tab_colors = {
  active = { bg_color = "#7aa2f7", fg_color = "#0b0e14", intensity = "Bold" },
  inactive = { bg_color = "#151922", fg_color = "#a9b1d6" },
  hover = { bg_color = "#24283b", fg_color = "#c0caf5", italic = false },
}

local function format_tab_title(tab, _, _, _, hover, max_width)
  local colors = tab.is_active and tab_colors.active or (hover and tab_colors.hover or tab_colors.inactive)
  local title = tab.tab_title ~= "" and tab.tab_title or tab.active_pane.title
  local index = "  " .. (tab.tab_index + 1) .. " "
  local title_width = max_width - #index - 5
  if title_width < 1 then
    return wezterm.truncate_right(title, max_width)
  end

  return {
    { Background = { Color = tab_bar_background } },
    { Foreground = { Color = colors.bg_color } },
    { Text = "" },
    { Background = { Color = colors.bg_color } },
    { Foreground = { Color = colors.fg_color } },
    { Text = index .. wezterm.truncate_right(title, title_width) .. "  " },
    { Background = { Color = tab_bar_background } },
    { Foreground = { Color = colors.bg_color } },
    { Text = " " },
  }
end

return function(config)
  wezterm.on("format-tab-title", format_tab_title)
  config.colors = { tab_bar = {
    background = tab_bar_background, inactive_tab_edge = "none",
    active_tab = tab_colors.active, inactive_tab = tab_colors.inactive, inactive_tab_hover = tab_colors.hover,
  } }
end
