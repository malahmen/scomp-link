#!/usr/bin/env bash
# description: Find processes that keep a CPU busy for no reason (rogue processes) and decide what happens to them
# Standalone export (export.sh): no extra setup deps — the engine needs only bash and /proc.
# -----------------------------------------------------------------------------
# restraining-bolt.sh — gum front-end for the restraining-bolt engine.
#
# scomp-link owns the interactive experience (this file): a scan you can act
# on, the allowlist, the autokill rules, the timer. The logic lives in the
# standalone restraining-bolt engine (its own repo): a gum-free, flag-driven
# CLI that runs from a systemd user timer or cron and sends the desktop
# notifications with Kill / Ignore buttons. This shim resolves the engine
# (local checkout → cache → clone) and drives it by flags — the astromech
# pattern.
#
# The engine owns the config and the lists (~/.config/restraining-bolt/); this
# file never reads or writes them, it asks the engine.
#
# Killing is the one thing here that cannot be undone, so:
#   - the question names the process and pid, and defaults to No;
#   - the process's start time is read when the list is shown and passed as
#     `kill --start`, so a pid the system gave to another process since is
#     refused by the engine, not killed;
#   - an autokill rule (kill without asking) is a separate, explicit step with
#     its own question, also defaulting to No.
#
# Engine resolution order:
#   1. $RESTRAINING_BOLT_DIR/restraining-bolt.sh          (explicit override)
#   2. ../../../restraining-bolt/restraining-bolt.sh      (sibling dev checkout)
#   3. ~/.cache/scomp-link/restraining-bolt/…             (cached clone; offers git pull)
#   4. git clone --depth 1 $RESTRAINING_BOLT_REPO         (first run)
#
# Sourced helpers (scripts/_common/):
#   ui.sh — header/info/success/warn/error_exit
# -----------------------------------------------------------------------------

if [[ "${BASH_VERSINFO[0]:-0}" -lt 4 ]]; then
    echo "[error] bash 4+ required (you have ${BASH_VERSION}). On macOS: brew install bash" >&2
    exit 1
fi

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# Vendor-aware: ../_common in the repo, or alongside this script when exported.
if [[ -d "${SCRIPT_DIR}/../_common" ]]; then
    COMMON_DIR="${SCRIPT_DIR}/../_common"   # scomp-link repo layout
else
    COMMON_DIR="${SCRIPT_DIR}"              # exported standalone: deps sit alongside
fi
# shellcheck source=../_common/ui.sh
source "${COMMON_DIR}/ui.sh"

command -v gum &>/dev/null || { echo "[error] gum is required. Run setup.sh first." >&2; exit 1; }
# The engine reads /proc: there is nothing to scan on macOS or under Termux's
# restricted /proc, and saying so here beats an empty list.
[[ -r /proc/self/stat ]] || error_exit "restraining-bolt needs Linux (/proc)."

RB_REPO="${RESTRAINING_BOLT_REPO:-https://github.com/malahmen/restraining-bolt.git}"
RB_CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/scomp-link/restraining-bolt"
ENGINE=""
REASONS=(dead-socket helper away long hot any)

trap 'echo ""; gum style --faint "Interrupted."; exit 0' INT TERM

