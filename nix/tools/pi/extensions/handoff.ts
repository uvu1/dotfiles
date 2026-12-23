import { SessionManager, type ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { spawn } from "node:child_process";
import { readFile } from "node:fs/promises";
import { Readable } from "node:stream";
import { pipeline } from "node:stream/promises";

async function send(path: string) {
  const data = await readFile(path);
  const ssh = spawn("ssh", ["-T", "-oBatchMode=yes", "-oConnectTimeout=10", "dev",
    `pi-handoff --receive ${data.length}`], { stdio: ["pipe", "ignore", "pipe"] });
  let error = "";
  ssh.stderr.on("data", chunk => { error += chunk; });
  const exit = new Promise<void>((resolve, reject) => {
    ssh.once("error", reject);
    ssh.once("close", code => code === 0 ? resolve() : reject(new Error(error || `ssh: ${code}`)));
  });
  const [input, result] = await Promise.allSettled([pipeline(Readable.from(data), ssh.stdin), exit]);
  if (result.status === "rejected") throw result.reason;
  if (input.status === "rejected") throw input.reason;
}

export default function (pi: ExtensionAPI) {
  pi.registerCommand("handoff", {
    description: "Send a saved session to dev for pi-handoff",
    handler: async (_, ctx) => {
      if (!ctx.hasUI) return;
      const current = ctx.sessionManager.getSessionFile();
      const sessions = (await SessionManager.list(ctx.cwd, ctx.sessionManager.getSessionDir()))
        .filter(s => s.cwd === ctx.cwd)
        .sort((a, b) => Number(b.path === current) - Number(a.path === current) || +b.modified - +a.modified);
      if (!sessions.length) return ctx.ui.notify("保存済みの会話がありません", "info");
      const labels = sessions.map((s, i) => {
        const title = (s.name || s.firstMessage).replace(/[\p{C}\s]+/gu, " ").slice(0, 80);
        return `${i + 1}. ${s.path === current ? "[現在] " : ""}${s.modified.toLocaleString()} ${title}`;
      });
      const choice = await ctx.ui.select("dev に送る会話", labels);
      if (!choice || !await ctx.ui.confirm("dev に送信？", `${choice}\n全分岐・ツール出力を含む保存済みの会話をコピーします。`)) return;
      try {
        await send(sessions[labels.indexOf(choice)].path);
        ctx.ui.notify("送信完了。VM の作業ディレクトリで pi-handoff を実行してください", "info");
      } catch (error) {
        ctx.ui.notify(`送信失敗: ${error}`, "error");
      }
    },
  });
}
