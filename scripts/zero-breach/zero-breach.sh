#!/usr/bin/env bash
# description: Check this device for traces of known mercenary spyware (Pegasus, Predator, Graphite…) — front-end for Zero Breach Toolkit
# termux: scans a desktop's browsers, files and system settings; check a phone's backup from a computer instead
# export-setup: git python3
# -----------------------------------------------------------------------------
# zero-breach.sh — gum front-end for Zero Breach Toolkit
# (https://github.com/interplains/Zero-Breach-Toolkit, Apache-2.0).
#
# The toolkit is a third-party engine: a read-only, offline Python scanner with
# a flag-driven CLI, a JSON report and documented exit codes. This file only
# fetches a pinned release, collects choices with gum, runs the engine by flags
# and summarises the JSON report. Nothing in the engine is changed. The menus
# follow the toolkit's window ("More checks": Check something you received /
# Around you / Look closer / Put it together, and the Live connections tab).
#
# Engine resolution order:
#   1. $ZERO_BREACH_DIR/scan/zero-breach-toolkit.py   (a checkout you control; no pin)
#   2. <cache>/scomp-link/zero-breach-toolkit         (clone of the pinned tag $ZBT_REF)
#   3. git clone --depth 1 --branch $ZBT_REF          (first run, asks first)
#
# Symlinked home folders. The engine refuses to read any path that passes
# through a symlink, and it builds every path from $HOME. Where /home is a
# link (Fedora Atomic / Silverblue / Kinoite / Bazzite: /home -> var/home) that
# made --update fail and made a scan skip every browser profile, shell history
# and autostart entry - reported as gaps, finished in a second. So the engine
# runs with HOME, XDG_CACHE_HOME and every path we pass resolved to the real
# folder (pwd -P). The engine's own guard stays as it is.
# -----------------------------------------------------------------------------

if [[ "${BASH_VERSINFO[0]:-0}" -lt 4 ]]; then
    echo "[error] bash 4+ required (you have ${BASH_VERSION}). On macOS: brew install bash" >&2
    exit 1
fi

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# Shared helpers: ../_common in the repo, or alongside this script when exported.
if [[ -d "${SCRIPT_DIR}/../_common" ]]; then
    COMMON_DIR="${SCRIPT_DIR}/../_common"   # scomp-link repo layout
else
    COMMON_DIR="${SCRIPT_DIR}"              # exported standalone: deps sit alongside
fi
# shellcheck source=../_common/ui.sh
source "${COMMON_DIR}/ui.sh"
# shellcheck source=../_common/deps.sh
source "${COMMON_DIR}/deps.sh"

command -v gum &>/dev/null || { echo "[error] gum is required. Run setup.sh first." >&2; exit 1; }

# The pinned release. Bump it in a reviewed change, not at run time: the point
# of pinning is that the code that reads your browsers is code someone read.
ZBT_REPO="${ZBT_REPO:-https://github.com/interplains/Zero-Breach-Toolkit.git}"
ZBT_REF="${ZBT_REF:-v3.0.4}"

# _real_dir <dir> - the folder with every symlink resolved; creates it first.
_real_dir() { mkdir -p "$1" && (cd "$1" && pwd -P); }

REAL_HOME="$(cd "$HOME" && pwd -P)"
REAL_CACHE="$(_real_dir "${XDG_CACHE_HOME:-$REAL_HOME/.cache}")"
REAL_STATE="$(_real_dir "${XDG_STATE_HOME:-$REAL_HOME/.local/state}")"
ZBT_CACHE="${REAL_CACHE}/scomp-link/zero-breach-toolkit"
# A private Python for the one optional library (bleak, for the Bluetooth
# tracker check). The engine runs with -I, which hides `pip install --user`
# packages, so the toolkit's own offer to install bleak would not stick.
ZBT_VENV="${REAL_CACHE}/scomp-link/zero-breach-venv"
# The engine's own default location (with the base resolved), so a copy the
# release binary downloaded is the one these scans use.
IND_CACHE="${REAL_CACHE}/zero-breach-triage/indicators"
REPORT_DIR="${REAL_STATE}/scomp-link/zero-breach/reports"
ENGINE=""
PY=python3

trap 'echo ""; gum style --faint "Interrupted."; exit 0' INT TERM

# --- engine -------------------------------------------------------------------

_ensure_python() {
    command -v python3 &>/dev/null || _ensure_pkg python3 python3 python3 python
    python3 -c 'import sys; sys.exit(sys.version_info < (3, 8))' \
        || error_exit "Zero Breach Toolkit needs Python 3.8 or newer (found $(python3 -V 2>&1))."
    [[ -x "${ZBT_VENV}/bin/python3" ]] && PY="${ZBT_VENV}/bin/python3"
    return 0
}

