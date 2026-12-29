-- Hyper-V reports no physical display size; avoid automatic scaling.
hl.monitor({ output = "Virtual-1", mode = "preferred", position = "auto", scale = 1 })

hl.on("hyprland.start", function()
  hl.exec_cmd("fcitx5 -d")
  hl.exec_cmd("noctalia-shell")
end)

local dsp = hl.dsp
hl.bind("ALT + Tab", dsp.window.cycle_next())
hl.bind("ALT + Space", dsp.exec_cmd("noctalia-shell ipc call launcher toggle"))
hl.bind("ALT + SHIFT + Return", dsp.exec_cmd("wezterm start"))
hl.bind("ALT + SHIFT + F", dsp.window.float({ action = "toggle" }))
hl.bind("ALT + SHIFT + Q", dsp.window.close())
hl.bind("ALT + SHIFT + Escape", dsp.exit())
for i = 1, 9 do
  hl.bind("ALT + SHIFT + " .. i, dsp.focus({ workspace = i }))
  hl.bind("ALT + SHIFT + CTRL + " .. i, dsp.window.move({ workspace = i }))
end
hl.window_rule({
  match = { title = "^(Settings|Preferences|設定|環境設定)( .*)?$" },
  float = true,
})
