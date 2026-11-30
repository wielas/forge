#!/usr/bin/env bash
# =============================================================================
# forge profiles bootstrap — create AND fully configure the five forge-* Hermes
# profiles, reproducibly, from this file alone.
#
# A Hermes profile is a separate HERMES_HOME directory (<root>/profiles/<name>)
# with its own config.yaml, .env, SOUL.md, skills, memory and cron. It is NOT an
# entry in a `profiles:` block — see hermes/config-examples.yaml.
#
# TOTAL, not partial. This script writes every key the runtime depends on and
# then READS EACH ONE BACK, failing if the readback disagrees. That is the whole
# point: a system whose live configuration cannot be rebuilt from version
# control is not self-upgrading, it is hand-tuned with documentation attached.
# Nothing here is "paste this yourself".
#
# Idempotent: safe to re-run. config.yaml is rewritten from the template below
# every time, so drift is corrected rather than accumulated. Hand edits to a
# forge-* config.yaml will be overwritten — change this file instead.
#
#   ./hermes/profiles-bootstrap.sh [--dry-run]
#   FORGE_PROFILES_ONLY="forge-gate" ./hermes/profiles-bootstrap.sh     only the named profiles
#
# Rebuild-from-scratch test (this is the F7 assertion — run it after any edit):
#   HERMES_HOME=/tmp/scratch-hermes ./hermes/profiles-bootstrap.sh
#   diff <(cat /tmp/scratch-hermes/profiles/forge-codex-lane/config.yaml) \
#        <(cat ~/.hermes/profiles/forge-codex-lane/config.yaml)
#
# WHY least privilege: the dispatcher spawns these unattended. A profile with no
# terminal tool cannot implement, cannot push, and cannot spend, no matter what a
# card body talks it into.
# =============================================================================
set -euo pipefail
DRY=0; [ "${1:-}" = "--dry-run" ] && DRY=1
HERE="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"
FORGE_DIR="$(cd "$HERE/.." && pwd)"

# The profile root. Hermes resolves <root>/profiles/<name>; pointing HERMES_HOME
# at a scratch directory outside ~/.hermes makes that scratch dir the root, which
# is how the rebuild test above works.
HERMES_ROOT="${HERMES_HOME:-$HOME/.hermes}"

run() {
  if [ "$DRY" = 1 ]; then
    printf '  + '; printf '%q ' "$@"; printf '\n'
  else
    "$@"
  fi
}

# Model pins. The values are NOT here: they live once, in
# `scripts/model-pins.sh`, together with the provenance of each (ADR-0018).
# They used to be stated here and in three prose places, each reconciled by its
# own `sed` in `scripts/verify.sh` — so a bump was a four-file hand-edit and a
# reworded copy made its reader extract nothing, which is F65's blind-not-red
# shape. That file is SOURCED, never parsed; do not reintroduce a literal model
# id below, `cli/model-pin-documented` fails if one appears.
#
# The operator overrides are unchanged and still win over the checked-in pin.
# Guarded the way `scripts/prejudge.sh` and `scripts/roadmap-check.sh` guard
# `touches-exempt.sh`: under `set -u` an unsourced file dies later, part-way
# through writing profiles, instead of here with the path named.
# shellcheck source=../scripts/model-pins.sh
MODEL_PINS_FILE="$FORGE_DIR/scripts/model-pins.sh"
[ -r "$MODEL_PINS_FILE" ] || {
  echo "profiles-bootstrap: missing $MODEL_PINS_FILE — the model pins have one definition and this is it" >&2
  exit 1; }
. "$MODEL_PINS_FILE"
[ -n "${FORGE_PIN_ROUTER:-}" ] && [ -n "${FORGE_PIN_DRIVER:-}" ] || {
  echo "profiles-bootstrap: $MODEL_PINS_FILE defined no FORGE_PIN_ROUTER/FORGE_PIN_DRIVER" >&2
  exit 1; }
[ -n "${FORGE_PIN_OVERSEER:-}" ] && [ -n "${FORGE_PIN_OVERSEER_PROVIDER:-}" ] || {
  echo "profiles-bootstrap: $MODEL_PINS_FILE defined no FORGE_PIN_OVERSEER/FORGE_PIN_OVERSEER_PROVIDER" >&2
  exit 1; }