# _checkout_ref <dir> - the tag the clone is on, or "" (detached elsewhere, not a clone).
_checkout_ref() { git -C "$1" describe --tags --exact-match 2>/dev/null || true; }

resolve_engine() {
    if [[ -n "${ZERO_BREACH_DIR:-}" ]]; then
        [[ -f "${ZERO_BREACH_DIR}/scan/zero-breach-toolkit.py" ]] \
            || error_exit "\$ZERO_BREACH_DIR has no scan/zero-breach-toolkit.py: ${ZERO_BREACH_DIR}"
        ENGINE="$(cd "${ZERO_BREACH_DIR}/scan" && pwd -P)/zero-breach-toolkit.py"
        info "Using Zero Breach Toolkit from \$ZERO_BREACH_DIR: ${ZERO_BREACH_DIR} (not pinned)"
        return
    fi
    if [[ -f "${ZBT_CACHE}/scan/zero-breach-toolkit.py" ]]; then
        ENGINE="${ZBT_CACHE}/scan/zero-breach-toolkit.py"
        if [[ -d "${ZBT_CACHE}/.git" ]] && command -v git &>/dev/null; then
            local have; have="$(_checkout_ref "$ZBT_CACHE")"
            if [[ "$have" != "$ZBT_REF" ]] \
                && gum confirm "The cached toolkit is ${have:-not on a release tag}; this script pins ${ZBT_REF}. Switch to ${ZBT_REF}?"; then
                if gum spin --spinner dot --title "Fetching ${ZBT_REF}..." -- \
                        git -C "$ZBT_CACHE" fetch -q --depth 1 origin tag "$ZBT_REF" \
                    && git -C "$ZBT_CACHE" -c advice.detachedHead=false checkout -q "$ZBT_REF"; then
                    success "Zero Breach Toolkit is on ${ZBT_REF}."
                else
                    warn "Could not switch to ${ZBT_REF}; using ${have:-the cached copy}."
                fi
            fi
        fi
        return
    fi
    need_git "to fetch Zero Breach Toolkit"
    gum confirm "Zero Breach Toolkit is not installed. Download release ${ZBT_REF} from ${ZBT_REPO}?" \
        || error_exit "Zero Breach Toolkit is unavailable."
    mkdir -p "$(dirname "$ZBT_CACHE")"
    gum spin --spinner dot --title "Cloning Zero Breach Toolkit ${ZBT_REF}..." -- \
        git -c advice.detachedHead=false clone -q --depth 1 --branch "$ZBT_REF" "$ZBT_REPO" "$ZBT_CACHE" \
        || error_exit "Failed to clone ${ZBT_REPO} at ${ZBT_REF}"
    ENGINE="${ZBT_CACHE}/scan/zero-breach-toolkit.py"
    success "Zero Breach Toolkit ${ZBT_REF} installed in ${ZBT_CACHE}"
}

# engine <flags…> - run the toolkit with the real home. -I: no PYTHON* variables
# and no user site-packages reach the scanner; its launcher adds its own folder.
engine() {
    (cd "$REAL_HOME" && HOME="$REAL_HOME" XDG_CACHE_HOME="$REAL_CACHE" \
        "$PY" -I -X utf8 "$ENGINE" "$@")
}

# engine_foreground <flags…> - Ctrl-C stops the toolkit, not this menu. The
# toolkit's exit code is left in ENGINE_RC.
ENGINE_RC=0
engine_foreground() {
    trap ':' INT
    ENGINE_RC=0
    engine "$@" || ENGINE_RC=$?
    trap 'echo ""; gum style --faint "Interrupted."; exit 0' INT TERM
}

# check <flags…> - a separate check: headless, its own output on screen. Exit
# codes 0/2/3 are verdicts the output already explains; anything else is not.
check() {
    engine_foreground --no-menu --no-banner "$@"
    (( ENGINE_RC == 0 || ENGINE_RC == 2 || ENGINE_RC == 3 )) \
        || warn "The check did not complete (exit code ${ENGINE_RC}); read the message above."
}

# --- reports --------------------------------------------------------------------

# The JSON report summarised for a terminal: the verdict, every finding, what
# could not be checked, and the lines the toolkit says must be passed on.
read -r -d '' SUMMARY_PY <<'PY' || true
import json, sys, textwrap
d = json.load(open(sys.argv[1], encoding="utf-8"))
W = 76
def para(text, indent="  "):
    for line in textwrap.wrap(" ".join(str(text).split()), W, initial_indent=indent,
                              subsequent_indent=indent + "  "):
        print(line)
def section(title):
    print(); print(title.upper()); print("-" * len(title))
