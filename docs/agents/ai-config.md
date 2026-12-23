# Pi / Claude Code configuration

- Home Manager links Claude Code's `settings.json` from `nix/tools/ai/claude.nix`. Keep authentication and local overrides outside the generated settings.
- Pi uses `nix/tools/pi/default.nix` and `sync-settings.py` to merge managed defaults into writable settings. Keep the `openai-codex` provider independent of any standalone CLI.
- Home Manager distributes `nix/tools/ai/skills/common/` to both `~/.agents/skills/` for Pi and `~/.claude/skills/` for Claude Code. Do not duplicate them with symlinks. Use only `name` and `description` in shared frontmatter. Put Claude-only skills directly in `skills/claude/`.
- Claude Code uses the official WakaTime plugin via `enabledPlugins` and `extraKnownMarketplaces` and finds the Nix CLI on PATH. `nix/tools/wakatime/default.nix` installs the third-party pi-wakatime extension for personal profiles. Keep its CLI downloader replaced with the Nix CLI and check heartbeat arguments before upgrading.
- `~/.wakatime.cfg` uses `api_key_vault_cmd` to read the API key from 1Password; never write `api_key` into it. wakatime-cli kills the vault command after 2 seconds and `op.exe read` takes about 3 seconds on WSL, so the command returns a copy cached at `~/.cache/wakatime/api_key` (mode 600) and fills it in a detached process on a miss; delete that file after rotating the key. The file is read-only, so vim-wakatime commands that write settings (`:WakaTimeApiKey`, `:WakaTimeDebugEnable`) fail by design.
- Do not add AI CLI configuration to the Windows profiles unless the user asks for Windows support.
