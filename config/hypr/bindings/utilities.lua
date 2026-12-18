-- Menus and launchers
hl.bind("SUPER + SPACE", hl.dsp.exec_cmd("r2-d2-shell shell toggle r2-d2.commandbar"), { description = "Command bar" })
hl.bind("SUPER + CTRL + E", hl.dsp.exec_cmd("r2-d2-launch-walker -m symbols"), { description = "Emoji picker" })
hl.bind("SUPER + CTRL + SPACE", hl.dsp.exec_cmd("r2-d2-theme-bg-switcher"), { description = "Background carousel" })
hl.bind("SUPER + ALT + SPACE", hl.dsp.exec_cmd("r2-d2-menu"), { description = "R2-D2 menu" })
hl.bind("SUPER + ESCAPE", hl.dsp.exec_cmd("r2-d2-menu system"), { description = "System menu" })
hl.bind("XF86PowerOff", hl.dsp.exec_cmd("r2-d2-menu system"), { locked = true, description = "Power menu" })
hl.bind("SUPER + K", hl.dsp.exec_cmd("r2-d2-menu-keybindings"), { description = "Show key bindings" })

-- K-2SO companion (Shift+A is Audio under system settings — use Alt for voice)
hl.bind("SUPER + A", hl.dsp.exec_cmd("r2-d2-k2so-ask"), { description = "Ask K-2SO" })
hl.bind("SUPER + ALT + A", hl.dsp.exec_cmd("r2-d2-k2so-listen"), { description = "K-2SO voice" })

-- System settings (Super + Shift + letter)
hl.bind("SUPER + SHIFT + B", hl.dsp.exec_cmd("r2-d2-shell shell toggle r2-d2.bluetooth"), { description = "Bluetooth panel" })
hl.bind("SUPER + SHIFT + W", hl.dsp.exec_cmd("r2-d2-shell shell toggle r2-d2.network"), { description = "Wifi panel" })
hl.bind("SUPER + SHIFT + A", hl.dsp.exec_cmd("r2-d2-shell shell toggle r2-d2.audio"), { description = "Audio panel" })
hl.bind("SUPER + SHIFT + I", hl.dsp.exec_cmd("r2-d2-launch-tui btop"), { description = "Activity" })
hl.bind("SUPER + SHIFT + S", hl.dsp.exec_cmd("r2-d2-cmd-screenshot"), { description = "Screenshot" })
hl.bind("SUPER + SHIFT + T", hl.dsp.exec_cmd("r2-d2-toggle-waybar"), { description = "Toggle top bar" })
hl.bind("SUPER + SHIFT + D", hl.dsp.exec_cmd("r2-d2-toggle-builtin-display"), { description = "Toggle device display" })
hl.bind("SUPER + SHIFT + M", hl.dsp.exec_cmd("r2-d2-toggle-display-mirror"), { description = "Toggle display mirror" })
hl.bind("SUPER + SHIFT + N", hl.dsp.exec_cmd("r2-d2-toggle-notification-silencing"), { description = "Toggle notification silencing" })
hl.bind("SUPER + ALT + N", hl.dsp.exec_cmd("uwsm-app -- den-den-mushi panel"), { description = "Notification history" })
hl.bind("SUPER + CTRL + N", hl.dsp.exec_cmd("den-den-mushi dismiss --all"), { description = "Dismiss notifications" })
hl.bind("SUPER + SHIFT + P", hl.dsp.exec_cmd("r2-d2-shell shell toggle r2-d2.power"), { description = "Power panel" })
hl.bind("SUPER + ALT + T", hl.dsp.exec_cmd("r2-d2-shell shell toggle r2-d2.screentime"), { description = "Screen time panel" })
hl.bind("SUPER + ALT + C", hl.dsp.exec_cmd("r2-d2-shell shell toggle r2-d2.pomodoro"), { description = "Pomodoro timer" })
hl.bind("SUPER + ALT + D", hl.dsp.exec_cmd("r2-d2-shell shell toggle r2-d2.drivehealth"), { description = "Drive health panel" })
hl.bind("SUPER + ALT + U", hl.dsp.exec_cmd("r2-d2-shell shell toggle r2-d2.agents"), { description = "Agents usage panel" })
hl.bind("SUPER + ALT + W", hl.dsp.exec_cmd("r2-d2-watchcat-dash"), { description = "WatchCat dashboard" })
hl.bind("SUPER + SHIFT + L", hl.dsp.exec_cmd("r2-d2-hyprland-monitor-layout external-left"), { description = "Apply monitor layout (external left)" })

