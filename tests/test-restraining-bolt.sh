#!/usr/bin/env bash
# The restraining-bolt front-end, driven through the gum stub against the REAL
# engine, with $HOME in a temp dir.
#
# What it protects is the one irreversible thing the menu can do: kill a
# process. The question must name it and default to No; the kill must carry
# the start time read when the list was shown, so a pid recycled since is
# refused by the engine and not killed; and an autokill rule must be asked
# for, defaulting to No. The other menus reach the engine with what was typed.
set -uo pipefail

TEST_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FRONT="${TEST_DIR}/../scripts/restraining-bolt/restraining-bolt.sh"
[[ -f "$FRONT" ]] || { echo "front-end not found at $FRONT" >&2; exit 1; }
if [[ "${BASH_VERSINFO[0]:-0}" -lt 4 ]]; then
    for b in /opt/homebrew/bin/bash /usr/local/bin/bash; do [[ -x "$b" ]] && exec "$b" "$0" "$@"; done
    echo "SKIP - bash 4+ not found (the front-end needs it)"; exit 77
fi
[[ -r /proc/self/stat ]] || { echo "SKIP - no /proc (the engine is Linux-only)"; exit 77; }

# The real engine, from a sibling checkout the way a user has it, or $RESTRAINING_BOLT.
REAL_ENGINE="${RESTRAINING_BOLT:-${TEST_DIR}/../../restraining-bolt/restraining-bolt.sh}"
if [[ ! -f "$REAL_ENGINE" ]]; then
    echo "SKIP - no restraining-bolt engine at ${REAL_ENGINE} (set \$RESTRAINING_BOLT)"; exit 77
fi
REAL_ENGINE="$(cd "$(dirname "$REAL_ENGINE")" && pwd)/$(basename "$REAL_ENGINE")"

T="$(mktemp -d)"
SPIN=""
# Every spinner this run starts carries this name, and the exit trap kills
# them all: tracking only the last one leaked a spinner whenever a check
# failed before it was killed - one burned a core on corelia for an hour
# (74 °C), and restraining-bolt flagged it.
SPIN_NAME="rb-spinner-$$"
trap 'pkill -f "^${SPIN_NAME} " 2>/dev/null; rm -rf "$T"' EXIT
T="$(cd "$T" && pwd)"
FAILS=0
check() { local d="$1"; shift; if "$@"; then echo "   ok   - $d"; else echo "   FAIL - $d"; FAILS=$((FAILS + 1)); fi; }
has()   { case "$2" in *"$1"*) return 0 ;; *) return 1 ;; esac; }
hasnt() { ! has "$@"; }

export HOME="$T/home"; mkdir -p "$HOME"
unset XDG_CONFIG_HOME XDG_STATE_HOME XDG_CACHE_HOME
export GUM_ANSWERS="$T/answers" GUM_STATE="$T/state"
# systemctl records instead of touching the user's manager.
mkdir -p "$T/bin"
cat > "$T/bin/systemctl" <<EOF
#!/usr/bin/env bash
printf '%s\n' "\$*" >> "$T/systemctl.log"
EOF
chmod +x "$T/bin/systemctl"
export PATH="${TEST_DIR}/stubs:$T/bin:$PATH"

CONF="$HOME/.config/restraining-bolt"; STATE="$HOME/.local/state/restraining-bolt"
mkdir -p "$CONF"
# A one-second measurement keeps "Scan now" short. AWAY_CMD=false: never
# away, whatever the machine's logind says - a CI runner's session can read as
# idle, and an instant scan then reports "away" where these checks expect
# "busy" (GitHub's runner failed this file while Gitea's, with no logind,
# passed).
printf 'SAMPLE_SECONDS=1\nKILL_GRACE=2\nAWAY_CMD=false\n' > "$CONF/restraining-bolt.conf"

# The engine the front-end resolves records its argv and runs the real one.
mkdir -p "$T/engine"
cat > "$T/engine/restraining-bolt.sh" <<WRAP
#!/usr/bin/env bash
printf '%s\n' "\$*" >> "$T/calls"
exec bash "$REAL_ENGINE" "\$@"
WRAP

OUT=""; CALLS=""
# tui <answer>... - one front-end run with those scripted gum answers.
tui() {
    : > "$T/calls"
    printf '%s\n' "$@" > "$GUM_ANSWERS"; echo 0 > "$GUM_STATE"
    OUT="$(RESTRAINING_BOLT_DIR="$T/engine" bash "$FRONT" </dev/null 2>&1)"
    CALLS="$(cat "$T/calls")"
}
eng() { bash "$REAL_ENGINE" "$@" 2>/dev/null; }
start_of() { local s; read -r s < "/proc/$1/stat"; s="${s##*) }"; local -a f; read -ra f <<< "$s"; echo "${f[19]}"; }
# A process that burns a core until killed; a subshell parent that exits at
# once, so init reaps it (a zombie child would still answer kill -0).
spinner() { bash -c 'exec -a "$0" bash -c "while :; do :; done"' "$SPIN_NAME" >/dev/null 2>&1 & echo $!; }
running() { kill -0 "$1" 2>/dev/null && ! grep -q '^[0-9]* (.*) Z' "/proc/$1/stat" 2>/dev/null; }

