import { McpServer } from "@modelcontextprotocol/sdk/server/mcp.js";
import { z } from "zod";
import { hyprctlJson, runR2d2Script } from "./exec.js";
import { loadEnabledTools } from "./config.js";

function textResult(text: string) {
  return { content: [{ type: "text" as const, text }] };
}

const SAFE_DESKTOP_ID = /^[A-Za-z0-9][A-Za-z0-9._-]*$/;

function isSafeDesktopId(value: string): boolean {
  return SAFE_DESKTOP_ID.test(value) && !value.includes("..") && !value.startsWith("-");
}

function desktopIdSchema(label: string) {
  return z
    .string()
    .refine(isSafeDesktopId, `${label} must be a desktop entry basename`)
    .describe(label);
}

function desktopLaunchId(desktopId: string): string {
  return desktopId.endsWith(".desktop") ? desktopId : `${desktopId}.desktop`;
}

function defaultWindowPattern(desktopId: string): string {
  return desktopId.endsWith(".desktop") ? desktopId.slice(0, -".desktop".length) : desktopId;
}

interface ToolDef {
  description: string;
  schema: Record<string, z.ZodTypeAny>;
  handler: (args: Record<string, unknown>) => Promise<string>;
}

const TOOL_REGISTRY: Record<string, ToolDef> = {
  lock_screen: {
    description: "Lock the Hyprland session",
    schema: {},
    handler: async () => runR2d2Script("lock_screen"),
  },
  screenshot: {
    description: "Capture a screenshot and return the saved file path",
    schema: {
      mode: z
        .enum(["smart", "region", "windows", "fullscreen"])
        .optional()
        .describe("Capture mode (default: fullscreen for non-interactive agent use)"),
    },
    handler: async ({ mode }) => runR2d2Script("screenshot", [String(mode ?? "fullscreen"), "save"]),
  },
  battery_remaining: {
    description: "Get battery percentage as an integer",
    schema: {},
    handler: async () => runR2d2Script("battery_remaining"),
  },
  toggle_nightlight: {
    description: "Toggle night light filter",
    schema: {},
    handler: async () => runR2d2Script("toggle_nightlight"),
  },
  toggle_waybar: {
    description: "Toggle the top bar visibility",
    schema: {},
    handler: async () => runR2d2Script("toggle_waybar"),
  },
  toggle_notification_silencing: {
    description: "Toggle do-not-disturb / notification silencing",
    schema: {},
    handler: async () => runR2d2Script("toggle_notification_silencing"),
  },
  notification_dismiss: {
    description: "Dismiss all notifications",
    schema: {},
    handler: async () => runR2d2Script("notification_dismiss"),
  },
  theme_set_background: {
    description: "Set desktop wallpaper from an image path",
    schema: { path: z.string().describe("Absolute path to wallpaper image") },
    handler: async ({ path }) => runR2d2Script("theme_bg_set", [String(path)]),
  },
  desktop_windows: {
    description: "List open Hyprland windows as JSON",
    schema: {},
    handler: async () => hyprctlJson(["clients", "-j"]),
  },
  system_reboot: {
    description: "Reboot the system (requires confirm: true)",
    schema: { confirm: z.boolean().describe("Must be true to proceed") },
    handler: async ({ confirm }) => runR2d2Script("system_reboot", [], Boolean(confirm)),
  },
  system_shutdown: {
    description: "Shut down the system (requires confirm: true)",
    schema: { confirm: z.boolean().describe("Must be true to proceed") },
    handler: async ({ confirm }) => runR2d2Script("system_shutdown", [], Boolean(confirm)),
  },
  open_application: {
    description: "Launch or focus an application by desktop ID",
    schema: {
      desktop_id: desktopIdSchema("Desktop entry ID, e.g. YouTube or org.gnome.Nautilus"),
      window_pattern: desktopIdSchema("Optional window class or title pattern").optional(),
    },
    handler: async ({ desktop_id, window_pattern }) => {
      const desktopId = String(desktop_id);
      if (!isSafeDesktopId(desktopId)) {
        throw new Error("Invalid desktop_id");
      }
      if (window_pattern !== undefined && !isSafeDesktopId(String(window_pattern))) {
        throw new Error("Invalid window_pattern");
      }
      const pattern = window_pattern ? String(window_pattern) : defaultWindowPattern(desktopId);
      return runR2d2Script("launch_or_focus", [
        pattern,
        "uwsm-app",
        "--",
        "gtk-launch",
        desktopLaunchId(desktopId),
      ]);
    },
  },
  theme_set_accent: {
    description: "Extract and apply accent color from the current wallpaper",
    schema: {},
    handler: async () => runR2d2Script("theme_accent_from_bg"),
  },
  volume_set: {
    description: "Set default audio sink volume (0-100 or percent string)",
    schema: { percent: z.number().describe("Volume percent (0-100)") },
    handler: async ({ percent }) => runR2d2Script("volume_set", [String(percent)]),
  },
  volume_toggle_mute: {
    description: "Toggle mute on the default audio sink",
    schema: {},
    handler: async () => runR2d2Script("volume_toggle_mute"),
  },
  media_play_pause: {
    description: "Toggle media playback via playerctl",
    schema: {},
    handler: async () => runR2d2Script("media_play_pause"),
  },
  clipboard_set: {
    description: "Copy text to the clipboard",
    schema: { text: z.string().describe("Text to copy") },
    handler: async ({ text }) => runR2d2Script("clipboard_set", [String(text)]),
  },
  ocr: {
    description:
      "Run OCR on a screenshot file to read on-screen text (dialogs, URLs, code). Returns the recognized text.",
    schema: {
      image_path: z
        .string()
        .optional()
        .describe("Absolute path to a PNG to OCR. If omitted, captures a fresh fullscreen screenshot first."),
    },
    handler: async ({ image_path }) => {
      let path = String(image_path ?? "");
      if (!path) {
        // Capture a fresh fullscreen screenshot in agent-friendly save mode.
        path = await runR2d2Script("screenshot", ["fullscreen", "save"]);
      }
      return runR2d2Script("ocr", ["--file", path]);
    },
  },
};

export async function createR2d2Server(): Promise<McpServer> {
  const server = new McpServer({
    name: "r2d2",
    version: "0.2.0",
  });

  const enabled = await loadEnabledTools(Object.keys(TOOL_REGISTRY));

  for (const [name, tool] of Object.entries(TOOL_REGISTRY)) {
    if (!enabled.has(name)) {
      continue;
    }

    server.tool(name, tool.description, tool.schema, async (args) => textResult(await tool.handler(args)));
  }

  return server;
}