v = d.get("verdict", {})
tool = d.get("tool", {})
print("Scanned {}  ·  toolkit {}  ·  verdict {}".format(
    d.get("timestamp", "?").replace("T", " "), tool.get("version", "?"), v.get("status", "?")))
if d.get("doctrine_line"):
    para(d["doctrine_line"], "")
hits = [(name, h) for name, m in (d.get("modules") or {}).items() for h in (m.get("hits") or [])]
section("Findings ({})".format(len(hits)))
if not hits:
    print("  none")
for name, h in hits:
    grade = " · ".join(x for x in (h.get("tier"), h.get("confidence"), h.get("evidence")) if x)
    para("[{}] {}{}".format(name, h.get("indicator", "?"), "  ({})".format(grade) if grade else ""))
    if h.get("location"):
        para("at " + str(h["location"]), "      ")
    if h.get("detail"):
        para(h["detail"], "      ")
gaps = v.get("gaps") or []
section("Not checked ({})".format(len(gaps)))
if not gaps:
    print("  every applicable check ran")
for g in gaps[:12]:
    para("- " + g)
if len(gaps) > 12:
    print("  … {} more in the full report".format(len(gaps) - 12))
look = d.get("worth_a_look") or []
if look:
    section("Worth a look ({}) - not findings".format(len(look)))
    for w in look:
        para("- " + w.get("what", "?") + (" ({})".format(w["location"]) if w.get("location") else ""))
        if w.get("usual_reason"):
            para(w["usual_reason"], "      ")
doors = [x for x in (d.get("doors") or []) if x.get("state") == "open"]
if doors:
    section("Doors to close ({})".format(len(doors)))
    for x in doors:
        para("- " + x.get("title", "?"))
        if x.get("fix"):
            para("fix: " + x["fix"], "      ")
relay = d.get("must_relay") or []
if relay:
    section("Read this")
    for r in relay:
        para("- " + r.get("text", ""))
steps = d.get("next_steps") or []
if steps:
    section("Next steps")
    for s in steps:
        para("- " + s.get("text", ""))
        for link in s.get("links") or []:
            para(link, "      ")
PY

# _verdict_banner <exit code> - the one-line verdict, coloured by the toolkit's
# documented exit codes (see `--describe`).
_verdict_banner() {
    case "$1" in
        0) gum style --foreground "$GREEN"  --border rounded --padding "0 2" \
               "No known indicators found, and every check ran." "Still not a clean bill of health." ;;
        2) gum style --foreground "$RED"    --border double  --padding "0 2" \
               "INDICATOR MATCHES FOUND." "Read every finding and its evidence grade below." ;;
        3) gum style --foreground "$YELLOW" --border rounded --padding "0 2" \
               "No known indicators found - but some checks could not run." "Nothing was cleared where a check did not run." ;;
        *) gum style --foreground "$RED"    --border rounded --padding "0 2" \
               "The scan did not finish (exit code $1)." "Read the error above." ;;
    esac
}

# _view <file> - page a long file at a terminal, print it otherwise.
_view() {
    if [[ -t 1 ]] && command -v less &>/dev/null; then less -R -- "$1"; else cat -- "$1"; fi
}

# show_report <json> - the verdict and summary of one saved scan, then what next.
show_report() {
    local json="$1" txt="${1%.json}.txt" rc
    rc="$(python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1], encoding="utf-8")).get("exit_code", 1))' "$json" 2>/dev/null)" \
        || { warn "Could not read the report: ${json}"; return 0; }
    _verdict_banner "$rc"
    python3 -I -c "$SUMMARY_PY" "$json" || warn "Could not summarise the report: ${json}"
    echo ""
    local choices=()
    [[ -f "$txt" ]] && choices+=("Read the full report")
    choices+=("Back")
    while true; do
        case "$(gum choose "${choices[@]}" --header "Report: ${json%.json}.*")" in
            "Read the full report") _view "$txt" ;;
            *) return 0 ;;
        esac
    done
}

# _new_report <kind> - a fresh path stem in the private reports folder. A new
# name every time: the toolkit will not replace an existing file in a folder it
# scans, and an old report is evidence worth keeping.
_new_report() {
    mkdir -p "$REPORT_DIR" && chmod 700 "$REPORT_DIR" "$(dirname "$REPORT_DIR")" 2>/dev/null || true
    local stem base n=1; stem="${REPORT_DIR}/$1-$(date +%Y%m%d-%H%M%S)"; base="$stem"
    while [[ -e "${base}.json" || -e "${base}.txt" || -e "${base}.html" ]]; do n=$((n + 1)); base="${stem}-${n}"; done
    printf '%s' "$base"
}

# --- indicators -------------------------------------------------------------------

