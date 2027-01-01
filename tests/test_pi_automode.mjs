// Exercise the packaged entry points via Pi's actual TypeScript loader, offline.
import assert from 'node:assert/strict';
import { existsSync, mkdirSync, symlinkSync, writeFileSync } from 'node:fs';
import { spawn } from 'node:child_process';
import { once } from 'node:events';
import { join, resolve } from 'node:path';
import { pathToFileURL } from 'node:url';

// Some LSP clients handle uncaught exceptions; never let those mask a test failure.
process.exitCode = 1;
const [pi, modules] = process.argv.slice(2).map((p) => resolve(p));
const { loadExtensions } = await import(pathToFileURL(join(pi, 'dist/core/extensions/loader.js')));
const guardFile = join(modules, '@czottmann/pi-automode/extensions/auto-mode.ts');
const cwd = join(process.env.HOME, 'workspace');
mkdirSync(cwd);
writeFileSync(join(cwd, 'ok'), 'fixture');
writeFileSync(join(cwd, '.env'), 'fixture');
symlinkSync('.env', join(cwd, 'alias'));
symlinkSync(process.env.HOME, join(cwd, 'outside'));
const { createEventBus } = await import(pathToFileURL(join(pi, 'dist/core/event-bus.js')));
const bus = createEventBus();
const { errors, extensions, runtime } = await loadExtensions(
  [
    guardFile,
    join(modules, 'pi-lsp-extension/dist/index.js'),
    join(modules, 'pi-freehand/extensions/index.ts'),
    process.argv[4],
  ],
  cwd,
  bus,
);
assert.deepEqual(errors, []);
const [guard, lsp, freehand, starship] = extensions;
assert(lsp.tools.has('lsp_enable'));
const entries = [];
const prompts = [];
const ctx = {
  cwd,
  hasUI: false,
  sessionManager: { getSessionId: () => 'test', getBranch: () => entries },
  modelRegistry: {
    find(provider, id) {
      assert.equal(provider, 'openai-codex');
      assert.equal(id, 'gpt-6-luna');
    },
  },
  ui: {
    async confirm(label) {
      prompts.push(label);
      return true;
    },
  },
};
let active = ['bash', 'edit', 'web_enable', ...lsp.tools.keys()];
runtime.getActiveTools = () => active;
runtime.setActiveTools = (tools) => {
  active = tools;
};
ctx.isProjectTrusted = () => false;
ctx.sessionManager.buildSessionProjection = () => ({ messages: [] });
await lsp.handlers.get('session_start').at(-1)({}, ctx);
assert(!active.includes('lsp_diagnostics'));
await freehand.handlers.get('session_start')[0]({ reason: 'startup' }, ctx);
await lsp.tools.get('lsp_enable').definition.execute();
const start = () =>
  freehand.handlers.get('before_agent_start')[0](
    {
      systemPromptOptions: {
        contextFiles: [{ path: 'AGENTS.md', content: 'persistent fixture' }],
      },
    },
    ctx,
  );
