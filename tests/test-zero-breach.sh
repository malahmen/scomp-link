#!/usr/bin/env bash
# The zero-breach front-end, driven through the gum stub against a fake Zero
# Breach Toolkit that records its argv and environment and writes a JSON
# report with whatever exit code the test asks for.
#
# What it protects:
#   - A home folder reached through a symlink (Fedora Atomic: /home -> var/home).
#     The toolkit refuses every path that crosses a link, so its --update
#     failed and a scan skipped every browser and shell file. The engine must
#     see HOME, XDG_CACHE_HOME and every path we pass with the links resolved.
#   - Each scan kind maps to the toolkit's flags; each documented exit code
#     gets its own verdict; a finding reaches the summary.
#   - Reports never collide (the toolkit will not replace an existing file in a
#     folder it scans), and removing things defaults to no.
#   - The engine is a clone of the pinned tag, and a clone on another tag is
#     offered the switch back.
# shellcheck disable=SC2016
set -uo pipefail

TEST_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FRONT="${TEST_DIR}/../scripts/zero-breach/zero-breach.sh"
[[ -f "$FRONT" ]] || { echo "front-end not found at $FRONT" >&2; exit 1; }
command -v python3 &>/dev/null || { echo "   SKIP - python3 is not installed"; exit 77; }

T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
T="$(cd "$T" && pwd -P)"
export PATH="${TEST_DIR}/stubs:$PATH"
export GUM_ANSWERS="$T/answers" GUM_STATE="$T/state"
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
unset XDG_CACHE_HOME XDG_STATE_HOME ZERO_BREACH_DIR ZBT_REF ZBT_REPO

FAILS=0
check() { local d="$1"; shift; if "$@"; then echo "   ok   - $d"; else echo "   FAIL - $d"; FAILS=$((FAILS + 1)); fi; }
has()   { case "$2" in *"$1"*) return 0 ;; *) return 1 ;; esac; }
lacks() { ! has "$@"; }

# The home: a real folder, reached by the test through a link to its parent,
# the way /home/<user> reaches /var/home/<user>.
mkdir -p "$T/var/home/user" "$T/var/home/user/Documents/case"
ln -s var/home "$T/home"
LINK_HOME="$T/home/user" REAL_HOME="$T/var/home/user"
echo "x" > "$REAL_HOME/Documents/case/sample.bin"

# The fake toolkit: one call per line in $T/calls as JSON (argv, HOME,
# XDG_CACHE_HOME, cwd, stdin for --check-message -). A scan writes the reports
# it was asked for, with exit code $ZB_RC (default 0) and one finding when 2.
# --update creates a file in the indicator cache. A separate check (any flag
# in SEPARATE) prints CHECKED and exits $ZB_CHECK_RC; --home-network writes its
# --json, --combine its --html.
make_engine() {   # make_engine <dir>
    mkdir -p "$1/scan"
    echo "bleak==1.1.1" > "$1/requirements-bluetooth.txt"
    cat > "$1/scan/zero-breach-toolkit.py" <<'PY'
import json, os, sys
a = sys.argv[1:]
rec = {"argv": a, "HOME": os.environ.get("HOME"), "XDG_CACHE_HOME": os.environ.get("XDG_CACHE_HOME"),
       "cwd": os.getcwd()}
if "--check-message" in a and a[a.index("--check-message") + 1] == "-":
    rec["stdin"] = sys.stdin.read()
with open(os.environ["ZB_CALLS"], "a") as f:
    f.write(json.dumps(rec) + "\n")
def opt(name):
    return a[a.index(name) + 1] if name in a else None
if "--version" in a:
    print("Zero Breach Toolkit 9.9.9"); sys.exit(0)
if "--update" in a:
    d = opt("--indicator-cache"); os.makedirs(d, exist_ok=True)
    open(os.path.join(d, "manifest.json"), "w").write("{}"); sys.exit(0)
SEPARATE = ("--check-link", "--check-message", "--check-email", "--check-qr", "--check-file", "--hash-lookup",
            "--set-lookup-key", "--home-network", "--wifi-nearby", "--trackers", "--check-traffic", "--was-extracted",
            "--accounts", "--threat-warning", "--fix-it", "--startup", "--hunt-windows", "--combine")
if any(x in SEPARATE for x in a):
    if opt("--json"):
        json.dump({"report_type": "home-network"}, open(opt("--json"), "w"))
    if opt("--html"):
        open(opt("--html"), "w").write("<html>household</html>")
    print("CHECKED"); sys.exit(int(os.environ.get("ZB_CHECK_RC", "0")))
rc = int(os.environ.get("ZB_RC", "0"))
for p in (opt("--json"), opt("--report")):
    if p and os.path.exists(p):
        print("error: {} exists".format(p), file=sys.stderr); sys.exit(1)
if rc == 1:
    print("error: something broke", file=sys.stderr); sys.exit(1)
hits = [{"indicator": "evil.example", "location": "History", "tier": "mercenary",
         "confidence": "high"}] if rc == 2 else []
report = {"tool": {"version": "9.9.9"}, "timestamp": "2026-12-05T10:00:00", "exit_code": rc,
          "verdict": {"status": "S{}".format(rc), "gaps": ["host/x: could not run"] if rc == 3 else []},
          "modules": {"browser": {"hits": hits}}, "doctrine_line": "Not a clean bill of health.",
          "must_relay": [{"text": "RELAY-LINE"}], "next_steps": [], "worth_a_look": [], "doors": []}
if opt("--json"):
    json.dump(report, open(opt("--json"), "w"))
if opt("--report"):
    open(opt("--report"), "w").write("READABLE REPORT\n")
print("STDOUT-REPORT")
sys.exit(rc)
PY
}
make_engine "$T/engine"

