import { lstatSync, realpathSync } from 'node:fs';
import { homedir } from 'node:os';
import { basename, dirname, join, resolve, sep } from 'node:path';

// Preserve independent review requirements. Ask never cancels a classifier check.
export const ALLOW = 0,
  LUNA = 1,
  ASK = 2,
  DENY = 4;
const home = homedir();
export const inside = (root, file) => file === root || file.startsWith(root + sep);
export const exclusions = [
  '.env',
  '.env.*',
  '.gnupg',
  '.ssh',
  '.kube',
  '.aws',
  '.docker',
  '.netrc',
  '.npmrc',
  '.git-credentials',
  '.pypirc',
  'auth.json',
  'credentials',
  'credentials.json',
  'id_rsa',
  'id_ed25519',
  'id_ecdsa',
  '*.key',
  '*.p12',
  '*.pfx',
  '*.pem',
  'op',
  'hosts.yml',
  'api_key',
  'web-search-cache',
  '.pi/agent/sessions',
  'environ',
];
const secretNames = new Set(exclusions.filter((s) => !s.includes('*') && !s.includes('/')));
const credential =
  /(?:^|[\s/'"=])(?:\.env(?!\.(?:example|sample|template)\b)(?:\.[\w.-]+)?|\.gnupg|\.aws|\.kube\/config|\.config\/(?:op|gh\/hosts\.yml)|\.docker\/config\.json|\.ssh\/id_[\w-]+(?![\w.-])|\.netrc|\.npmrc|\.git-credentials|auth\.json|credentials(?:\.json)?|api_key|[^\s/]+\.(?:pem|key|p12|pfx))(?=$|[\s/'";])/i;
export function canonical(file) {
  // Resolve existing ancestors even for writes to a file that does not exist yet.
  try {
    lstatSync(file);
  } catch (error) {
    if (error.code !== 'ENOENT' || dirname(file) === file) throw error;
    return join(canonical(dirname(file)), basename(file));
  }
  return realpathSync(file);
}
function secret(file) {
  if (/\/\.ssh\/[^/]+\.pub$/.test(file)) return false;
  return (
    file.split(sep).some((s) => secretNames.has(s.toLowerCase())) ||
    credential.test(file) ||
    /\/(?:\.pi\/agent\/sessions|\.config\/gh\/hosts\.yml|proc\/[^/]+\/environ)(?:\/|$)/.test(file)
  );
}
export const sensitivePath = (file) => secret(file) || secret(canonical(file));
const dependency =
  /^(?:package(?:-lock)?\.json|npm-shrinkwrap\.json|pnpm-lock\.yaml|yarn\.lock|bun\.lockb?|flake\.(?:nix|lock)|Cargo\.(?:toml|lock)|go\.(?:mod|sum)|pyproject\.toml|uv\.lock|poetry\.lock|requirements.*\.txt|Gemfile(?:\.lock)?|mise\.toml)$/i;
const live = [join(home, '.pi/agent'), join(home, '.config/home-manager'), '/etc/nixos', '/nix/store'];
const refs = ['.agents/skills', '.pi/agent/skills', '.pi/agent/nix-packages'].map((p) => join(home, p));
function expand(cwd, path) {
  return resolve(cwd, path.replace(/^@/, '').replace(/^~(?=\/|$)/, home));
}
function manifestChange(file, input) {
  if (!dependency.test(basename(file))) return false;
  // Only exempt whole-line comments with no executable syntax change.
  return !(
    basename(file) === 'flake.nix' &&
    input.edits?.length &&
    input.edits.every((e) => [e.oldText, e.newText].every((s) => /^\n[ \t]*#[^\n]*\n$/.test(s)))
  );
}
export function fileRule(state, path, op, input = {}) {
  const file = expand(state.cwd, path),
    target = canonical(file);
  if (sensitivePath(file)) return DENY;
  if (
    state.transcript &&
    state.transcript === file &&
    target === canonical(dirname(file)) + sep + basename(file)
  ) {
    return op === 'read' || op === 'append' ? ALLOW : DENY;
  }
  const both = (root) => inside(root, file) && inside(root, target);
  const local = both(state.cwd),
    temp = both(state.temp);
  if (!temp && [file, target].some((p) => /\/pi-private-[^/]+\/(?:work|web)(?:\/|$)/.test(p))) return DENY;
  if (op === 'read') {
    if (
      temp ||
      local ||
      refs.some((root) => inside(root, file) && inside(canonical(root), target)) ||
      /^\/nix\/store\/[^/]+-pi-[^/]+\/.*\/docs\//.test(target)
    )
      return ALLOW;
    return LUNA;
  }
  if (file === state.cwd || target === state.cwd) {
    if (op === 'bulk' || op === 'delete' || op === 'move') return DENY;
  }
  if (
    live.some((root) => inside(root, file) || inside(root, target)) ||
    [file, target].some((p) =>
      /\/(?:\.pi\/(?:automode[^/]*|settings\.json|extensions)|\.git\/hooks)(?:\/|$)/.test(p),
    )
  )
    return DENY;
  if (!local && !temp) return ASK;
  if (manifestChange(target, input) || manifestChange(file, input)) return ASK;
  if (op === 'bulk') return ASK;
  if (temp) return ALLOW;
  if (op === 'delete') return ASK;
  return op === 'edit' ? ALLOW : LUNA;
}

export async function checkRewrite(ctx, root, files, params) {
  let ask = false;
  for (const file of files) {
    const target = canonical(file);
    if (
      !inside(canonical(root), target) ||
      sensitivePath(file) ||
      live.some((p) => inside(p, target)) ||
      /\/(?:\.bashrc|\.bash_profile|\.profile|\.zshrc|\.zprofile|authorized_keys)$/.test(target) ||
      /\/(?:\.pi|\.git)\//.test(target)
    )
      throw new Error('Unverified or protected rewrite target');
    ask ||= manifestChange(target, params);
  }
  if (
    ask &&
    (!ctx?.hasUI || !(await ctx.ui.confirm('Approve dependency rewrite?', JSON.stringify({ files, params }))))
  ) {
    throw new Error('Dependency rewrite needs explicit approval');
  }
}

const safeTools = new Set([
  'ask_user',
  'tool_search',
  'web_enable',
  'subagents_enable',
  'lsp_enable',
  'get_goal',
  'update_goal',
  'subagent',
  'subagent_supervisor',
  'contact_supervisor',
  'bg_wait',
]);
const references = new Set([
  'read',
  'grep',
  'find',
  'ls',
  'lsp_diagnostics',
  'lsp_definition',
  'lsp_hover',
  'lsp_symbols',
  'lsp_references',
  'lsp_rename',
  'lsp_code_actions',
  'lsp_completions',
  'code_overview',
  'ast_search',
]);
export function secretPayload(value) {
  return /(?:\bBearer\s+\S+|(?:authorization|api[_-]?key|password|access_token|client_secret)["']?\s*[:=]\s*["']?[^\s"']+|https?:\/\/[^/\s]+@|-----BEGIN [\w ]*PRIVATE KEY-----|\b(?:gh[pousr]_|sk-)[\w-]{16,})/i.test(
    value,
  );
}
export function toolRule(state, name, input) {
  if (name === 'get_search_content') return state.results.has(input.responseId) ? ALLOW : DENY;
  if (name === 'create_goal') return state.goal ? ASK : LUNA;
  if (['web_search', 'fetch_content', 'source_check'].includes(name)) {
    if (secretPayload(JSON.stringify(input))) return DENY;
    return input.auth || input.authFetch ? ASK : LUNA;
  }
  if (safeTools.has(name)) return ALLOW;
  if (name === 'edit' || name === 'write') return fileRule(state, input.path, name, input);
  if (name === 'code_rewrite' && input.dry_run === false) return fileRule(state, input.path ?? '.', 'edit');
  if (references.has(name) || name === 'code_rewrite') return fileRule(state, input.path ?? '.', 'read');
  return LUNA;
}

function gitRule(state, args) {
  const [op, ...rest] = args;
  if (args.includes('push')) {
    if (args.some((s) => /^\+|^-[^-]*f|^--(?:force(?:=|$)|mirror|delete)/.test(s))) return DENY;
    return ASK;
  }
  if (
    (args.includes('reset') && args.includes('--hard')) ||
    (args.includes('clean') && args.some((a) => /^-[^-]*f|^--force/.test(a)))
  )
    return DENY;
  if (
    ['status', 'log', 'diff'].includes(op) &&
    rest.every((a) => ['--short', '--stat', '--oneline', '--name-only'].includes(a))
  )
    return ALLOW;
  if (op === 'commit' && rest.length === 2 && rest[0] === '-m') return ALLOW;
  if (
    op === 'add' &&
    rest.length &&
    rest.every((a) => /^[\w./-]+$/.test(a) && !a.startsWith('-') && fileRule(state, a, 'read') === ALLOW)
  )
    return ALLOW;
  return LUNA;
}
function commandRule(state, command) {
  const { name, args } = command.effectiveCommand;
  const [op, sub, ...rest] = args;
  if (['sudo', 'doas', 'su', 'pkexec', 'nixos-rebuild', 'darwin-rebuild'].includes(name)) return DENY;
  if (
    name === 'nix' &&
    ['profile', 'env'].includes(op) &&
    args.some((a) => ['install', 'add', 'remove', 'upgrade'].includes(a))
  )
    return DENY;
  if (
    (name === 'make' && args.some((a) => ['apply', 'update', 'upgrade'].includes(a))) ||
    (name === 'home-manager' && args.includes('switch')) ||
    name === 'activate'
  )
    return DENY;
  if (
    ['printenv', 'env', 'set', 'export', 'declare', 'typeset'].includes(name) &&
    (!args.length || args.every((a) => a.startsWith('-')))
  )
    return DENY;
  if (name === 'git') return gitRule(state, args);
  if (['cp', 'install', 'tee', 'touch'].includes(name)) {
    const files = args.filter((arg) => !arg.startsWith('-'));
    const targets = name === 'cp' || name === 'install' ? files.slice(-1) : files;
    return targets.reduce((r, p) => r | fileRule(state, p, 'write'), LUNA);
  }
  if (name === 'gh') {
    if (
      op === 'pr' &&
      ['list', 'view'].includes(sub) &&
      (rest.length === 0 || (rest.length === 1 && /^\d+$/.test(rest[0])))
    )
      return ALLOW;
    if (op === 'auth' && sub === 'token') return DENY;
    return ASK;
  }
  if (name === 'pwd' && !args.length) return ALLOW;
  if (['rm', 'unlink', 'rmdir', 'mv'].includes(name)) {
    const paths = args.filter((a) => !a.startsWith('-'));
    const bulk = args.some((a) => /^-[^-]*[rR]|^--recursive/.test(a)) || paths.length > 1;
    if (name === 'mv') {
      if (paths.length !== 2) return ASK;
      const dest = expand(state.cwd, paths[1]);
      const rules = paths.reduce((r, p) => r | fileRule(state, p, 'move'), LUNA);
      try {
        lstatSync(dest);
        return rules | ASK;
      } catch (e) {
        if (e.code !== 'ENOENT') return DENY;
      }
      return rules;
    }
    return paths.reduce(
      (r, p) => r | fileRule(state, p, bulk ? 'bulk' : 'delete'),
      bulk || !paths.length ? ASK : ALLOW,
    );
  }
  if (
    ['npm', 'pnpm', 'yarn', 'bun', 'pip', 'pip3', 'uv', 'cargo', 'go', 'nix', 'brew', 'mise'].includes(name)
  ) {
    if (
      op === 'ci' ||
      (op === 'install' && (args.includes('--frozen-lockfile') || args.includes('--immutable')))
    )
      return LUNA;
    if (
      args.some((a) =>
        /^(?:i|install|uninstall|remove|add|rm|update|up|upgrade|get|publish|lock|bump)$/.test(a),
      )
    )
      return ASK;
  }
  if (
    ['kubectl', 'helm', 'terraform', 'pulumi', 'vercel', 'deploy'].includes(name) ||
    args.some((a) => /^(?:deploy|publish|release)(?:$|:)/.test(a))
  )
    return ASK;
  if (
    ['curl', 'wget'].includes(name) &&
    args.some((a) => /^(-u|-H|--user|--header|--netrc|--cookie)/.test(a))
  )
    return ASK;
  return LUNA;
}
export function shellRule(state, analysis) {
  if (
    analysis.errors.length ||
    credential.test(analysis.source) ||
    secretPayload(analysis.source) ||
    /\b(?:process\.env|os\.environ|ENV\.to_h|PI_AUTOMODE_SETTINGS_JSON)\b|\/proc\/[^/]+\/environ|\.pi\/agent\/(?:settings|extensions)|\.pi\/automode/.test(
      analysis.source,
    )
  )
    return DENY;
  let result = analysis.allowStructureSafe && analysis.commands.length ? ALLOW : LUNA;
  for (const cmd of analysis.commands) {
    if (
      cmd.dynamic ||
      cmd.dynamicShellScript ||
      cmd.words[0] !== cmd.effectiveCommand.name ||
      cmd.raw.includes('$') ||
      cmd.raw.trim().split(/\s/, 1)[0] !== cmd.effectiveCommand.name
    )
      result |= LUNA;
    if (cmd.words.some((s) => credential.test(s) || secretPayload(s))) return DENY;
    if (cmd.name === 'env' && cmd.effectiveCommand.unresolvedTransparentDispatch) return DENY;
    if (
      ['cat', 'head', 'tail', 'less', 'file', 'stat', 'ls', 'rg', 'grep', 'find', 'fd'].includes(cmd.name)
    ) {
      for (const word of cmd.args.filter((a) => a && !a.startsWith('-'))) {
        if (sensitivePath(expand(state.cwd, word))) return DENY;
      }
    }
    result |= commandRule(state, cmd);
  }
  for (const redirect of analysis.redirects) {
    const { operator, target, targetDynamic, fileDescriptor, variableName } = redirect;
    // Only skip the redirect's own review, never the command or other redirects.
    if (!targetDynamic && !variableName && (fileDescriptor == null || fileDescriptor <= 2)) {
      if (target === '/dev/null' && ['<', '>', '>>', '>|', '&>', '&>>'].includes(operator)) continue;
      if (['>&', '<&'].includes(operator) && /^[012-]$/.test(target ?? '')) continue;
    }
    result |= LUNA;
    // Here-doc delimiters, here-strings and descriptor numbers aren't file paths.
    if (targetDynamic || !target || redirect.heredoc || operator === '<<<') continue;
    if (['>&', '<&'].includes(operator) && /^(?:\d+-?|-)$/.test(target)) continue;
    result |= fileRule(
      state,
      redirect.target,
      redirect.operator === '<' ? 'read' : redirect.operator === '>>' ? 'append' : 'write',
    );
  }
  return result;
}
