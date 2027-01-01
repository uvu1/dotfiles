// Compare the adapter and the actual pinned built-ins, including result metadata.
import assert from 'node:assert/strict';
import { mkdirSync, symlinkSync, writeFileSync } from 'node:fs';
import { join, resolve } from 'node:path';
import { pathToFileURL } from 'node:url';

const [pi, modules] = process.argv.slice(2).map((p) => resolve(p));
const { loadExtensions } = await import(pathToFileURL(join(pi, 'dist/core/extensions/loader.js')));
const { createGrepToolDefinition, createFindToolDefinition } = await import(
  pathToFileURL(join(pi, 'dist/core/tools/index.js'))
);
const cwd = join(process.env.HOME, 'search');
mkdirSync(cwd);
writeFileSync(join(cwd, 'sample.txt'), 'a\nb\nc\nTODO first\nd\ne\nf\nTODO second\ng\nh\ni\nTODO third\n');
const { errors, extensions } = await loadExtensions(
  [join(modules, '@czottmann/pi-automode/extensions/search.ts')],
  cwd,
);
assert.deepEqual(errors, []);
const run = (tool, input) => tool.execute('test', input, undefined, undefined, { cwd });
const adapter = (name) => extensions[0].tools.get(name).definition;
for (const [name, factory, cases] of [
  [
    'grep',
    createGrepToolDefinition,
    [
      { pattern: 'TODO', context: 3, limit: 2 },
      { pattern: 'TODO', context: 1, limit: 3 },
      { pattern: 'todo', ignoreCase: true, literal: true, limit: 1 },
      { pattern: 'missing' },
    ],
  ],
  ['find', createFindToolDefinition, [{ pattern: '*.txt' }, { pattern: '*.missing' }]],
]) {
  for (const input of cases) {
    const result = await run(adapter(name), input);
    assert.deepEqual(result, await run(factory(cwd), input));
    if (input.limit === 2) {
      assert.match(result.content[0].text, /TODO first[\s\S]*TODO second/);
      assert.equal(result.details.matchLimitReached, 2);
    }
  }
}
writeFileSync(join(cwd, '.env'), 'TODO secret');
symlinkSync('.env', join(cwd, 'alias'));
for (const name of ['grep', 'find']) {
  const input = name === 'grep' ? { pattern: 'TODO', glob: '*' } : { pattern: '*' };
  const result = await run(adapter(name), input);
  assert.match(result.content[0].text, /sample.txt/);
  assert.doesNotMatch(result.content[0].text, /\.env|secret/);
  for (const path of ['.env', 'alias'])
    await assert.rejects(run(adapter(name), { ...input, path }), /Protected search root/);
}
console.log('Pi search: native compatibility and exclusion tests passed');