echo "## 1. scan now lists a busy process; the kill names it, defaults to No"
SPIN=$(spinner); sleep 0.3
tui "Scan now" "$SPIN bash" "Kill it" enter Quit
check "an instant scan, no notification"        grep -qx -- "scan --instant --no-notify" <<<"$CALLS"
check "the spinner is listed"                   has "<option> $SPIN bash" "$OUT"
check "  with its reason"                       has "busy -: busy" "$OUT"
check "the question names it"                   has "<confirm> Kill bash ($SPIN)?" "$OUT"
check "Enter is No"                             has "(enter: the default, no)" "$OUT"
check "no kill was sent"                        hasnt "kill " "$CALLS"
check "it is still running"                     running "$SPIN"

echo "## 2. ...and yes kills it, with the start time shown"
st=$(start_of "$SPIN")
tui "Scan now" "$SPIN bash" "Kill it" yes Quit
check "kill --start <its start time> <pid>"     grep -qx -- "kill --start $st $SPIN" <<<"$CALLS"
sleep 0.3
check "it is gone"                              bash -c "! kill -0 $SPIN 2>/dev/null || grep -q '^[0-9]* (.*) Z' /proc/$SPIN/stat"

echo "## 3. a recycled pid is refused, not killed"
SPIN=$(spinner); sleep 0.3
# The flagged list, as the engine's timer scan writes it, holds this pid -
# but the front-end reads the start time itself when it shows the list. What
# the engine must refuse is a start time that is not the process's own; the
# engine's own test covers that, so here: the front-end passes what it read.
mkdir -p "$STATE"
printf 'scanned %s\n%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$(date +%s000)" "$SPIN" "$(start_of "$SPIN")" 99 12m helper bash "bash -c spin" > "$STATE/flagged"
tui "Flagged by the last scan" "$SPIN bash" "Kill it" no Quit
check "the flagged list shows it"               has "<option> $SPIN bash" "$OUT"
check "  with the timer's reasons"              has "99% CPU, busy 12m: helper" "$OUT"
check "declined: still running"                 running "$SPIN"
eng kill --start 1 "$SPIN" >/dev/null 2>&1; rc=$?
check "the engine refuses a wrong start time"   [ "$rc" = 1 ]
check "  and it is still running"               running "$SPIN"

echo "## 4. allow from the list"
tui "Flagged by the last scan" "$SPIN bash" "Allow bash (never flag it again)" Quit
check "allow add bash"                          grep -qx -- "allow add bash" <<<"$CALLS"
check "on the engine's allowlist"               grep -qx bash <<<"$(eng allow list)"
kill "$SPIN" 2>/dev/null; SPIN=""

echo "## 5. allowlist: add and remove"
tui Allowlist "Add a pattern" '*LM Studio*' "Remove patterns" 'bash' "← back" Quit
check "added"                                   grep -qx -- "allow add \*LM Studio\*" <<<"$CALLS"
check "removed"                                 grep -qx -- "allow remove bash" <<<"$CALLS"
check "the list is what was left"               [ "$(eng allow list)" = '*LM Studio*' ]

echo "## 6. autokill: asked, defaults to No"
tui "Autokill rules" "Add a rule" dead-socket '*kio_ftp.so*' enter "← back" Quit
check "the question says what it does"          has "<confirm> Kill any process flagged for dead-socket that matches *kio_ftp.so*, without asking?" "$OUT"
check "Enter adds nothing"                      [ -z "$(eng autokill list)" ]
tui "Autokill rules" "Add a rule" dead-socket '*kio_ftp.so*' yes "← back" Quit
check "yes adds it"                             [ "$(eng autokill list)" = 'dead-socket *kio_ftp.so*' ]
tui "Autokill rules" "Remove rules" 'dead-socket *kio_ftp.so*' "← back" Quit
check "remove splits reason and pattern"        grep -qx -- "autokill remove dead-socket \*kio_ftp.so\*" <<<"$CALLS"
check "gone"                                    [ -z "$(eng autokill list)" ]

echo "## 7. timer"
tui Timer "Install or change the timer" 10min Quit
check "install-timer --every 10min"             grep -qx -- "install-timer --every 10min" <<<"$CALLS"
check "the unit exists"                         grep -qx 'OnUnitActiveSec=10min' "$HOME/.config/systemd/user/restraining-bolt.timer"
tui Timer "Remove the timer" yes Quit
check "remove is offered once installed"        has "<option> Remove the timer" "$OUT"
check "remove-timer"                            grep -qx -- "remove-timer" <<<"$CALLS"
check "the unit is gone"                        [ ! -e "$HOME/.config/systemd/user/restraining-bolt.timer" ]
tui Timer "Show a crontab line instead" Quit
check "not installed: no remove offered"        hasnt "<option> Remove the timer" "$OUT"
check "the cron line is shown"                  has "scan --quiet" "$OUT"

echo "## 8. events and status"
tui Events Quit
check "the log shows the kill"                  has "killed " "$OUT"
tui Status Quit
check "status, readable"                        has "threshold: 50% of one core" "$OUT"

echo
if (( FAILS )); then echo "${FAILS} check(s) failed"; exit 1; fi
echo "all checks passed"