# -----------------------------------------------------------------------------
# Resolve the engine (override → sibling → cache → clone).
# -----------------------------------------------------------------------------
resolve_engine() {
    if [[ -n "${RESTRAINING_BOLT_DIR:-}" && -f "${RESTRAINING_BOLT_DIR}/restraining-bolt.sh" ]]; then
        ENGINE="${RESTRAINING_BOLT_DIR}/restraining-bolt.sh"; info "Using restraining-bolt from \$RESTRAINING_BOLT_DIR: ${RESTRAINING_BOLT_DIR}"; return
    fi
    local sib="${SCRIPT_DIR}/../../../restraining-bolt/restraining-bolt.sh"
    if [[ -f "$sib" ]]; then
        ENGINE="$(cd "$(dirname "$sib")" && pwd)/restraining-bolt.sh"; info "Using local restraining-bolt checkout: $(dirname "$ENGINE")"; return
    fi
    if [[ -f "${RB_CACHE}/restraining-bolt.sh" ]]; then
        ENGINE="${RB_CACHE}/restraining-bolt.sh"; info "Using cached restraining-bolt: ${RB_CACHE}"
        if [[ -d "${RB_CACHE}/.git" ]] && command -v git &>/dev/null && gum confirm "Update restraining-bolt (git pull)?"; then
            gum spin --spinner dot --title "Updating restraining-bolt..." -- \
                git -C "$RB_CACHE" pull --ff-only || warn "Update failed; using the existing copy."
        fi
        return
    fi
    need_git "to fetch the restraining-bolt engine"
    gum confirm "restraining-bolt engine not found. Clone it from ${RB_REPO}?" \
        || error_exit "restraining-bolt engine is unavailable."
    mkdir -p "$(dirname "$RB_CACHE")"
    gum spin --spinner dot --title "Cloning restraining-bolt..." -- \
        git clone --depth 1 "$RB_REPO" "$RB_CACHE" \
        || error_exit "Failed to clone restraining-bolt from ${RB_REPO} (set \$RESTRAINING_BOLT_REPO to another copy)"
    ENGINE="${RB_CACHE}/restraining-bolt.sh"; success "restraining-bolt cloned to ${RB_CACHE}"
}

engine() { bash "$ENGINE" "$@"; }

# _ask <prompt> [gum flags] — 0 yes, 1 no, 2 cancelled. gum confirm exits 130
# on Esc / Ctrl-C, which a plain `gum confirm … && …` would read as "no".
_ask() {
    local rc=0
    gum confirm "$@" || rc=$?
    case "$rc" in
        0)   return 0 ;;
        130) return 2 ;;
        *)   return 1 ;;
    esac
}

# The engine's key<TAB>value output, readable on a terminal.
_kv() { sed $'s/\t/: /'; }

# Start time (clock ticks after boot, /proc/<pid>/stat field 22) — what the
# engine's `kill --start` compares, so the process shown is the one killed.
_start_of() {
    local line; { read -r line < "/proc/$1/stat"; } 2>/dev/null || return 1
    line="${line##*) }"
    local -a f; read -ra f <<< "$line"
    printf '%s' "${f[19]:-}"
}

