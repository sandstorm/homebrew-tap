# typed: false
# frozen_string_literal: true

class ClaudeSafe < Formula
  desc "Claude Code wrapped with agent-safehouse sandboxing"
  homepage "https://github.com/sandstorm/homebrew-tap"
  url "https://github.com/sandstorm/homebrew-tap-placeholder/archive/refs/tags/1.0.0.tar.gz"
  sha256 "bedbe2717586bed363eef050a021b6c5de168ce9228a5ec3529274996d882a95"
  version "2.20.0"

  depends_on :macos
  depends_on "eugene1g/safehouse/agent-safehouse"

  def install
    (buildpath/"claude-safe").write <<~EOS
      #!/bin/bash

      # Custom profiles installed alongside this script.
      # Names listed here are mapped to --append-profile=PROFILES_DIR/NAME.sb
      # Everything else is passed through to safehouse as --enable=NAME.
      CUSTOM_PROFILES=(env git flutter mistral codex pi opencode vault)
      PROFILES_DIR="#{share}/profiles"

      # DS4 (https://dwarfstar.sh) is a local inference engine that is used from
      # its checkout directory (./ds4, ./ds4-agent, helper scripts, model weights)
      # — it is not installed on PATH. The checkout is not always in the same
      # place, so these are overridable from ~/.zshrc.
      DS4_HOME="${DS4_HOME:-$HOME/src/ds4}"
      DS4_MODELS="${DS4_MODELS:-$DS4_HOME/models}"
      DS4_CACHE="${DS4_CACHE:-$HOME/.ds4}"

      usage() {
        cat <<EOF
      Usage: $(basename "$0")  [options] [-- claude-args...]
             vibe-safe        [options] [-- vibe-args...]
             codex-safe       [options] [-- codex-args...]
             pi-safe          [options] [-- pi-args...]
             opencode-safe    [options] [-- opencode-args...]
             ds4-safe        [options] [-- ds4-args...]
             ds4-agent-safe   [options] [-- ds4-agent-args...]

      WHAT CLAUDE-SAFE DOES
        Runs Claude Code (or Vibe for Mistral Code, Codex for OpenAI, Pi
        (pi-coding-agent), OpenCode, or DS4 / DS4-agent for local inference)
        inside an agent-safehouse sandbox.
        By default, the agent can ONLY read/write the current directory.

      DEFAULT RESTRICTIONS (Sandstorm policy)
        .env files        blocked (read+write)   re-enable: --enable=env
        .git folder       blocked (read+write)   re-enable: --enable=git
        .vault files      blocked (read+write)   re-enable: --enable=vault
        ~/.kube           blocked (read+write)   NOT re-enableable (too dangerous)
        .dev.vars files   blocked (read+rename)  NOT re-enableable
        *.key             blocked (read+rename)  NOT re-enableable
        secrets/          blocked (read+write)   NOT re-enableable
        credentials/      blocked (read+write)   NOT re-enableable
        .aws/             blocked (read+write)   NOT re-enableable
        .ssh/             blocked (read+write)   NOT re-enableable
        .npmrc / .pypirc  blocked (read+rename)  NOT re-enableable
        database.yml, credentials.json
                          blocked (read+rename)  NOT re-enableable
                          "rename" includes deleting: macOS cannot tell them apart
        bw / rbw          blocked (exec+read)    Bitwarden CLIs
        .claude-safe-deny blocked (read+write+exec) your own deny list, see below
        localhost         blocked (network)       re-enable: --allow-localhost[=PORTS]
        ~/go/pkg/mod      readable (read)        Go module cache, name rules above do not apply

      CUSTOM PROFILES (claude-safe specific)
        --enable=env        Re-allow .env file access
        --enable=git        Re-allow .git folder access
        --enable=flutter    Flutter/Dart toolchain + .git access
        --enable=mistral    Vibe config (~/.vibe) — auto-enabled by vibe-safe
        --enable=codex      Codex config (~/.codex) — auto-enabled by codex-safe
        --enable=pi         Pi config (~/.pi) — auto-enabled by pi-safe
        --enable=opencode   OpenCode config (~/.config/opencode,
                            ~/.local/share/opencode, ~/.cache/opencode)
                            — auto-enabled by opencode-safe
        --enable=vault     Re-allow .vault file access
        --enable=localhost  Re-allow ALL localhost ports (= --allow-localhost)
        --enable=sdd        SDD decision-graph skill — required for the /sdd skill.
                            Re-allows localhost binding (Claude Code's own nested
                            sandbox proxy needs it) + .git access.
        --enable=sandbox    Claude Code's own sandbox (/sandbox) inside claude-safe.
                            Re-allows ALL localhost ports (srt proxies bind random
                            high ports) + the srt control socket in \\$TMPDIR.
        --enable=sockets    Unix sockets, ONLY in a private temp folder that is
                            created per launch and set as \\$TMPDIR. Sockets of
                            other programs (tmux, ssh-agent, Docker) stay blocked.
        --enable=tmp-keys   *.key files, ONLY in that same private temp folder
                            (throwaway TLS keys in tests). All others stay blocked.
        --enable=intellij   JetBrains IDE integration — classic Claude Code plugin
                            AND the IntelliJ 2026.3+ agent panel ("Air").
                            Re-allows loopback to the discovered IDE ports ONLY,
                            read access to Air's hook settings / open-in-IDE script,
                            signals to host processes (IDE liveness check — note:
                            this also lets the agent kill your other processes)
                            and passes the IDE's env vars through. Required for the
                            native diff viewer, selection sharing, /ide and Air's
                            in-IDE diffs. Use the claude-safe-intellij wrapper as the
                            IDE's Claude command (it adds --enable=intellij -- ).

      SAFEHOUSE FEATURES (pass-through, comma-separated)
        --enable=FEATURES   1password, agent-browser, browser-native-messaging,
                            chromium-full, chromium-headless, cleanshot, clipboard,
                            cloud-credentials, cloud-storage, docker, electron,
                            keychain, kubectl, lldb, macos-gui, microphone,
                            playwright-chrome, process-control, shell-init,
                            spotlight, ssh, vscode, xcode,
                            all-agents, all-apps, wide-read

      DIRECTORY ACCESS
        --add-dirs-ro=PATHS   Colon-separated read-only paths
        --add-dirs=PATHS      Colon-separated read/write paths
        --workdir=DIR         Override working directory (default: .)
        ~/.sandstorm-agent-kit is always readable (read-only).

      ENVIRONMENT
        --env                 Pass full host environment to agent
        --env=FILE            Source FILE for env vars (bash syntax)
        --env-pass=NAMES      Comma-separated env var names to pass through

      OTHER SAFEHOUSE OPTIONS
        --append-profile=PATH Additional sandbox profile file
        --trust-workdir-config Load .safehouse from workdir
        --explain             Print effective grants summary to stderr
        --stdout              Print policy text (don't execute)

      DENY LISTS (claude-safe specific, always on — no flag needed)
        Patterns in these files are denied read+write+exec, and CANNOT be
        re-opened by --enable=..., --add-dirs=... or a .safehouse config:
          ~/.config/claude-safe/deny     global, all projects
          <git root>/.claude-safe-deny   project-wide
          ./.claude-safe-deny            current directory
        One pattern per line, # or ; for comments:
          secrets/        any path component named "secrets", anywhere
          bw              any file/dir named "bw", anywhere (blocks the binary)
          *.pem           any file ending in .pem, anywhere
          ./customer-data path, relative to the deny file
          /etc/foo        absolute path
          ~/Documents     path under \\$HOME
        Bad patterns (**, ?, [], quotes, backslashes, wildcards in paths,
        patterns matching everything) are a hard error naming file:line.
        --show-deny       Print the generated deny profile to stderr

      NETWORK ISOLATION
        --allow-localhost=PORTS     Comma-separated localhost ports to whitelist
                                    Example: --allow-localhost=3000,5432
                                    Ranges:  --allow-localhost=20000-20050
                                    (max. 1000 ports in total)
        --allow-localhost           ALL localhost ports (no port list)
        --allow-localhost=all       Same as the bare flag
        --enable=localhost          Same as the bare flag

      DS4 (https://dwarfstar.sh) — local inference engine
        ds4-safe             Interactive DS4 chat, sandboxed
        ds4-agent-safe       DS4 coding agent, sandboxed (in-process, no server)

        DS4 lives in a checkout, not on PATH. Configure it in ~/.zshrc:
          export DS4_HOME=~/src/ds4      # checkout  (default: ~/src/ds4)
          export DS4_MODELS=/Volumes/ssd/ds4-models
                                        # weights    (default: \\$DS4_HOME/models)
          export DS4_CACHE=~/.ds4        # config + KV cache (default: ~/.ds4)

        Inside the sandbox DS4 gets: \\$DS4_HOME and \\$DS4_MODELS read+execute,
        \\$DS4_CACHE and ~/.ds4_history / ~/.ds4_agent_history read+write.
        Everything else stays under the normal claude-safe restrictions.

      OPENCODE
        opencode-safe runs OpenCode with --standalone (private server inside
        the sandbox instead of the shared background service; skipped if you
        pass --standalone or --server) and opens ALL localhost ports (TUI and
        server talk over a random loopback port).
        State + pty sockets are private per project and sandbox policy
        (~/.local/state/opencode-safe/<key>, /tmp/ocsafe-<uid>/<key>), so
        recent model / prompt history are per project, not global.

      EXAMPLES
        claude-safe                           Basic sandboxed Claude
        claude-safe --enable=docker           Allow Docker commands
        claude-safe --enable=docker,env       Docker + .env access
        claude-safe --add-dirs-ro=../shared   Read access to sibling dir
        claude-safe -- --resume               Pass --resume to Claude

        claude-safe --allow-localhost=3000    Allow only localhost:3000
        claude-safe --allow-localhost         Allow all localhost ports
        claude-safe --enable=sockets,tmp-keys --allow-localhost=20000-20050
                                              Integration tests (sockets, TLS)

        claude-safe --show-deny               Show active deny rules

        ds4-safe                              Sandboxed DS4 chat
        ds4-agent-safe --enable=git           DS4 agent with .git access

      MORE INFO
        safehouse -h          Full safehouse documentation
        claude-unsafe -h      Claude without sandbox
        pi-unsafe -h          Pi without sandbox
        opencode-unsafe -h    OpenCode without sandbox
        ds4-unsafe -h         DS4 without sandbox

      EOF
      }

      for arg in "$@"; do
        case "$arg" in
          -h|--help) usage; exit 0 ;;
        esac
      done

      # Detect --mistral, --codex, --pi, --opencode, --ds4, --ds4-agent and
      # --allow-localhost flags,
      # strip them from the arg list
      cmd="claude"
      allow_localhost_ports=""
      allow_localhost_all=false
      show_deny=false
      # --env means "pass the whole host env"; safehouse rejects combining it with
      # --env-pass, so --enable=intellij must not add one in that case.
      pass_full_env=false
      _filtered=()
      for arg in "$@"; do
        if [[ "$arg" == "--mistral" ]]; then
          cmd="vibe"
        elif [[ "$arg" == "--codex" ]]; then
          cmd="codex"
        elif [[ "$arg" == "--pi" ]]; then
          cmd="pi"
        elif [[ "$arg" == "--opencode" ]]; then
          cmd="opencode"
        elif [[ "$arg" == "--ds4" ]]; then
          cmd="ds4"
        elif [[ "$arg" == "--ds4-agent" ]]; then
          cmd="ds4-agent"
        elif [[ "$arg" == "--show-deny" ]]; then
          show_deny=true
        elif [[ "$arg" == "--allow-localhost" ]]; then
          # Bare flag (no =PORTS) → all localhost ports
          allow_localhost_all=true
        elif [[ "$arg" == --allow-localhost=* ]]; then
          _value="${arg#--allow-localhost=}"
          if [[ "$_value" == "all" || "$_value" == "*" || -z "$_value" ]]; then
            allow_localhost_all=true
          else
            allow_localhost_ports="$_value"
          fi
        else
          [[ "$arg" == "--env" ]] && pass_full_env=true
          _filtered+=("$arg")
        fi
      done
      set -- "${_filtered[@]}"

      if [[ "$cmd" == "vibe" ]] && ! command -v vibe &>/dev/null; then
        echo "Error: vibe (Mistral CLI) is not installed. Run: brew install mistral-vibe" >&2
        exit 1
      fi

      if [[ "$cmd" == "codex" ]] && ! command -v codex &>/dev/null; then
        echo "Error: codex (OpenAI CLI) is not installed. Run: brew install --cask codex" >&2
        exit 1
      fi

      if [[ "$cmd" == "pi" ]] && ! command -v pi &>/dev/null; then
        echo "Error: pi (pi-coding-agent) is not installed. Run: brew install pi-coding-agent" >&2
        exit 1
      fi

      if [[ "$cmd" == "opencode" ]] && ! command -v opencode &>/dev/null; then
        echo "Error: opencode (OpenCode) is not installed. Run: brew install opencode" >&2
        exit 1
      fi

      # DS4 is run from its checkout by absolute path — it is not on PATH.
      ds4_mode=false
      if [[ "$cmd" == "ds4" || "$cmd" == "ds4-agent" ]]; then
        ds4_mode=true
        _ds4_bin="${DS4_HOME}/${cmd}"
        if [[ ! -x "$_ds4_bin" ]]; then
          echo "Error: DS4 executable not found at $_ds4_bin" >&2
          echo "       Install DS4 from https://dwarfstar.sh, then point DS4_HOME at" >&2
          echo "       the checkout in your ~/.zshrc, e.g.:" >&2
          echo "         export DS4_HOME=~/src/ds4" >&2
          exit 1
        fi
        cmd="$_ds4_bin"
      fi

      if [[ "$cmd" == "vibe" ]]; then
        set -- "--enable=mistral" "$@"
      elif [[ "$cmd" == "codex" ]]; then
        set -- "--enable=codex" "$@"
      elif [[ "$cmd" == "pi" ]]; then
        set -- "--enable=pi" "$@"
      elif [[ "$cmd" == "opencode" ]]; then
        set -- "--enable=opencode" "$@"
        # TUI <-> server over a random loopback port; SBPL has no port ranges.
        allow_localhost_all=true
      fi

      # Expand a comma-separated enable value.
      # Custom names  → --append-profile=PROFILES_DIR/NAME.sb (null-delimited output)
      # Other names   → --enable=NAME
      _expand_enable() {
        local value="$1"
        local name
        local IFS=','
        for name in $value; do
          local p is_custom=false
          for p in "${CUSTOM_PROFILES[@]}"; do
            [[ "$p" == "$name" ]] && is_custom=true && break
          done
          if $is_custom; then
            printf '%s\\0' "--append-profile=${PROFILES_DIR}/${name}.sb"
          else
            printf '%s\\0' "--enable=${name}"
          fi
        done
      }

      # --enable=sdd and --enable=localhost and --enable=intellij are handled specially: they re-allow
      # localhost, which must be appended AFTER network-isolation.sb to win (SBPL
      # is last-match-wins). So we pull those names out of the --enable value
      # here, set a flag, and append the grants later (see below). Runs in the
      # parent shell (not a subshell) so it can set the flags.
      enable_sdd=false
      enable_sandbox=false
      enable_intellij=false
      enable_sockets=false
      enable_tmp_keys=false
      _enable_filtered=""
      _filter_special() {
        local value="$1" name
        local out=()
        local IFS=','
        for name in $value; do
          if [[ "$name" == "sdd" ]]; then
            enable_sdd=true
          elif [[ "$name" == "sandbox" ]]; then
            # Claude Code's own sandbox (/sandbox): srt control socket in
            # $TMPDIR + proxies on random localhost ports → all localhost.
            enable_sandbox=true
            allow_localhost_all=true
          elif [[ "$name" == "sockets" ]]; then
            enable_sockets=true
          elif [[ "$name" == "tmp-keys" ]]; then
            enable_tmp_keys=true
          elif [[ "$name" == "localhost" ]]; then
            # --enable=localhost is a synonym for --allow-localhost (all ports)
            allow_localhost_all=true
          elif [[ "$name" == "intellij" || "$name" == "jetbrains" || "$name" == "idea" ]]; then
            # JetBrains IDE integration: only the discovered IDE ports are
            # opened (see below), never all of localhost.
            enable_intellij=true
          else
            out+=("$name")
          fi
        done
        _enable_filtered="${out[*]}"
      }

      # Pre-process args: expand --enable=a,b and --enable a,b forms.
      expanded=()
      args=("$@")
      i=0
      while [[ $i -lt ${#args[@]} ]]; do
        arg="${args[$i]}"
        if [[ "$arg" == --enable=* ]]; then
          _filter_special "${arg#--enable=}"
          if [[ -n "$_enable_filtered" ]]; then
            while IFS= read -r -d '' token; do
              expanded+=("$token")
            done < <(_expand_enable "$_enable_filtered")
          fi
        elif [[ "$arg" == "--enable" && $((i+1)) -lt ${#args[@]} ]]; then
          ((i++))
          _filter_special "${args[$i]}"
          if [[ -n "$_enable_filtered" ]]; then
            while IFS= read -r -d '' token; do
              expanded+=("$token")
            done < <(_expand_enable "$_enable_filtered")
          fi
        else
          expanded+=("$arg")
        fi
        ((i++))
      done

      safehouse_args=()
      claude_args=()
      found_sep=false
      for arg in "${expanded[@]}"; do
        if ! $found_sep && [[ "$arg" == "--" ]]; then
          found_sep=true
        elif $found_sep; then
          claude_args+=("$arg")
        else
          safehouse_args+=("$arg")
        fi
      done
      # ---------------------------------------------------------------------------
      # Install Claude Code skills (idempotent — skips if symlink already exists)
      # ---------------------------------------------------------------------------
      _claude_install_skill() {
        local repo="$1" ref="$2" subdir="$3"
        local owner="${repo%%/*}" reponame="${repo##*/}"
        local skill_name
        skill_name="$(basename "$subdir")"
        local clone_dir="${HOME}/.claude/.skills/${owner}-${reponame}"
        local link="${HOME}/.claude/skills/${skill_name}"

        [ -L "$link" ] && return 0  # already installed

        if [ ! -d "$clone_dir/.git" ]; then
          echo "📦 Installing skill: $skill_name ..." >&2
          git clone "https://github.com/${repo}" "$clone_dir" --quiet
        else
          git -C "$clone_dir" fetch --all --tags --quiet
        fi

        git -C "$clone_dir" checkout "$ref" --quiet

        local target="$clone_dir/$subdir"
        if [ ! -d "$target" ]; then
          echo "⚠️  Skill subdir '$subdir' not found in $clone_dir, skipping." >&2
          return 1
        fi

        mkdir -p "${HOME}/.claude/skills"
        ln -s "$target" "$link"

        local sha
        sha=$(git -C "$clone_dir" rev-parse --short HEAD)
        echo "✅ Skill $skill_name installed: $link -> $target @ $sha" >&2
      }

      if [[ "$cmd" == "claude" ]]; then
        _claude_install_skill "mattpocock/skills" "b2039ab896a01ebcc539704f69974f7bcdfb1226" "tdd"
      fi

      # ---------------------------------------------------------------------------
      # Network isolation — blocks localhost by default
      # ---------------------------------------------------------------------------
      safehouse_args+=("--append-profile=${PROFILES_DIR}/network-isolation.sb")

      # --enable=sdd: re-allow localhost binding (+ .git). MUST come after
      # network-isolation.sb so its localhost allows override the localhost denies.
      if [[ "$enable_sdd" == true ]]; then
        safehouse_args+=("--append-profile=${PROFILES_DIR}/sdd.sb")
      fi

      # --enable=sandbox: unix-socket grants for Claude Code's sandbox runtime.
      # The localhost part is covered by allow_localhost_all (set above).
      if [[ "$enable_sandbox" == true ]]; then
        safehouse_args+=("--append-profile=${PROFILES_DIR}/sandbox.sb")
      fi

      if [[ "$allow_localhost_all" == true || "$enable_sdd" == true || "$enable_sandbox" == true ]]; then
        echo "⚠️  claude-safe: ALL localhost ports are open — any local service (databases, dev servers, admin UIs) is reachable from the agent." >&2
      fi

      # Temp profiles generated below are cleaned up on exit.
      _tmpprofiles=()
      trap 'rm -f "${_tmpprofiles[@]}"' EXIT

      _mktemp_profile() {
        local f
        f=$(mktemp "${TMPDIR:-/tmp}/claude-safe-$1-XXXXXX")
        mv "$f" "${f}.sb"
        _tmpprofiles+=("${f}.sb")
        printf '%s' "${f}.sb"
      }

      # ---------------------------------------------------------------------------
      # DS4 (https://dwarfstar.sh)
      #
      # DS4 is run from a checkout whose location differs per machine, so the
      # grants cannot live in a static .sb file — they are generated here from
      # DS4_HOME / DS4_MODELS / DS4_CACHE.
      #
      #   $DS4_HOME    read + execute  (ds4, ds4-agent, helper scripts)
      #   $DS4_MODELS  read            (model weights; may live outside DS4_HOME)
      #   $DS4_CACHE   read + write    (config + KV cache, default ~/.ds4)
      #   ~/.ds4_history, ~/.ds4_agent_history   read + write
      #
      # Appended AFTER the guards profile so these allows win (SBPL is
      # last-match-wins) — e.g. model files under a path the guards would
      # otherwise deny.
      # ---------------------------------------------------------------------------
      if [[ "$ds4_mode" == true ]]; then
        mkdir -p "$DS4_CACHE"

        _ds4profile=$(_mktemp_profile ds4)
        cat > "$_ds4profile" <<EOSB
      (version 1)
      (allow process-exec* file-read* (subpath "$DS4_HOME"))
      (allow file-read* (subpath "$DS4_MODELS"))
      (allow file-read* file-write* (subpath "$DS4_CACHE"))
      (allow file-read* file-write*
        (literal "$HOME/.ds4_history")
        (literal "$HOME/.ds4_agent_history"))
      EOSB
        safehouse_args+=("--append-profile=$_ds4profile")

        # Also tell safehouse about the directories, so its own bookkeeping
        # (and --explain output) matches the profile above.
        safehouse_args+=("--add-dirs-ro=${DS4_HOME}:${DS4_MODELS}")
        safehouse_args+=("--add-dirs=${DS4_CACHE}")
      fi

      # ---------------------------------------------------------------------------
      # --enable=intellij: JetBrains IDE integration
      #
      # Two independent channels, both over loopback (which network-isolation.sb
      # denies):
      #
      # 1. Classic "Claude Code" plugin: runs a WebSocket server on a random
      #    loopback port and writes ~/.claude/ide/<port>.lock (+ exports
      #    CLAUDE_CODE_SSE_PORT). Claude Code connects OUT to it; native diff
      #    viewer, selection sharing and /ide ride on that connection. Blocked, the
      #    plugin reports "Claude failed to start".
      #
      # 2. IntelliJ 2026.3+ agent panel ("Air"): launches
      #    `claude --session-id … --settings ~/Library/Caches/JetBrains/<IDE>/claude-hooks/settings-*.json`
      #    whose HTTP hooks (PostToolUse Write|Edit → IDE diff, Stop, …) POST to
      #    localhost:<port>/air/claude/hook, and sets VISUAL to a script under
      #    …/air/editor/ that curls the same port. The port is in
      #    ~/Library/Caches/JetBrains/<IDE>/air/agent-callback-port.
      #
      # Rather than re-opening localhost wholesale (what --enable=sdd does), we
      # discover the ports the IDE is actually listening on and whitelist only
      # those. No other local service (DB, dev server, other MCP server) becomes
      # reachable. File grants for the Air paths live in profiles/intellij.sb.
      #
      # Runs BEFORE the localhost temp-profile block below, which turns
      # allow_localhost_ports into the actual SBPL allows.
      # ---------------------------------------------------------------------------
      if [[ "$enable_intellij" == true ]]; then
        _ide_ports=()

        # Classic plugin: exported into the terminal it launches Claude from.
        if [[ -n "${CLAUDE_CODE_SSE_PORT:-}" ]]; then
          _ide_ports+=("$CLAUDE_CODE_SSE_PORT")
        fi

        # Classic plugin fallback: the lockfile basename IS the port.
        for _lock in "$HOME"/.claude/ide/*.lock; do
          [[ -e "$_lock" ]] || continue
          _lock_port="$(basename "$_lock" .lock)"
          case "$_lock_port" in
            ""|*[!0-9]*) ;;
            *) _ide_ports+=("$_lock_port") ;;
          esac
        done

        # Air: one callback-port file per installed IDE version.
        for _pf in "$HOME"/Library/Caches/JetBrains/*/air/agent-callback-port; do
          [[ -r "$_pf" ]] || continue
          _air_port="$(tr -dc '0-9' < "$_pf")"
          [[ -n "$_air_port" ]] && _ide_ports+=("$_air_port")
        done

        safehouse_args+=("--append-profile=${PROFILES_DIR}/intellij.sb")

        if [[ ${#_ide_ports[@]} -eq 0 ]]; then
          echo "⚠️  --enable=intellij: no JetBrains IDE port found — IDE features will stay off." >&2
          echo "    CLAUDE_CODE_SSE_PORT is unset, ~/.claude/ide/ holds no *.lock file and no" >&2
          echo "    ~/Library/Caches/JetBrains/*/air/agent-callback-port exists." >&2
          echo "    Open the project in IntelliJ (Claude Code plugin or agent panel) and start" >&2
          echo "    claude-safe-intellij from there, or pass --allow-localhost=PORT." >&2
        else
          # Feed the discovered ports into the existing --allow-localhost machinery.
          for _ide_port in "${_ide_ports[@]}"; do
            if [[ -z "$allow_localhost_ports" ]]; then
              allow_localhost_ports="$_ide_port"
            else
              allow_localhost_ports="${allow_localhost_ports},${_ide_port}"
            fi
          done
        fi

        # Hide the "running in a JetBrains terminal" signal from Claude.
        # When Claude sees TERMINAL_EMULATOR=JetBrains-JediTerm (or
        # FORCE_CODE_TERMINAL), /ide only lists an IDE whose lock-file port equals
        # CLAUDE_CODE_SSE_PORT or whose pid is one of Claude's ancestors — found
        # by running `ps -o ppid=` in a loop. /bin/ps is setuid and cannot be
        # executed inside the sandbox at all, so the ancestor walk always fails
        # and /ide shows "No available IDEs detected". Without these vars Claude
        # matches the IDE by workspace folder (lock file vs. cwd) instead.
        # unset (not just "don't pass") so this also holds with --env.
        unset TERMINAL_EMULATOR FORCE_CODE_TERMINAL

        # The IDE identifies itself to Claude through env vars that safehouse's
        # sanitized allowlist drops. --env-pass silently skips names that are unset.
        #   classic plugin: CLAUDE_CODE_SSE_PORT, CLAUDE_CODE_IDE_HOST_OVERRIDE
        #   Air:            VISUAL/EDITOR (open-in-IDE script), CLAUDE_CODE_AUTO_CONNECT_IDE,
        #                   CLAUDE_CODE_IDE_SKIP_AUTO_INSTALL
        if [[ "$pass_full_env" != true ]]; then
          safehouse_args+=("--env-pass=CLAUDE_CODE_SSE_PORT,CLAUDE_CODE_IDE_HOST_OVERRIDE,VISUAL,EDITOR,CLAUDE_CODE_AUTO_CONNECT_IDE,CLAUDE_CODE_IDE_SKIP_AUTO_INSTALL")
        fi
      fi

      # Generate temp profile for --allow-localhost / --allow-localhost=PORTS.
      # Appended after network-isolation.sb, so these allows override its denies.
      if [[ "$allow_localhost_all" == true || -n "$allow_localhost_ports" ]]; then
        _tmpprofile=$(_mktemp_profile localhost)
        echo '(version 1)' > "$_tmpprofile"
        if [[ "$allow_localhost_all" == true ]]; then
          # All ports — "*" as the port in an (ip) filter matches any port.
          cat >> "$_tmpprofile" <<EOSB
      (allow network-outbound (remote ip "localhost:*"))
      (allow network-bind (local ip "localhost:*"))
      (allow network-inbound (local ip "localhost:*"))
      EOSB
        else
          # PORT or FROM-TO. SBPL has no port ranges → one rule set per port.
          # Limited to 1000 ports in total: large profiles start slowly (10000
          # ports: 4 s) and from about 20000 ports sandbox-exec fails.
          _port_count=0
          IFS=',' read -ra _ports <<< "$allow_localhost_ports"
          for _port in "${_ports[@]}"; do
            _port="${_port//[[:space:]]/}"
            if [[ ! "$_port" =~ ^[0-9]{1,5}(-[0-9]{1,5})?$ ]]; then
              echo "claude-safe: --allow-localhost: '$_port' is not a port or range (e.g. 3000 or 20000-20050)" >&2
              exit 1
            fi
            _port_from=$((10#${_port%-*}))
            _port_to=$((10#${_port#*-}))
            if (( _port_from < 1 || _port_to > 65535 || _port_from > _port_to )); then
              echo "claude-safe: --allow-localhost: invalid port range '$_port'" >&2
              exit 1
            fi
            _port_count=$((_port_count + _port_to - _port_from + 1))
            if (( _port_count > 1000 )); then
              echo "claude-safe: --allow-localhost: more than 1000 ports — use --allow-localhost without a list to open all ports" >&2
              exit 1
            fi
            for (( _p = _port_from; _p <= _port_to; _p++ )); do
              echo "(allow network-outbound (remote ip \\"localhost:$_p\\"))"
              echo "(allow network-bind network-inbound (local ip \\"localhost:$_p\\"))"
            done >> "$_tmpprofile"
          done
        fi
        safehouse_args+=("--append-profile=$_tmpprofile")
      fi

      # ---------------------------------------------------------------------------
      # Persistent deny lists — .claude-safe-deny
      #
      # Read unconditionally (no trust flag): a deny file can only RESTRICT access,
      # never widen it, so loading it needs no trust decision — unlike safehouse's
      # .safehouse config, which grants and is therefore opt-in.
      #
      # Loaded in this order (all of them, if present):
      #   ~/.config/claude-safe/deny      global, all projects
      #   <git root>/.claude-safe-deny    project-wide
      #   ./.claude-safe-deny             current directory
      #
      # Line format (one pattern per line, # or ; comments, blank lines ignored):
      #   secrets/        any path component named "secrets", anywhere
      #   bw              any file or dir named "bw", anywhere (blocks the binary)
      #   *.pem           any file whose name ends in .pem, anywhere
      #   ./customer-data a path — resolved relative to the deny file
      #   /etc/foo        an absolute path
      #   ~/Documents     a path under $HOME
      #
      # Anything else (**, ?, [] and wildcards inside path patterns) is rejected
      # with file:line — the script fails closed rather than applying a deny list
      # it had to guess at.
      #
      # The generated profile is appended LAST, after every other profile, so these
      # denies cannot be re-opened by --enable=..., --add-dirs=... or a .safehouse
      # config. The deny files themselves are made read-only to the agent.
      # ---------------------------------------------------------------------------
      DENY_FILENAME=".claude-safe-deny"
      GLOBAL_DENY_FILE="$HOME/.config/claude-safe/deny"

      _deny_files=()
      _deny_rules=()
      # Filled below; appended at the very end (after the OpenCode profile).
      _deny_profile_args=()

      _deny_fail() {
        echo "claude-safe: $1" >&2
        exit 1
      }

      # Escape a literal string for use inside an SBPL (regex #"…") pattern.
      _deny_escape_regex() {
        printf '%s' "$1" | sed -e 's/[][\\\\^$.|?+(){}]/\\\\&/g'
      }

      # Escape a literal string for use inside an SBPL "…" string.
      _deny_escape_sb() {
        printf '%s' "$1" | sed -e 's/[\\\\"]/\\\\&/g'
      }

      _deny_parse_file() {
        local file="$1"
        local dir line trimmed core name escaped rx path seen
        local lineno=0
        local any='[^/]*'

        dir="$(cd "$(dirname "$file")" && pwd)" || _deny_fail "cannot resolve directory of $file"
        # Canonicalize, so the same file reached via two candidate paths
        # (e.g. git root == cwd) is only applied once.
        file="${dir%/}/$(basename "$file")"
        for seen in "${_deny_files[@]}"; do
          [[ "$seen" == "$file" ]] && return 0
        done

        while IFS= read -r line || [[ -n "$line" ]]; do
          lineno=$((lineno + 1))
          trimmed="${line#"${line%%[![:space:]]*}"}"
          trimmed="${trimmed%"${trimmed##*[![:space:]]}"}"
          [[ -z "$trimmed" ]] && continue
          [[ "${trimmed:0:1}" == "#" || "${trimmed:0:1}" == ";" ]] && continue

          case "$trimmed" in
            *'"'*|*'\\'*)
              _deny_fail "$file:$lineno: pattern contains a quote or backslash — refusing, because it cannot be embedded in a sandbox profile safely" ;;
            *'**'*|*'?'*|*'['*|*']'*)
              _deny_fail "$file:$lineno: unsupported pattern '$trimmed' (no **, ?, [ or ]) — use NAME, NAME/, *.EXT or a path" ;;
            '/'|'/*'|'*'|'.'|'./'|'~'|'~/'|'$HOME')
              _deny_fail "$file:$lineno: pattern '$trimmed' would deny everything" ;;
          esac

          core="${trimmed%/}"
          if [[ "$core" == */* ]]; then
            # Path pattern → (subpath "…")
            case "$core" in
              '~/'*) path="$HOME/${core#\\~/}" ;;
              /*)    path="$core" ;;
              *)     path="${dir%/}/${core#./}" ;;
            esac
            if [[ "$path" == *'*'* ]]; then
              _deny_fail "$file:$lineno: wildcards are not supported in path patterns ('$trimmed')"
            fi
            path="${path%/}"
            if [[ -z "$path" || "$path" == "/" || "$path" == "$HOME" ]]; then
              _deny_fail "$file:$lineno: pattern '$trimmed' would deny everything"
            fi
            _deny_rules+=("(subpath \\"$(_deny_escape_sb "$path")\\")")
          else
            # Name pattern → any path component with that name, anywhere
            name="$core"
            escaped="$(_deny_escape_regex "$name")"
            rx="${escaped//\\*/$any}"
            _deny_rules+=("(regex #\\"/${rx}(/|\\$)\\")")
          fi
        done < "$file"

        _deny_files+=("$file")
      }

      _deny_candidates=("$GLOBAL_DENY_FILE")
      _deny_git_root="$(git rev-parse --show-toplevel 2>/dev/null)"
      if [[ -n "$_deny_git_root" && "$_deny_git_root" != "$PWD" ]]; then
        _deny_candidates+=("${_deny_git_root}/${DENY_FILENAME}")
      fi
      _deny_candidates+=("${PWD}/${DENY_FILENAME}")

      for _deny_candidate in "${_deny_candidates[@]}"; do
        [[ -f "$_deny_candidate" ]] && _deny_parse_file "$_deny_candidate"
      done

      if [[ ${#_deny_rules[@]} -gt 0 ]]; then
        _denyprofile=$(_mktemp_profile deny)
        {
          echo '(version 1)'
          echo ";; Generated by claude-safe from: ${_deny_files[*]}"
          echo ''
          echo '(deny file-read* file-write* process-exec*'
          for _deny_rule in "${_deny_rules[@]}"; do
            echo "  $_deny_rule"
          done
          echo ')'
          echo ''
          echo ';; The agent must not be able to edit its own deny list.'
          for _deny_file in "${_deny_files[@]}"; do
            echo "(deny file-write* (literal \\"$(_deny_escape_sb "$_deny_file")\\"))"
          done
        } > "$_denyprofile"

        # Appended last (see end of script) → nothing can re-allow these paths.
        _deny_profile_args=("--append-profile=$_denyprofile")

        echo "🚫 claude-safe: ${#_deny_rules[@]} deny rule(s) from ${_deny_files[*]}" >&2
        if [[ "$show_deny" == true ]]; then
          echo "--- generated deny profile ---" >&2
          cat "$_denyprofile" >&2
          echo "------------------------------" >&2
        fi
      fi

      # ---------------------------------------------------------------------------
      # OpenCode: private server + private state per sandbox policy
      #
      # 1. --standalone (added unless the user passes --standalone / --server):
      #    by default OpenCode v2 attaches to a shared background service — fixed
      #    port 49374, registered with URL + password in
      #    $XDG_STATE_HOME/opencode/service.json and reused by every client,
      #    sandboxed or not. --standalone runs a private server inside the
      #    sandbox (random port + password) that exits with the TUI.
      #
      # 2. Private state + pty sockets per sandbox policy. The opencode-pty
      #    helper outlives servers and can be handed over to the next one, so a
      #    helper started with broader rights must never be reachable from a
      #    stricter sandbox:
      #      XDG_STATE_HOME          ~/.local/state/opencode-safe/<key>
      #      OPENCODE_PTY_SOCKET_DIR /tmp/ocsafe-<uid>/<key>  (sun_path ≤ 104 B)
      #    <key> hashes workdir + every policy input (args and profile CONTENT).
      #    Host OpenCode state, other <key> dirs and /tmp/opencode-pty-<uid> are
      #    denied; unix sockets are allowed only in this socket dir.
      #    <key> dirs unused for 30 days are pruned.
      # ---------------------------------------------------------------------------
      if [[ "$cmd" == "opencode" ]]; then
        _oc_server_flag=false
        for _oc_arg in "${claude_args[@]}"; do
          case "$_oc_arg" in
            --standalone|--server|--server=*) _oc_server_flag=true ;;
          esac
        done
        if [[ "$_oc_server_flag" == false ]]; then
          claude_args=("--standalone" "${claude_args[@]}")
        fi

        _oc_uid="$UID"
        _oc_host_state="${XDG_STATE_HOME:-$HOME/.local/state}/opencode"
        _oc_safe_root="$HOME/.local/state/opencode-safe"

        _oc_key="$(
          {
            printf 'claude-safe=%s\\0' "#{version}"
            printf 'pwd=%s\\0' "$PWD"
            # Their profile is added later: its random path would change the key.
            printf 'sockets=%s tmp-keys=%s\\0' "$enable_sockets" "$enable_tmp_keys"
            for _oc_arg in "${safehouse_args[@]}" "${_deny_profile_args[@]}"; do
              if [[ "$_oc_arg" == --append-profile=* && -f "${_oc_arg#--append-profile=}" ]]; then
                printf 'profile\\0'
                cat "${_oc_arg#--append-profile=}"
                printf '\\0'
              else
                printf 'arg=%s\\0' "$_oc_arg"
              fi
            done
          } | shasum -a 256 | cut -c1-12
        )"
        if [[ ! "$_oc_key" =~ ^[0-9a-f]{12}$ ]]; then
          echo "claude-safe: could not derive the OpenCode server key" >&2
          exit 1
        fi

        _oc_state_home="${_oc_safe_root}/${_oc_key}"
        _oc_sock_parent="/tmp/ocsafe-${_oc_uid}"
        _oc_sock_dir="${_oc_sock_parent}/${_oc_key}"

        mkdir -p "${_oc_state_home}/opencode" "$_oc_sock_dir" || exit 1
        # /tmp is shared between users: refuse a socket dir someone else
        # created (or swapped for a symlink).
        for _oc_dir in "$_oc_sock_parent" "$_oc_sock_dir"; do
          if [[ -L "$_oc_dir" || ! -O "$_oc_dir" ]]; then
            echo "claude-safe: $_oc_dir is not a directory owned by you — refusing to use it" >&2
            exit 1
          fi
        done
        chmod 700 "$_oc_safe_root" "$_oc_state_home" "$_oc_sock_parent" "$_oc_sock_dir" || exit 1
        # Keep this key fresh, drop keys (+ their .sb) unused for 30 days.
        touch "$_oc_state_home"
        find "$_oc_safe_root" -mindepth 1 -maxdepth 1 -mtime +30 -exec rm -rf {} + 2>/dev/null

        export XDG_STATE_HOME="$_oc_state_home"
        export OPENCODE_PTY_SOCKET_DIR="$_oc_sock_dir"
        # XDG_STATE_HOME is on safehouse's default env allowlist,
        # OPENCODE_PTY_SOCKET_DIR is not. (--env already passes everything and
        # cannot be combined with --env-pass.)
        if [[ "$pass_full_env" != true ]]; then
          safehouse_args+=("--env-pass=OPENCODE_PTY_SOCKET_DIR")
        fi

        # Fixed path per key (overwritten each launch, pruned with the key) —
        # no temp file left behind. The root is denied inside the sandbox.
        _ocprofile="${_oc_state_home}.sb"
        _oc_sock_rx="^(/private)?$(_deny_escape_regex "$_oc_sock_dir")/[^/]+\\$"
        {
          echo '(version 1)'
          echo ";; Generated by claude-safe: private OpenCode state ${_oc_key}"
          echo ''
          echo ';; Other opencode-safe servers (other projects / policies): off limits.'
          echo "(deny file-read* file-write* (subpath \\"$(_deny_escape_sb "$_oc_safe_root")\\"))"
          echo ';; ... except the state of this sandbox (last match wins).'
          echo "(allow file-read* file-write* (subpath \\"$(_deny_escape_sb "$_oc_state_home")\\"))"
          echo ''
          echo ';; Host OpenCode state: service.json holds URL + password of the host'
          echo ';; server (possibly unsandboxed). Never readable from inside.'
          echo "(deny file-read* file-write* (subpath \\"$(_deny_escape_sb "$_oc_host_state")\\"))"
          echo ';; Host pty runtime of other OpenCode servers.'
          echo "(deny file-read* file-write*"
          echo "  (subpath \\"/tmp/opencode-pty-${_oc_uid}\\")"
          echo "  (subpath \\"/private/tmp/opencode-pty-${_oc_uid}\\"))"
          echo ''
          echo ';; opencode-pty: server <-> pty helper over unix sockets, ONLY in this'
          echo ';; sandbox socket dir. Seatbelt treats unix-socket bind/connect as'
          echo ';; network ops, so file access to /tmp alone is not enough.'
          echo "(allow network-bind network-inbound"
          echo "  (local unix-socket (path-regex #\\"${_oc_sock_rx}\\")))"
          echo "(allow network-outbound"
          echo "  (remote unix-socket (path-regex #\\"${_oc_sock_rx}\\")))"
        } > "$_ocprofile"
        safehouse_args+=("--append-profile=$_ocprofile")

        if [[ "$_oc_server_flag" == false ]]; then
          echo "🔒 opencode-safe: standalone server, private state ${_oc_key} (${_oc_state_home})" >&2
        else
          echo "⚠️  opencode-safe: --standalone/--server given by you — not adding --standalone. Private state ${_oc_key} (${_oc_state_home})" >&2
        fi
      fi

      # ---------------------------------------------------------------------------
      # --enable=sockets / --enable=tmp-keys: private temp folder
      #
      # Each launch gets a fresh /tmp/cs-<uid>/<random>, exported as TMPDIR (which
      # safehouse passes on). Only in there:
      #   sockets    unix sockets may be bound and connected to
      #   tmp-keys   *.key files may be read, renamed and deleted
      #
      # Why not all of /tmp and $TMPDIR: sockets of unsandboxed programs live
      # there (tmux, ssh-agent, editors) — connecting to one can be a sandbox
      # escape. The short path also helps with the 104-byte limit for sockets.
      #
      # The grants depend on the path, so host sockets and real keys must not be
      # MOVED into the folder:
      #   - sockets elsewhere cannot be renamed, deleted or hardlinked
      #   - *.key elsewhere: guards profile
      #   - folders holding a key or socket at launch (and their parents), and all
      #     folders directly in /tmp, cannot be renamed or deleted
      # Not covered: folders that receive a key or socket after launch.
      # ---------------------------------------------------------------------------
      if [[ "$enable_sockets" == true || "$enable_tmp_keys" == true ]]; then
        # Created while TMPDIR is still the host's: the profile stays outside.
        _ptprofile=$(_mktemp_profile private-tmp)

        _pt_parent="/tmp/cs-${UID}"
        mkdir -p "$_pt_parent" || exit 1
        # /tmp is shared between users: refuse a folder someone else created.
        if [[ -L "$_pt_parent" || ! -O "$_pt_parent" ]]; then
          echo "claude-safe: $_pt_parent is not a directory owned by you — refusing to use it" >&2
          exit 1
        fi
        chmod 700 "$_pt_parent" || exit 1
        # Drop folders of old sessions.
        find "$_pt_parent" -mindepth 1 -maxdepth 1 -mtime +30 -exec rm -rf {} + 2>/dev/null
        _pt_dir="$(mktemp -d "${_pt_parent}/XXXXXX")" || exit 1

        # Folders the agent can write to, i.e. could move something out of.
        _pt_roots=("/private/tmp")
        _pt_user_tmp="$(getconf DARWIN_USER_TEMP_DIR 2>/dev/null)"
        [[ -n "$_pt_user_tmp" ]] && _pt_roots+=("$(dirname "$_pt_user_tmp")")
        _pt_add_dirs() {
          local d
          local IFS=':'
          set -f
          for d in $1; do
            case "$d" in
              '~') d="$HOME" ;;
              '~/'*) d="$HOME/${d#\\~/}" ;;
            esac
            [[ -n "$d" ]] && _pt_roots+=("$d")
          done
          set +f
        }
        _pt_workdir="$PWD"
        _pt_prev=""
        for _pt_arg in "${safehouse_args[@]}"; do
          case "$_pt_prev" in
            --add-dirs) _pt_add_dirs "$_pt_arg" ;;
            --workdir)  _pt_workdir="$_pt_arg" ;;
          esac
          case "$_pt_arg" in
            --add-dirs=*) _pt_add_dirs "${_pt_arg#--add-dirs=}" ;;
            --workdir=*)  _pt_workdir="${_pt_arg#--workdir=}" ;;
          esac
          _pt_prev="$_pt_arg"
        done
        _pt_add_dirs "${SAFEHOUSE_ADD_DIRS:-}"
        [[ -n "$_pt_workdir" ]] && _pt_roots+=("$_pt_workdir")
        # .safehouse only counts if trusted; locking its folders anyway is harmless.
        if [[ -f "${_pt_workdir:-.}/.safehouse" ]]; then
          while IFS= read -r _pt_line || [[ -n "$_pt_line" ]]; do
            [[ "$_pt_line" == add-dirs=* ]] && _pt_add_dirs "${_pt_line#add-dirs=}"
          done < "${_pt_workdir:-.}/.safehouse"
        fi

        _pt_find=()
        [[ "$enable_tmp_keys" == true ]] && _pt_find+=(-name '*.key')
        if [[ "$enable_sockets" == true ]]; then
          [[ ${#_pt_find[@]} -gt 0 ]] && _pt_find+=(-o)
          _pt_find+=(-type s)
        fi

        # Every folder from a hit up to its root, one per line.
        _pt_locked="$(
          for _pt_root in "${_pt_roots[@]}"; do
            _pt_root="$(cd "$_pt_root" 2>/dev/null && pwd -P)" || continue
            find "$_pt_root" \\( "${_pt_find[@]}" \\) -print0 2>/dev/null |
              while IFS= read -r -d '' _pt_hit; do
                _pt_d="${_pt_hit%/*}"
                if [[ "$_pt_d" == *$'\\n'* ]]; then
                  echo "!newline"
                  continue
                fi
                while [[ -n "$_pt_d" && "$_pt_d" == "$_pt_root"* ]]; do
                  printf '%s\\n' "$_pt_d"
                  _pt_d="${_pt_d%/*}"
                done
              done
          done | sort -u
        )"
        if [[ "$_pt_locked" == *'!newline'* ]]; then
          echo "claude-safe: a folder holding a *.key file or socket has a line break in its name — refusing, because it cannot be locked safely" >&2
          exit 1
        fi

        _pt_rx="^(/private)?$(_deny_escape_regex "$_pt_dir")"
        {
          echo '(version 1)'
          echo ';; Generated by claude-safe: private temp folder'
          echo ''
          echo ';; Private folders of other sessions: off limits.'
          echo "(deny file-read* file-write* (require-all"
          echo "  (regex #\\"^(/private)?${_pt_parent}/[^/]+\\")"
          echo "  (require-not (regex #\\"${_pt_rx}(/|\\$)\\"))))"
          echo ''
          echo ';; Nothing may be moved in from elsewhere (see claude-safe).'
          echo "(deny file-write-unlink (require-all (vnode-type DIRECTORY)"
          echo "  (regex #\\"^(/private)?/tmp/[^/]+\\$\\")))"
          if [[ -n "$_pt_locked" ]]; then
            echo '(deny file-write-unlink'
            while IFS= read -r _pt_d; do
              echo "  (literal \\"$(_deny_escape_sb "$_pt_d")\\")"
            done <<< "$_pt_locked"
            echo ')'
          fi
          if [[ "$enable_sockets" == true ]]; then
            echo "(deny file-write-unlink file-link (require-all (vnode-type SOCKET)"
            echo "  (require-not (regex #\\"${_pt_rx}/\\"))))"
            echo ''
            echo "(allow network-bind network-inbound"
            echo "  (local unix-socket (path-regex #\\"${_pt_rx}/.+\\$\\")))"
            echo "(allow network-outbound"
            echo "  (remote unix-socket (path-regex #\\"${_pt_rx}/.+\\$\\")))"
          elif [[ "$enable_sandbox" == true ]]; then
            echo ';; --enable=sandbox: srt puts its socket in $TMPDIR, which is now here.'
            echo "(allow network-bind network-inbound"
            echo "  (local unix-socket (path-regex #\\"${_pt_rx}/srt-[^/]*[.]sock\\$\\")))"
            echo "(allow network-outbound"
            echo "  (remote unix-socket (path-regex #\\"${_pt_rx}/srt-[^/]*[.]sock\\$\\")))"
          fi
          if [[ "$enable_tmp_keys" == true ]]; then
            echo ''
            echo "(allow file-read* file-write-unlink"
            echo "  (regex #\\"${_pt_rx}/(.+/)?[^/]*[.]key\\$\\"))"
          fi
        } > "$_ptprofile"
        safehouse_args+=("--append-profile=$_ptprofile")

        export TMPDIR="$_pt_dir"

        _pt_what=""
        [[ "$enable_sockets" == true ]] && _pt_what="unix sockets"
        [[ "$enable_tmp_keys" == true ]] && _pt_what="${_pt_what:+$_pt_what and }*.key files"
        echo "🔌 claude-safe: ${_pt_what} allowed only in ${_pt_dir} (\\$TMPDIR)" >&2
      fi

      # Deny lists go LAST, after every other profile → nothing re-allows them.
      safehouse_args+=("${_deny_profile_args[@]}")

      exec env SAFEHOUSE_WORKDIR=. safehouse \
        --append-profile="#{share}/sandstorm-additional-claude-safe-guards.sb" \
        --append-profile="#{share}/profiles/claude-metrics.sb" \
        "${safehouse_args[@]}" -- "$cmd" "${claude_args[@]}"

      EOS

    bin.install "claude-safe"

    (buildpath/"vibe-safe").write <<~EOS
      #!/bin/bash
      exec "#{bin}/claude-safe" --mistral "$@"
    EOS

    bin.install "vibe-safe"

    # Drop-in replacement for `claude` in JetBrains IDEs (classic plugin and the
    # Air agent panel). The IDE appends claude args (--session-id, --settings,
    # --resume, …); the `--` makes sure they reach claude, not safehouse.
    (buildpath/"claude-safe-intellij").write <<~EOS
      #!/bin/bash
      exec "#{bin}/claude-safe" --enable=intellij -- "$@"
    EOS

    bin.install "claude-safe-intellij"

    (buildpath/"codex-safe").write <<~EOS
      #!/bin/bash
      exec "#{bin}/claude-safe" --codex "$@"
    EOS

    bin.install "codex-safe"

    (buildpath/"pi-safe").write <<~EOS
      #!/bin/bash
      exec "#{bin}/claude-safe" --pi "$@"
    EOS

    bin.install "pi-safe"

    (buildpath/"opencode-safe").write <<~EOS
      #!/bin/bash
      exec "#{bin}/claude-safe" --opencode "$@"
    EOS

    bin.install "opencode-safe"

    (buildpath/"ds4-safe").write <<~EOS
      #!/bin/bash
      exec "#{bin}/claude-safe" --ds4 "$@"
    EOS

    bin.install "ds4-safe"

    (buildpath/"ds4-agent-safe").write <<~EOS
      #!/bin/bash
      exec "#{bin}/claude-safe" --ds4-agent "$@"
    EOS

    bin.install "ds4-agent-safe"

    (buildpath/"aliases.zsh").write <<~EOS
      # Managed by brew install sandstorm/tap/claude-safe — do not edit manually
      # This file is updated automatically when the formula is upgraded.

      # Save original claude path before overriding
      if command -v claude &>/dev/null; then
        _claude_original="$(command -v claude)"
      fi

      claude() {
        echo "⚠️  Use 'claude-safe' for sandboxed Claude (recommended) or 'claude-unsafe' for unrestricted access." >&2
        return 1
      }

      claude-unsafe() {
        if [[ -n "$_claude_original" ]]; then
          "$_claude_original" "$@"
        else
          command claude "$@"
        fi
      }

      # Save original vibe path before overriding
      if command -v vibe &>/dev/null; then
        _vibe_original="$(command -v vibe)"
      fi

      vibe() {
        echo "⚠️  Use 'vibe-safe' for sandboxed Vibe (recommended) or 'vibe-unsafe' for unrestricted access." >&2
        return 1
      }

      vibe-unsafe() {
        if [[ -n "$_vibe_original" ]]; then
          "$_vibe_original" "$@"
        else
          command vibe "$@"
        fi
      }

      # Save original codex path before overriding
      if command -v codex &>/dev/null; then
        _codex_original="$(command -v codex)"
      fi

      codex() {
        echo "⚠️  Use 'codex-safe' for sandboxed Codex (recommended) or 'codex-unsafe' for unrestricted access." >&2
        return 1
      }

      codex-unsafe() {
        if [[ -n "$_codex_original" ]]; then
          "$_codex_original" "$@"
        else
          command codex "$@"
        fi
      }

      # Save original pi (pi-coding-agent) path before overriding
      if command -v pi &>/dev/null; then
        _pi_original="$(command -v pi)"
      fi

      pi() {
        echo "⚠️  Use 'pi-safe' for sandboxed Pi (recommended) or 'pi-unsafe' for unrestricted access." >&2
        return 1
      }

      pi-unsafe() {
        if [[ -n "$_pi_original" ]]; then
          "$_pi_original" "$@"
        else
          command pi "$@"
        fi
      }

      # Save original opencode (OpenCode) path before overriding
      if command -v opencode &>/dev/null; then
        _opencode_original="$(command -v opencode)"
      fi

      opencode() {
        echo "⚠️  Use 'opencode-safe' for sandboxed OpenCode (recommended) or 'opencode-unsafe' for unrestricted access." >&2
        return 1
      }

      opencode-unsafe() {
        if [[ -n "$_opencode_original" ]]; then
          "$_opencode_original" "$@"
        else
          command opencode "$@"
        fi
      }

      # DS4 (https://dwarfstar.sh) — local inference engine.
      # DS4 lives in a checkout and is normally invoked as ./ds4 from there.
      # Set DS4_HOME in this file (before sourcing aliases.zsh) if your checkout
      # is not at ~/src/ds4:
      #   export DS4_HOME=~/src/ds4
      # Optional: DS4_MODELS (weights, default $DS4_HOME/models)
      #           DS4_CACHE  (config + KV cache, default ~/.ds4)

      ds4() {
        echo "⚠️  Use 'ds4-safe' for sandboxed DS4 (recommended) or 'ds4-unsafe' for unrestricted access." >&2
        return 1
      }

      ds4-agent() {
        echo "⚠️  Use 'ds4-agent-safe' for the sandboxed DS4 agent (recommended) or 'ds4-agent-unsafe' for unrestricted access." >&2
        return 1
      }

      # Runs the DS4 binary from the checkout, without a sandbox.
      _ds4_run_unsafe() {
        local name="$1"; shift
        local home="${DS4_HOME:-$HOME/src/ds4}"
        if [[ ! -x "$home/$name" ]]; then
          echo "Error: DS4 executable not found at $home/$name" >&2
          echo "       Set DS4_HOME in your ~/.zshrc to your DS4 checkout." >&2
          return 1
        fi
        # Run from the current directory (like ds4-safe does), not from the checkout.
        "$home/$name" "$@"
      }

      ds4-unsafe() {
        _ds4_run_unsafe ds4 "$@"
      }

      ds4-agent-unsafe() {
        _ds4_run_unsafe ds4-agent "$@"
      }
    EOS

    share.install "aliases.zsh"

    (buildpath/"sandstorm-additional-claude-safe-guards.sb").write <<~EOS
      ;; safehouse profile with additional restriction for claude
      ;; - deny .env files — reads and writes
      ;; - deny .git - reads and writes
      ;; - deny .vault files — reads and writes
      ;; - deny bw (Bitwarden CLI) — execution and reads
      ;; - deny rbw (inofficial Bitwarden CLI) — execution and reads
      ;; - allow OrbStack binary

      (version 1)

      ;; ---------------------------------------------------------------------------
      ;; allow ~/.sandstorm-agent-kit — reads only
      ;;
      ;; Shared Sandstorm agent kit (skills, prompts, configs). Always readable,
      ;; never writable, so the agent cannot tamper with it.
      ;;
      ;; Placed BEFORE the denies below on purpose (SBPL is last-match-wins), so
      ;; .env / .git / *.key / secrets/ inside it stay blocked.
      ;; ---------------------------------------------------------------------------

      (allow file-read*
        (home-subpath "/.sandstorm-agent-kit")
      )

      ;; ---------------------------------------------------------------------------
      ;; deny .env files — reads and writes
      ;;
      ;; Although not checked in, local .env files might contain secrets for
      ;; local development. We must not share those with claude.
      ;;
      ;; Covers:
      ;;   .env                  (root of any allowed subpath)
      ;;   .env.*                (any suffix — caught by the regex rule below)
      ;;   .env_*                (any suffix — caught by the regex rule below)
      ;;
      ;; macOS sandbox-exec does not support glob/wildcard path matching in
      ;; (literal) or (subpath) rules. For suffix-based matching you must use
      ;; (regex). The pattern below matches any absolute path whose last
      ;; component starts with ".env" — with or without a suffix.
      ;; ---------------------------------------------------------------------------

      (deny file-read* file-write*
        ;; .env .env.dev .env_dev …
        (regex #"/[.]env([._][^/]*)?$")
        ;; http-client.env.json http-client.private.env.json …
        (regex #"/[^/]*[.]env[.](json|yaml|yml)?$")
      )

      ;; ---------------------------------------------------------------------------
      ;; deny .git - reads and writes
      ;;
      ;; The git history is of no concern for claude. It should not contain sensible
      ;; information but just in case.
      ;;
      ;; Covers:
      ;;   .git                  (root of any allowed subpath)
      ;;
      ;; macOS sandbox-exec does not support glob/wildcard path matching in
      ;; (literal) or (subpath) rules. For suffix-based matching you must use
      ;; (regex). The pattern below matches any absolute path whose last
      ;; component starts with ".env" — with or without a suffix.
      ;; ---------------------------------------------------------------------------

      (deny file-read* file-write*
        (regex #"/\.git/")
      )

      ;; ---------------------------------------------------------------------------
      ;; deny .vault files — reads and writes
      ;;
      ;; Vault-related files may contain secrets (Ansible Vault passwords,
      ;; HashiCorp Vault configs, etc.).
      ;;
      ;; Covers:
      ;;   .vault, .vault.yml, .vault_pass    (dotfiles starting with .vault)
      ;;   vault, vault.yml, vault-secrets    (files/dirs starting with vault)
      ;;
      ;; The regex /vault ensures vault appears right after a /, i.e. at the
      ;; start of a path component — so /somevault will NOT match.
      ;; ---------------------------------------------------------------------------

      (deny file-read* file-write*
        (regex #"/\.vault([^/]*)?$")
        (regex #"/\.vault[^/]*/")
        (regex #"/vault([^/]*)?$")
        (regex #"/vault[^/]*/")
      )

      ;; ---------------------------------------------------------------------------
      ;; deny .dev.vars files — reads
      ;;
      ;; Cloudflare Workers / Wrangler local secrets files.
      ;; NOT re-enableable.
      ;; ---------------------------------------------------------------------------

      (deny file-read*
        (regex #"/\\.dev\\.vars([^/]*)?$")
      )

      ;; ---------------------------------------------------------------------------
      ;; deny private key files — reads
      ;;
      ;; Covers *.key: SSH/GPG/TLS private keys.
      ;; *.pem is intentionally not blocked because Python/Vibe may need
      ;; CA bundles such as certifi/cacert.pem for TLS verification.
      ;; NOT re-enableable.
      ;; ---------------------------------------------------------------------------

      (deny file-read*
        (regex #"/[^/]*\\.key$")
      )

      ;; ---------------------------------------------------------------------------
      ;; deny secrets/ and credentials/ directories — reads and writes
      ;;
      ;; Matches any path component named "secrets" or "credentials".
      ;; NOT re-enableable.
      ;; ---------------------------------------------------------------------------

      (deny file-read* file-write*
        (regex #"/secrets(/|$)")
        (regex #"/credentials(/|$)")
      )

      ;; ---------------------------------------------------------------------------
      ;; deny .aws/ and .ssh/ directories — reads and writes
      ;;
      ;; Cloud credentials and SSH key material. NOT re-enableable.
      ;; SSH agent socket access via safehouse --enable=ssh is unaffected.
      ;; ---------------------------------------------------------------------------

      (deny file-read* file-write*
        (regex #"/\\.aws(/|$)")
        (regex #"/\\.ssh(/|$)")
      )

      ;; ---------------------------------------------------------------------------
      ;; deny sensitive config and token files — reads
      ;;
      ;; Covers: Rails DB config, app credentials JSON, npm auth token, PyPI token.
      ;; NOT re-enableable.
      ;; ---------------------------------------------------------------------------

      (deny file-read*
        ;; In any folder, not only config/ — else "mv config cfg" lifts the block.
        (regex #"/database\\.yml$")
        (regex #"/credentials\\.json$")
        (regex #"/\\.npmrc$")
        (regex #"/\\.pypirc$")
      )

      ;; ---------------------------------------------------------------------------
      ;; deny renaming (and deleting) files that are only read-protected above
      ;;
      ;; The denies match by NAME, so "mv a.key b.txt" would make the content
      ;; readable. A rename needs file-write-unlink on the source path. Deleting
      ;; needs the same permission, so it is blocked too — SBPL cannot separate
      ;; the two. Do not carve out folders such as node_modules/: a key could be
      ;; moved in there together with its parent folder and then be renamed.
      ;;
      ;; .git: the rule above covers its contents, not the folder itself.
      ;; Re-allowed by --enable=git and --enable=sdd.
      ;;
      ;; Files whose guard already denies file-write* (.env, .vault, secrets/, …)
      ;; are covered by that.
      ;; ---------------------------------------------------------------------------

      (deny file-write-unlink
        (regex #"/[^/]*\\.key$")
        (regex #"/\\.dev\\.vars([^/]*)?$")
        (regex #"/\\.npmrc$")
        (regex #"/\\.pypirc$")
        (regex #"/database\\.yml$")
        (regex #"/credentials\\.json$")
        (regex #"/\\.git$")
      )

      ;; ---------------------------------------------------------------------------
      ;; deny bw (Bitwarden CLI) — execution and reads
      ;;
      ;; Blocks the agent from running `bw`
      ;;
      ;; exec* covers process-exec and process-exec-interpreter so the binary
      ;; cannot be launched directly or via a shebang wrapper.
      ;; file-read* on the same regex prevents the agent from reading the binary
      ;; itself (e.g. to inspect or copy it).
      ;; ---------------------------------------------------------------------------

      (deny process-exec* file-read*
        (regex #"(^|/)bw$")
      )

      ;; ---------------------------------------------------------------------------
      ;; deny rbw (inofficial Bitwarden CLI) — execution and reads
      ;;
      ;; Blocks the agent from running `rbw`
      ;;
      ;; exec* covers process-exec and process-exec-interpreter so the binary
      ;; cannot be launched directly or via a shebang wrapper.
      ;; file-read* on the same regex prevents the agent from reading the binary
      ;; itself (e.g. to inspect or copy it).
      ;; ---------------------------------------------------------------------------

      (deny process-exec* file-read*
        (regex #"(^|/)rbw$")
      )

      ;; ---------------------------------------------------------------------------
      ;; deny ~/.kube — reads and writes
      ;;
      ;; The ~/.kube directory contains kubeconfig files with cluster credentials,
      ;; client certificates, and tokens. Leaking these could grant full access
      ;; to Kubernetes clusters. This MUST NOT be accessible under any circumstances.
      ;; ---------------------------------------------------------------------------

      (deny file-read* file-write*
        (home-subpath "/.kube")
      )

      ;; ---------------------------------------------------------------------------
      ;; allow OrbStack binary
      ;;
      ;; the actual usage is restricted with --enable=docker (which already supports the OrbStack socket)
      ;; ---------------------------------------------------------------------------

      (allow process-exec* file-read*
        (subpath "/Applications/OrbStack.app/")
      )

      ;; ---------------------------------------------------------------------------
      ;; allow Shottr screenshot temp dir — reads only
      ;;
      ;; Shottr (screenshot tool) drops captures here. Claude needs to read them
      ;; when the user shares a screenshot. home-subpath resolves per-user, so this
      ;; works for arbitrary users (not just one hardcoded home).
      ;; ---------------------------------------------------------------------------

      (allow file-read*
        (home-subpath "/Library/Containers/cc.ffitch.shottr/Data/tmp/cc.ffitch.shottr")
      )

      ;; ---------------------------------------------------------------------------
      ;; allow Go module cache — reads only
      ;;
      ;; ~/go/pkg/mod holds public, read-only library source. The guards above deny
      ;; by name (credentials/, secrets/, *.key, .env, ...) and hit packages such
      ;; as google.golang.org/grpc/credentials, which breaks go build/vet/test.
      ;;
      ;; Placed AFTER all guard denies on purpose (SBPL is last-match-wins), so
      ;; the whole cache is readable. Writes keep the guard denies. Profiles
      ;; appended later (--enable, .claude-safe-deny) still win.
      ;; ---------------------------------------------------------------------------

      (allow file-read*
        (home-subpath "/go/pkg/mod")
      )
    EOS

    share.install "sandstorm-additional-claude-safe-guards.sb"

    # Custom profiles — activated via --enable=NAME
    (buildpath/"profiles/env.sb").write <<~EOS
      ;; Custom sandbox profile: env
      ;;
      ;; Re-enables access to things blocked by sandstorm-additional-claude-safe-guards.sb:
      ;;   - .env files (read + write)
      ;;
      ;; Activated via: claude-safe --enable=env

      (version 1)

      ;; Re-allow .env files
      (allow file-read* file-write*
        ;; .env .env.dev .env_dev …
        (regex #"/[.]env([._][^/]*)?$")
        ;; http-client.env.json http-client.private.env.json …
        (regex #"/[^/]*[.]env[.](json|yaml|yml)?$")
      )
    EOS

    (buildpath/"profiles/git.sb").write <<~EOS
      ;; Custom sandbox profile: git
      ;;
      ;; Re-enables access to things blocked by sandstorm-additional-claude-safe-guards.sb:
      ;;   - .git folder (read + write)
      ;;
      ;; Activated via: claude-safe --enable=git

      (version 1)

      (allow file-read* file-write*
        (regex #"/\.git/")
      )

      ;; Re-allow renaming / deleting .git itself (worktrees, submodules, rm of clones)
      (allow file-write-unlink
        (regex #"/\\.git$")
      )
    EOS

    (buildpath/"profiles/flutter.sb").write <<~EOS
      ;; Custom sandbox profile: flutter
      ;;
      ;; Re-enables access to things blocked by sandstorm-additional-claude-safe-guards.sb:
      ;;   - .git folder (read + write)
      ;; Re-enables access to things blockes by safehouse defaults:
      ;;   - $HOME/.config/flutter (read + write)
      ;;   - $HOME/.dart-tool (read + write)
      ;;   - $HOME/.pub-cache (read + write)
      ;;   - $HOME/.dartServer (read + write)
      ;;   - $HOME/.local/share/mise (read + write)
      ;;   - $HOME/.android (read + write)
      ;;   - /opt/homebrew/share/android-commandlinetools (read)
      ;;
      ;; Activated via: claude-safe --enable=flutter

      (version 1)

      (allow file-read*
        (regex #"/\.git/")
        (regex #"^/opt/homebrew/share/android-commandlinetools/") ;; --add-dirs-ro=/opt/homebrew/share/android-commandlinetools
      )
      (allow file-read* file-write*
          (home-subpath "/.config/flutter")         ;; --add-dirs=$HOME/.config/flutter
          (home-subpath "/.dart-tool")              ;; --add-dirs=$HOME/.dart-tool
          (home-subpath "/.pub-cache")              ;; --add-dirs=$HOME/.pub-cache
          (home-subpath "/.dartServer")             ;; --add-dirs=$HOME/.dartServer
          (home-subpath "/.local/share/mise")       ;; --add-dirs=$HOME/.local/share/mise
          (home-subpath "/.android")                ;; --add-dirs=$HOME/.android
      )
    EOS

    (buildpath/"profiles/mistral.sb").write <<~EOS
      ;; Custom sandbox profile: mistral
      ;;
      ;; Re-enables access to things blocked by safehouse defaults:
      ;;   - $HOME/.vibe (read + write)
      ;;
      ;; Activated automatically when using --mistral / vibe-safe

      (version 1)

      (allow file-read* file-write*
        (home-subpath "/.vibe")
      )
    EOS

    (buildpath/"profiles/codex.sb").write <<~EOS
      ;; Custom sandbox profile: codex
      ;;
      ;; Re-enables access to things blocked by safehouse defaults:
      ;;   - $HOME/.codex (read + write)
      ;;
      ;; Activated automatically when using --codex / codex-safe

      (version 1)

      (allow file-read* file-write*
        (home-subpath "/.codex")
      )
    EOS

    (buildpath/"profiles/pi.sb").write <<~EOS
      ;; Custom sandbox profile: pi
      ;;
      ;; Re-enables access to things blocked by safehouse defaults:
      ;;   - $HOME/.pi (read + write)
      ;;       ~/.pi/agent holds auth.json, settings.json, models.json,
      ;;       sessions/, themes/, prompts/, tools/ (pi-coding-agent state)
      ;;   - $HOME/.agents/skills (read)
      ;;       user-level skills pi discovers on startup
      ;;
      ;; Activated automatically when using --pi / pi-safe

      (version 1)

      (allow file-read* file-write*
        (home-subpath "/.pi")
      )
      (allow file-read*
        (home-subpath "/.agents/skills")
      )
    EOS

    (buildpath/"profiles/opencode.sb").write <<~EOS
      ;; Custom sandbox profile: opencode
      ;;
      ;; Re-enables access to things blocked by safehouse defaults:
      ;;   - $HOME/.config/opencode (read + write)
      ;;       opencode.json, cli.json, plugins/, commands/, agents/ …
      ;;   - $HOME/.local/share/opencode (read + write)
      ;;       opencode.db holds sessions AND auth — since v2 credentials are
      ;;       stored in the database, there is no separate auth.json
      ;;   - $HOME/.cache/opencode (read + write)
      ;;       downloaded helpers (opencode-pty) and LSP/formatter binaries
      ;;   - $HOME/.opencode, $HOME/.opencode.json (read + write)
      ;;       legacy pre-XDG locations
      ;;
      ;; NOT here: OpenCode state (service.json, pty runtime) and localhost —
      ;; opencode-safe sets those up per sandbox, see "OpenCode: private server
      ;; + private state" in claude-safe.
      ;;
      ;; NOTE: assumes the default $HOME-based XDG locations. XDG_CONFIG_HOME
      ;; / XDG_DATA_HOME / XDG_CACHE_HOME overrides are not covered.
      ;;
      ;; Activated automatically when using --opencode / opencode-safe

      (version 1)

      (allow file-read* file-write*
        (home-subpath "/.config/opencode")
        (home-subpath "/.local/share/opencode")
        (home-subpath "/.cache/opencode")
        (home-subpath "/.opencode")
      )
      (allow file-read* file-write*
        (home-literal "/.opencode.json")
      )
    EOS

    (buildpath/"profiles/network-isolation.sb").write <<~EOS
      ;; Network isolation profile
      ;;
      ;; Blocks localhost/loopback traffic.
      ;;
      ;; Re-enable localhost: --allow-localhost=PORTS (selected ports)
      ;;                       --allow-localhost / --enable=localhost (all ports)
      ;;
      ;; NOTE: Private network deny rules use wildcard IP patterns (e.g.
      ;; "10.*:*") whose support in SBPL is undocumented. These rules are
      ;; best-effort — they are harmless if the syntax is unsupported.

      (version 1)

      ;; Block localhost/loopback
      ;;
      ;; SBPL only allows "localhost" or "*" as host in (remote ip) / (local ip)
      ;; filters — literal IPs like "127.0.0.1" are rejected. "localhost" covers
      ;; both IPv4 (127.0.0.1) and IPv6 (::1) loopback.
      (deny network-outbound (remote ip "localhost:*"))
      (deny network-bind     (local ip "localhost:*"))
      (deny network-inbound  (local ip "localhost:*"))

      ;; NOTE: Private network blocking (10.x, 172.16-31.x, 192.168.x) is not
      ;; possible at the SBPL level — the ip filter only accepts "localhost" or
      ;; "*" as host. Blocking private networks would require a proxy layer.
    EOS

    (buildpath/"profiles/vault.sb").write <<~EOS
      ;; Custom sandbox profile: vault
      ;;
      ;; Re-enables access to vault files blocked by
      ;; sandstorm-additional-claude-safe-guards.sb
      ;;
      ;; Activated via: claude-safe --enable=vault

      (version 1)

      (allow file-read* file-write*
        (regex #"/\.vault([^/]*)?$")
        (regex #"/\.vault[^/]*/")
        (regex #"/vault([^/]*)?$")
        (regex #"/vault[^/]*/")
      )
    EOS

    (buildpath/"profiles/sdd.sb").write <<~EOS
      ;; Custom sandbox profile: sdd
      ;;
      ;; Re-enables what the /sdd Claude Code skill needs:
      ;;   - localhost bind/inbound/outbound
      ;;       The /sdd skill runs the `sdd` CLI, which spawns a nested
      ;;       `claude -p` subprocess. Claude Code's own sandbox (enabled in the
      ;;       user's settings) enforces network rules via a localhost proxy +
      ;;       control server that must bind loopback ports. network-isolation.sb
      ;;       denies that, producing "Failed to start server. Is port 0 in use?"
      ;;       and severing the API connection. Re-allowing localhost fixes it.
      ;;   - .git read/write
      ;;       sdd derives repo_id from the git remote and sdd-groom inspects
      ;;       commits; .git is blocked by default.
      ;;
      ;; Activated via: claude-safe --enable=sdd
      ;;
      ;; NOTE: this re-opens ALL of localhost. It is only loaded when --enable=sdd
      ;; is passed, and claude-safe appends it AFTER network-isolation.sb so these
      ;; allows override the localhost denies (SBPL is last-match-wins).

      (version 1)

      (allow network-bind     (local ip "localhost:*"))
      (allow network-inbound  (local ip "localhost:*"))
      (allow network-outbound (remote ip "localhost:*"))

      (allow file-read* file-write*
        (regex #"/\.git/")
      )

      ;; Re-allow renaming / deleting .git itself (worktrees, submodules, rm of clones)
      (allow file-write-unlink
        (regex #"/\\.git$")
      )
    EOS

    (buildpath/"profiles/intellij.sb").write <<~EOS
      ;; Custom sandbox profile: intellij
      ;;
      ;; File grants for the IntelliJ 2026.3+ agent panel ("Air"):
      ;;   - claude-hooks/settings-*.json (read)
      ;;       passed as `claude --settings …`; holds the HTTP hooks that send
      ;;       Write/Edit events to the IDE (in-IDE diff), Stop, Notification, …
      ;;   - air/agent-callback-port (read)
      ;;   - air/editor/*.sh (read + exec)
      ;;       the VISUAL script Claude runs to open a file in the IDE (curl to
      ;;       the IDE's loopback port).
      ;; Everything else under ~/Library/Caches/JetBrains — notably
      ;; air/launch-access.key — stays blocked.
      ;;
      ;; The loopback ports themselves are opened by claude-safe's generated
      ;; --allow-localhost profile (only the discovered IDE ports).
      ;;
      ;; Activated via: claude-safe --enable=intellij  (or claude-safe-intellij)

      (version 1)

      (allow file-read*
        (regex #"/Library/Caches/JetBrains/[^/]+/claude-hooks/settings-[^/]+[.]json$")
        (regex #"/Library/Caches/JetBrains/[^/]+/air/agent-callback-port$")
      )
      (allow file-read* process-exec*
        (regex #"/Library/Caches/JetBrains/[^/]+/air/editor/[^/]+[.]sh$")
      )

      ;; Classic plugin: liveness check of the IDE process.
      ;;   Claude Code checks each ~/.claude/ide/<port>.lock with kill(pid, 0) on
      ;;   the IDE's pid. safehouse only allows signals within the same sandbox,
      ;;   so the check fails with EPERM, Claude treats the IDE as dead and
      ;;   DELETES the lock file → /ide shows "No available IDEs detected".
      ;;   SBPL cannot narrow signal targets to one pid, so this allows signalling
      ;;   the user's other processes — only with --enable=intellij.
      ;;   Deliberately NOT process-info-pidinfo (that would expose other
      ;;   processes' argv/env).
      (allow signal (target others))
    EOS

    (buildpath/"profiles/sandbox.sb").write <<~EOS
      ;; Custom sandbox profile: sandbox
      ;;
      ;; Re-enables what Claude Code's own sandbox (/sandbox, "srt") needs:
      ;;   - unix socket bind/connect for $TMPDIR/srt-*.sock
      ;;       srt starts a control/multiplexer socket there. Seatbelt treats
      ;;       unix-socket bind()/connect() as network ops, so file access to
      ;;       /var/folders is not enough → "EPERM: operation not permitted,
      ;;       listen '/var/folders/.../T/srt-mux-….sock'".
      ;;   - localhost bind/inbound/outbound on ALL ports
      ;;       srt's HTTP/SOCKS proxies listen on port 0 (random ephemeral port,
      ;;       49152–65535). SBPL only accepts a single port or "*" — no ranges —
      ;;       so this cannot be narrowed. claude-safe generates these rules via
      ;;       its --allow-localhost profile, not in this file.
      ;;
      ;; Activated via: claude-safe --enable=sandbox
      ;; Appended AFTER network-isolation.sb (SBPL is last-match-wins).

      (version 1)

      (allow network-bind network-inbound
        (local unix-socket (path-regex #"^(/private)?/var/folders/[^/]+/[^/]+/T/srt-[^/]*\\.sock$"))
      )
      (allow network-outbound
        (remote unix-socket (path-regex #"^(/private)?/var/folders/[^/]+/[^/]+/T/srt-[^/]*\\.sock$"))
      )
    EOS

    (buildpath/"profiles/claude-metrics.sb").write <<~EOS
      ;; Sandbox profile: claude-metrics
      ;;
      ;; Allows the claude-metrics-emit hook (fired from inside the sandbox
      ;; by Claude Code) to reach its config and state directories:
      ;;   - $HOME/.config/claude-metrics/  — nats.conf + nkey seed (read-only)
      ;;   - $HOME/.cache/claude-metrics/   — session timing + statusline debounce (r/w)
      ;;
      ;; Auto-loaded by claude-safe — no --enable flag needed.

      (version 1)

      (allow file-read*
        (home-subpath "/.config/claude-metrics")
      )
      (allow file-read* file-write*
        (home-subpath "/.cache/claude-metrics")
      )
    EOS

    (share/"profiles").install Dir["profiles/*"]

    # Zsh completion for claude-safe
    (buildpath/"_claude-safe").write <<~ZSH
      #compdef claude-safe

      # All features accepted by --enable (custom + safehouse built-in)
      local -a _claude_safe_features=(
        'env:Re-allow .env file access'
        'git:Re-allow .git folder access'
        'flutter:Flutter/Dart toolchain + .git access'
        'mistral:Vibe config (~/.vibe)'
        'codex:Codex config (~/.codex)'
        'pi:Pi config (~/.pi)'
        'opencode:OpenCode config (~/.config, share, cache) — auto-enabled by opencode-safe'
        'vault:Re-allow vault file access'
        'localhost:Re-allow ALL localhost ports'
        'sdd:SDD decision-graph skill (localhost proxy + .git) — needed for /sdd'
        'sandbox:Claude Code /sandbox (ALL localhost + srt socket)'
        'sockets:Unix sockets in a private temp folder only'
        'tmp-keys:*.key files in a private temp folder only'
        'intellij:JetBrains IDE integration — native diff viewer, /ide, plugin startup'
        '1password:1Password integration'
        'agent-browser:Agent browser (implies chromium)'
        'browser-native-messaging:Browser native messaging'
        'chromium-full:Full Chromium access (implies headless)'
        'chromium-headless:Headless Chromium'
        'cleanshot:CleanShot access'
        'clipboard:Clipboard access'
        'cloud-credentials:Cloud credential files'
        'cloud-storage:Cloud storage access'
        'docker:Docker commands and socket'
        'electron:Electron apps (implies macos-gui)'
        'keychain:Keychain access'
        'kubectl:Kubernetes CLI'
        'lldb:LLDB debugger (implies process-control)'
        'macos-gui:macOS GUI frameworks'
        'microphone:Microphone access'
        'playwright-chrome:Playwright Chrome (implies chromium)'
        'process-control:Process enumeration/signalling'
        'shell-init:Shell startup file reads'
        'spotlight:Spotlight search'
        'ssh:SSH agent and keys'
        'vscode:VS Code integration'
        'xcode:Xcode developer tools'
        'all-agents:All agent profiles'
        'all-apps:All app profiles'
        'wide-read:Read-only visibility across /'
      )

      # Handle comma-separated --enable values
      _claude_safe_enable() {
        # Get text after last comma (or full text if no comma)
        local prefix="${IPREFIX}"
        local -a already=("${(@s:,:)PREFIX}")
        if (( ${#already} > 1 )); then
          # There are commas — complete after the last one
          local done="${(j:,:)already[1,-2]}"
          IPREFIX="${prefix}${done},"
          PREFIX="${already[-1]}"
        fi
        _describe -t features 'feature' _claude_safe_features
      }

      _arguments -s -S \\
        '(-h --help)'{-h,--help}'[Show help]' \\
        '*--enable=[Enable features]:feature:_claude_safe_enable' \\
        '*--enable[Enable features (space form)]: :_claude_safe_enable' \\
        '--env=-[Pass environment]::env file:_files' \\
        '*--env-pass=[Pass env vars]:variable names: ' \\
        '*--add-dirs-ro=[Read-only paths]:directories:_files -/' \\
        '*--add-dirs=[Read/write paths]:directories:_files -/' \\
        '--workdir=[Working directory]:directory:_files -/' \\
        '*--append-profile=[Additional sandbox profile]:profile:_files -g "*.sb"' \\
        '--trust-workdir-config[Load .safehouse from workdir]' \\
        '--explain[Print effective grants summary]' \\
        '--stdout[Print policy text to stdout]' \\
        '--mistral[Use Vibe/Mistral instead of Claude]' \\
        '--pi[Use pi-coding-agent instead of Claude]' \\
        '--opencode[Use OpenCode instead of Claude]' \\
        '--ds4[Use DS4 chat instead of Claude]' \\
        '--ds4-agent[Use the DS4 agent instead of Claude]' \\
        '--show-deny[Print the generated .claude-safe-deny profile]' \\
        '--allow-localhost=[Whitelist localhost ports, e.g. 3000,20000-20050 (or "all")]:ports: ' \\
        '--allow-localhost[Whitelist ALL localhost ports]' \\
        '(-)--[Stop processing safehouse args]' \\
        '*::: :->cmd_args' && return

      # After --, no completion (claude/vibe handles its own args)
      if [[ "$state" == cmd_args ]]; then
        _default
      fi
    ZSH

    zsh_completion.install "_claude-safe"

    # Zsh completion for vibe-safe (delegates to claude-safe)
    (buildpath/"_vibe-safe").write <<~ZSH
      #compdef vibe-safe
      _claude-safe "$@"
    ZSH

    zsh_completion.install "_vibe-safe"

    # Zsh completion for pi-safe (delegates to claude-safe)
    (buildpath/"_pi-safe").write <<~ZSH
      #compdef pi-safe
      _claude-safe "$@"
    ZSH

    zsh_completion.install "_pi-safe"

    # Zsh completion for opencode-safe (delegates to claude-safe)
    (buildpath/"_opencode-safe").write <<~ZSH
      #compdef opencode-safe
      _claude-safe "$@"
    ZSH

    zsh_completion.install "_opencode-safe"

    # Zsh completion for ds4-safe / ds4-agent-safe (delegate to claude-safe)
    (buildpath/"_ds4-safe").write <<~ZSH
      #compdef ds4-safe
      _claude-safe "$@"
    ZSH

    zsh_completion.install "_ds4-safe"

    (buildpath/"_ds4-agent-safe").write <<~ZSH
      #compdef ds4-agent-safe
      _claude-safe "$@"
    ZSH

    zsh_completion.install "_ds4-agent-safe"

  end

  def caveats
    <<~EOS
      Run the following two commands to enable claude-safe wrapper

        echo 'source "#{share}/aliases.zsh"' >> ~/.zshrc
        source "#{share}/aliases.zsh"

      Zsh completions are installed automatically (restart your shell or run compinit).

      Prerequisites:
        Claude Code:  brew install --cask claude-code
        Vibe/Mistral: brew install mistral-vibe (optional)
        Pi:           brew install pi-coding-agent (optional)
        OpenCode:     brew install opencode (optional)
        DS4:          see https://dwarfstar.sh (optional, clone + make)

      Available commands:
        claude           → shows a warning (use claude-safe instead)
        claude-safe      → runs Claude inside agent-safehouse sandbox
        claude-unsafe    → runs Claude without sandboxing
        claude-safe-intellij → claude-safe --enable=intellij -- … (IDE drop-in)
        vibe            → shows a warning (use vibe-safe instead)
        vibe-safe        → runs Vibe/Mistral inside agent-safehouse sandbox
        vibe-unsafe      → runs Vibe/Mistral without sandboxing
        codex            → shows a warning (use codex-safe instead)
        codex-safe       → runs Codex inside agent-safehouse sandbox
        codex-unsafe     → runs Codex without sandboxing
        pi               → shows a warning (use pi-safe instead)
        pi-safe          → runs Pi (pi-coding-agent) inside agent-safehouse sandbox
        pi-unsafe        → runs Pi without sandboxing
        opencode         → shows a warning (use opencode-safe instead)
        opencode-safe    → runs OpenCode inside agent-safehouse sandbox
        opencode-unsafe  → runs OpenCode without sandboxing
        ds4              → shows a warning (use ds4-safe instead)
        ds4-safe         → runs DS4 chat inside agent-safehouse sandbox
        ds4-unsafe       → runs DS4 chat without sandboxing
        ds4-agent        → shows a warning (use ds4-agent-safe instead)
        ds4-agent-safe   → runs the DS4 agent inside agent-safehouse sandbox
        ds4-agent-unsafe → runs the DS4 agent without sandboxing

      DS4 is used from its checkout, not from PATH. If it is not at ~/src/ds4,
      configure it in ~/.zshrc BEFORE the 'source .../aliases.zsh' line:

        export DS4_HOME=~/src/ds4                 # checkout
        export DS4_MODELS=/Volumes/ssd/ds4-models # weights (default: $DS4_HOME/models)
        export DS4_CACHE=~/.ds4                   # config + KV cache

      JetBrains IDEs (IntelliJ, PhpStorm, …) — use claude-safe-intellij as the
      Claude command so IDE diffs and /ide work inside the sandbox:
        Claude Code plugin: set the plugin's Claude command to
                            claude-safe-intellij
        Agent panel (Air):  add a custom Claude agent with executable
                            claude-safe-intellij and disable the auto-discovered
                            one — otherwise Air runs plain `claude` UNSANDBOXED.

    EOS
  end

  test do
    assert_predicate share/"aliases.zsh", :exist?
    assert_predicate bin/"ds4-safe", :executable?
    assert_predicate bin/"claude-safe-intellij", :executable?
    assert_predicate share/"profiles/intellij.sb", :exist?
    assert_predicate bin/"ds4-agent-safe", :executable?
    assert_predicate bin/"pi-safe", :executable?
    assert_predicate share/"profiles/pi.sb", :exist?
    assert_predicate bin/"opencode-safe", :executable?
    assert_predicate share/"profiles/opencode.sb", :exist?
    # DS4 is optional — without a checkout, ds4-safe must fail with a clear hint.
    output = shell_output("DS4_HOME=#{testpath}/nonexistent #{bin}/ds4-safe 2>&1", 1)
    assert_match "DS4 executable not found", output

    # A bad port range must abort instead of producing a broken profile.
    output = shell_output("cd #{testpath} && HOME=#{testpath} #{bin}/claude-safe --allow-localhost=5-1 2>&1", 1)
    assert_match "invalid port range", output

    # Deny lists: a bad pattern must abort with file:line, not be applied blindly.
    (testpath/".claude-safe-deny").write("**/nope\n")
    output = shell_output("cd #{testpath} && HOME=#{testpath} #{bin}/claude-safe --show-deny 2>&1", 1)
    assert_match ".claude-safe-deny:1", output
    assert_match "unsupported pattern", output
  end
end
