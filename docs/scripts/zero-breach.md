# zero-breach (check for known mercenary spyware)

`zero-breach/zero-breach.sh`

A gum front-end for **[Zero Breach Toolkit](https://github.com/interplains/Zero-Breach-Toolkit)**
(Apache-2.0, third-party). The toolkit checks a computer, or a phone's backup, for
published traces of mercenary spyware: Pegasus, Predator, Graphite, Candiru and others.
It is read-only, and scans never go online. scomp-link ships only this front-end. The
scanner is the toolkit's own Python code, run unmodified, from a pinned release.

> A result that finds nothing is **not** a clean bill of health. The toolkit looks only
> for publicly documented indicators, and the traces this spyware leaves usually expire
> within weeks. If you have a credible reason to think you are targeted, get expert help
> (for example [Access Now's helpline](https://www.accessnow.org/help/)) whatever the
> scan says.

## Engine resolution

1. `$ZERO_BREACH_DIR/scan/zero-breach-toolkit.py`: a checkout you control (not pinned).
2. `~/.cache/scomp-link/zero-breach-toolkit/`: a clone of the pinned release tag
   (`ZBT_REF` in the script, currently `v3.0.4`). A clone on any other tag is offered
   the switch back.
3. Otherwise, after asking, `git clone --depth 1 --branch <pinned tag>` of the public repo.

The pin moves in a reviewed change to the script, not at run time. Status shows when a
newer upstream release exists. Read its changelog, then bump `ZBT_REF`.

Needs `python3` (3.8 or newer; the toolkit uses only the standard library for these
checks) and `git` for the first download. It runs as `python3 -I`, so no `PYTHON*`
variable and no user site-packages reach the scanner.

## Menu

The sections follow the toolkit's own window ("More checks" and the Live connections tab).

| Item | What it runs |
| --- | --- |
| **Scan** → Standard / Quick / Full / Browsers only | `--no-menu --no-banner` plus nothing, `--quick`, `--scan-type full` or `--scan-type browser` |
| **Scan** → Specific files or folders | `--scan-type targeted --target …` (one prompt per path) |
| **Scan** → A phone backup or collection | `--phone DIR`, plus `--backup-password` for an encrypted iPhone backup (the toolkit asks for the password privately) |
| **Update indicator sets** | `--update` (Amnesty, MVT, Echap). This is the only step that goes online. Anything that compares against the sets offers it first when they are missing or over 30 days old. |
| **Check something you received** → A suspicious file | `--check-file`, optionally `--seal-copy DIR` (a ZIP with the password `infected`, for an expert) |
| … → A link or a message | `--check-link TEXT`, or `--check-message -` with the pasted text on stdin |
| … → A suspicious email (file) / A QR code picture | `--check-email FILE` / `--check-qr IMAGE` |
| … → Look up a file's fingerprint | `--hash-lookup PATH`; offline unless you say yes and pick services, then `--online circl,…` (fingerprints only, never files or names) |
| … → Keys for online look-ups | `--set-lookup-key abusech\|virustotal\|hybrid` (the toolkit asks for the key privately; empty removes it) |
| **Around you** → My home network | `--home-network`, optionally `--no-camera-check` / `--no-router-lookups`. The toolkit shows what it will contact and asks you to type YES itself. The JSON is saved for the household report. |
| … → Hidden Wi-Fi networks nearby | `--wifi-nearby` (reads what is already heard, joins nothing) |
| … → Bluetooth trackers | `--trackers MINUTES`. Needs the `bleak` library: offered once and installed (the toolkit's pinned version, ready-made packages only) into a private venv, `~/.cache/scomp-link/zero-breach-venv`. The toolkit runs from that venv's Python from then on. |
| … → A network recording (.pcap) | `--check-traffic FILE` (for example from PCAPdroid on Android) |
| … → A router or Pi-hole DNS log | `--dns-log FILE` (repeatable): a scan with a saved report and the same verdict and summary |
| **Look closer** → Was a phone copied by a forensics tool? | `--was-extracted DIR` (an AndroidQF collection or an iPhone backup folder) |
| … → Check my online accounts | `--accounts`: the toolkit's guided checklist; you look and answer |
| … → I got a threat warning | `--threat-warning` |
| … → Close the doors found open | `--fix-it` on its own, which lists and changes nothing. The automatic fixes are Windows settings; on Linux and macOS it tells you what to do yourself. |
| … → What starts automatically | `--startup`, optionally `--startup-all` |
| … → Open a Windows log file (.evtx) | `--hunt-windows FILE` per file, optionally `--hunt-all` |
| **Household report** | `--combine LABEL=FILE …` over the saved reports you pick (and any others), `--html` saved beside them |
| **Live connections** | The window's tab. The toolkit has no flag for it, so this calls the same functions the window does (`netconns.nc_list` / `nc_match`, with the indicator sets a scan would use). Shows connections to the internet, marks any to a known spyware address, and can refresh. If a later release moves those functions, it says so. |
| **Past scans** | summary of a saved scan, its full readable report, or delete it |
| **Status** | toolkit version, pin vs newest upstream tag, indicator-set date, saved reports, Bluetooth library |
| **Remove** | any of: the toolkit clone, the Bluetooth library, the downloaded indicator sets, the saved reports (defaults to no) |

After a scan the front-end shows a verdict based on the toolkit's documented exit codes
(`--describe` lists them):

| Code | Verdict |
| --- | --- |
| 0 | no known indicators, and every applicable check ran |
| 2 | **indicator matches found**: every finding is listed with its tier and confidence |
| 3 | no known indicators, but some checks could not run: nothing was cleared there |
| 1 | the scan did not finish |

Then comes a summary of the JSON report: findings, what was not checked, "worth a look"
items, open "doors", and the lines the toolkit says must always be passed on with a result.

## Where things are kept

| What | Where |
| --- | --- |
| Toolkit clone | `${XDG_CACHE_HOME:-~/.cache}/scomp-link/zero-breach-toolkit/` |
| Indicator sets | `${XDG_CACHE_HOME:-~/.cache}/zero-breach-triage/indicators/`, the toolkit's own default, so the release binary and this front-end share them |
| Reports | `${XDG_STATE_HOME:-~/.local/state}/scomp-link/zero-breach/reports/`: `scan-<date>-<time>.{json,txt}`, `homenet-….json`, `household-….html` (folder mode 700). They hold paths and browsing traces, so treat them as private. |
| Bluetooth library | `${XDG_CACHE_HOME:-~/.cache}/scomp-link/zero-breach-venv/`, only after you accept it in the tracker check |

Every scan writes a new pair of files. The toolkit will not replace an existing file in
a folder it scans.

## Symlinked home folders (Fedora Atomic, Bazzite, Silverblue, Kinoite)

The toolkit refuses to read any path that passes through a symlink, and it builds every
path from `$HOME`. On Fedora Atomic `/home` is a link to `var/home`, so run directly:

- `--update` fails with
  `indicator cache /home/<you>/.cache/…: symlink or reparse point was not followed: /home`.
- A scan "finishes" in about a second. It skips every browser profile, shell history,
  shell profile, autostart entry and systemd user unit, and reports them only as gaps
  (exit code 3).

This front-end runs the toolkit with `HOME`, `XDG_CACHE_HOME`, its working folder and
every path it passes resolved to the real folder (`/var/home/<you>`), so those checks
run. The toolkit's own guard is left as it is. On the same host, one check is still
reported as a gap: `/usr/local` is a link too (`/usr/local/lib/systemd/system`), and
fixing that is up to the toolkit.

## Not covered here

- **Look through Windows' own records** (`--hunt-windows` with no file) reads only the computer
  it runs on, and only on Windows. scomp-link runs on Linux, macOS and WSL, so export the logs
  on the Windows computer and use *Open a Windows log file (.evtx)*.
- Applying a fix by name (`--fix-it NAME`, `--undo-fix`): every automatic fix is a Windows setting.
- Phone acquisition and helper packages: `--collect-android`, `--make-iphone-backup`,
  `--package-for-helper`, `--verify-package`, `--evidence-bundle`, `--share-json`,
  `--export-blocklist`, `--training`.

Run them directly with the same environment:

```sh
HOME="$(cd ~ && pwd -P)" python3 -I -X utf8 \
  ~/.cache/scomp-link/zero-breach-toolkit/scan/zero-breach-toolkit.py --help
```
