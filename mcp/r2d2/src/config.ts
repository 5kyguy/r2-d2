import { access, readFile } from "node:fs/promises";
import { homedir } from "node:os";
import { join } from "node:path";
import { parse } from "smol-toml";
import { r2d2Path } from "./exec.js";

function userMcpConfigPath(): string {
  const configHome = process.env.XDG_CONFIG_HOME || join(homedir(), ".config");
  return join(configHome, "r2-d2", "mcp.toml");
}

function repoMcpConfigPath(): string {
  return join(r2d2Path(), "config", "r2-d2", "mcp.toml");
}

async function resolveMcpConfigPath(): Promise<string> {
  const userPath = userMcpConfigPath();
  try {
    await access(userPath);
    return userPath;
  } catch (err) {
    if ((err as NodeJS.ErrnoException).code === "ENOENT") {
      return repoMcpConfigPath();
    }
    throw err;
  }
}

export async function loadEnabledTools(allTools: string[]): Promise<Set<string>> {
  const configPath = await resolveMcpConfigPath();
  try {
    const text = await readFile(configPath, "utf8");
    const raw = parse(text) as { tools?: Record<string, boolean> };
    const tools = raw.tools ?? {};
    const enabled = new Set<string>();

    for (const name of allTools) {
      if (tools[name] === false) {
        continue;
      }
      if (tools[name] === true || !(name in tools)) {
        enabled.add(name);
      }
    }

    return enabled;
  } catch (err) {
    if ((err as NodeJS.ErrnoException).code === "ENOENT") {
      return new Set(allTools);
    }
    throw err;
  }
}