OUT="" RC=0
tui() {   # tui <answers…>  (env: ZB_RC, ZERO_BREACH_DIR, ZBT_REPO, ZBT_REF)
    : > "$T/calls"
    printf '%s\n' "$@" > "$GUM_ANSWERS"; echo 0 > "$GUM_STATE"
    OUT="$(cd "$T" && HOME="$LINK_HOME" ZB_CALLS="$T/calls" ZB_RC="${ZB_RC:-0}" \
        ZERO_BREACH_DIR="${ZERO_BREACH_DIR-$T/engine}" bash "$FRONT" </dev/null 2>&1)"; RC=$?
}
# call <n> <python expression on the record r> - evaluates against the nth call (1-based).
call() { python3 -I -c 'import json,sys; r=[json.loads(l) for l in open(sys.argv[1])][int(sys.argv[2])-1]; print(eval(sys.argv[3]))' "$T/calls" "$1" "$2"; }
ncalls() { grep -c . "$T/calls" || true; }
REPORTS="$REAL_HOME/.local/state/scomp-link/zero-breach/reports"
IND="$REAL_HOME/.cache/zero-breach-triage/indicators"

echo "## 1. a symlinked home: the engine sees only real paths"
mkdir -p "$IND" && touch "$IND/fresh"
tui Scan "Standard - browsers, files and system settings" Back Quit
check "it exits zero"                         [ "$RC" -eq 0 ]
check "one engine call (the scan)"            [ "$(ncalls)" -eq 1 ]
check "HOME is the real folder"               [ "$(call 1 'r["HOME"]')" = "$REAL_HOME" ]
check "XDG_CACHE_HOME is under the real home" [ "$(call 1 'r["XDG_CACHE_HOME"]')" = "$REAL_HOME/.cache" ]
check "it runs from the real home"            [ "$(call 1 'r["cwd"]')" = "$REAL_HOME" ]
check "--indicator-cache is the real path"    [ "$(call 1 'r["argv"][r["argv"].index("--indicator-cache")+1]')" = "$IND" ]
check "--json is under the real home"         has "$REPORTS/scan-" "$(call 1 'r["argv"][r["argv"].index("--json")+1]')"
check "no argument passes through the link"   bash -c '! grep -q -- "$1" "$2"' _ "$T/home/" "$T/calls"
check "the scan is headless"                  has "--no-menu --no-banner" "$(call 1 '" ".join(r["argv"])')"
check "the engine's stdout is not printed"    lacks "STDOUT-REPORT" "$OUT"
check "the reports folder is private"         [ "$(stat -c %a "$REPORTS" 2>/dev/null || stat -f %Lp "$REPORTS")" = 700 ]