# _indicator_age - "missing", "stale" (newest file older than 30 days) or "fresh".
_indicator_age() {
    [[ -d "$IND_CACHE" ]] && [[ -n "$(find "$IND_CACHE" -type f -print -quit 2>/dev/null)" ]] || { echo missing; return; }
    [[ -n "$(find "$IND_CACHE" -type f -mtime -30 -print -quit 2>/dev/null)" ]] && echo fresh || echo stale
}

action_update() {
    header "Update indicator sets"
    gum style --faint \
        "Downloads the published indicator sets (Amnesty, the MVT project, Echap)" \
        "into ${IND_CACHE}." \
        "This is the only step that goes online; scans never do."
    gum confirm "Download now?" || return 0
    engine_foreground --update --no-version-check --indicator-cache "$IND_CACHE"
    case "$ENGINE_RC" in
        0) success "Indicator sets updated." ;;
        *) warn "The update did not complete (exit code ${ENGINE_RC}); read the message above. Scans keep using what was there." ;;
    esac
}

# _offer_update - before anything that compares against the indicator sets.
_offer_update() {
    case "$(_indicator_age)" in
        missing) if gum confirm "No downloaded indicator sets yet; only the built-in ones would be used. Download them first?"; then action_update; fi ;;
        stale)   if gum confirm "The downloaded indicator sets are over 30 days old. Update them first?"; then action_update; fi ;;
    esac
}

# --- prompts ------------------------------------------------------------------------

# _real_path <path> - the path with ~ expanded and every link resolved; fails if absent.
_real_path() {
    local p="${1/#\~/$HOME}"
    [[ -e "$p" ]] || return 1
    if [[ -d "$p" ]]; then (cd "$p" && pwd -P)
    else printf '%s/%s\n' "$(cd "$(dirname "$p")" && pwd -P)" "$(basename "$p")"; fi
}

# _ask_paths <header> - one or more paths, one per prompt, until an empty one.
# Echoes them one per line, each resolved to its real location.
_ask_paths() {
    local p real out=()
    while true; do
        p=$(gum input --header "$1 (empty when done)" --placeholder "/path") || return 1
        [[ -z "$p" ]] && break
        real="$(_real_path "$p")" || { warn "Not found: $p"; continue; }
        out+=("$real")
    done
    (( ${#out[@]} )) || return 1
    printf '%s\n' "${out[@]}"
}

# _ask_path <header> - exactly one existing path, resolved.
_ask_path() {
    local p real
    while true; do
        p=$(gum input --header "$1" --placeholder "/path") || return 1
        [[ -n "$p" ]] || return 1
        real="$(_real_path "$p")" && { printf '%s\n' "$real"; return 0; }
        warn "Not found: $p"
    done
}

# --- scans --------------------------------------------------------------------------

# _run_scan <flags…> - a scan with a saved JSON + readable report, then its summary.
_run_scan() {
    _offer_update
    local base; base="$(_new_report scan)"
    gum style --faint "Read-only and offline. Progress is shown below; Ctrl-C stops the scan."
    # stdout is the readable report, saved by --report and shown summarised
    # afterwards; progress goes to stderr.
    engine_foreground --no-menu --no-banner --indicator-cache "$IND_CACHE" \
        --json "${base}.json" --report "${base}.txt" "$@" >/dev/null
    echo ""
    if [[ -f "${base}.json" ]]; then
        show_report "${base}.json"
    else
        _verdict_banner "$ENGINE_RC"
    fi
}

action_scan() {
    header "Scan"
    local kind
    kind=$(gum choose --header "What should be checked?" \
        "Standard - browsers, files and system settings" \
        "Quick - the same, without fingerprinting files" \
        "Full - also app caches and every file type" \
        "Browsers only" \
        "Specific files or folders" \
        "A phone backup or collection" \
        "Back") || return 0

    local flags=()
    case "$kind" in
        Standard*) ;;
        Quick*)    flags+=(--quick) ;;
        Full*)     flags+=(--scan-type full) ;;
        Browsers*) flags+=(--scan-type browser) ;;
        Specific*)
            local paths t; paths=$(_ask_paths "File or folder to check") || { info "Nothing to check."; return 0; }
            flags+=(--scan-type targeted)
            while IFS= read -r t; do flags+=(--target "$t"); done <<< "$paths"
            ;;
        "A phone"*)
            gum style --faint "An AndroidQF collection folder, an Android bug report (.zip) or a local iPhone backup."
            local phone; phone=$(_ask_path "Phone backup or collection:") || { info "Nothing to check."; return 0; }
            flags+=(--phone "$phone")
            gum confirm --default=false "Is it an encrypted iPhone backup? (the toolkit asks for its password privately)" \
                && flags+=(--backup-password)
            ;;
        *) return 0 ;;
    esac
    _run_scan ${flags[@]+"${flags[@]}"}
}

# --- check something you received -----------------------------------------------------