MODEL_ROUTER="${FORGE_MODEL_ROUTER:-$FORGE_PIN_ROUTER}"  # orchestrator: decomposition quality matters
MODEL_OVERSEER="${FORGE_MODEL_OVERSEER:-$FORGE_PIN_OVERSEER}"  # overseer: gates only, never a chunk (MS3)
PROVIDER_OVERSEER="${FORGE_PROVIDER_OVERSEER:-$FORGE_PIN_OVERSEER_PROVIDER}"
MODEL_DRIVER="${FORGE_MODEL_DRIVER:-$FORGE_PIN_DRIVER}"  # lane + prejudge + digest: shell driver only

# `codex exec` and `make check` run SYNCHRONOUSLY inside a worker. The 180s
# stock default kills the lane at `make check` — after the code is written and
# before it is verified, the most expensive possible place to fail.
TERMINAL_TIMEOUT=1800

# Which forge skills each profile may load. Everything else in skills/ is
# DISABLED for that profile.
#
# WHY: external_dirs exposes the whole skills/ tree, so all eight ceremonies were
# live in every profile — including start-chunk (which branches) and end-chunk
# (which pushes and opens a PR), both of which duplicate what forge-lane already
# does and collide with the Hermes worker lifecycle. Auto-invocation in the wrong
# layer branches, pushes, or completes twice.
#
# The control is Hermes-side on purpose. `disable-model-invocation` is a
# Claude-Code-only frontmatter key and ADR-0002 commits the portable skill core
# to `name` + `description` only; using it would break a recorded decision to fix
# a Hermes problem. `skills.disabled` is a per-profile YAML list read by
# hermes_cli/skills_config.py, and card-level `--skill forge-lane` force-loading
# is the second half of the same mechanism.
#
# The interactive ceremonies (scope, architect, start-chunk, end-chunk, judge,
# retro) belong to Claude Code reading this repo directly — not to any unattended
# profile.
skills_allowed_for() {  # $1=profile -> space-separated skill names, or empty
  case "$1" in
    forge-codex-lane)   echo "forge-lane";;
    forge-orchestrator) echo "roadmap";;
    *)                  echo "";;
  esac
}

# name | description (feeds kanban orchestrator routing) | core toolsets
#
# TOOLSET NAMES ARE NOT FREE TEXT. Every entry must be a real toolset — check
# with `python -c 'import toolsets; print(toolsets.get_toolset_names())'` in the
# hermes venv. An unknown name resolves to ZERO tools, silently: `toolsets:
# [forge]` with a `custom_toolsets:` block gave all four profiles no tools at
# all on 0.19.0, because nothing in the code reads `custom_toolsets` (it is
# documented in website/docs/reference/toolsets-reference.md but unimplemented).
# `messaging` is likewise not a toolset; the gateway platforms carry those tools.
PROFILES=(
  "forge-orchestrator|Routes forge work: decomposes chunks, links dependencies, assigns lanes. Never implements.|kanban,memory,skills"
  "forge-codex-lane|Implements one chunk contract by driving codex exec in a git worktree, verifies make check, opens the PR.|terminal,file,kanban,memory,skills"
  "forge-verifier|Verifies one chunk PR on its own card: deterministic gate, make check on the merged tree, then recommend or request changes. Never edits code, never creates cards.|terminal,kanban,memory,skills"
  "forge-digest|Reads the forge boards and sends one short daily status message. Read-only.|kanban,memory"
  "forge-overseer|Judges milestone gates, exceptions and triage by running three scripts. Gate-only: never implements, reviews or runs a chunk.|terminal,memory,skills"
  "forge-gate|The paired gateway: a dedicated Telegram bot that explains /accept, /redirect and /park. It has no tools at all and never acts.|"
)
# forge-gate carries NO tools at all (owner ruling, 2026-11-11): `toolsets: []` for its own runs and
# `platform_toolsets.telegram: []` for the bot, which Hermes reads as "none" (hermes_cli/tools_config.py
# _get_platform_tools: an explicit empty list is authoritative). Its bot is the only one that answers the gate
# verbs (hermes/plugins/forge-gateway), and a bot that cannot call a tool cannot turn a verb that arrives as text
# into a board write. It is bound to its own Telegram bot by the profile's .env (TELEGRAM_BOT_TOKEN and
# TELEGRAM_ALLOWED_USERS), which this script NEVER writes: the multiplexed gateway reads a profile's credentials
# from its own scope (gateway/run_adapters.py _start_one_profile_adapters). It is asserted by verify
# gateway/forge-gate-profile-has-no-tools and, on the host, by the preflight.
gate_profile() {  # $1=profile -> succeeds for the paired-gateway profile
  [ "$1" = forge-gate ]
}
# forge-overseer carries NO `kanban` toolset, deliberately (decision 13, 2026-11-09). Hermes registers
# kanban_* for a dispatcher-spawned worker, "else the profile toolset decides" (tools/kanban_tools.py
# check_fn), and the overseer is never dispatched: an operator or the gateway invokes it, unfenced. With the
# toolset it would hold in-process kanban_create / _comment / _complete / _unblock, outside the fence a
# worker's terminal sits behind. It reads the board through scripts/triage.sh and checkpoint.sh in its
# terminal (the `hermes kanban` CLI, not a tool), and those programs, which an operator applies, write it.
# Asserted by verify overseer/profile-has-no-kanban-toolset and, on the host, by the preflight.

