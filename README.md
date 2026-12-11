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
| `--enable=opencode` | OpenCode config (`~/.config/opencode`, `~/.local/share/opencode`, `~/.cache/opencode`) — auto-enabled by `opencode-safe`. File access only; the localhost and private-server setup comes from `opencode-safe` itself, see [Other agents](#other-agents) |
| `--enable=vault` | Re-allow `.vault` file access |
| `--enable=localhost` | Re-allow **all** localhost ports (synonym for bare `--allow-localhost`) |
| `--enable=sdd` | SDD decision-graph skill (required for the `/sdd` skill). Re-allows localhost binding (Claude Code's own nested sandbox proxy needs it) + `.git` access |
| `--enable=sandbox` | Claude Code's own sandbox (`/sandbox`) inside claude-safe. Re-allows **all** localhost ports (srt's proxies bind random high ports; SBPL has no port ranges) + the srt control socket in `$TMPDIR` |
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
claude-safe --allow-localhost             # all ports
claude-safe --allow-localhost=all         # all ports (same thing)
claude-safe --enable=localhost            # all ports (same thing)
claude-safe --enable=sandbox              # all ports + srt socket (Claude Code /sandbox)
```

Run `claude-safe -h` for the full, always-current list.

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

OpenCode's TUI and its server communicate over a random loopback port, which SBPL cannot whitelist selectively — so `opencode-safe` always opens **all** localhost ports (the same tradeoff `--enable=sandbox` makes for Claude Code's own sandbox) and prints the matching warning on every run.

OpenCode v2 runs a detached background server and reuses any running one it finds in `$XDG_STATE_HOME/opencode/service.json`. Shared, that would let `opencode-safe` silently attach to an unsandboxed server started by `opencode-unsafe`, or to one sandboxed for another project. `opencode-safe` therefore gives every sandbox its own server:

- state in `~/.local/state/opencode-safe/<key>` (via `XDG_STATE_HOME`), pty sockets in `/tmp/ocsafe-<uid>/<key>` (via `OPENCODE_PTY_SOCKET_DIR`);
- `<key>` hashes the workdir and the effective sandbox policy (flags, profiles, deny lists): same project + same flags reuses its server, anything else starts a new one;
- the host's `~/.local/state/opencode` (other servers' URL + password), other `opencode-safe` state dirs and `/tmp/opencode-pty-<uid>` are denied inside the sandbox.

Side effect: recently used model and prompt history are per project/policy instead of global. Config, auth and sessions (`~/.config/opencode`, `~/.local/share/opencode`) stay shared. Stale state dirs under `~/.local/state/opencode-safe/` can be deleted.

Don't configure a fixed server password in the OpenCode config: every server, sandboxed or not, would then accept the same credential, and with localhost open any sandboxed agent could drive any of them. The default random per-server password is what keeps them apart.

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