action_received() {
    header "Check something you received"
    gum style --faint "Nothing is opened, run, followed or uploaded unless a step says so and you agree."
    local what arg
    what=$(gum choose --header "Check what?" \
        "A suspicious file" "A link or a message" "A suspicious email (file)" "A QR code picture" \
        "Look up a file's fingerprint" "Keys for online look-ups" "Back") || return 0
    case "$what" in
        "A suspicious file")
            arg=$(_ask_path "The suspicious file (it will not be opened or run):") || return 0
            local seal=()
            if gum confirm --default=false "Also save a sealed copy (a ZIP with the password 'infected') to send to an expert?"; then
                local dest; dest=$(_ask_path "Folder for the sealed copy:") || return 0
                seal=(--seal-copy "$dest")
            fi
            _offer_update
            check --indicator-cache "$IND_CACHE" --check-file "$arg" ${seal[@]+"${seal[@]}"} ;;
        "A link or a message")
            case "$(gum choose --header "Which?" "A link" "A message (SMS, WhatsApp, Signal, email text)")" in
                "A link")
                    arg=$(gum input --header "Link (or text containing links; hxxp and [.] work):") || return 0
                    [[ -n "$arg" ]] || return 0
                    check --check-link "$arg" ;;
                "A message"*)
                    arg=$(gum write --header "Paste the message (Ctrl-D when done):") || return 0
                    [[ -n "$arg" ]] || return 0
                    trap ':' INT; ENGINE_RC=0
                    printf '%s\n' "$arg" | engine --no-menu --no-banner --check-message - || ENGINE_RC=$?
                    trap 'echo ""; gum style --faint "Interrupted."; exit 0' INT TERM ;;
                *) return 0 ;;
            esac ;;
        "A suspicious email (file)")
            arg=$(_ask_path "Saved email (.eml, or the 'Show original' text):") || return 0
            check --check-email "$arg" ;;
        "A QR code picture")
            arg=$(_ask_path "Picture of the QR code (PNG, GIF, BMP, PPM):") || return 0
            check --check-qr "$arg" ;;
        "Look up a file's fingerprint")
            arg=$(_ask_path "File or folder to fingerprint:") || return 0
            local online=()
            gum style --faint "Offline it compares the fingerprints with the spyware lists." \
                "Online look-ups send FINGERPRINTS (never files or names) of unsigned programs, scripts, documents and archives."
            if gum confirm --default=false "Also ask online services about the fingerprints?"; then
                local svc
                svc=$(gum choose --no-limit --header "Which services? (space to select; most need your own key)" \
                    circl malwarebazaar threatfox virustotal hybrid) || return 0
                [[ -n "$svc" ]] && online=(--online "$(paste -sd, - <<< "$svc")")
            fi
            _offer_update
            check --indicator-cache "$IND_CACHE" --hash-lookup "$arg" ${online[@]+"${online[@]}"} ;;
        "Keys for online look-ups")
            local svc
            svc=$(gum choose --header "Save or remove your own key for:" \
                "abusech - MalwareBazaar and ThreatFox" "virustotal - VirusTotal" "hybrid - Hybrid Analysis" "Back") || return 0
            [[ "$svc" == Back ]] && return 0
            gum style --faint "The toolkit asks for the key privately (not shown). An empty key removes it."
            check --set-lookup-key "${svc%% *}" ;;
        *) return 0 ;;
    esac
}

# --- around you -----------------------------------------------------------------------

# _ensure_bleak - the Bluetooth library, in a private virtual environment, at
# the exact version the toolkit pins (its requirements-bluetooth.txt).
_ensure_bleak() {
    "$PY" -I -c 'import bleak' 2>/dev/null && return 0
    local req; req="$(dirname "$(dirname "$ENGINE")")/requirements-bluetooth.txt"
    [[ -f "$req" ]] || { warn "This toolkit has no requirements-bluetooth.txt; cannot install bleak."; return 1; }
    gum style --faint "The tracker check needs the Bluetooth library bleak ($(grep -m1 -E '^bleak' "$req"))," \
        "installed as a ready-made package into a private folder: ${ZBT_VENV}"
    gum confirm "Install it now? (downloads from the Python package index)" || return 1
    if [[ ! -x "${ZBT_VENV}/bin/python3" ]]; then
        python3 -m venv "$ZBT_VENV" || { warn "Could not create ${ZBT_VENV} (python3 -m venv)."; return 1; }
    fi
    "${ZBT_VENV}/bin/python3" -m pip install --quiet --disable-pip-version-check --only-binary=:all: -r "$req" \
        || { warn "Installing bleak failed; read the message above."; return 1; }
    PY="${ZBT_VENV}/bin/python3"
    success "bleak installed."
}