echo "## 2. each scan kind maps to the toolkit's flags"
kind_flags() { tui Scan "$@" Back Quit; call 1 '" ".join(x for x in r["argv"] if x.startswith("--") or not x.startswith("/"))'; }
check "Quick -> --quick"                      has "--quick"              "$(kind_flags "Quick - the same, without fingerprinting files")"
check "Full -> --scan-type full"              has "--scan-type full"     "$(kind_flags "Full - also app caches and every file type")"
check "Browsers -> --scan-type browser"       has "--scan-type browser"  "$(kind_flags "Browsers only")"
tui Scan "Specific files or folders" "$LINK_HOME/Documents/case" "$LINK_HOME/Documents/case/sample.bin" "" Back Quit
check "targeted -> --scan-type targeted"      has "--scan-type targeted" "$(call 1 '" ".join(r["argv"])')"
check "both targets, links resolved"          [ "$(call 1 '[r["argv"][i+1] for i,x in enumerate(r["argv"]) if x=="--target"]')" = "['$REAL_HOME/Documents/case', '$REAL_HOME/Documents/case/sample.bin']" ]
tui Scan "Specific files or folders" "$LINK_HOME/nope" "" Quit
check "a missing path is refused, no scan"    [ "$(ncalls)" -eq 0 ]
check "it says so"                            has "Not found: $LINK_HOME/nope" "$OUT"
tui Scan "A phone backup or collection" "$LINK_HOME/Documents/case" yes Back Quit
check "phone -> --phone <real> --backup-password" has "--phone $REAL_HOME/Documents/case --backup-password" "$(call 1 '" ".join(r["argv"])')"
tui Scan "A phone backup or collection" "$LINK_HOME/Documents/case" enter Back Quit
check "the password question defaults to no"  lacks "--backup-password" "$(call 1 '" ".join(r["argv"])')"

echo "## 3. each exit code gets its own verdict"
ZB_RC=0 tui Scan "Browsers only" Back Quit
check "0: every check ran"                    has "every check ran" "$OUT"
ZB_RC=2 tui Scan "Browsers only" Back Quit
check "2: matches found"                      has "INDICATOR MATCHES FOUND" "$OUT"
check "2: the finding is in the summary"      has "[browser] evil.example (mercenary · high)" "$OUT"
check "2: the front-end does not exit on it"  [ "$RC" -eq 0 ]
ZB_RC=3 tui Scan "Browsers only" Back Quit
check "3: some checks could not run"          has "some checks could not run" "$OUT"
check "3: the gap is listed"                  has "host/x: could not run" "$OUT"
check "the must-relay lines are shown"        has "RELAY-LINE" "$OUT"
ZB_RC=1 tui Scan "Browsers only" Quit
check "1: the scan did not finish"            has "did not finish (exit code 1)" "$OUT"
check "1: the engine's error is visible"      has "something broke" "$OUT"

echo "## 4. two scans in one second do not collide"
rm -rf "$REPORTS"
tui Scan "Browsers only" Back Scan "Browsers only" Back Quit
check "both scans ran"                        [ "$(ncalls)" -eq 2 ]
check "they wrote different files"            [ "$(call 1 'r["argv"][r["argv"].index("--json")+1]')" != "$(call 2 'r["argv"][r["argv"].index("--json")+1]')" ]
check "neither failed on an existing file"    lacks "exists" "$OUT"
check "two reports saved"                     [ "$(find "$REPORTS" -name 'scan-*.json' | wc -l | tr -d ' ')" -eq 2 ]

