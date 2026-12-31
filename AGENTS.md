# Repository guidance

## Architecture

- Treat this repository's `master` branch as the source of truth. `chezmoi-master` is migration history only.
- Keep every globally available tool in Nix and Home Manager: the base environment, language servers, linters, formatters, everyday CLIs, and the fallback language runtimes. `flake.lock` is what pins them.
- Use mise only for per-project tools and runtimes. Declare them in the project's own `mise.toml` or idiomatic version file. Personal profiles get Pi from its official stable Flake, Claude Code from nixpkgs-unstable and agent-browser from the hash-pinned official binaries in `nix/tools/ai/agent-browser.nix`.
- Declare user configuration and delivery in `nix/tools/`. Lua callbacks, shell scripts, skills and assets can stay in their native files beside their tool module.
- `home-dev` uses `nixosConfigurations.home-dev` with embedded Home Manager. Preserve the VM-local SSH public key at `/etc/nixos/key.pub` and the existing disk layout. Never format disks during updates.
- Keep entry points in `Makefile` and the profile, Git update and pin update logic in `scripts/`. Select personal services in the corresponding environment profile. WSL activation installs generated WezTerm files into Windows.

## Design rules for changes

- Start with the change a reader would look for. `flake.nix` wires inputs, hosts, profiles and outputs. Put OS policy, compatibility overlays and hardware facts in `nix/hosts/<host>/`. Pass facts to consumers (e.g. `displays.nix` via Home Manager arguments); tools must not import a host or profile.
- Profiles say **what** is enabled, tools say **how**. Keep imports, environment choices and simple package lists visible in the profile. Move a wrapper, service, package recipe or integration into `nix/tools/<feature>/` even for a single host. Keep its files together, not grouped by programming language.
- Split by reason to change, not line count. Keep short glue inline; put nontrivial JS, Lua, shell and Python in native files beside the Nix module. Inject paths and settings at the Nix boundary. Prefer structured data for machine-updated pins over matching Nix whitespace.
- Use `common/` for shared policy and `lib/` for reusable mechanisms. Prefer explicit imports over automatic discovery or an enable flag per module. Keep personal/work policy separate from OS and hardware checks. A few repeated imports are fine.
- New environment: update flake outputs/checks, `scripts/profile`, `tests/test_make.py`, `tests/check-profiles.nix`, README and setup/architecture docs together. Keep expected feature sets independent of implementation; verify work profiles exclude personal features.
- New direct flake input: assign an update group in `scripts/upgrade` or document an intentional hold, and cover it in `tests/test_upgrade.py` and `docs/upgrades.md`. Never run a real upgrade to test this.

## Changes

- Read the relevant profile and its source dotfile before editing.
- Declare global CLIs in `nix/common/home.nix`, editor and language tools in `nix/common/development.nix`, and feature-specific tools in the corresponding module. Keep one entry per environment in `nix/profiles/`.
- A tool must never be declared in both a Nix module and the global mise toolset. mise prepends its install directories ahead of the Nix profile, so mise silently wins and the Nix entry becomes dead weight.
- Sheldon activates mise with `mise activate zsh` (PATH activation), not `--shims`. Shims abort with `No version is set for shim: <tool>` instead of falling through to the Nix profile, which would break every fallback runtime. Keep `wsl-local-bin` ordered before the mise plugin so `~/.local/bin` survives in `__MISE_ORIG_PATH`.
- On WSL, `wsl-local-bin` drops the Windows PATH (`/mnt/<drive>/...`) inside zsh, because scanning it over 9P cost about 80 ms before the first prompt and 40 ms after it. Expose a Windows command that must be callable by name through the `wslCommands` map in `nix/profiles/wsl.nix`, which writes a `~/.local/bin` wrapper; never re-add `/mnt/c` directories to PATH.
- Keep `nix/tools/mise/default.nix` free of tool declarations. Do not add a global task runner: run GNU Make in the repository root.
- Do not add project-only tools such as `bun`, `uv`, PostgreSQL, or libpq to the global toolsets.
- Keep project-specific shell UI and editor shortcuts in the project that uses them.
- Do not track credentials, OAuth state, histories, sessions, caches, generated memories, installation IDs, or machine-local trust decisions.
- Preserve unrelated worktree changes and avoid destructive Git operations.

## Component notes

Before editing a path below, read its note in `docs/agents/`; it holds that component's constraints and validation steps.

- `nix/tools/neovim/runtime/`, `tests/test_nvim_config.py`, `tests/nvim/`: `docs/agents/nvim.md`
- `nix/tools/ai/`, `nix/tools/pi/`, `nix/tools/wakatime/`: `docs/agents/ai-config.md`
- `nix/tools/wezterm/`: `docs/agents/wezterm.md`
- `nix/tools/herdr/`, `nix/tools/starship/default.nix`, the herdr hook scripts: `docs/agents/herdr.md`
- `nix/tools/takumi-guard/sync-takumi-guard.sh`: `docs/agents/takumi-guard.md`

## Validation

- Run `nix flake check --no-build` after Nix or Home Manager changes. It only evaluates, so it cannot catch `buildEnv` filename collisions between two packages; build the profile as a dry run to catch those: `nix build --no-link '.#darwinConfigurations."uvu1-mac".config.home-manager.users.uvu1.home.path'`.
- During actual deployment, regenerate the shim directory after removing anything from the global mise toolset (`rm -rf ~/.local/share/mise/shims && mise reshim`). `mise reshim` alone keeps orphans and `mise prune` only removes installed versions, so a stale shim would shadow the Nix profile. Do not modify live shims during a repository-only change.
- Build the affected Home Manager generation and check the generated files in an isolated HOME.
- Run `tests/check-ai-config.sh` after AI configuration changes.
- `make check` evaluates all profiles. `make test` builds the current user generation and tests it without applying. `make apply` and `make update` deploy; `make upgrade all` changes pins and upgrades Homebrew on macOS. Never run those as validation.