# Keys this script owns end to end. Every one is written by write_config and
# then verified by verify_config — if you add a key to the template, add it
# here or it is not actually guaranteed.
VERIFIED_KEYS=(model.default model.provider toolsets skills.external_dirs skills.disabled skills.write_approval terminal.timeout hooks.pre_tool_call)
GATE_VERIFIED_KEYS=(model.default toolsets platform_toolsets.telegram plugins.enabled unauthorized_dm_behavior skills.disabled skills.write_approval)

# THE DRIVER-CALL HOOK (P34). The two profiles whose programs name a terminal call
# (lane.sh, prejudge-review.sh) get a `pre_tool_call` shell hook that rewrites the driver's
# retyped kanban_request_review / _block / _request_changes / _complete to the call the program
# recorded (~/.forge/repo/scripts/driver-call-hook.sh, whose header holds the policy). The command is the
# literal ~/.forge/repo form: a bare relative path cannot resolve from a worker's worktree, and
# Hermes expands the `~` itself. Deliberately NO fail_closed: a hook fault must leave the driver
# its own arguments, never a card stuck `running`. Dispatched workers pass --accept-hooks, which
# records the first-use consent. The reviewer the lane names is in the record, not here, so
# FORGE_LANE_REVIEWER needs no counterpart in this file.
HOOK_MATCHER='kanban_request_review|kanban_block|kanban_request_changes|kanban_complete'
HOOK_COMMAND='~/.forge/repo/scripts/driver-call-hook.sh'
HOOK_TIMEOUT=20
hook_profile() {  # $1=profile -> succeeds when it carries the hook
  case "$1" in forge-codex-lane|forge-verifier) return 0;; *) return 1;; esac
}

# `hermes config set` provably cannot write a YAML list — it stores it as a
# quoted string and the value is then silently ignored (see
# docs/hermes-field-notes.md). So the file is the interface, not the CLI.
write_config() {  # $1=name $2=model $3=comma-separated toolsets $4=dest $5=provider (optional)
  local name="$1" model="$2" tools="$3" dest="$4" provider="${5:-}"
  {
    echo "# GENERATED by hermes/profiles-bootstrap.sh — do not hand-edit."
    echo "# Profile: $name. Edit the script and re-run; this file is overwritten."
    echo "model:"
    echo "  default: $model"
    [ -z "$provider" ] || echo "  provider: $provider"
    if [ -z "$tools" ]; then echo "toolsets: []"; else
      echo "toolsets:"
      printf '  - %s\n' ${tools//,/ }
    fi
    if gate_profile "$name"; then
      echo "# The bot of this profile has no tools. An explicit empty list is authoritative (it is not 'unset')."
      echo "platform_toolsets:"
      echo "  telegram: []"
      echo "# Only this profile's bot answers the gate verbs. A stranger who messages it is ignored, not paired."
      echo "plugins:"
      echo "  enabled:"
      echo "    - forge-gateway"
      echo "unauthorized_dm_behavior: ignore"
    fi
    echo "skills:"
    echo "  # ADR-0013: Hermes cannot disable skill_manage separately from"
    echo "  # the skills toolset. Profiles retaining it may stage a skill edit,"
    echo "  # but write approval prevents it taking effect unattended."
    echo "  write_approval: true"
    if ! gate_profile "$name"; then   # forge-gate has no skills toolset, so it is shown no skill directory either
      echo "  # Forge methodology skills stay in git and are read from the"
      echo "  # checkout. The curator never touches external-dir skills, so"
      echo "  # nothing drifts out of version control."
      echo "  external_dirs:"
      echo "    - $FORGE_DIR/skills"
    fi
    echo "  # Scoped per profile: everything this profile is not documented to"
    echo "  # run is disabled, so nothing auto-invokes in the wrong layer."
    echo "  disabled:"
    printf '    - %s\n' $(disabled_skills_for "$name")
    if ! gate_profile "$name"; then
      echo "terminal:"
      echo "  timeout: $TERMINAL_TIMEOUT"
    fi
    if hook_profile "$name"; then
      echo "# P34: make the driver's terminal call the one its program recorded. No fail_closed."
      echo "hooks:"
      echo "  pre_tool_call:"
      echo "    - matcher: \"$HOOK_MATCHER\""
      echo "      command: \"$HOOK_COMMAND\""
      echo "      timeout: $HOOK_TIMEOUT"
    fi
  } > "$dest"
}

# Every skill in the repo minus the ones this profile may load. Derived from the
# checkout rather than hardcoded, so a new skill is disabled-by-default
# everywhere instead of silently going live in all four profiles.
disabled_skills_for() {  # $1=profile
  local allowed=" $(skills_allowed_for "$1") " s
  for s in $(cd "$FORGE_DIR/skills" && ls -d */ 2>/dev/null | tr -d '/'); do
    case "$allowed" in *" $s "*) ;; *) echo "$s";; esac
  done
}