echo "## 5. indicator sets: missing or stale ones are offered an update"
rm -rf "$IND"
tui Scan "Browsers only" yes yes Back Quit
check "missing: it offers the download"       has "No downloaded indicator sets yet" "$OUT"
check "--update runs first, then the scan"    [ "$(call 1 '"--update" in r["argv"] and "--no-version-check" in r["argv"]')" = True ]
check "--update uses the real cache"          [ "$(call 1 'r["argv"][r["argv"].index("--indicator-cache")+1]')" = "$IND" ]
check "the scan follows"                      [ "$(call 2 '"--json" in r["argv"]')" = True ]
touch -t 202001010000 "$IND"/*
tui Scan "Browsers only" no Back Quit
check "stale: it offers the update"           has "over 30 days old" "$OUT"
check "declined: only the scan runs"          [ "$(ncalls)" -eq 1 ]
touch "$IND"/*
tui Scan "Browsers only" Back Quit
check "fresh: no offer"                       lacks "Download them first" "$OUT"

echo "## 6. check something you received"
RCV="Check something you received" F="$LINK_HOME/Documents/case/sample.bin" RF="$REAL_HOME/Documents/case/sample.bin"
argv1() { call 1 '" ".join(r["argv"])'; }
tui "$RCV" "A link or a message" "A link" 'hxxps://bad[.]example' Quit
check "--check-link gets the text"            [ "$(call 1 'r["argv"][-1]')" = 'hxxps://bad[.]example' ]
check "its output is shown"                   has "CHECKED" "$OUT"
tui "$RCV" "A link or a message" "A message (SMS, WhatsApp, Signal, email text)" 'hello\nvisit https://x.example' Quit
check "--check-message - reads stdin"         [ "$(call 1 'r["argv"][-2:]')" = "['--check-message', '-']" ]
check "the message arrives on stdin"          has "visit https://x.example" "$(call 1 'r["stdin"]')"
tui "$RCV" "A suspicious email (file)" "$F" Quit
check "--check-email gets the real path"      [ "$(call 1 'r["argv"][-1]')" = "$RF" ]
tui "$RCV" "A QR code picture" "$F" Quit
check "--check-qr gets the real path"         [ "$(call 1 'r["argv"][-1]')" = "$RF" ]
tui "$RCV" "A suspicious file" "$F" enter Quit
check "--check-file, no sealed copy by default" [ "$(call 1 'r["argv"][-2:]')" = "['--check-file', '$RF']" ]
tui "$RCV" "A suspicious file" "$F" yes "$LINK_HOME/Documents" Quit
check "a sealed copy goes to the real folder" has "--check-file $RF --seal-copy $REAL_HOME/Documents" "$(argv1)"
tui "$RCV" "Look up a file's fingerprint" "$F" enter Quit
check "--hash-lookup is offline by default"   lacks "--online" "$(argv1)"
check "...and gets the real path"             has "--hash-lookup $RF" "$(argv1)"
tui "$RCV" "Look up a file's fingerprint" "$F" yes 'circl\nvirustotal' Quit
check "chosen services -> --online a,b"       has "--online circl,virustotal" "$(argv1)"
tui "$RCV" "Keys for online look-ups" "virustotal - VirusTotal" Quit
check "--set-lookup-key <service>"            [ "$(call 1 'r["argv"][-2:]')" = "['--set-lookup-key', 'virustotal']" ]
ZB_CHECK_RC=1 tui "$RCV" "A suspicious email (file)" "$F" Quit
check "a failed check says so"                has "did not complete (exit code 1)" "$OUT"
ZB_CHECK_RC=2 tui "$RCV" "A suspicious email (file)" "$F" Quit
check "exit 2 is a verdict, not a failure"    lacks "did not complete" "$OUT"

echo "## 7. past scans and removal"
tui "Past scans" "$(basename "$(find "$REPORTS" -name 'scan-*.json' | sort | head -n1)" .json)" "Show the summary" "Read the full report" Back Quit
check "a past scan is summarised"             has "Not a clean bill of health." "$OUT"
check "its readable report can be read"       has "READABLE REPORT" "$OUT"
tui Remove "Saved reports ($REPORTS)" enter Quit
check "enter on remove keeps everything"      [ -d "$REPORTS" ]
check "it says nothing was removed"           has "Nothing removed." "$OUT"
tui Remove "Saved reports ($REPORTS)" yes Quit
check "yes removes the saved reports"           [ ! -d "$REPORTS" ]
check "and only those"                        [ -d "$IND" ]
check "a \$ZERO_BREACH_DIR checkout is never offered" lacks "The toolkit (" "$OUT"

echo "## 8. the pinned clone"
# An offline "upstream": a repo with two tagged releases.
make_engine "$T/upstream"
git -C "$T/upstream" init -q && git -C "$T/upstream" add -A && git -C "$T/upstream" commit -qm one && git -C "$T/upstream" tag v1.0.0
echo "# two" >> "$T/upstream/scan/zero-breach-toolkit.py"
git -C "$T/upstream" commit -qam two && git -C "$T/upstream" tag v2.0.0
CLONE="$REAL_HOME/.cache/scomp-link/zero-breach-toolkit"
ZERO_BREACH_DIR="" ZBT_REPO="file://$T/upstream" ZBT_REF=v1.0.0 tui no
check "declining the download ends the run"   [ "$RC" -ne 0 ] && [ ! -d "$CLONE" ]
ZERO_BREACH_DIR="" ZBT_REPO="file://$T/upstream" ZBT_REF=v1.0.0 tui yes Quit
check "first run clones the pinned tag"       [ "$(git -C "$CLONE" describe --tags 2>/dev/null)" = v1.0.0 ]
ZERO_BREACH_DIR="" ZBT_REPO="file://$T/upstream" ZBT_REF=v2.0.0 tui yes Quit
check "a new pin is offered and applied"      [ "$(git -C "$CLONE" describe --tags 2>/dev/null)" = v2.0.0 ]
check "it names both tags"                    has "is v1.0.0; this script pins v2.0.0" "$OUT"
ZERO_BREACH_DIR="" ZBT_REPO="file://$T/upstream" ZBT_REF=v2.0.0 tui Quit
check "on the pin: no question"               lacks "this script pins" "$OUT"
ZERO_BREACH_DIR="" ZBT_REPO="file://$T/upstream" ZBT_REF=v2.0.0 tui Scan "Browsers only" Back Quit
check "the clone is what runs"                [ "$(ncalls)" -eq 1 ]

echo "## 9. around you"
AR="Around you"
tui "$AR" "My home network" enter enter Quit
check "--home-network, the toolkit asks itself" bash -c '! grep -q -- "--yes-my-network" "$1"' _ "$T/calls"
check "both probes on by default"             lacks "--no-camera-check" "$(argv1)"
check "its JSON is saved for the household"   [ -n "$(find "$REPORTS" -name 'homenet-*.json')" ]
tui "$AR" "My home network" no no Quit
check "declined probes are left out"          has "--no-camera-check --no-router-lookups" "$(argv1)"
tui "$AR" "Hidden Wi-Fi networks nearby" Quit
check "--wifi-nearby"                         [ "$(call 1 'r["argv"][-1]')" = "--wifi-nearby" ]
tui "$AR" "A network recording (.pcap)" "$F" Quit
check "--check-traffic gets the real path"    [ "$(call 1 'r["argv"][-2:]')" = "['--check-traffic', '$RF']" ]
tui "$AR" "A router or Pi-hole DNS log" "$F" "$F" "" Back Quit
check "DNS logs are a scan with a report"     has "--json $REPORTS/scan-" "$(argv1)"
check "each log gets its own --dns-log"       [ "$(call 1 'r["argv"].count("--dns-log")')" = 2 ]
check "...and its summary is shown"           has "RELAY-LINE" "$OUT"

echo "## 10. Bluetooth trackers: the library lives in a private venv"
VENV="$REAL_HOME/.cache/scomp-link/zero-breach-venv"
rm -rf "$VENV"
tui "$AR" "Bluetooth trackers" no Quit
check "no bleak: it offers the install"       has "needs the Bluetooth library bleak" "$OUT"
check "declined: no tracker check, no venv"   [ "$(ncalls)" -eq 0 ] && [ ! -d "$VENV" ]
# A venv whose python has bleak: a wrapper that answers the import probe.
mkdir -p "$VENV/bin"
printf '#!/bin/sh\ncase "$*" in *"import bleak"*) exit 0 ;; esac\nexec python3 "$@"\n' > "$VENV/bin/python3"
chmod +x "$VENV/bin/python3"
tui "$AR" "Bluetooth trackers" 10 Quit
check "with bleak: no offer"                  lacks "needs the Bluetooth library" "$OUT"
check "--trackers <minutes>"                  [ "$(call 1 'r["argv"][-2:]')" = "['--trackers', '10']" ]
tui Remove "The Bluetooth library ($VENV)" yes Quit
check "Remove deletes the venv"               [ ! -d "$VENV" ]

echo "## 11. look closer"
LC="Look closer"
tui "$LC" "Was a phone copied by a forensics tool?" "$LINK_HOME/Documents/case" Quit
check "--was-extracted gets the real folder"  [ "$(call 1 'r["argv"][-2:]')" = "['--was-extracted', '$REAL_HOME/Documents/case']" ]
tui "$LC" "Check my online accounts" Quit
check "--accounts"                            [ "$(call 1 'r["argv"][-1]')" = "--accounts" ]
tui "$LC" "I got a threat warning" Quit
check "--threat-warning"                      [ "$(call 1 'r["argv"][-1]')" = "--threat-warning" ]
tui "$LC" "Close the doors found open" Quit
check "--fix-it on its own: lists, changes nothing" [ "$(call 1 'r["argv"][-1]')" = "--fix-it" ]
tui "$LC" "What starts automatically" enter Quit
check "--startup without system components"   [ "$(call 1 'r["argv"][-1]')" = "--startup" ]
tui "$LC" "What starts automatically" yes Quit
check "...or with them"                       [ "$(call 1 'r["argv"][-2:]')" = "['--startup', '--startup-all']" ]
tui "$LC" "Open a Windows log file (.evtx)" "$F" "$F" "" enter Quit
check "one --hunt-windows per file"           [ "$(call 1 'r["argv"].count("--hunt-windows")')" = 2 ]
check "never --hunt-windows on its own"       [ "$(call 1 'all(r["argv"][i+1].startswith("/") for i,x in enumerate(r["argv"]) if x=="--hunt-windows")')" = True ]

echo "## 12. household report and live connections"
rm -rf "$REPORTS"
tui Scan "Browsers only" Back Quit
SCAN="$(basename "$(find "$REPORTS" -name 'scan-*.json')" .json)"
tui "Household report" "$SCAN" yes "$F" "" laptop "Sam's phone" Quit
check "--combine LABEL=FILE for each report"  [ "$(call 1 '[x for x in r["argv"] if "=" in x]')" = "['laptop=$REPORTS/$SCAN.json', \"Sam's phone=$RF\"]" ]
check "the page is saved"                     [ -n "$(find "$REPORTS" -name 'household-*.html')" ]
# Live connections: a fake zbtriage beside the fake engine, with one match.
mkdir -p "$T/engine/scan/zbtriage"
: > "$T/engine/scan/zbtriage/__init__.py"
cat > "$T/engine/scan/zbtriage/cli.py" <<'PY'
import os, json
def _parse(argv):
    open(os.environ["ZB_CALLS"], "a").write(json.dumps({"argv": ["live"] + argv, "HOME": os.environ["HOME"]}) + "\n")
    return argv
def _load_iocs(args):
    return "IOCS"
PY
cat > "$T/engine/scan/zbtriage/netconns.py" <<'PY'
import os
class Ind: value, family = "203.0.113.9", "Predator"
def nc_list():
    rows = [{"remote": "203.0.113.9", "remote_port": 443, "state": "ESTABLISHED", "pid": 1, "program": "/usr/bin/evil"},
            {"remote": "198.51.100.1", "remote_port": 443, "state": "ESTABLISHED", "pid": 2, "program": "/usr/bin/ok"}]
    return (rows, "") if not os.environ.get("ZB_LIVE_EMPTY") else ([], "")
def nc_match(rows, iocs):
    for r in rows:
        r["remote_public"] = True
        r["match"] = Ind() if r["remote"] == "203.0.113.9" else None
    return [r for r in rows if r["match"]]
PY
tui "Live connections" Refresh Back Quit
check "the indicator cache is the real one"   [ "$(call 1 'r["argv"]')" = "['live', '--indicator-cache', '$IND']" ]
check "...with the real home"                 [ "$(call 1 'r["HOME"]')" = "$REAL_HOME" ]
check "the match is marked"                   has "MATCH 203.0.113.9:443 ESTABLISHED /usr/bin/evil" "$(tr -s ' ' <<< "$OUT")"
check "its indicator is named"                has "indicator 203.0.113.9 (Predator)" "$OUT"
check "a match raises the alarm"              has "known spyware address" "$OUT"
check "Refresh lists again"                   [ "$(ncalls)" -eq 2 ]
rm -rf "$T/engine/scan/zbtriage"
tui "Live connections" Quit
check "no such API: it says so, back to the menu" has "does not offer live connections here" "$OUT"

echo
if (( FAILS )); then echo "${FAILS} check(s) failed"; exit 1; fi
echo "all checks passed"
