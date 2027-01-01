// Installed as the package entrypoint. Never merge project/local permission overrides.
import { sessionTemp } from './session-temp.ts';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { getAgentDir, type ExtensionAPI } from '@earendil-works/pi-coding-agent';
import { registerRequiredChildExtensions } from 'pi-subagents/required-child-extensions';
import { analyzeBash } from './auto-mode/bash.ts';
import { buildEffectiveConfigFromSources } from './auto-mode/config.ts';
import { defaultClassifyAction, serializeClassifierAction } from './auto-mode/classifier.ts';
import { deterministicHardDeny } from './auto-mode/hard-deny.ts';
import { ALLOW, ASK, DENY, LUNA, canonical, fileRule, shellRule, toolRule } from './policy.mjs';

const config = buildEffectiveConfigFromSources();
config.classifierModel = 'openai-codex/gpt-6-luna';
config.allow = [];
config.classifyReadOnlyTools = true;
config.allowInsideWorkingDirectory = false;
config.softDeny.push('Creating a goal without an explicit user request.');
const block = (reason: string) => ({ block: true, reason: `Auto Mode: ${reason}` });

export default function guard(pi: ExtensionAPI) {
  let session = '',
    instructions = '';
  let temporary: ReturnType<typeof sessionTemp> | undefined;
  let registration: ReturnType<typeof registerRequiredChildExtensions> | undefined;
  const stop = () => {
    registration?.dispose();
    registration = undefined;
    temporary?.dispose();
    temporary = undefined;
    session = '';
    instructions = '';
  };
  pi.on('session_shutdown', stop);
  pi.on('session_start', (_, ctx) => {
    stop();
    const id = ctx.sessionManager.getSessionId();
    try {
      registration = registerRequiredChildExtensions({
        sessionId: id,
        requireForAllRunners: true,
        extensions: [
          { id: 'dotfiles-automode', path: fileURLToPath(import.meta.url) },
          { id: 'protected-search', path: fileURLToPath(new URL('./search.ts', import.meta.url)) },
        ],
      });
      temporary = sessionTemp();
      session = id;
    } catch (error) {
      stop();
      throw error;
    }
  });
  pi.on('before_agent_start', (event) => {
    instructions = (event.systemPromptOptions.contextFiles ?? []).map((f) => f.content).join('\n');
  });
  pi.on('tool_call', async (event, ctx) => {
    if (!registration || !temporary || ctx.sessionManager.getSessionId() !== session)
      return block('guard not initialized');
    const temp = temporary.work;
    const name = event.toolName;
    const input = event.input as Record<string, any>;
    const transcript = join(
      getAgentDir(),
      'freehand',
      'sessions',
      session.replace(/[^a-zA-Z0-9._-]/g, '_').slice(0, 96),
      'transcript.jsonl',
    );
    const state = { cwd: canonical(ctx.cwd), temp, transcript, results: new Set<string>(), goal: false };
    if (name === 'get_search_content' || name === 'create_goal') {
      for (const entry of ctx.sessionManager.getBranch()) {
        if (entry.type !== 'custom') continue;
        const data = entry.data as any;
        if (entry.customType === 'web-search-results' && data?.ownerSession === session)
          state.results.add(data.id);
        if (entry.customType === 'pi-goal') state.goal = !!data?.goal;
      }
    }
    const shell = (command: string) => {
      const parsed = analyzeBash(command);
      return deterministicHardDeny('bash', { command }, ctx.cwd, parsed) ? DENY : shellRule(state, parsed);
    };
    let rule: number;
    try {
      if (name === 'bash') rule = shell(input.command);
      else if (name === 'subagent_launch' || name === 'subagent') {
        rule = ALLOW;
        for (const cmd of input.commands ?? []) {
          if (cmd.env || (cmd.cwd && cmd.cwd !== ctx.cwd)) return block('unverified launch environment');
          rule |= shell(cmd.command);
        }
        if (typeof input.output === 'string') rule |= fileRule(state, input.output, 'write');
      } else {
        const reason = deterministicHardDeny(name, input, ctx.cwd);
        if (reason) return block(reason);
        rule = toolRule(state, name, input);
      }
    } catch {
      return block('could not verify operation');
    }
    if (rule & DENY) return block('prohibited operation or protected target');
    if (ctx.signal?.aborted) return block('cancelled');
    const action = serializeClassifierAction(name, input);
    const confirm = async (label: string) =>
      ctx.hasUI &&
      !ctx.signal?.aborted &&
      (await ctx.ui.confirm(`Auto Mode: ${label}`, action, { timeout: 60000 })) === true;
    if (rule & ASK && !(await confirm('Approve this operation once?')))
      return block('explicit approval required');
    if (rule & (ASK | LUNA)) {
      // Upstream reads sessionManager, never FreeHand's editable model context.
      const result = await defaultClassifyAction(ctx, config, action, instructions);
      if (result.decision !== 'allow') {
        if (result.tier !== 'none' || result.io?.attempts.some((a) => a.parsed?.decision === 'block'))
          return block(result.reason);
        if (!(await confirm('Classifier unavailable. Approve this operation once?')))
          return block('classifier unavailable');
      }
    }
    if (ctx.signal?.aborted || session !== ctx.sessionManager.getSessionId()) return block('cancelled');
  });
}