# Read back through the CLI, not the file, so we verify what the RUNTIME sees.
#
# STDOUT IS THE VALUE; STDERR IS COMMENTARY. This used to capture `2>&1` for
# every key, which made the CLI's diagnostics part of the value being compared.
# Hermes 0.21.5 prints
#
#   ⚠ 'skills.disabled' is not a recognized config key — Hermes may not read it
#
# on stderr from `hermes_cli/config.py`'s key registry, and the key IS still
# read at runtime (`agent/skill_utils.py:308`, `tools/skills_tool.py:168`;
# `config/lane-skill-scope` passes live against it). So all four profiles failed
# readback with got and want identical apart from that line, and every bootstrap
# ended in the FATAL below on a run that had written every SOUL and config
# correctly — a FATAL the operator has to learn to ignore, which is the state in
# which a real one stops being read (epic P6, operator run 2026-09-26).
#
# The fail-closed property is unchanged and does not rest on stderr: a wrong
# value is wrong on stdout, and a CLI that dies without printing one leaves
# `got` empty, which matches no `want` here. Stderr is surfaced rather than
# discarded — a diagnostic nobody sees is the other half of the same failure —
# but it is never compared.
cfg_get() {  # $1=profile $2=key -> the value on stdout; stderr surfaced, never compared
  local err out
  err="$(mktemp "${TMPDIR:-/tmp}/forge-cfgget.XXXXXX")"
  out="$(hermes -p "$1" config get "$2" --json 2>"$err")" || true
  [ -s "$err" ] && sed "s|^|  note ($1 $2): |" "$err" >&2
  rm -f "$err"
  # Structured output survives YAML indentation and line-wrapping changes.
  printf '%s\n' "$out" | jq -Scr 'if . == null then empty else . end'
}

