import type { ChildProcess } from 'node:child_process';
import { channel } from 'node:diagnostics_channel';
import { mkdirSync, mkdtempSync, realpathSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

// Never delete a caller-supplied directory. pi-subagents owns its retained artifacts.
export function sessionTemp() {
  const root = realpathSync(mkdtempSync(join(tmpdir(), 'pi-private-')));
  const work = join(root, 'work');
  const values = { TMPDIR: work, PI_WEB_ACCESS_CACHE_ROOT: join(root, 'web') };
  const previous = new Map(Object.keys(values).map((key) => [key, process.env[key]]));
  const channelChildren = channel('child_process');
  let children = 0;
  let closed = false;
  function cleanup() {
    if (!closed || children) return;
    try {
      rmSync(root, { recursive: true, force: true });
    } catch (error) {
      console.warn('Could not remove Pi session temporary files:', error);
    }
  }
  function track(message: unknown) {
    // Node publishes the ChildProcess at construction. Wait for stdio closure too.
    const child = (message as { process: ChildProcess }).process;
    children++;
    child.once('close', () => {
      children--;
      cleanup();
    });
  }
  function dispose() {
    if (closed) return;
    closed = true;
    channelChildren.unsubscribe(track);
    for (const [key, value] of previous) {
      if (value === undefined) delete process.env[key];
      else process.env[key] = value;
    }
    cleanup();
  }
  try {
    for (const dir of Object.values(values)) mkdirSync(dir, { mode: 0o700 });
    Object.assign(process.env, values);
    channelChildren.subscribe(track);
    return { work, dispose };
  } catch (error) {
    dispose();
    throw error;
  }
}