-- Captures (hardware keys)
hl.bind("PRINT", hl.dsp.exec_cmd("r2-d2-cmd-screenshot"), { description = "Screenshot" })
hl.bind("ALT + PRINT", hl.dsp.exec_cmd("r2-d2-menu screenrecord"), { description = "Screenrecording" })
hl.bind("SUPER + PRINT", hl.dsp.exec_cmd("r2-d2-capture-text-extraction"), { description = "Extract text (OCR) from screen" })

-- Keyboard control for the slurp region picker (see r2-d2-capture-region).
-- The binds live exactly as long as a selection layer is on screen (slurp
-- opens one per monitor), so they cannot leak or get stuck.
-- Unbinding by key would take a same-key binding out of the user's own config
-- with it, so each handle is kept and removed individually.
local selection_layers = 0
local selection_binds = {}

hl.on("layer.opened", function(layer)
  if layer.namespace == "selection" then
    selection_layers = selection_layers + 1
    if selection_layers == 1 then
      selection_binds = {
        hl.bind("RETURN", hl.dsp.exec_cmd("r2-d2-capture-region --take-window"), { description = "Capture highlighted window" }),
        hl.bind("CTRL + RETURN", hl.dsp.exec_cmd("r2-d2-capture-region --take-fullscreen"), { description = "Capture entire screen" }),
        hl.bind("TAB", hl.dsp.exec_cmd("r2-d2-capture-region --select-window next"), { description = "Select next window to capture" }),
        hl.bind("CTRL + TAB", hl.dsp.exec_cmd("r2-d2-capture-region --select-window prev"), { description = "Select previous window to capture" }),
      }
      for _, direction in ipairs({ "left", "right", "up", "down" }) do
        table.insert(
          selection_binds,
          hl.bind(direction:upper(), hl.dsp.exec_cmd("r2-d2-capture-region --select-window " .. direction), { description = "Select window to capture" })
        )
      end
    end
  end
end)

hl.on("layer.closed", function(layer)
  if layer.namespace == "selection" and selection_layers > 0 then
    selection_layers = selection_layers - 1
    if selection_layers == 0 then
      for _, keybind in ipairs(selection_binds) do
        keybind:unbind()
      end
      selection_binds = {}
    end
  end
end)

-- Hold Super + D to dictate into whatever text field is focused.
-- The release bind is universal so it still stops recording if a submap is active.
hl.define_submap("voxtype_suppress", function()
  hl.bind("Super_L", hl.dsp.no_op())
  hl.bind("Super_R", hl.dsp.no_op())
  hl.bind("Control_L", hl.dsp.no_op())
  hl.bind("Control_R", hl.dsp.no_op())
  hl.bind("Alt_L", hl.dsp.no_op())
  hl.bind("Alt_R", hl.dsp.no_op())
  hl.bind("Shift_L", hl.dsp.no_op())
  hl.bind("Shift_R", hl.dsp.no_op())
  hl.bind("F12", hl.dsp.submap("reset"), { description = "Leave dictation output" })
end)

hl.bind("SUPER + D", hl.dsp.exec_cmd("voxtype record start"), { description = "Dictate into the focused text field" })
hl.bind("SUPER + D", hl.dsp.exec_cmd("voxtype record stop"), { release = true, submap_universal = true, description = "Insert dictation" })

-- Lid switch: lock when undocked; always reconcile clamshell display state.
hl.bind("switch:on:Lid Switch", hl.dsp.exec_cmd("r2-d2-system-lid-close"), { locked = true })
hl.bind("switch:off:Lid Switch", hl.dsp.exec_cmd("r2-d2-hyprland-monitor-clamshell"), { locked = true })