verify_config() {  # $1=name $2=model $3=comma-separated toolsets $4=provider (optional)
  local name="$1" model="$2" tools="$3" provider="${4:-}" got want rc=0
  got=$(cfg_get "$name" model.default)
  [ "$got" = "$model" ] || { echo "  FAIL model.default: got '$got' want '$model'" >&2; rc=1; }
  if [ -n "$provider" ]; then
    got=$(cfg_get "$name" model.provider)
    [ "$got" = "$provider" ] || { echo "  FAIL model.provider: got '$got' want '$provider'" >&2; rc=1; }
  fi

  if [ -z "$tools" ]; then want='[]'; else want=$(jq -cn --args '$ARGS.positional' ${tools//,/ }); fi
  got=$(cfg_get "$name" toolsets)
  [ "$got" = "$want" ] || { echo "  FAIL toolsets: got '$got' want '$want'" >&2; rc=1; }

  if gate_profile "$name"; then
    # The paired gateway's bot has no tools, answers the gate verbs and ignores strangers.
    got=$(cfg_get "$name" platform_toolsets.telegram)
    [ "$got" = "[]" ] || { echo "  FAIL platform_toolsets.telegram: got '$got' want '[]'" >&2; rc=1; }
    got=$(cfg_get "$name" plugins.enabled)
    [ "$got" = '["forge-gateway"]' ] || { echo "  FAIL plugins.enabled: got '$got' want '[\"forge-gateway\"]'" >&2; rc=1; }
    got=$(cfg_get "$name" unauthorized_dm_behavior)
    [ "$got" = "ignore" ] || { echo "  FAIL unauthorized_dm_behavior: got '$got' want 'ignore'" >&2; rc=1; }
  else
  got=$(cfg_get "$name" skills.external_dirs)
  [ "$got" = "$(jq -cn --arg p "$FORGE_DIR/skills" '[$p]')" ] || { echo "  FAIL skills.external_dirs: got '$got'" >&2; rc=1; }
  fi

  want=$(jq -cn --args '$ARGS.positional' $(disabled_skills_for "$name"))
  got=$(cfg_get "$name" skills.disabled)
  [ "$got" = "$want" ] || { echo "  FAIL skills.disabled: got '$got' want '$want'" >&2; rc=1; }

  got=$(cfg_get "$name" skills.write_approval)
  [ "$got" = "true" ] || { echo "  FAIL skills.write_approval: got '$got' want 'true'" >&2; rc=1; }

  if ! gate_profile "$name"; then
    got=$(cfg_get "$name" terminal.timeout)
    [ "$got" = "$TERMINAL_TIMEOUT" ] || { echo "  FAIL terminal.timeout: got '$got' want '$TERMINAL_TIMEOUT'" >&2; rc=1; }
  fi

  # The hook block is read back whole, so a changed matcher, command or timeout is as visible as a
  # missing one — and a profile that must NOT carry it is checked too.
  got=$(cfg_get "$name" hooks.pre_tool_call)
  if hook_profile "$name"; then
    want=$(jq -Scn --arg matcher "$HOOK_MATCHER" --arg command "$HOOK_COMMAND" --argjson timeout "$HOOK_TIMEOUT" \
      '[{matcher:$matcher,command:$command,timeout:$timeout}]')
    [ "$got" = "$want" ] || { echo "  FAIL hooks.pre_tool_call: got '$got' want '$want'" >&2; rc=1; }
  else
    [ -z "$got" ] || { echo "  FAIL hooks.pre_tool_call: '$name' must carry no hook, got '$got'" >&2; rc=1; }
  fi

  return $rc
}

failed=0
for spec in "${PROFILES[@]}"; do
  IFS='|' read -r name desc tools <<< "$spec"
  # FORGE_PROFILES_ONLY="forge-gate" (space-separated names) writes only those: to add one profile to a live root without
  # touching the others, and for the verify cases, which bootstrap a single profile into a scratch root.
  case " ${FORGE_PROFILES_ONLY:-} " in "  ") ;; *" $name "*) ;; *) continue;; esac
  echo "── $name"

  provider=""
  case "$name" in
    forge-orchestrator) model="$MODEL_ROUTER";;
    forge-overseer)     model="$MODEL_OVERSEER"; provider="$PROVIDER_OVERSEER";;
    *)                  model="$MODEL_DRIVER";;
  esac

  if [ -d "$HERMES_ROOT/profiles/$name" ]; then
    echo "  exists, skipping create"
  else
    if gate_profile "$name"; then
      # No wrapper script in ~/.local/bin and no bundled skills: nothing for this profile to run or to be shown.
      run hermes profile create "$name" --no-alias --no-skills --description "$desc"
    else
      run hermes profile create "$name" --description "$desc"
    fi
  fi

  # SOUL.md is the profile's identity slot. Rewriting it is safe and idempotent;
  # it takes effect on the profile's next session.
  soul="$HERE/profiles/$name.SOUL.md"
  dest="$HERMES_ROOT/profiles/$name/SOUL.md"
  if [ -f "$soul" ]; then
    if [ "$DRY" = 1 ]; then echo "  + cp $soul -> $dest"; else cp "$soul" "$dest"; fi
  else
    echo "  WARN no SOUL file at $soul"
  fi

  # A PROFILE-LOCAL SKILL THAT SHADOWS ONE HERMES FORCE-LOADS. The dispatcher adds `sdlc-review` to
  # EVERY review claim (kanban_db_dispatch.py: `if lane == "review": claimed.skills += ["sdlc-review"]`),
  # and the bundled skill tells a reviewer to read the diff and `kanban_complete` on approve — the
  # opposite of forge-verifier's SOUL. It cannot be disabled (with forge-lane already disabled for the
  # verifier, both preloads would be missing and `finalize_preloaded_skills` raises: every verifier
  # spawn would crash). A skill in the PROFILE's own skills dir wins over the bundled sync and over
  # external dirs, and Hermes's manifest sync leaves a user-customised copy alone (measured, S6d F6);
  # so the shim is written over the bundled copy's path. Identity only, no methodology (ADR-0010/L3).
  shim="$HERE/profiles/$name.sdlc-review.SKILL.md"
  shim_dest="$HERMES_ROOT/profiles/$name/skills/devops/sdlc-review/SKILL.md"
  if [ -f "$shim" ]; then
    if [ "$DRY" = 1 ]; then echo "  + cp $shim -> $shim_dest"
    else mkdir -p "$(dirname "$shim_dest")" && cp "$shim" "$shim_dest" && echo "  wrote $shim_dest"; fi
  fi

  # The gate verbs' plugin is installed INTO forge-gate's own plugins directory: plugins are per profile (a manager is
  # keyed by the profile's home, hermes_cli/plugins.py get_plugin_manager), and enabling is the config below.
  if gate_profile "$name"; then
    plug_dest="$HERMES_ROOT/profiles/$name/plugins/forge-gateway"
    run mkdir -p "$(dirname "$plug_dest")"
    run ln -sfn "$FORGE_DIR/hermes/plugins/forge-gateway" "$plug_dest"
    [ "$DRY" = 1 ] || { [ -L "$plug_dest" ] && [ "$(readlink "$plug_dest")" = "$FORGE_DIR/hermes/plugins/forge-gateway" ] \
      && echo "  linked $plug_dest" || { echo "  FAIL the plugin link $plug_dest" >&2; failed=1; }; }
  fi

  cfg="$HERMES_ROOT/profiles/$name/config.yaml"
  if [ "$DRY" = 1 ]; then
    echo "  + write $cfg :"
    write_config "$name" "$model" "$tools" /dev/stdout "$provider" | sed 's/^/      /'
    if gate_profile "$name"; then echo "  + then read back and require: ${GATE_VERIFIED_KEYS[*]}"; else echo "  + then read back and require: ${VERIFIED_KEYS[*]}"; fi
  else
    write_config "$name" "$model" "$tools" "$cfg" "$provider"
    echo "  wrote $cfg"
    if verify_config "$name" "$model" "$tools" "$provider"; then
      if gate_profile "$name"; then echo "  verified: ${GATE_VERIFIED_KEYS[*]}"; else echo "  verified: ${VERIFIED_KEYS[*]}"; fi
    else
      echo "  READBACK FAILED for $name" >&2
      failed=1
    fi
  fi