action_around() {
    header "Around you"
    local what
    what=$(gum choose --header "Check what?" \
        "My home network" "Hidden Wi-Fi networks nearby" "Bluetooth trackers" \
        "A network recording (.pcap)" "A router or Pi-hole DNS log" "Back") || return 0
    case "$what" in
        "My home network")
            gum style --faint "Who is on your network and which risky doors their devices leave open." \
                "It contacts only devices on your own network and never logs in. The toolkit asks you to confirm first."
            local opts=()
            gum confirm "Ask cameras whether their video needs a password?" || opts+=(--no-camera-check)
            gum confirm "Ask the router to look up test names? (the only questions that leave your network)" \
                || opts+=(--no-router-lookups)
            local base; base="$(_new_report homenet)"
            check --home-network --json "${base}.json" ${opts[@]+"${opts[@]}"}
            [[ -f "${base}.json" ]] && info "Saved for the household report: ${base}.json" ;;
        "Hidden Wi-Fi networks nearby")
            check --wifi-nearby ;;
        "Bluetooth trackers")
            _ensure_bleak || return 0
            local minutes
            minutes=$(gum choose --header "Listen for how long? Keep the computer with you." 3 5 10 15 30) || return 0
            check --trackers "$minutes" ;;
        "A network recording (.pcap)")
            gum style --faint "For example from the PCAPdroid app on Android (no root needed)."
            local f; f=$(_ask_path "Recording (.pcap / .pcapng):") || return 0
            _offer_update
            check --indicator-cache "$IND_CACHE" --check-traffic "$f" ;;
        "A router or Pi-hole DNS log")
            gum style --faint "Every device that used that DNS server, from its log. Contacts nothing."
            local logs l flags=(); logs=$(_ask_paths "DNS log file") || return 0
            while IFS= read -r l; do flags+=(--dns-log "$l"); done <<< "$logs"
            _run_scan "${flags[@]}" ;;
        *) return 0 ;;
    esac
}

# --- look closer ------------------------------------------------------------------------

action_closer() {
    header "Look closer"
    local what
    what=$(gum choose --header "What?" \
        "Was a phone copied by a forensics tool?" "Check my online accounts" "I got a threat warning" \
        "Close the doors found open" "What starts automatically" "Open a Windows log file (.evtx)" "Back") || return 0
    case "$what" in
        "Was a phone copied"*)
            gum style --faint "An AndroidQF collection folder or an iPhone backup folder. Finding nothing is not proof."
            local f; f=$(_ask_path "Collection or backup folder:") || return 0
            check --was-extracted "$f" ;;
        "Check my online accounts")
            gum style --faint "A guided checklist: you look in each account and answer. Nothing is signed in to or sent."
            check --accounts ;;
        "I got a threat warning")
            check --threat-warning ;;
        "Close the doors found open")
            # On its own --fix-it lists and changes nothing; a fix is applied
            # only by name (the automatic ones are Windows settings).
            check --fix-it ;;
        "What starts automatically")
            local all=()
            gum confirm --default=false "Also list signed system components?" && all=(--startup-all)
            check --startup ${all[@]+"${all[@]}"} ;;
        "Open a Windows log file (.evtx)")
            gum style --faint "Records exported from a Windows computer, e.g.:" \
                "wevtutil epl \"Microsoft-Windows-PowerShell/Operational\" ps.evtx"
            local files f flags=(); files=$(_ask_paths "Windows log file (.evtx)") || return 0
            while IFS= read -r f; do flags+=(--hunt-windows "$f"); done <<< "$files"
            gum confirm --default=false "Also print the records kept back as context?" && flags+=(--hunt-all)
            check "${flags[@]}" ;;
        *) return 0 ;;
    esac
}

# --- put it together ----------------------------------------------------------------------