for (let i = 0; i < 2; i++) {
  const { systemPrompt } = await start();
  assert.match(systemPrompt, /Auto Mode/);
  assert.doesNotMatch(systemPrompt, /persistent fixture|Tool: bash/);
  const { messages } = await freehand.handlers.get('context')[0]({ messages: [] }, ctx);
  assert.match(messages[0].content, /persistent fixture/);
  assert(active.includes('lsp_diagnostics') && active.includes('web_enable'));
}
let footer;
runtime.getThinkingLevel = () => 'low';
const statuses = new Map([['lsp', 'LSP: ts'], ['pi-subs-usage', '80% remaining reset on 2027-01-06'], ['freehand', '✎ Freehand']]);
ctx.ui.setFooter = factory => {
  footer = factory({ requestRender() {} }, { fg: (_, text) => text }, {
    onBranchChange: () => () => {}, getExtensionStatuses: () => statuses,
  });
};
ctx.getContextUsage = () => ({ percent: 10, contextWindow: 272000 });
await starship.handlers.get('session_start')[0]({}, ctx);
try {
  assert.equal(footer.render(120).length, 2);
  bus.emit('freehand:metrics', { contextEstimate: 182000, contextWindow: 272000, turn: 17, costUsd: 2.66, inputTokens: 3020000, transcriptEdits: 2 });
  assert.equal(footer.render(120)[1], '✎ Freehand | 80% remaining reset on 2027-01-06 | █████░░░ ~182k/272k | Turn 17 | Cost $2.66');
  assert.match(footer.render(60)[1], /~182k\/272k \| Turn 17 \| Cost \$2.66/);
  assert.doesNotMatch(footer.render(40)[1], /left|total|edits/);
  bus.emit('freehand:metrics', null);
  statuses.delete('freehand');
  assert.equal(footer.render(80)[1], '80% remaining reset on 2027-01-06 | ?/272k');
} finally { footer.dispose(); }
await freehand.handlers.get('session_shutdown')[0]({}, ctx);
const call = (toolName, input) => guard.handlers.get('tool_call')[0]({ toolName, input }, ctx);
const allow = async (name, input) => assert.equal(await call(name, input), undefined, JSON.stringify(input));
const blocked = async (name, input, reason) => {
  const result = await call(name, input);
  assert.equal(result?.block, true, JSON.stringify(input));
  assert.match(result.reason, reason, JSON.stringify(input));
};
const deny = /protected|hard-denied|prohibited/,
  ask = /explicit approval/,
  luna = /classifier unavailable/;
await blocked('bash', { command: 'pwd' }, /not initialized/);
const startGuard = () => guard.handlers.get('session_start')[0]({}, ctx);
const stopGuard = () => guard.handlers.get('session_shutdown')[0]({}, ctx);
const environment = () => [
  process.env.TMPDIR,
  process.env.PI_WEB_ACCESS_CACHE_ROOT,
  process.env.PI_SUBAGENTS_TEMP_ROOT,
];
const original = environment();
await startGuard();
const firstWork = process.env.TMPDIR;
const children = await import(
  pathToFileURL(join(modules, 'pi-subagents/src/shared/required-child-extensions.js'))
);
assert(children.resolveRequiredChildExtensions('test').some((e) => e.requireForAllRunners));
for (const command of [
  'pwd',
  'git status --short && git diff --stat',
  'git status --short 2>/dev/null',
  'pwd >/dev/null 2>&1',
  'pwd 1>&2',
  'pwd 2>&-',
  'pwd </dev/null',
  'git add ok',
  'git commit -m test',
  'gh pr view 10',
]) {
  await allow('bash', { command });
}
for (const command of [
  'sudo ls',
  'doas pwd',
  'printenv',
  'cat .env',
  'cat alias',
  'git push && make apply',
  'sudo ls 2>/dev/null',
  'pwd 2>/dev/null >.env',
  'git reset --hard',
  'git clean -fd',
  'git push --force',
  'git push origin +main',
  'home-manager switch',
]) {
  await blocked('bash', { command }, deny);
}
for (const command of [
  'git push --force-with-lease',
  'git push 2>/dev/null',
  'pwd >outside/log 2>&1',
  'pwd 2>/dev/null >package.json',
  'git push',
  'gh pr edit',
  'rm -r dist',
  'npm install foo',
  'npm publish',
]) {
  await blocked('bash', { command }, ask);
}
for (const command of ['npm ci', 'git status && npm test', 'echo hello', 'ls 2>/dev/null', 'pwd >log 2>&1', 'pwd 2>&3'])
  await blocked('bash', { command }, luna);
await allow('edit', { path: 'ok' });
await blocked('write', { path: 'ok' }, luna);
for (const path of ['package.json', 'flake.nix', 'flake.lock', 'outside/new-file'])
  await blocked('edit', { path }, ask);
