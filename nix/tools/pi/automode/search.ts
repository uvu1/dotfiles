import type { ExtensionAPI } from '@earendil-works/pi-coding-agent';
import { createGrepToolDefinition } from './protected-grep.js';
import { createFindToolDefinition } from './protected-find.js';

// These are private copies of the pinned Pi tools with pre-scan exclusions only.
export default function protectedSearch(pi: ExtensionAPI) {
  pi.registerTool(createGrepToolDefinition(process.cwd()));
  pi.registerTool(createFindToolDefinition(process.cwd()));
}