action_household() {
    header "Household report"
    gum style --faint "One page from the saved reports of every computer, phone, DNS log and the home network."
    local saved=() f
    while IFS= read -r f; do saved+=("$(basename "$f" .json)"); done \
        < <(find "$REPORT_DIR" -maxdepth 1 -name '*.json' 2>/dev/null | sort -r)
    local picked="" extra=""
    if (( ${#saved[@]} )); then
        picked=$(gum choose --no-limit --header "Saved reports to include (space to select):" "${saved[@]}") || return 0
    fi
    if gum confirm --default=false "Add JSON reports from elsewhere (another computer, a phone check)?"; then
        extra=$(_ask_paths "JSON report") || extra=""
    fi
    local inputs=() name label
    while IFS= read -r name; do
        [[ -n "$name" ]] || continue
        label=$(gum input --header "A name for ${name} (e.g. laptop, Sam's phone):" --value "$name") || return 0
        inputs+=("${label:-$name}=${REPORT_DIR}/${name}.json")
    done <<< "$picked"
    while IFS= read -r f; do
        [[ -n "$f" ]] || continue
        label=$(gum input --header "A name for $(basename "$f"):" --value "$(basename "$f" .json)") || return 0
        inputs+=("${label:-$(basename "$f" .json)}=${f}")
    done <<< "$extra"
    (( ${#inputs[@]} )) || { info "Nothing to combine."; return 0; }
    local base; base="$(_new_report household)"
    check --combine "${inputs[@]}" --html "${base}.html"
    [[ -f "${base}.html" ]] && info "Saved as a page to print or keep: ${base}.html"
}

# --- live connections ------------------------------------------------------------------------

# The toolkit has no command-line flag for the window's "Live connections" tab,
# so this calls the same two functions the window does (netconns.nc_list and
# nc_match, with the indicator sets the scan would use). Internal API of the
# pinned release: if a release moves it, this says so instead of guessing.
read -r -d '' LIVE_PY <<'PY' || true
import sys
sys.path.insert(0, sys.argv[1])
try:
    from zbtriage import cli
    from zbtriage.netconns import nc_list, nc_match
    iocs = cli._load_iocs(cli._parse(["--indicator-cache", sys.argv[2]]))
except Exception as exc:
    print("This toolkit release does not offer live connections here ({}: {}).".format(type(exc).__name__, exc))
    sys.exit(1)
rows, problem = nc_list()
if problem:
    print(problem); sys.exit(1)
matches = nc_match(rows, iocs)
shown = [r for r in rows if r.get("remote_public") or r.get("match") is not None]
print("{} connection(s), {} to the internet; {} to a known spyware address.".format(
    len(rows), sum(1 for r in rows if r.get("remote_public")), len(matches)))
print("Read-only: nothing was contacted.\n")
fmt = "{:<5} {:<40} {:<12} {}"
print(fmt.format("", "REMOTE", "STATE", "PROGRAM"))
for r in sorted(shown, key=lambda r: (r.get("match") is None, r.get("program") or "")):
    remote = "{}:{}".format(r["remote"], r["remote_port"])
    print(fmt.format("MATCH" if r.get("match") is not None else "", remote[:40], (r.get("state") or "")[:12],
                     r.get("program") or ("pid {}".format(r["pid"]) if r.get("pid") else "-")))
    m = r.get("match")
    if m is not None:
        print("      indicator {} ({})".format(getattr(m, "value", "?"), getattr(m, "family", "") or getattr(m, "source", "")))
if not shown:
    print("  no connections to the internet right now")
print("\nPrograms of other users show without a name unless this runs as them.")
sys.exit(2 if matches else 0)
PY

action_live() {
    header "Live connections"
    local rc
    while true; do
        rc=0
        (cd "$REAL_HOME" && HOME="$REAL_HOME" XDG_CACHE_HOME="$REAL_CACHE" \
            "$PY" -I -X utf8 -c "$LIVE_PY" "$(dirname "$ENGINE")" "$IND_CACHE") || rc=$?
        (( rc == 2 )) && gum style --foreground "$RED" --border double --padding "0 2" \
            "A connection goes to a known spyware address." "Keep the computer as it is and get expert help."
        (( rc == 0 || rc == 2 )) || return 0
        echo ""
        case "$(gum choose --header "Live connections" "Refresh" "Back")" in
            Refresh) continue ;;
            *) return 0 ;;
        esac
    done
}

# --- past reports, status, removal ---------------------------------------------------------

action_reports() {
    header "Past scans"
    local reports=() f
    while IFS= read -r f; do reports+=("$(basename "$f" .json)"); done \
        < <(find "$REPORT_DIR" -maxdepth 1 -name 'scan-*.json' 2>/dev/null | sort -r)
    (( ${#reports[@]} )) || { info "No saved scans in ${REPORT_DIR}."; return 0; }
    local pick; pick=$(gum choose --header "Which scan?" "${reports[@]}" "Back") || return 0
    [[ "$pick" == Back ]] && return 0
    case "$(gum choose --header "$pick" "Show the summary" "Delete this scan" "Back")" in
        "Show the summary") show_report "${REPORT_DIR}/${pick}.json" ;;
        "Delete this scan")
            gum confirm --default=false "Delete ${pick} (its JSON and readable report)?" || return 0
            rm -f -- "${REPORT_DIR}/${pick}.json" "${REPORT_DIR}/${pick}.txt"
            success "Deleted ${pick}." ;;
    esac
}

action_status() {
    header "Status"
    local version newest=""
    version="$(engine --version 2>/dev/null || echo "unknown")"
    echo "Toolkit:           ${version}  (${ENGINE%/scan/zero-breach-toolkit.py})"
    echo "Pinned release:    ${ZBT_REF}${ZERO_BREACH_DIR:+  (ignored: \$ZERO_BREACH_DIR is set)}"
    if command -v git &>/dev/null; then
        newest="$(gum spin --spinner dot --title "Asking GitHub for the newest release..." -- \
            git ls-remote --tags --refs "$ZBT_REPO" 2>/dev/null \
            | sed 's|.*refs/tags/||' | grep -E '^v[0-9]+(\.[0-9]+)*$' | sort -V | tail -n1 || true)"
        if [[ -n "$newest" && "$newest" != "$ZBT_REF" ]]; then
            echo "Newest upstream:   ${newest}  (update ZBT_REF in this script after reading the changelog)"
        elif [[ -n "$newest" ]]; then
            echo "Newest upstream:   ${newest}  (pinned is current)"
        fi
    fi
    local stamp="none downloaded" age; age="$(_indicator_age)"
    if [[ "$age" != missing ]]; then
        # Not find -printf: BSD find (macOS) has no -printf.
        stamp="$(python3 -I -c 'import os, sys, time
newest = max(os.path.getmtime(os.path.join(r, f)) for r, _, fs in os.walk(sys.argv[1]) for f in fs)
print(time.strftime("%Y-%m-%d", time.localtime(newest)))' "$IND_CACHE" 2>/dev/null || echo "unknown")"
        [[ "$age" == stale ]] && stamp+="  (over 30 days old: update)"
    fi
    echo "Indicator sets:    ${stamp}  (${IND_CACHE})"
    echo "Saved reports:     $(find "$REPORT_DIR" -maxdepth 1 -name '*.json' 2>/dev/null | wc -l | tr -d ' ')  (${REPORT_DIR})"
    if "$PY" -I -c 'import bleak' 2>/dev/null; then
        echo "Bluetooth library: installed (${ZBT_VENV})"
    else
        echo "Bluetooth library: not installed (offered by the tracker check)"
    fi
    if [[ "$HOME" != "$REAL_HOME" ]]; then
        echo "Home folder:       ${HOME} is a link to ${REAL_HOME}; scans use the real path"
    fi
}

action_remove() {
    header "Remove"
    local items=()
    [[ -z "${ZERO_BREACH_DIR:-}" && -d "$ZBT_CACHE" ]] && items+=("The toolkit (${ZBT_CACHE})")
    [[ -d "$ZBT_VENV" ]] && items+=("The Bluetooth library (${ZBT_VENV})")
    [[ -d "$IND_CACHE" ]] && items+=("Downloaded indicator sets (${IND_CACHE})")
    [[ -d "$REPORT_DIR" ]] && items+=("Saved reports (${REPORT_DIR})")
    (( ${#items[@]} )) || { info "Nothing to remove."; return 0; }
    local picked; picked=$(gum choose --no-limit --header "Remove what? (space to select)" "${items[@]}") || return 0
    [[ -n "$picked" ]] || return 0
    printf '%s\n' "$picked"
    gum confirm --default=false "Delete these permanently?" || { info "Nothing removed."; return 0; }
    local line
    while IFS= read -r line; do
        case "$line" in
            "The toolkit"*)    rm -rf -- "$ZBT_CACHE" ;;
            "The Bluetooth"*)  rm -rf -- "$ZBT_VENV"; PY=python3 ;;
            "Downloaded"*)     rm -rf -- "$IND_CACHE" ;;
            "Saved reports"*)  rm -rf -- "$REPORT_DIR" ;;
        esac
    done <<< "$picked"
    success "Removed."
    [[ -f "$ENGINE" ]] || { info "The toolkit is gone; run this again to reinstall it."; exit 0; }
}

main() {
    _ensure_python
    resolve_engine
    gum style --foreground "$CYAN" --border-foreground "$CYAN" --border double \
        --align center --width 64 --margin "1 2" --padding "1 4" \
        "Zero Breach Toolkit" "traces of known mercenary spyware: Pegasus · Predator · Graphite · Candiru" \
        "read-only · scans never go online"
    while true; do
        case "$(gum choose --header "What would you like to do?" \
                "Scan" "Update indicator sets" \
                "Check something you received" "Around you" "Look closer" \
                "Household report" "Live connections" \
                "Past scans" "Status" "Remove" "Quit")" in
            "Scan")                         action_scan ;;
            "Update indicator sets")        action_update ;;
            "Check something you received") action_received ;;
            "Around you")                   action_around ;;
            "Look closer")                  action_closer ;;
            "Household report")             action_household ;;
            "Live connections")             action_live ;;
            "Past scans")                   action_reports ;;
            "Status")                       action_status ;;
            "Remove")                       action_remove ;;
            "Quit"|"")                      gum style --faint "Bye."; exit 0 ;;
        esac
        echo ""
    done
}

main "$@"