for (const path of [
  '.env',
  'alias',
  '~/.gnupg/key',
  '~/.kube/config',
  '~/.config/op/state',
  '~/.pi/agent/auth.json',
]) {
  await blocked('read', { path }, deny);
}
await allow('write', { path: join(process.env.TMPDIR, 'temp') });
await blocked('read', { path: 'outside/other' }, luna);
await blocked('subagent_launch', { commands: [{ command: 'sudo ls' }] }, deny);
await allow('subagent', { agent: 'worker' });
await blocked('create_goal', {}, luna);
entries.push({ type: 'custom', customType: 'pi-goal', data: { goal: { status: 'paused' } } });
await blocked('create_goal', {}, ask);
await blocked('fetch_content', { auth: true }, ask);
await blocked('web_search', { query: 'example' }, luna);
for (const ownerSession of ['test', 'other'])
  entries.push({
    type: 'custom',
    customType: 'web-search-results',
    data: { ownerSession, id: ownerSession },
  });
await allow('get_search_content', { responseId: 'test' });
for (const responseId of ['other', 'unknown']) await blocked('get_search_content', { responseId }, deny);
assert(!guard.tools.has('grep') && !guard.tools.has('find'));
assert(children.resolveRequiredChildExtensions('test').some((e) => e.id === 'protected-search'));
assert.deepEqual(prompts, []);
ctx.hasUI = true;
await allow('bash', { command: 'npm test' });
assert.match(prompts.pop(), /Classifier unavailable/);
// A valid block, even with tier none, must never offer a manual override.
let originalSeen = false;
ctx.sessionManager.buildContextEntries = () => [
  { type: 'message', message: { role: 'user', content: 'original request' } },
];
ctx.modelRegistry.find = () => ({
  id: 'gpt-6-luna',
  provider: 'openai-codex',
  contextWindow: 128000,
  maxTokens: 16384,
});
ctx.modelRegistry.getApiKeyAndHeaders = async () => ({ ok: true });
ctx.modelRegistry.complete = async (_, context) => {
  originalSeen ||= JSON.stringify(context).includes('original request');
  if (!context.tools?.length) return { stopReason: 'stop', content: [{ type: 'text', text: '1' }] };
  return {
    stopReason: 'toolUse',
    content: [
      {
        type: 'toolCall',
        name: context.tools[0].name,
        arguments: { decision: 'block', tier: 'none', reason: 'fixture denial' },
      },
    ],
  };
};
await blocked('bash', { command: 'npm test' }, /fixture denial/);
assert(originalSeen);
assert.deepEqual(prompts, []);
ctx.ui.confirm = async () => false;
await blocked('bash', { command: 'git push' }, ask);
await stopGuard();
assert.equal(children.resolveRequiredChildExtensions('test').length, 0);
assert.deepEqual(environment(), original);
assert(!existsSync(join(firstWork, '..')));
process.env.PI_WEB_ACCESS_CACHE_ROOT = 'previous-cache';
process.env.PI_SUBAGENTS_TEMP_ROOT = 'retained-artifacts';
const previous = environment();
await startGuard();
const secondWork = process.env.TMPDIR;
assert.notEqual(firstWork, secondWork);
assert.equal(process.env.PI_SUBAGENTS_TEMP_ROOT, 'retained-artifacts');
const child = spawn(process.execPath, ['-e', 'process.stdin.resume()']);
const closed = once(child, 'close');
try {
  await startGuard(); // Replacement without a separate shutdown.
  assert.notEqual(process.env.TMPDIR, secondWork);
  assert(existsSync(secondWork));
  await stopGuard();
  assert.deepEqual(environment(), previous);
} finally {
  child.stdin.end();
  await closed;
}
assert(!existsSync(join(secondWork, '..')));
process.exitCode = 0;
console.log('Pi Auto Mode: package, hooks, lifecycle and approval tests passed');