# -----------------------------------------------------------------------------
# A list of flagged / busy processes, and what to do with one of them.
# Rows are the engine's: pid, cpu, busy for, reasons, name, command line.
# -----------------------------------------------------------------------------
_act_on_rows() {
    local rows="$1" pid cpu busy reasons comm cmd
    declare -A start=() name=()
    local items=()
    while IFS=$'\t' read -r pid cpu busy reasons comm cmd; do
        [[ "$pid" =~ ^[0-9]+$ ]] || continue
        start[$pid]="$(_start_of "$pid" || true)"
        name[$pid]="$comm"
        cpu="${cpu%\%}%"   # list printed it without the % before restraining-bolt #2
        gum style --foreground "$YELLOW" "  ${pid}  ${comm}  ${cpu} CPU, busy ${busy}: ${reasons}"
        gum style --faint "      ${cmd}"
        items+=("${pid} ${comm}")
    done <<< "$rows"
    (( ${#items[@]} )) || return 0
    echo ""

    local pick
    pick=$(gum choose "${items[@]}" "← back" --header "Act on which process?" || true)
    [[ -n "$pick" && "$pick" != "← back" ]] || return 0
    pid="${pick%% *}"; comm="${name[$pid]}"

    local choice
    choice=$(gum choose "Kill it" "Allow ${comm} (never flag it again)" "← back" \
        --header "${comm} (${pid}):" || true)
    case "$choice" in
        "Kill it")
            [[ -n "${start[$pid]}" ]] || { info "${comm} (${pid}) has already exited."; return 0; }
            gum style --faint "SIGTERM first; SIGKILL if it is still running after the grace period."
            _ask "Kill ${comm} (${pid})?" --default=false || { info "Not killed."; return 0; }
            engine kill --start "${start[$pid]}" "$pid" || warn "${comm} (${pid}) was not killed (see above)."
            ;;
        "Allow "*)
            engine allow add "$comm" || warn "Could not add ${comm} to the allowlist."
            ;;
    esac
}

# -----------------------------------------------------------------------------
# Actions
# -----------------------------------------------------------------------------
action_scan() {
    header "Restraining bolt — Scan now"
    local out err rc=0
    out="$(mktemp)"; err="$(mktemp)"
    # --instant: measure now and list everything busy (it cannot know for how
    # long); no state kept, no autokill, no notification.
    gum spin --spinner dot --title "Measuring CPU use for a few seconds..." -- \
        bash -c 'bash "$0" scan --instant --no-notify > "$1" 2> "$2"' "$ENGINE" "$out" "$err" || rc=$?
    local rows; rows="$(cat "$out")"; rm -f "$out"
    case "$rc" in
        0)  info "Nothing is busy right now." ;;
        10) _act_on_rows "$rows" ;;
        *)  sed -nE 's/^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]+Z //; /\[(warn|error)\]/p' "$err"
            warn "The scan failed (the engine exited ${rc})." ;;
    esac
    rm -f "$err"
}

action_flagged() {
    header "Restraining bolt — Flagged by the last scan"
    local rows; rows="$(engine list 2>/dev/null || true)"
    if [[ -z "$rows" ]]; then
        info "Nothing flagged is still running."
        gum style --faint "Flags come from the timer's scans (Timer, in the menu); Scan now does not keep any."
        return 0
    fi
    _act_on_rows "$rows"
}

