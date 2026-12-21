// Local adaptation of pi-starship 0.1.2 for Pi 1.10.
import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { truncateToWidth, visibleWidth } from "@earendil-works/pi-tui";
import { execFile } from "node:child_process";
import { promisify } from "node:util";
import { fileURLToPath } from "node:url";

const run = promisify(execFile);
const config = fileURLToPath(new URL("./starship.toml", import.meta.url));

async function prompt(cwd: string) {
  const root = await run("git", ["rev-parse", "--show-toplevel"], { cwd, timeout: 2000 })
    .then(({ stdout }) => stdout.trimEnd()).catch(() => cwd);
  const { stdout } = await run("starship", ["prompt"], {
    cwd: root, timeout: 3000,
    env: { ...process.env, PWD: root, STARSHIP_CONFIG: config, STARSHIP_SHELL: "unknown" },
  });
  return stdout.trimEnd();
}

export default function (pi: ExtensionAPI) {
  let refresh = () => {};
  let fast = false;
  pi.registerCommand("fast", {
    description: "Toggle Codex priority requests (on/off; may consume more quota)",
    async handler(args, ctx) {
      const mode = args.trim().toLowerCase();
      if (mode && mode !== "on" && mode !== "off") {
        ctx.ui.notify("Usage: /fast [on|off]", "warning");
        return;
      }
      const enable = mode ? mode === "on" : !fast;
      if (enable && ctx.model?.provider !== "openai-codex") {
        ctx.ui.notify("Fast mode requires openai-codex", "warning");
        return;
      }
      fast = enable;
      ctx.ui.notify(fast ? "⚡ Fast ON: requesting priority (may use more quota)" : "Fast OFF", "info");
    },
  });
  pi.on("before_provider_request", ({ payload }, ctx) => {
    if (!fast || ctx.model?.provider !== "openai-codex") return;
    if (!payload || typeof payload !== "object" || !("model" in payload) || payload.model !== ctx.model.id) return;
    return { ...payload, service_tier: "priority" };
  });
  pi.on("session_start", (_, ctx) => {
    fast = false;
    ctx.ui.setFooter((tui, theme, data) => {
      let left = "";
      let generation = 0;
      refresh = () => {
        const id = ++generation;
        prompt(ctx.cwd).catch(() => ctx.cwd).then(text => {
          if (id !== generation) return;
          left = text;
          tui.requestRender();
        });
      };
      refresh();
      const unsubscribe = data.onBranchChange(refresh);
      const timer = setInterval(refresh, 60000);
      return {
        dispose() { ++generation; clearInterval(timer); unsubscribe(); },
        invalidate() {},
        render(width) {
          const model = ctx.model?.name ?? "unknown";
          const badge = fast && ctx.model?.provider === "openai-codex" ? "⚡ " : "";
          const right = "with " + badge + theme.fg("accent", model) + "-" + theme.fg("success", pi.getThinkingLevel());
          const room = width - visibleWidth(right) - 1;
          const lines = [room > 0 && left ? truncateToWidth(left, room) + " " + right : truncateToWidth(right, width)];
          const statuses = new Map(data.getExtensionStatuses());
          const lsp = statuses.get("lsp") ?? "";
          const style = lsp.match(/^(?:\x1b\[[0-9;:]*m)+/)?.[0] ?? "";
          const styled = (text: string) => style && text ? style + text + "\x1b[0m" : text;
          const usage = styled(statuses.get("pi-subs-usage") ?? "");
          const used = ctx.getContextUsage()?.percent;
          const remaining = used == null ? "?" : `${Math.max(0, Math.round(100 - used))}%`;
          const context = styled(`context left ${remaining}`);
          statuses.delete("pi-subs-usage");
          statuses.delete("lsp");
          const available = Math.max(0, width - visibleWidth(context) - 3);
          const lspWidth = usage ? Math.max(0, available - visibleWidth(usage) - 3) : available;
          const summary = [truncateToWidth(lsp, lspWidth), truncateToWidth(usage, available), context].filter(Boolean).join(" | ");
          for (const text of [summary, ...statuses.values()]) {
            if (text) lines.push(truncateToWidth(text.replace(/[\r\n]+/g, " "), width));
          }
          return lines;
        },
      };
    });
  });
  pi.on("agent_end", () => refresh());
}
