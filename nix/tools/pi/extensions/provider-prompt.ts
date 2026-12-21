import { getAgentDir, type ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { readFile } from "node:fs/promises";
import { join } from "node:path";

export default function (pi: ExtensionAPI) {
  pi.on("before_agent_start", async (event, ctx) => {
    if (ctx.model?.provider !== "opencode-go") return;

    const path = join(getAgentDir(), "provider-prompts", "opencode-go.md");
    try {
      const text = (await readFile(path, "utf8")).trim();
      if (text) return { systemPrompt: event.systemPrompt + "\n\n" + text };
    } catch (error) {
      if ((error as NodeJS.ErrnoException).code !== "ENOENT") throw error;
    }
  });
}
