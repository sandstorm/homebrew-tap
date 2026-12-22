# Sandstorm Homebrew Tap

## Quick start

Install formula locally without push to Github.

```bash
# add local dev folder as tap
brew tap sandstorm-dev/tap "$(pwd)"

# remove installation from regular tap
brew uninstall claude-safe

# only committed update are considered by homebrew
git commit -am "..."

# reads latest formulas (also from dev tap)
brew update

# (re)install new version from local formula
brew install sandstorm-dev/tap/claude-safe
brew install sandstorm-dev/tap/claude-metrics
```

## claude-safe

`claude-safe` is a macOS security wrapper for Claude Code (by Sandstorm) that mitigates prompt-injection risks — e.g. an agent being tricked into exfiltrating SSH keys, API keys, or cookies via hidden instructions in read content.
It builds on [Agent Safehouse](https://agent-safehouse.dev/) (using macOS's sandbox-exec), adding stricter defaults: deny-by-default access to .git, .env file and more, plus simplified team-wide usage so no one accidentally runs unsandboxed Claude.

For all details, see this German blog post: [claude-safe: Ein Security Wrapper für Claude Code](https://sandstorm.de/blog/posts/claude-safe).

```bash
# installation
brew update && brew install sandstorm/tap/claude-safe claude-code eugene1g/safehouse/agent-safehouse
echo 'source "/opt/homebrew/opt/claude-safe/share/aliases.zsh"' >> ~/.zshrc

# update
brew update && brew upgrade sandstorm/tap/claude-safe claude-code@latest eugene1g/safehouse/agent-safehouse
```

### `--enable` flags

`claude-safe` blocks several sensitive paths by default (`.env`, `.git`, `.vault`, `~/.kube`, `.ssh`, `.aws`, `secrets/`, `credentials/`, etc.). Some of these can be re-enabled per-run via `--enable=NAME` (comma-separated for multiple). Flags marked "NOT re-enableable" in `claude-safe -h` cannot be lifted this way.

Files that are blocked by name (`*.key`, `.npmrc`, `.pypirc`, `.dev.vars`, `database.yml`, `credentials.json`, and `.git` without `--enable=git`) can also not be renamed or deleted by the agent; otherwise `mv a.key b.txt` would make them readable. If a cleanup such as `rm -rf node_modules` fails on one of these files, run it outside the sandbox.

The Go module cache `~/go/pkg/mod` is always readable, because public packages such as `grpc/credentials` would otherwise trip the name rules. Writes there keep the default restrictions; `.claude-safe-deny` still applies.

Custom profiles (claude-safe specific):

| Flag | Effect |
|------|--------|
| `--enable=env` | Re-allow `.env` file access |
| `--enable=git` | Re-allow `.git` folder access |
| `--enable=flutter` | Flutter/Dart toolchain + `.git` access |
| `--enable=mistral` | Vibe config (`~/.vibe`) — auto-enabled by `vibe-safe` |
| `--enable=codex` | Codex config (`~/.codex`) — auto-enabled by `codex-safe` |
| `--enable=pi` | Pi config (`~/.pi`, read-only `~/.agents/skills`) — auto-enabled by `pi-safe` |
| `--enable=opencode` | OpenCode config (`~/.config/opencode`, `~/.local/share/opencode`, `~/.cache/opencode`) — auto-enabled by `opencode-safe` |
| `--enable=vault` | Re-allow `.vault` file access |
| `--enable=localhost` | Re-allow **all** localhost ports (synonym for bare `--allow-localhost`) |
| `--enable=sdd` | SDD decision-graph skill (required for the `/sdd` skill). Re-allows localhost binding (Claude Code's own nested sandbox proxy needs it) + `.git` access |
| `--enable=sandbox` | Claude Code's own sandbox (`/sandbox`) inside claude-safe. Re-allows **all** localhost ports (srt's proxies bind random high ports; SBPL has no port ranges) + the srt control socket in `$TMPDIR` |
| `--enable=sockets` | Unix sockets, **only** in a private temp folder — see [Sockets and test keys](#sockets-and-test-keys) |
| `--enable=tmp-keys` | `*.key` files, **only** in that same private temp folder |
| `--enable=intellij` | JetBrains IDE integration (Claude Code plugin). Whitelists **only** the IDE's WebSocket port on loopback and passes the plugin's env vars through — see [IntelliJ / JetBrains](#intellij--jetbrains) |

Safehouse built-in features (pass-through, comma-separated): `1password`, `agent-browser`, `browser-native-messaging`, `chromium-full`, `chromium-headless`, `cleanshot`, `clipboard`, `cloud-credentials`, `cloud-storage`, `docker`, `electron`, `keychain`, `kubectl`, `lldb`, `macos-gui`, `microphone`, `playwright-chrome`, `process-control`, `shell-init`, `spotlight`, `ssh`, `vscode`, `xcode`, `all-agents`, `all-apps`, `wide-read`.

```bash
claude-safe --enable=docker           # allow Docker commands
claude-safe --enable=docker,env       # Docker + .env access
```

### Localhost

Localhost/loopback traffic is blocked by default. Re-enable it per run:

```bash
claude-safe --allow-localhost=3000,5432   # only these ports
claude-safe --allow-localhost=20000-20050 # a range (max. 1000 ports in total)
claude-safe --allow-localhost             # all ports
claude-safe --allow-localhost=all         # all ports (same thing)
claude-safe --enable=localhost            # all ports (same thing)
claude-safe --enable=sandbox              # all ports + srt socket (Claude Code /sandbox)
```

Run `claude-safe -h` for the full, always-current list.

### Sockets and test keys

Integration tests often need unix sockets or throwaway TLS keys. Both are blocked by default and can be enabled separately:

```bash
claude-safe --enable=sockets                # unix sockets
claude-safe --enable=tmp-keys               # *.key files
claude-safe --enable=sockets,tmp-keys       # both
```

Either flag creates a fresh folder `/tmp/cs-<uid>/<random>` and passes it to the agent as `$TMPDIR`. Sockets and `*.key` files work **only in there**. Sockets of other programs (tmux, ssh-agent, Docker) and all other `*.key` files stay blocked. Folders older than 30 days are removed at launch.

- Go's `t.TempDir()` and Python's `tempfile` follow `$TMPDIR`. Plain `mktemp` on macOS does not: use `mktemp "$TMPDIR/x.XXXXXX"`. Hardcoded paths such as `/tmp/app.sock` stay blocked.
- So that nothing can be moved into the private folder, the agent cannot rename or delete folders that contain a key (with `tmp-keys`) or a socket (with `sockets`) at launch, nor folders directly in `/tmp`. Folders that receive a real key or a socket *after* launch are not protected.

`scripts/check-claude-safe.sh` checks these rules against the installed version. Run it in a normal terminal, not inside claude-safe.

### Deny lists (`.claude-safe-deny`)

claude-safe reads deny lists **unconditionally — no flag, no opt-in**. A deny list can only *restrict* access, never widen it, so there is no trust decision to make.

Three layers, all applied if present:

| File | Scope |
|------|-------|
| `~/.config/claude-safe/deny` | global, every project |
| `<git root>/.claude-safe-deny` | project-wide — commit it |
| `./.claude-safe-deny` | the directory claude-safe was started in |

One pattern per line; `#` and `;` start a comment:

```gitignore
# ~/.config/claude-safe/deny
*.pem               # any file ending in .pem, anywhere
bw                  # any file or dir named "bw" — blocks the binary
id_rsa

# <git root>/.claude-safe-deny
customer-data/      # any path component named "customer-data", anywhere
./fixtures/real-dump.sql
/etc/some-shared-secret
~/Documents/Taxes
```

| Pattern form | Becomes |
|---|---|
| `NAME` or `NAME/` | any path component with that name, at any depth |
| `*.EXT` (wildcard in a bare name) | `*` matches within one path segment |
| `./rel`, `/abs`, `~/under-home` (anything containing `/`) | that exact subtree |

Everything listed is denied for **read, write and exec**.

Properties worth knowing:

- The generated profile is appended **last**, after the Sandstorm guards, the `--enable=…` profiles and the localhost profile. SBPL is last-match-wins, so **nothing can re-open a denied path** — not `--enable=git`, not `--add-dirs=`, not a `.safehouse` workdir config.
- The deny files themselves get a terminal `(deny file-write* …)`, so the agent cannot edit its own leash.
- It fails closed: an unsupported pattern (`**`, `?`, `[]`, a quote or backslash, a wildcard inside a path, or anything that would match everything) aborts the run with `file:line` instead of silently applying a deny list it had to guess at.

Inspect what is active:

```bash
claude-safe --show-deny     # prints the generated profile to stderr, then runs
```

### Other agents

The same sandbox wraps other coding agents. Each has a `-safe` command, an `-unsafe` escape hatch, and the plain command prints a warning once `aliases.zsh` is sourced:

| Agent | Sandboxed | Unsandboxed | Install |
|-------|-----------|-------------|---------|
| Vibe (Mistral) | `vibe-safe` | `vibe-unsafe` | `brew install mistral-vibe` |
| Codex (OpenAI) | `codex-safe` | `codex-unsafe` | `brew install --cask codex` |
| Pi (pi-coding-agent) | `pi-safe` | `pi-unsafe` | `brew install pi-coding-agent` |
| OpenCode | `opencode-safe` | `opencode-unsafe` | `brew install opencode` |

All `claude-safe` options work the same, e.g. `pi-safe --enable=git -- --continue`. Pi packages/extensions (`pi install npm:…`) write to the global npm prefix, which the sandbox blocks — install them with `pi-unsafe`.

OpenCode specifics:

- **`--standalone`** is added (unless you pass `--standalone` or `--server`): a private server inside the sandbox instead of OpenCode's shared background service, which every client — sandboxed or not — would otherwise attach to.
- **All localhost ports are open**: TUI and server talk over a random loopback port, and SBPL has no port ranges (same tradeoff as `--enable=sandbox`).
- **Private state per project + sandbox policy**: `~/.local/state/opencode-safe/<key>` and pty sockets in `/tmp/ocsafe-<uid>/<key>`; the host's `~/.local/state/opencode`, other keys and `/tmp/opencode-pty-<uid>` are denied. Recent model and prompt history are therefore per project; config, auth and sessions stay shared. Keys unused for 30 days are pruned automatically.
- Don't set a fixed password for OpenCode's background service: the config is readable inside the sandbox, and with localhost open the agent could use it to drive the unsandboxed service.

### DS4 (dwarfstar.sh)

[DS4](https://dwarfstar.sh) is a local inference engine that is run from its checkout (`./ds4`, `./ds4-agent`, helper scripts, model weights) rather than from `PATH`. Two sandboxed commands are provided:

| Command | Effect |
|---------|--------|
| `ds4-safe` | Interactive DS4 chat inside the sandbox |
| `ds4-agent-safe` | DS4 coding agent inside the sandbox (in-process, no server needed) |
| `ds4-unsafe` / `ds4-agent-unsafe` | Same, without sandboxing |

Because the checkout location differs per machine, configure it in `~/.zshrc` **before** the `source .../aliases.zsh` line:

```bash
export DS4_HOME=~/src/ds4                  # checkout (default: ~/src/ds4)
export DS4_MODELS=/Volumes/ssd/ds4-models  # weights  (default: $DS4_HOME/models)
export DS4_CACHE=~/.ds4                    # config + KV cache (default: ~/.ds4)
```

Inside the sandbox DS4 gets `$DS4_HOME` and `$DS4_MODELS` read+execute, and `$DS4_CACHE` plus `~/.ds4_history` / `~/.ds4_agent_history` read+write. All other claude-safe restrictions (including localhost blocking) stay in place.

### IntelliJ / JetBrains

The Claude Code JetBrains plugin talks to the CLI over a WebSocket on a random loopback port
(advertised via `~/.claude/ide/<port>.lock` and `CLAUDE_CODE_SSE_PORT`). `claude-safe` denies all
loopback traffic by default, so that connection fails with `EPERM`. Claude still works in the IDE
terminal, but the plugin reports **"Claude failed to start"** and every IDE-side feature stays
dead — native diff viewer, selection sharing, `/ide`.

Fix: launch Claude with `--enable=intellij`, which whitelists only the port the IDE is listening
on and forwards the plugin's env vars into the sandbox.

Point the plugin at a wrapper instead of the bare CLI (Settings → Tools → Claude Code → CLI path,
or the plugin's "Claude command"):

```bash
# ~/.local/bin/claude-safe-intellij
#!/bin/bash
exec claude-safe --enable=intellij "$@"
```

```bash
chmod +x ~/.local/bin/claude-safe-intellij
```

Port discovery needs the IDE to be up first: open the project in IntelliJ with the plugin active,
then start Claude. If the plugin's port cannot be found, `claude-safe` prints a warning and leaves
loopback closed instead of silently widening the sandbox.