done

if [ "$failed" != 0 ]; then
  echo >&2
  echo "FATAL: at least one profile's config did not read back as written." >&2
  echo "       The runtime is NOT in the state this script describes." >&2
  exit 1
fi

cat <<'EOF'

── verify
  hermes profile list
  hermes kanban assignees          # every forge-* name must appear here BEFORE
                                   # any card is assigned to it. An unknown
                                   # assignee is NOT an error: the card sits in
                                   # `ready` forever with a skipped_nonspawnable
                                   # event, and only surfaces ~30 min later in
                                   # `hermes kanban diagnostics` as stranded.

── the lane profiles also need, in ~/.hermes/.env (the gateway injects it):
  CLAUDE_CODE_OAUTH_TOKEN=...      # subscription auth, keychain-independent
  GH_TOKEN=...                     # only if `gh auth login` state is not inherited
  (secrets are the one thing this script deliberately does NOT write)

── forge-gate is a DEDICATED Telegram bot (owner ruling, 2026-11-11). This script writes its config and links its plugin and
   NEVER its secrets. Create the bot with @BotFather, then put its token and your numeric Telegram user id in the
   PROFILE's own env file (the multiplexed gateway reads a profile's credentials from there, and refuses a token that
   another profile also uses):
     ~/.hermes/profiles/forge-gate/.env     TELEGRAM_BOT_TOKEN=...   TELEGRAM_ALLOWED_USERS=<your id>
   Then `hermes gateway restart`. See docs/hermes-field-notes.md (The paired gateway) for the exact steps.

── and in the DEFAULT profile's config.yaml (see hermes/config-examples.yaml):
  approvals.mode: smart            # `manual` hangs an unattended worker forever
EOF