action_allowlist() {
    while true; do
        header "Restraining bolt — Allowlist"
        gum style --faint "Never flagged: a glob on the process name (mangosd) or its command line (*LM Studio*)."
        local items=() line
        while IFS= read -r line; do [[ -n "$line" ]] && items+=("$line"); done < <(engine allow list 2>/dev/null)
        if (( ${#items[@]} )); then printf '  • %s\n' "${items[@]}"; else gum style --faint "  (empty)"; fi
        case "$(gum choose "Add a pattern" "Remove patterns" "← back" --header "Allowlist:" || true)" in
            "Add a pattern")
                local pat
                pat=$(gum input --placeholder "mangosd" --width 60 --header "Name or command-line pattern to allow:") || continue
                [[ -n "${pat// /}" ]] || continue
                engine allow add "$pat" || warn "Could not add it."
                ;;
            "Remove patterns")
                (( ${#items[@]} )) || { warn "The allowlist is empty."; continue; }
                local out picked=() p
                out=$(printf '%s\n' "${items[@]}" | gum choose --no-limit \
                    --header "Patterns to REMOVE (space toggles):") || continue
                [[ -n "$out" ]] || continue
                mapfile -t picked <<< "$out"
                for p in "${picked[@]}"; do engine allow remove "$p" || warn "Could not remove ${p}."; done
                ;;
            *) return 0 ;;
        esac
    done
}

action_autokill() {
    while true; do
        header "Restraining bolt — Autokill rules"
        gum style --faint \
            "A process flagged for the rule's reason AND matching its pattern is killed without asking." \
            "Everything else only gets a notification. With no rules, nothing is ever killed by itself."
        local items=() line
        while IFS= read -r line; do [[ -n "$line" ]] && items+=("$line"); done < <(engine autokill list 2>/dev/null)
        if (( ${#items[@]} )); then printf '  • %s\n' "${items[@]}"; else gum style --faint "  (none)"; fi
        case "$(gum choose "Add a rule" "Remove rules" "← back" --header "Autokill rules:" || true)" in
            "Add a rule")
                local reason pat
                reason=$(gum choose "${REASONS[@]}" --header "Kill without asking when flagged for:") || continue
                [[ -n "$reason" ]] || continue
                pat=$(gum input --placeholder "*kio_ftp.so*" --width 60 \
                    --header "...and the name or command line matches:") || continue
                [[ -n "${pat// /}" ]] || continue
                _ask "Kill any process flagged for ${reason} that matches ${pat}, without asking?" --default=false \
                    || { info "No rule added."; continue; }
                engine autokill add "$reason" "$pat" || warn "Could not add the rule."
                ;;
            "Remove rules")
                (( ${#items[@]} )) || { warn "There are no rules."; continue; }
                local out picked=() r
                out=$(printf '%s\n' "${items[@]}" | gum choose --no-limit \
                    --header "Rules to REMOVE (space toggles):") || continue
                [[ -n "$out" ]] || continue
                mapfile -t picked <<< "$out"
                # A rule is "<reason> <pattern>"; the pattern may hold spaces.
                for r in "${picked[@]}"; do engine autokill remove "${r%% *}" "${r#* }" || warn "Could not remove ${r}."; done
                ;;
            *) return 0 ;;
        esac
    done
}

action_timer() {
    header "Restraining bolt — Timer"
    local timer
    timer="$(engine status 2>/dev/null | sed -n $'s/^timer\t//p')"
    info "Timer: ${timer:-unknown}"
    gum style --faint \
        "The timer runs a scan every few minutes. Flagged processes get a desktop notification" \
        "with Kill and Ignore buttons; only autokill rules kill anything by themselves."
    local items=("Install or change the timer")
    [[ "$timer" == *installed* && "$timer" != "not installed" ]] && items+=("Remove the timer")
    items+=("Show a crontab line instead" "← back")
    case "$(gum choose "${items[@]}" --header "Timer:" || true)" in
        "Install or change the timer")
            local every
            every=$(gum choose 2min 5min 10min 15min --header "Scan every:") || return 0
            [[ -n "$every" ]] || return 0
            engine install-timer --every "$every" || warn "Could not install the timer."
            ;;
        "Remove the timer")
            _ask "Remove the timer? Nothing will scan until it is installed again." || { info "Kept."; return 0; }
            engine remove-timer || warn "Could not remove the timer."
            ;;
        "Show a crontab line instead")
            gum style --faint "Add this with crontab -e (it names the session bus, which cron does not have):"
            engine cron-line || true
            ;;
    esac
}

action_log() {
    header "Restraining bolt — Events"
    local out; out="$(engine log 30 2>/dev/null || true)"
    if [[ -n "$out" ]]; then printf '%s\n' "$out"; else info "No events yet."; fi
}

action_status() {
    header "Restraining bolt — Status"
    engine status | _kv || true
}

# -----------------------------------------------------------------------------
main() {
    resolve_engine
    gum style --foreground "$CYAN" --border-foreground "$CYAN" --border double \
        --align center --width 60 --margin "1 2" --padding "1 4" \
        "Restraining Bolt" "Rogue processes: find them, then decide"
    while true; do
        case "$(gum choose "Scan now" "Flagged by the last scan" "Allowlist" "Autokill rules" \
                "Timer" "Events" "Status" "Quit" --header "What would you like to do?" || true)" in
            "Scan now")                 action_scan ;;
            "Flagged by the last scan") action_flagged ;;
            "Allowlist")                action_allowlist ;;
            "Autokill rules")           action_autokill ;;
            "Timer")                    action_timer ;;
            "Events")                   action_log ;;
            "Status")                   action_status ;;
            "Quit"|"")                  gum style --faint "Bye."; exit 0 ;;
        esac
        echo ""
    done
}

main "$@"
