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

type Metrics = {
  contextEstimate: number | null;
  lastContextTokens: number;
  contextWindow: number | null;
  turn: number;
  costUsd: number;
};

function tokens(n: number) {
  if (n >= 1_000_000) return `${+(n / 1_000_000).toFixed(2)}M`;
  return n >= 1000 ? `${Math.round(n / 1000)}k` : String(n);
}

export default function (pi: ExtensionAPI) {
  let metrics: Metrics | null = null;
  pi.events.on("freehand:metrics", value => { metrics = value as Metrics | null; });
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
          const usage = statuses.get("pi-subs-usage") ?? "";
          // Keep FreeHand's original gradient, not its duplicate metric segments.
          const freehand = statuses.get("freehand") ?? "";
          statuses.delete("pi-subs-usage");
          statuses.delete("lsp");
          statuses.delete("freehand");
          const native = ctx.getContextUsage();
          const count = metrics?.contextEstimate ?? (metrics?.lastContextTokens || native?.tokens);
          const capacity = metrics?.contextWindow ?? native?.contextWindow;
          const turn = metrics ? `Turn ${metrics.turn}` : "";
          const cost = metrics ? `Cost $${metrics.costUsd.toFixed(2)}` : "";
          const row = (value: string, quota = usage) => [freehand, quota, value, turn, cost].filter(Boolean).join(" | ");
          const candidates: string[] = [];
          const label = `${metrics?.contextEstimate != null ? "~" : ""}${count == null ? "?" : tokens(count)}/${capacity ? tokens(capacity) : "?"}`;
          if (count != null && capacity) {
            const filled = Math.max(0, Math.min(8, Math.round(count / capacity * 8)));
            const bar = theme.fg(filled >= 7 ? "warning" : "accent", "█".repeat(filled)) + theme.fg("dim", "░".repeat(8 - filled));
            candidates.push(row(`${bar} ${label}`));
          }
          candidates.push(row(label), row(label, usage.split(" reset on ")[0]));
          const summary = candidates.find(text => visibleWidth(text) <= width) ?? row(label, usage.match(/[<>]?[\d.]+%/)?.[0] ?? usage);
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
