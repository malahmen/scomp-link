# Rogue-process restraint — restraining-bolt

`restraining-bolt/restraining-bolt.sh` · Engine: [malahmen/restraining-bolt](https://github.com/malahmen/restraining-bolt)

Listed in the launcher as `restraining-bolt/restraining-bolt.sh — Find processes that keep a CPU busy for no reason (rogue processes) and decide what happens to them`.

Finds processes that keep a CPU busy for no reason, and lets you decide what happens to them. It was written after a KDE `kio_ftp` worker spun at 100% for nine hours on a connection the server had already closed, on a machine that was meant to be idle.

The logic is in the standalone, gum-free **restraining-bolt** engine, which has its own repository. scomp-link ships only this interactive front-end. The front-end looks for the engine in this order:

1. `$RESTRAINING_BOLT_DIR`
2. a sibling checkout
3. `~/.cache/scomp-link/restraining-bolt`
4. a clone of `$RESTRAINING_BOLT_REPO` (by default the GitHub repository)

It then drives the engine with flags. The engine runs unattended from a systemd user timer or cron. That's where the desktop notifications with **Kill** and **Ignore** buttons come from.

**Linux only:** the engine reads `/proc`.

## How a process gets flagged

A process counts as busy when it uses 50% or more of one core, averaged since the previous scan (both configurable). A busy process is flagged only when one of these also holds:

| Reason | When |
| --- | --- |
| `dead-socket` | It holds a TCP connection the other end has closed (CLOSE-WAIT). Busy plus that is almost always a loop on a dead connection. |
| `helper` | It's a background helper that should be idle (KIO workers, portals, indexers, plugin hosts) and has been busy for 10 minutes. |
| `away` | You're idle or the screen is locked, and it has been busy for 15 minutes. |
| `long` | It has been busy for 2 hours, whatever it is. |
| `hot` | The CPU sensor is at or above a temperature you set (off by default). |

Processes on the allowlist are never flagged.

## Menu

| Item | Does |
| --- | --- |
| Scan now | Measures for a few seconds and lists everything busy at that moment, with its reason (or `busy`) and command line. Pick a process to kill it or allow it. Keeps no state and sends no notification. |
| Flagged by the last scan | What the timer's last scan flagged and is still running, with the same kill and allow choices. |
| Allowlist | Add a pattern, or remove patterns (multi-select). Patterns are globs on the process name (`mangosd`) or the command line (`*LM Studio*`). |
| Autokill rules | Add a rule (a reason plus a pattern, after a question that defaults to No), or remove rules. With no rules, nothing is ever killed without you. |
| Timer | Install or change the systemd user timer (every 2, 5, 10 or 15 minutes), remove it, or show a crontab line instead. |
| Events | The last 30 flags, kills and allowlist additions. |
| Status | Thresholds, the rules, the sensor reading, whether you're away, the timer, and the last scan. |

## Killing

Killing is the one thing here that can't be undone:

- **The question names the process and its pid, and Enter means No.**
- **The kill checks the process's start time.** The front-end reads it when it shows the list and passes it as `kill --start`. If the process has exited and the system has given its pid to another process, the engine refuses rather than killing the wrong one.
- **SIGTERM first, then SIGKILL** if the process is still running after the grace period (5 seconds by default).

## Without the TUI

```bash
restraining-bolt.sh scan                       # one pass; exit 10 when something is flagged
restraining-bolt.sh scan --instant             # what is busy right now
restraining-bolt.sh list
restraining-bolt.sh kill <pid>
restraining-bolt.sh allow add mangosd
restraining-bolt.sh autokill add dead-socket '*kio_ftp.so*'
restraining-bolt.sh install-timer --every 5min
restraining-bolt.sh status
```

Config, thresholds and the full command list are in the engine's README.
