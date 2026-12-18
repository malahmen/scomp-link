# Scomp-Link

A TUI-powered shell script launcher and management framework. Drop your scripts into the folder and access them through a beautiful interactive menu.

## What is Scomp-Link?

Scomp-Link is a **framework for organizing and launching shell scripts** via an interactive terminal interface. It automatically discovers any `.sh` script in its directory and presents them in a gum-powered TUI menu.

**Use it to:**

- Organize your personal automation scripts in one place
- Launch scripts without remembering file names or paths
- Share script collections with your team
- Build your own TUI-driven tooling

## Features

- **Auto-Discovery** - Any `.sh` file in the directory appears in the menu automatically
- **Interactive TUI** - Powered by [gum](https://github.com/charmbracelet/gum) for beautiful terminal interfaces
- **Zero Config** - Just drop scripts in and they work
- **Cross-Platform** - Supports macOS, Linux, Windows (via WSL) and Android (via [Termux](#termux-android))
- **Bash 4+ Handling** - Automatically finds modern bash on macOS (which ships with bash 3.2)
- **Standalone Export** - Bundle any script into a self-contained, scomp-link-free folder (`export.sh`)
- **Trash Compactor** - Multi-select scripts and delete their folders, confirming each one (`trash-compactor.sh`)

## Included Scripts

Scomp-Link comes with several ready-to-use scripts organized by category. Each links to its full reference under [`docs/scripts/`](docs/scripts/).

### Infrastructure

| Script                                        | Description                                                                 |
| --------------------------------------------- | --------------------------------------------------------------------------- |
| [`kind.sh`](docs/scripts/kind.md)             | Create and manage Kind Kubernetes clusters                                  |
| [`karpenter.sh`](docs/scripts/karpenter.md)   | Local dev/test Karpenter install (from source, KWOK provider) on any K8s cluster |
| [`ansible.sh`](docs/scripts/ansible.md)       | Install and manage Ansible (core + collections) via mise, user-local        |
| [`argo.sh`](docs/scripts/argo.md)             | Install and manage Argo Workflows, Argo CD & Argo Events                    |
| [`akinn_tui.sh`](docs/scripts/akinn.md)       | Provision an Ubuntu/Raspberry Pi node as a Kubernetes master/worker (Akinn) |
| [`docker.sh`](docs/scripts/docker.md)         | Install, uninstall, start/stop, and check the status of Docker itself (Linux) |
| [`k9s.sh`](docs/scripts/k9s.md)               | Install and launch k9s, terminal UI for Kubernetes                          |
| [`lazydocker.sh`](docs/scripts/lazydocker.md) | Install and launch lazydocker, terminal UI for Docker                       |
| [`lazygit.sh`](docs/scripts/lazygit.md)       | Install and launch lazygit, terminal UI for git                             |

### Databases

All database scripts follow the same pattern: Docker, kind, or K8s target (picked at runtime), multiple named instances (container name or namespace/release prompted per session), install/status/connect/uninstall actions plus a K8s `port-forward` toggle. Exceptions: Qdrant has `health-check` instead of `connect`; Redis adds `list-queues`. K8s connect/port-forward paths use `nc` for readiness checks.

Credentials are asked for (or generated, if left empty) only for **new** data. Recreating a container on a kept data volume, or upgrading an existing Helm release, keeps the credentials the data was created with - read back from the old container, or reused with `helm upgrade --reuse-values` - because the images apply them only to an empty data directory and would ignore new ones. A volume whose container is gone asks for the existing credentials instead of generating any. The same holds for Grafana's admin, Harbor's admin password and n8n's encryption key.

| Script                                    | Targets      | Description                                    |
| ----------------------------------------- | ------------ | ---------------------------------------------- |
| [`postgres.sh`](docs/scripts/postgres.md) | Docker · K8s | PostgreSQL - install, connect, manage          |
| [`mariadb.sh`](docs/scripts/mariadb.md)   | Docker · K8s | MariaDB - install, connect, manage             |
| [`mysql.sh`](docs/scripts/mysql.md)       | Docker · K8s | MySQL - install, connect, manage               |
| [`mongodb.sh`](docs/scripts/mongodb.md)   | Docker · K8s | MongoDB - install, connect, manage             |
| [`redis.sh`](docs/scripts/redis.md)       | Docker · K8s | Redis - install, connect, queue listing        |
| [`qdrant.sh`](docs/scripts/qdrant.md)     | Docker · K8s | Qdrant vector database - install, health-check |
| [`influxdb.sh`](docs/scripts/influxdb.md) | Docker · K8s | InfluxDB 2.x time-series database              |

### Observability

| Script                                        | Targets      | Description                                         |
| --------------------------------------------- | ------------ | --------------------------------------------------- |
| [`lgtm.sh`](docs/scripts/lgtm.md)             | Docker · K8s | Full LGTM stack (Loki, Grafana, Tempo, Mimir, OTel) |
| [`prometheus.sh`](docs/scripts/prometheus.md) | K8s          | Prometheus with optional components                 |
| [`grafana.sh`](docs/scripts/grafana.md)       | Docker · K8s | Grafana with datasource provisioning                |
| [`dozzle.sh`](docs/scripts/dozzle.md)         | Docker · K8s | Real-time container log viewer (no Helm required)   |

### Platform

| Script                                | Targets      | Description               |
| ------------------------------------- | ------------ | ------------------------- |
| [`harbor.sh`](docs/scripts/harbor.md) | K8s          | Harbor container registry |
| [`n8n.sh`](docs/scripts/n8n.md)       | Docker · K8s | n8n workflow automation   |

### AI / ML

| Script                                    | Description                                                               |
| ----------------------------------------- | ------------------------------------------------------------------------- |
| [`lmstudio.sh`](docs/scripts/lmstudio.md) | Install and manage LM Studio (Flatpak), headless service support included; `bench` measures each model's generation and prefill speed on this host |
| [`speaches.sh`](docs/scripts/speaches.md) | Speaches speech server (OpenAI-compatible speech-to-text and text-to-speech) - install, models, round-trip test, speed bench; Podman (systemd user service) · Docker · K8s |
| [`protocol.sh`](docs/scripts/protocol.md) | protocol, the conversion API (marker · markitdown · transcription behind one non-blocking API) - build from source, install, status, round-trip test; Podman (systemd user services) |

### Gaming

| Script                                                               | Targets      | Description                                                              |
| -------------------------------------------------------------------- | ------------ | ------------------------------------------------------------------------ |
| [`bazzite-utils/bazzite-utils.sh`](docs/scripts/bazzite-utils.md)    | -            | EA App staged-update fix + Ubisoft Connect offscreen-window fix + KDE greeter refresh-rate fix + per-device keyd keyboard remap + Wine keyboard-focus fix |
| [`comfyengine/comfyengine.sh`](docs/scripts/comfyengine.md)          | -            | Build & install the ComfyEngine memory scanner from source               |
| [`gameconqueror/gameconqueror.sh`](docs/scripts/gameconqueror.md)    | -            | Build & install GameConqueror/scanmem (GUI memory scanner) from source   |
| [`wow-vmangos-nordrassil/wow-vmangos-nordrassil.sh`](docs/scripts/wow-vmangos-nordrassil.md) | Docker · K8s | Build, containerize, and deploy a VMaNGOS vanilla WoW server — front-end for the standalone [nordrassil](https://github.com/malahmen/nordrassil) engine |
| [`wow-cmangos-teldrassil/wow-cmangos-teldrassil.sh`](docs/scripts/wow-cmangos-teldrassil.md) | Podman · Docker | Build, run and manage a cmangos-classic vanilla WoW server with playerbots and shape its bots (roster, guilds, optional LLM chat, attunements, search) — front-end for the standalone [teldrassil](https://github.com/malahmen/teldrassil) engine |
| [`wow-dark-portal/wow-dark-portal.sh`](docs/scripts/wow-dark-portal.md) | -            | Configure & launch multiple vanilla WoW clients under Wine (multiboxing) — front-end for the standalone [dark-portal](https://github.com/malahmen/dark-portal) engine |

### Utilities

| Script                                                  | Description                                                                 |
| ------------------------------------------------------- | --------------------------------------------------------------------------- |
| [`starlight/starlight_astro.sh`](docs/scripts/starlight.md) | Create and manage Starlight documentation sites, including sites served live over an existing folder of Markdown |
| [`protocol-droid/protocol-droid.sh`](docs/scripts/protocol-droid.md) | Convert PDF/Office/audio/etc -> Markdown/JSON (local or scalable service) — front-end for the standalone [protocol-droid](https://github.com/malahmen/protocol-droid) engine, a multi-backend converter driving [marker](https://github.com/datalab-to/marker) and [Microsoft markitdown](https://github.com/microsoft/markitdown) |
| [`holo-convert`](docs/scripts/holo-convert.md)         | Convert documents (Markdown ↔ PDF/DOCX) — front-end for the standalone [holo-convert](https://github.com/malahmen/holo-convert) engine |
| [`bmad/bmad.sh`](docs/scripts/bmad.md)                 | Manage BMAD-METHOD projects — create, update BMAD version, delete project |
| [`younglings-key/younglings-key.sh`](docs/scripts/younglings-key.md) | Generate certificates (self-signed/CSR/template/convert) — front-end for the standalone [younglings-key](https://github.com/malahmen/younglings-key) engine |
| [`navicomputer/navicomputer.sh`](docs/scripts/navicomputer.md) | Manage SSH profiles in `~/.ssh/config` — front-end for the standalone [navicomputer](https://github.com/malahmen/navicomputer) engine |
| [`mind-trick/mind-trick.sh`](docs/scripts/mind-trick.md) | Scrub commit-message trailers (e.g. AI co-author) from git history — front-end for the standalone [mind-trick](https://github.com/malahmen/mind-trick) engine |
| [`holonet-sync/holonet-sync.sh`](docs/scripts/holonet-sync.md) | Reconcile repos both ways between Gitea and GitHub — branches, tags, auto-merge, never a force-push — front-end for the standalone [holonet-sync](https://github.com/malahmen/holonet-sync) engine, which also runs unattended from cron |
| [`astromech/astromech.sh`](docs/scripts/astromech.md) | Keep every git repo under your folders on a fresh main/master — commits feature-branch work, stashes changes on main, `pull --rebase`, never pushes — plus tidying local branches the trunk already holds (`git branch -d`, after showing you the list) and a toggle for git's `fetch.prune`; front-end for the standalone [astromech](https://github.com/malahmen/astromech) engine, which also runs from cron |
| [`thermal-exhaust-port/thermal-exhaust-port.sh`](docs/scripts/thermal-exhaust-port.md) | Stepped fan curve for machines whose fans the embedded controller owns rather than hwmon PWM (a Framework Desktop exposes no `pwm*` nodes at all, so fan-control and `fancontrol` have nothing to drive) — temperature → duty steps with one-sided hysteresis, driving the EC through `ectool`; front-end for the standalone [thermal-exhaust-port](https://github.com/malahmen/thermal-exhaust-port) engine, which runs as a systemd service |
| [`edcmea/edcmea.sh`](docs/scripts/edcmea.md) | Elite Dangerous commodity market alerts - watch rules (commodity, price, pad, distance, data age; fleet carriers left out) over Ardent Insight's market data, emailed through Charm's pop when a station pays enough, and the schedule (systemd user timer or crontab); front-end for the standalone [EDCMEA](https://github.com/malahmen/EDCMEA) engine, made for cron |
| [`carbonite/carbonite.sh`](docs/scripts/carbonite.md) | Fan curve for desktop boards whose headers *are* hwmon PWM (an MSI board's NCT6687) but sit on a BIOS curve — writes a temperature → duty curve into CoolerControl over its API (Graph profile per sensor, Mix of the hottest, one-sided hysteresis) and reads it back, the AIO pump pinned at 100% by name (header labels lie), and per-fan floors for fans that stall; front-end for the standalone [carbonite](https://github.com/malahmen/carbonite) engine |
| [`restraining-bolt/restraining-bolt.sh`](docs/scripts/restraining-bolt.md) | Find processes that keep a CPU busy for no reason - a helper spinning on a dead connection, anything busy while you are away or for hours - and decide: kill it (the question names it, Enter is No, a recycled pid is refused), allow it, or add an autokill rule; plus the timer that scans every few minutes and notifies with Kill / Ignore buttons. Linux; front-end for the standalone [restraining-bolt](https://github.com/malahmen/restraining-bolt) engine, made for a systemd timer or cron |
| [`kessel-run/kessel-run.sh`](docs/scripts/kessel-run.md) | Connection speed test - internet latency, jitter, download and upload against Cloudflare's speed endpoints (curl, nothing to install), LAN throughput both ways with iperf3 to another machine, started there over ssh as a one-shot server, and the path - every hop's loss and latency plus how fast each of your routers sets up new connections, with a verdict naming the slow hop - to tell a slow line from a slow home network, and which router |

### Security

| Script                                        | Description                                                                 |
| --------------------------------------------- | --------------------------------------------------------------------------- |
| [`zero-breach/zero-breach.sh`](docs/scripts/zero-breach.md) | Check this computer, chosen files or a phone backup for published traces of mercenary spyware (Pegasus, Predator, Graphite, Candiru…) — read-only, offline scans, a verdict and summary from the JSON report, saved scans and indicator updates, plus the toolkit window's other checks (suspicious files, links, messages, emails and QR codes, fingerprint look-ups, home network, hidden Wi-Fi, Bluetooth trackers, network recordings, router/Pi-hole DNS logs, forensic-extraction signs, online accounts, startup items, Windows .evtx logs, a household report and live connections); front-end for the third-party [Zero Breach Toolkit](https://github.com/interplains/Zero-Breach-Toolkit), pinned to a release tag and run so a symlinked `/home` (Fedora Atomic) does not hide your browsers from it |

---

## Quick Start

```bash
# Clone the repository
git clone https://github.com/your-username/scomp-link.git
cd scomp-link

# Run the bootstrap installer (one-time setup)
./setup.sh
```

The setup script will:

1. Detect your operating system
2. Install required dependencies (curl, mise, bash 4+ on macOS, gum, vim, tree) and persist mise activation in your shell profile
3. Optionally install Node.js LTS
4. Launch the main menu

## Requirements

### Automatically Installed

- [mise](https://mise.jdx.dev/) - Version manager for development tools
- [gum](https://github.com/charmbracelet/gum) - TUI library
- git - Version control (needed by most engine front-ends, each of which clones its own repo)
- vim - Text editor
- tree - Directory visualization

### System Requirements

- **macOS**: Xcode Command Line Tools (`xcode-select --install`)
- **Linux**: apt (Debian/Ubuntu) or dnf (Fedora/RHEL) package manager
- **Windows**: WSL2 with a Linux distribution installed
- **Android**: [Termux](https://termux.dev) from F-Droid or GitHub (see [Termux](#termux-android))

### Optional Dependencies

| Tool                        | Required For                                          |
| --------------------------- | ----------------------------------------------------- |
| Docker                      | Any Docker-target script                              |
| kubectl                     | Any Kubernetes-target script                          |
| helm                        | K8s database, observability, and platform scripts     |
| kind                        | Kind cluster management                               |
| Node.js                     | Starlight documentation sites, bmad (npx bmad-method) |
| pandoc                      | holo-convert (document conversion)                    |
| TeX Live (xelatex/lualatex) | holo-convert PDF output                               |
| openssl                     | younglings-key certificate generation                 |
| redis-cli                   | Redis connect and queue listing (prompted at runtime) |
| jq                          | navicomputer (SSH profile manager), holonet-sync engine, kessel-run LAN test |
| curl                        | Akinn, Argo, kessel-run                               |
| flock, git (>= 2.38)        | holonet-sync engine (offered via dnf/apt/rpm-ostree from its menu) |
| nc (netcat)                 | K8s port-forward/connect readiness checks (DB, observability, platform scripts; not auto-checked) |
| docker-compose (v1 binary)  | lgtm and dozzle Docker targets (not auto-checked)     |
| psql, mysql/mariadb, mongosh | DB connect on the K8s target (prompted at runtime)   |
| go, make, ko                | karpenter local from-source build (go required; make/ko offered) |
| lsof or ss                  | kind port-conflict check, lgtm/dozzle port checks     |
| xdotool, wmctrl             | bazzite-utils (auto-installed via dnf/apt/rpm-ostree)  |
| keyd                        | bazzite-utils `lofree-edge-fix` only (COPR-layered on Fedora Atomic, `dnf`/`apt` elsewhere; requires a reboot on rpm-ostree hosts) |
| mtr or tracepath            | kessel-run `path` (mtr gives loss per hop; tracepath, from iputils, needs no privilege anywhere) |
| iperf3                      | kessel-run `lan` only, on both machines (offered here via Homebrew or dnf/apt/rpm-ostree; never installed on the other machine) |
| ectool                      | thermal-exhaust-port engine (ships with the host's EC/firmware tooling; already in the Bazzite image — not installable from a package manager) |
| curl, jq, coolercontrold    | carbonite engine (CoolerControl is a host package with its own GUI; the engine needs a write-access token from it, not root) |
| python3 (>= 3.9), pop       | EDCMEA engine (pop sends the alerts: `brew install pop`, or https://github.com/charmbracelet/pop) |
| uv, python3                 | bmad                                                  |
| flatpak, Xvfb, systemd      | lmstudio (Linux only)                                 |
| podman (>= 4.4), systemd    | speaches Podman target (Linux only; podman installed via dnf/apt/rpm-ostree if missing) |
| podman (>= 4.5), systemd, git | protocol (Linux only; builds its images from source) |
| python3 (>= 3.8), git       | zero-breach (git only for the first download of the toolkit) |

> **Helm** is checked at runtime and can be auto-installed via `mise` if missing. **kubectl** is checked but not installed by the shared helpers; only `kind.sh` and `karpenter.sh` install it themselves via `mise`.

## Usage

After setup, run the main launcher:

```bash
./init.sh
```

Or re-run setup to bootstrap dependencies:

```bash
./setup.sh
```

## File conversion — holo-convert

Markdown ↔ PDF / DOCX conversion is provided by **[holo-convert](https://github.com/malahmen/holo-convert)**, a standalone, gum-free engine kept in its own repository. scomp-link ships only the interactive front-end (`scripts/holo-convert/holo-convert.sh`), auto-discovered in the launcher menu like any other script.

The front-end resolves the engine automatically — an explicit `$HOLO_CONVERT_DIR`, then a local sibling checkout, then a cached clone under `~/.cache/scomp-link/`, then a fresh `git clone` from the public repo — collects options via gum, and runs the engine with the matching flags. On a missing dependency it offers to run the engine's `--setup` and retry.

You can also drive the engine directly, without the TUI:

```bash
holo-convert.sh --from md --to pdf --toc --title-page doc.md
holo-convert.sh --setup --to docx        # install dependencies
holo-convert.sh --help
```

## Exporting a Script

Any script can be exported as a **standalone, self-contained folder** that runs
on its own — no scomp-link checkout, no `init.sh`, no `_common/` parent.

```bash
./export.sh                   # pick a script + target interactively
./export.sh postgres ~/pg     # or pass them directly
```

You can also trigger it from the launcher: pick **“Export a script → standalone folder”** at the top of the `init.sh` menu.

The result is a **flat** directory:

```
~/pg/
  postgres.sh                             # the script (+ any co-located assets)
  ui.sh deps.sh cluster.sh portforward.sh # only the _common helpers it sources
  setup.sh                                # slimmed bootstrap — floor + this script's deps
  wsl-setup.ps1                           # Windows/WSL bootstrap
```

Run it anywhere:

```bash
cd ~/pg
bash setup.sh          # once — installs dependencies
bash postgres.sh
```

This works because every script is **vendor-aware**: it sources shared helpers
from `../_common` when run inside this repo, and falls back to helpers sitting
**alongside** it when exported. What the slimmed `setup.sh` installs is driven
by each script's [export manifest](#export-manifest). See
[docs on exporting](docs/export.md) for the full mechanics.

## Removing Scripts — trash-compactor

`trash-compactor.sh` deletes scripts from `scripts/`. Each script's **whole
folder** goes: the `.sh`, its subfolders and all its files.

```bash
./trash-compactor.sh                  # multi-select: Tab to mark, Enter to continue
./trash-compactor.sh postgres redis   # or name the folders directly
```

Before deleting each folder, it lists the files inside and asks for
confirmation (the default answer is *No*). The shared folders (`_common`,
`_templates`) are never offered. You can also start it from the launcher:
pick **“Trash compactor → delete scripts”** at the top of the `init.sh` menu.

Only `scripts/` is touched. Remove the matching `docs/scripts/<name>.md` and the
README rows by hand. Deleted tracked files can be restored with `git restore scripts/<name>`.

## Adding Your Own Scripts

Create a folder under `scripts/` and drop your `.sh` file inside it:

```bash
# Example: add your custom script
mkdir -p scripts/deploy
cp ~/my-scripts/deploy.sh scripts/deploy/

# It will appear in the menu next time you run init.sh
./init.sh
```

**That's it.** The launcher auto-discovers all `.sh` files one level deep inside `scripts/` (excluding folders listed in `EXCLUDED_DIRS`, such as `_common` and `_templates`).

**Starting from a template.** Rather than a blank file, copy one of the skeletons in [`scripts/_templates/`](scripts/_templates/) — `service.sh` (Docker/K8s deploy), `engine-frontend.sh` (thin front-end for a standalone flag-driven engine), or `build-from-source.sh` (Linux build-from-source) — into `scripts/<name>/<name>.sh` and replace the `TODO`/`foo` placeholders. See the [templates README](scripts/_templates/README.md).

### Script Guidelines

For best results, your scripts should:

1. **Use gum for interaction** - Provides consistent UX across all scripts
2. **Start with the shebang** - `#!/usr/bin/env bash`
3. **Use strict mode** - `set -euo pipefail`
4. **Source `_common/` vendor-aware** - Resolve `COMMON_DIR` so the script also works when [exported](#exporting-a-script) (deps sit alongside it instead of in `../_common`)
5. **Declare an export manifest** - so a standalone export knows what to install
6. **Add a `# description:` header** - a one-line summary the launcher shows next to the script in the picker (and filters on), e.g. `# description: Manage SSH profiles in ~/.ssh/config`
7. **Add a `# termux:` header if it cannot run on Android** - the reason, e.g. `# termux: needs Docker`; the launcher hides the script on [Termux](#termux-android)

Example script template:

```bash
#!/usr/bin/env bash
# export-setup: kubectl helm      # tools the standalone-export setup.sh installs
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# Shared helpers: ../_common in the repo, or alongside this script when exported.
if [[ -d "${SCRIPT_DIR}/../_common" ]]; then
    COMMON_DIR="${SCRIPT_DIR}/../_common"
else
    COMMON_DIR="${SCRIPT_DIR}"
fi
source "${COMMON_DIR}/ui.sh"
source "${COMMON_DIR}/cluster.sh"

# Check dependencies
command -v gum &>/dev/null || { echo "[error] gum is required. Run setup.sh first." >&2; exit 1; }

header "My Script"

# Your script logic here
ACTION=$(gum choose "Option 1" "Option 2" "Quit")

case "$ACTION" in
    "Option 1") info "Running option 1..." ;;
    "Option 2") info "Running option 2..." ;;
    "Quit") exit 0 ;;
esac
```

<a name="export-manifest"></a>
#### Export manifest

Add a `# export-setup:` comment near the top so [`export.sh`](#exporting-a-script)
knows what the standalone `setup.sh` should install beyond the framework floor
(`curl` / `mise` / `bash` / `gum`):

```bash
# export-setup: kubectl helm     # installed via mise (fallback: brew/apt/dnf)
```

- `vim`, `tree`, `node` map to `setup.sh`'s own `ensure_*` steps.
- Any other token is installed best-effort via `mise` (then `brew`/`apt`/`dnf`);
  whatever can't be pre-installed is resolved by your script's runtime checks.
- **No manifest** (or a plain `# ... no extra setup deps` note) → the export
  ships the floor only, which is right for OS packages, daemons, or apps that
  your script provisions at runtime.

---

## Project Structure

```
scomp-link/
├── setup.sh                          # Bootstrap installer
├── init.sh                           # Main TUI launcher
├── export.sh                         # Export a script as a standalone folder
├── trash-compactor.sh                # Delete script folders (multi-select, per-folder confirm)
├── wsl-setup.ps1                     # Windows WSL bootstrap
│
├── tests/                            # Front-end tests, driven through a gum stub
│   ├── run-all.sh                    # runs every tests/test-*.sh
│   ├── stubs/gum                     # scripted answers instead of a terminal
│   ├── lib/service-stubs.sh          # recording docker/podman/kubectl/helm/kind for the service tests
│   ├── test-astromech.sh             # the astromech front-end
│   ├── test-bazzite-utils.sh         # bazzite-utils wine-focus-fix (staged prefixes and /proc, fake wine)
│   ├── test-carbonite.sh             # the carbonite front-end (real engine, fake CoolerControl)
│   ├── test-edcmea.sh                # the EDCMEA front-end (fake engine, recording crontab/systemctl)
│   ├── test-git-optional.sh          # the front-ends without git: a local engine still runs
│   ├── test-holo-convert.sh          # the holo-convert front-end (fake engine)
│   ├── test-lmstudio.sh              # the lmstudio bench (fake server, recording lms)
│   ├── test-mind-trick.sh            # the mind-trick front-end (fake engine)
│   ├── test-navicomputer.sh          # the navicomputer front-end (real engine, temp ~/.ssh): key deletion
│   ├── test-protocol.sh              # the protocol front-end
│   ├── test-restraining-bolt.sh      # the restraining-bolt front-end (real engine, real throwaway processes)
│   ├── test-service-credentials.sh   # the service scripts keep a kept volume's / release's credentials
│   ├── test-service-dozzle.sh        # dozzle: auth only with v11+ (password on stdin); port-forward failure stays in the TUI
│   ├── test-service-kube-context.sh  # the service scripts act only on the chosen kube-context
│   ├── test-service-paths.sh         # dozzle uninstall / lgtm purge delete only folders they created
│   ├── test-service-secrets.sh       # the service scripts' auto-generated secrets
│   ├── test-speaches.sh              # the speaches front-end
│   ├── test-starlight.sh             # the starlight front-end
│   ├── test-termux.sh                # Termux: setup.sh's detection, pkg in deps.sh, the launcher's '# termux:' filter
│   ├── test-thermal-exhaust-port.sh  # the thermal-exhaust-port front-end
│   ├── test-wow-cmangos-teldrassil.sh # the teldrassil front-end (fake engine)
│   ├── test-wow-vmangos-nordrassil.sh # the nordrassil front-end's restore (fake engine)
│   └── test-zero-breach.sh           # the zero-breach front-end (fake toolkit, symlinked home, offline pinned clone)
│
└── scripts/                          # All runnable scripts live here
    │
    ├── _common/                       # [Shared] Sourced by app scripts, not run directly
    │   ├── cluster.sh                 # Deployment target detection (docker/kind/k8s)
    │   ├── ui.sh                      # gum display helpers (header, info, warn, …)
    │   ├── deps.sh                    # helm/kubectl/docker checks, repo management,
    │   │                              #   dnf/apt/rpm-ostree package install helpers
    │   ├── portforward.sh             # Port-forward pid-file helpers (also reused for
    │   │                              #   tracking arbitrary background processes; per-user
    │   │                              #   0700 folder), and svc_publish (SCOMP_BIND_ADDR)
    │   ├── conf.sh                    # KEY=%q settings files, read without `source`
    │   ├── gh_releases.sh             # GitHub release fetching helpers
    │   ├── owned_dirs.sh              # folders a script created (marker) - the only ones it may delete
    │   ├── secret.sh                  # _gen_secret (pipefail-safe random secrets)
    │   └── windows.sh                 # X11/XWayland window discovery (wmctrl + xdotool)
    │
    ├── _templates/                     # [Excluded] Skeletons for new scripts, not run directly
    │   ├── service.sh                  #   Docker/K8s deploy archetype
    │   ├── engine-frontend.sh          #   thin front-end for a standalone flag-driven engine
    │   └── build-from-source.sh        #   Linux build-from-source archetype
    │
    ├── # Infrastructure
    ├── akinn/
    │   └── akinn_tui.sh              # Akinn node installer front-end (master/worker)
    ├── argo/
    │   └── argo.sh                   # Argo Workflows, CD & Events manager
    ├── karpenter/
    │   └── karpenter.sh              # Karpenter local dev install (from source + KWOK)
    ├── kind/
    │   └── kind.sh                   # Kind cluster manager
    ├── docker/
    │   └── docker.sh                 # Install/uninstall/start/stop/status for Docker itself
    ├── k9s/
    │   └── k9s.sh                    # k9s: Kubernetes terminal UI (install + launch)
    ├── lazydocker/
    │   └── lazydocker.sh             # lazydocker: Docker terminal UI (install + launch)
    ├── lazygit/
    │   └── lazygit.sh                # lazygit: git terminal UI (install + launch)
    │
    ├── # Databases
    ├── postgres/
    │   └── postgres.sh               # PostgreSQL (Docker · K8s)
    ├── mariadb/
    │   └── mariadb.sh                # MariaDB (Docker · K8s)
    ├── mysql/
    │   └── mysql.sh                  # MySQL (Docker · K8s)
    ├── mongodb/
    │   └── mongodb.sh                # MongoDB (Docker · K8s)
    ├── redis/
    │   └── redis.sh                  # Redis + queue inspector (Docker · K8s)
    ├── qdrant/
    │   └── qdrant.sh                 # Qdrant vector database (Docker · K8s)
    ├── influxdb/
    │   └── influxdb.sh               # InfluxDB 2.x (Docker · K8s)
    │
    ├── # Observability
    ├── lgtm/
    │   └── lgtm.sh                   # LGTM stack: Loki, Grafana, Tempo, Mimir, OTel
    ├── prometheus/
    │   └── prometheus.sh             # Prometheus (K8s only)
    ├── grafana/
    │   └── grafana.sh                # Grafana + datasource provisioning (Docker · K8s)
    ├── dozzle/
    │   ├── dozzle.sh                 # Dozzle log viewer (Docker · K8s)
    │   └── templates/                # docker-compose + k8s manifest templates
    │
    ├── # Platform
    ├── harbor/
    │   └── harbor.sh                 # Harbor container registry (K8s only)
    ├── n8n/
    │   └── n8n.sh                    # n8n workflow automation (Docker · K8s)
    │
    ├── # AI / ML
    ├── lmstudio/
    │   └── lmstudio.sh               # LM Studio install/manage, headless service, bench
    ├── speaches/
    │   └── speaches.sh               # Speaches speech server (Podman · Docker · K8s)
    ├── protocol/
    │   └── protocol.sh               # protocol conversion API (Podman)
    │
    ├── # Gaming
    ├── bazzite-utils/
    │   ├── bazzite-utils.sh          # EA App / Ubisoft Connect / KDE greeter / Lofree Edge keyd / Wine focus fixes
    │   └── templates/
    │       └── lofree-edge.conf      # keyd remap for lofree-edge-fix
    ├── comfyengine/
    │   └── comfyengine.sh            # ComfyEngine memory scanner (build from source)
    ├── gameconqueror/
    │   └── gameconqueror.sh          # GameConqueror/scanmem (build from source)
    ├── wow-vmangos-nordrassil/
    │   └── wow-vmangos-nordrassil.sh  # front-end for the nordrassil VMaNGOS server engine (Docker · K8s)
    ├── wow-cmangos-teldrassil/
    │   └── wow-cmangos-teldrassil.sh  # front-end for the teldrassil cmangos + playerbots server engine
    ├── wow-dark-portal/
    │   └── wow-dark-portal.sh         # front-end for the dark-portal Wine multibox client engine
    │
    ├── # Utilities
    ├── starlight/
    │   ├── starlight_astro.sh        # Starlight documentation manager
    │   └── converter/
    │       └── convert.sh            # per-project doc converter (runs the holo-convert engine vendored at scaffold time)
    ├── holo-convert/
    │   └── holo-convert.sh           # front-end for the holo-convert engine (its own repo)
    ├── navicomputer/
    │   └── navicomputer.sh           # front-end for the navicomputer SSH-profile engine (its own repo)
    ├── mind-trick/
    │   └── mind-trick.sh             # front-end for the mind-trick git-history-scrub engine (its own repo)
    ├── protocol-droid/
    │   └── protocol-droid.sh         # front-end for the protocol-droid doc-conversion engine (marker + markitdown backends; its own repo)
    ├── holonet-sync/
    │   └── holonet-sync.sh           # front-end for the holonet-sync Gitea <-> GitHub reconciler engine (its own repo)
    ├── astromech/
    │   └── astromech.sh              # front-end for the astromech repo-maintenance engine (its own repo)
    ├── thermal-exhaust-port/
    │   └── thermal-exhaust-port.sh   # front-end for the thermal-exhaust-port EC fan-curve engine (its own repo)
    ├── carbonite/
    │   └── carbonite.sh              # front-end for the carbonite CoolerControl fan-curve engine (its own repo)
    ├── edcmea/
    │   └── edcmea.sh                 # front-end for the EDCMEA market-alert engine (its own repo, made for cron)
    ├── restraining-bolt/
    │   └── restraining-bolt.sh       # front-end for the restraining-bolt rogue-process engine (its own repo, made for a timer)
    │
    ├── # Security
    ├── zero-breach/
    │   └── zero-breach.sh            # front-end for Zero Breach Toolkit (third-party, pinned release tag)
    │
    └── your-script/
        └── your-script.sh            # Add your own scripts here
```

**Core files** (`setup.sh`, `init.sh`) are the framework. Scripts placed under `scripts/<folder>/` are auto-discovered and shown in the menu. The `_common/` folder is excluded from the menu since it contains shared libraries sourced by other scripts.

---

## Termux (Android)

scomp-link runs in [Termux](https://termux.dev), installed from F-Droid or
GitHub (the Play Store build is outdated):

```bash
pkg install git
git clone https://github.com/malahmen/scomp-link.git
cd scomp-link
./setup.sh
```

`setup.sh` recognises Termux and installs with `pkg`, without sudo. It skips
mise, because gum and Node.js come from `pkg` there. The package helpers in
`scripts/_common/deps.sh` use `pkg` too, so a script that needs `jq`,
`traceroute` or `iperf3` installs it the same way.

Android gives apps no Docker, no systemd and no desktop, so the scripts that
need one say why in a `# termux: <reason>` header, and the launcher leaves
them out. It shows how many it hid; `SCOMP_SHOW_ALL=1 ./init.sh` lists them
anyway. What works there:

- the tools: kessel-run (no `mtr` - it falls back to `traceroute`), k9s and
  lazygit (from `pkg`), holo-convert, younglings-key, mind-trick, holonet-sync
  and the other engine front-ends;
- the service scripts, against a Kubernetes cluster only: `pkg install kubectl
  helm` and copy the cluster's kubeconfig to `~/.kube/config`;
- `export.sh`: an exported script's `setup.sh` installs with `pkg` too.

A new script that cannot work on Android should carry the header:

```bash
# description: Manage the local Docker engine
# termux: Android gives apps no way to run Docker
```

---

## Configuration

### SCOMP_BIND_ADDR

The service scripts publish container ports on `127.0.0.1` - what their
summaries always said - instead of every interface (Kamino 196). To reach a
service from the LAN, set `SCOMP_BIND_ADDR=0.0.0.0` (or the host's LAN
address) and install it again so the container is recreated. Dozzle refuses a
non-loopback address while its authentication is off: it hands out the Docker
socket.

Two are LAN services, published on every interface (`0.0.0.0`) by default,
deliberately, and say so when installed: **speaches** and **protocol**, whose
purpose is other machines reaching them (Kamino 235). `SCOMP_BIND_ADDR`
overrides them the same way - `127.0.0.1` keeps one on this machine.

### GUM_INPUT_WIDTH

On macOS/zsh, gum v0.15+ has a known double-render bug. The setup script will prompt you to set `GUM_INPUT_WIDTH` to fix this. This value is saved to your shell profile.

### Document conversion assets

Conversion assets — pandoc Lua filters, the code-block theme, the DOCX reference
documents, and title-page templates — ship with the **holo-convert** engine in
its `.fcc/` directory and are copied into a working `./.fcc/` in the current
directory on first run (so they can be customized per project). Title-page
templates live in `.fcc/title-pages/` and support `{{TITLE}}` and `{{IMAGE}}`
placeholders.

### Starlight Projects

Generated projects include a `mise.toml` with useful tasks:

```bash
mise run dev          # Start development server
mise run build        # Build for production
mise run preview      # Preview production build
mise run convert      # Interactive: pick files, PDF or DOCX, TOC / title page / strip-rules prompts
mise run convert:pdf  # PDF preset: title page, TOC (depth 3), rules stripped, Helvetica
mise run convert:docx # DOCX preset: plain reference doc, TOC (depth 3)
```

---

## Windows Installation

For Windows users with WSL:

```powershell
# Run from PowerShell (as Administrator if needed)
.\wsl-setup.ps1
```

This will detect your WSL distribution and run the setup inside it.

---

## Troubleshooting

### Bash Version Issues (macOS)

macOS ships with Bash 3.2, but some scripts require Bash 4+. The launcher automatically detects and uses a newer bash from Homebrew if available:

- `/opt/homebrew/bin/bash` (Apple Silicon)
- `/usr/local/bin/bash` (Intel)

If you encounter issues, install bash via Homebrew:

```bash
brew install bash
```

### Missing Dependencies

Re-run the setup script to install missing dependencies:

```bash
./setup.sh
```

### Docker Issues

For Docker-target scripts, ensure Docker is running:

```bash
docker info
```

### Kubernetes Connectivity

If a script reports it cannot reach the cluster, verify your kubeconfig context:

```bash
kubectl config current-context
kubectl cluster-info
```

### Permission Errors

Some operations require sudo. On systems without passwordless sudo, you may need administrator assistance to install system packages.

---

## Roadmap

Scomp-Link is evolving into a comprehensive shell scripting framework:

- ~~**Shared Library** - Common functions for logging, prompts, validation~~ ✓ done (`scripts/_common/`)
- ~~**Standalone Export** - Bundle a script into a self-contained folder~~ ✓ done (`export.sh`)
- ~~**Script Templates** - Starting points for new scripts~~ ✓ done ([`scripts/_templates/`](scripts/_templates/) — service, engine-frontend, build-from-source skeletons)
- **Engine split** - Continue factoring scripts whose core is real, reusable logic into standalone flag-driven CLI engines (own repos) with a thin gum front-end here — see [`docs/engine-split-candidates.md`](docs/engine-split-candidates.md)

---

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Test on both macOS and Linux if possible
5. Submit a pull request

### Code Style

- Use `set -euo pipefail` at the start of scripts
- Follow existing patterns for error handling and user interaction
- A front-end whose behaviour is worth protecting gets a `tests/test-<name>.sh` (see below)
- Use gum for all user prompts and selections
- Add new scripts under `scripts/<folder>/` (auto-discovered by `init.sh`)
- Source `scripts/_common/cluster.sh` for deployment target selection (`select_target`); on kind/k8s pass `--context "$KUBE_CONTEXT"` (kubectl) / `--kube-context "$KUBE_CONTEXT"` (helm) on every call and never `kubectl config use-context` - it changes the user's current context in every terminal
- Source `scripts/_common/ui.sh` for consistent gum-based display helpers

### Tests

```bash
tests/run-all.sh            # a file that cannot run here is reported SKIP
tests/run-all.sh --strict   # ...and a skip fails the run (what CI does)
```

A front-end is driven through `tests/stubs/gum`, which answers `choose`,
`confirm` and `input` from a scripted list instead of a terminal, and echoes
the options and headers it was given — so a test can assert on which items a
menu actually offers. Like gum, `choose` takes its options from the arguments
or, given none, from stdin; and it **refuses an answer that was not offered**,
logging it so `run-all.sh` fails that file even if its checks passed. It used
to return the scripted answer whatever the menu held, so a picker listing the
wrong things passed every test. `esc` (or running out of answers) is the user
pressing Esc. `spin` runs its command and exits with the command's status, as
gum does. No network and no terminal: `file://` remotes only.

`input` and `write` open holding their `--value`, as gum does, so a **blank
answer is Enter** and returns the pre-filled value; `<clear>` is the user
emptying the field, `esc` (or no answer left) exits 130. `confirm` answers
`enter` with its `--default`. `filter` is `choose` with a search box, and
refuses what it did not offer. A command gum does not have exits 80, and one
the stub does not model fails and is logged: both used to print nothing and
exit 0, which a front-end reads as an empty answer (Kamino item 196, which also
found the teldrassil front-end saving every pre-filled answer - see
`tests/test-gum-stub.sh`).

The service scripts (databases, observability, platform) run against
recording stubs of `docker`, `docker-compose`, `podman`, `kubectl`, `helm` and
`kind` (`tests/lib/service-stubs.sh`) on a `PATH` without `/usr/local/bin` or
`/opt/homebrew/bin`, so no container runtime or cluster is ever reached.

The astromech, carbonite, thermal-exhaust-port, navicomputer and
restraining-bolt tests drive the real engine, found beside this repository
(`../astromech`, …) or through `$ASTROMECH`, `$CARBONITE`, `$TEP`,
`$NAVICOMPUTER` and `$RESTRAINING_BOLT`. Without one the file exits 77 and is reported
**SKIP** - it used to exit 0 and be reported PASS, which is how those three
had never run in CI.

What these tests are mostly for is the seam between a front-end and its
engine. The astromech one, for example, asks with gum and then tells the engine
the answer with `--yes`; if that pairing breaks, the engine falls back to its
own `/dev/tty` prompt — which it *can* open from inside the TUI — and you get
asked twice, or `--yes` is sent with nobody having been asked at all. The test
asserts on the flags the engine was actually invoked with, via a recording
wrapper, rather than on what appeared on screen.

### CI

[`.github/workflows/ci.yml`](.github/workflows/ci.yml) runs on every push to
`main`, every pull request, and on demand:

- **`shellcheck -S warning -x --source-path=SCRIPTDIR`** over every shell file, **found with `find`
  rather than globbed**. `scripts/*/*.sh` misses the four scripts at the
  repository root, `scripts/_templates/`, and
  `scripts/starlight/converter/convert.sh` — six files a one-level glob
  quietly stops covering. `tests/stubs/gum` is added by name, being bash with
  no `.sh` extension. `-x --source-path=SCRIPTDIR` follows the
  `source ../_common/ui.sh` chain - `-x` alone resolved it against the
  repository root, followed nothing, and the 118 SC1091 notes saying so were
  below `-S warning` (Kamino 196). A second run with `--include=SC1091` fails
  on any source still not followed. The severity
  floor is pinned because SC2002 is off by default in shellcheck 0.11+ and on
  in older releases.
- **`tests/run-all.sh --strict`**, which needs no gum: the suite prepends
  `tests/stubs` to `PATH`, so the stub is found whether or not the real thing
  is installed. The three engines are checked out beside it (their `main`), so
  no file skips - and if one did, `--strict` fails the run.

Getting to a clean baseline cleared 18 findings across 9 files. Most were the
tool being unable to see what the code does — namerefs (`local -n`), array
names built at runtime and read through `eval`, and `read` columns consumed
only to advance the field split — and those carry a directive naming the
reason. Three were worth changing: a `local` that was never read, a message
with a `~` in it, and an apostrophe inside a `"${VAR:?akinn's …}"` guard.

"18" is also the reason to distrust a first count. An apostrophe shellcheck
cannot parse **truncates analysis of the rest of that file**, so two of the
findings were hiding others in the same file, and they only appeared once the
parse completed. The total was never wrong about whether the tree was clean —
it exits non-zero either way, which is what makes this a gate rather than a
report — but it was wrong about how much was left.

### Contributing Scripts

Have a useful script? Contributions are welcome! Good candidates:

- Scripts that solve common developer tasks
- Scripts with good error handling and user feedback
- Scripts that leverage gum for consistent UX

---

## License

[MIT](LICENSE) © 2026 malahmen.

## Acknowledgments

- [Charm](https://charm.sh/) for the excellent gum TUI library
- [mise](https://mise.jdx.dev/) for seamless tool version management
- [Kind](https://kind.sigs.k8s.io/) for Kubernetes-in-Docker
- [Akinn](https://github.com/malahmen/akinn) for automated Kubernetes node provisioning
- [groundhog2k](https://github.com/groundhog2k/helm-charts) for the PostgreSQL / MariaDB / MySQL / MongoDB / Redis Helm charts (deploying the official upstream images) and [InfluxData](https://github.com/influxdata/helm-charts) for the InfluxDB 2.x chart
- [Prometheus Community](https://github.com/prometheus-community) for the Prometheus Helm chart
- [Grafana](https://grafana.com/) for the Grafana, Loki, Tempo and Mimir Helm charts and observability tooling, and [OpenTelemetry](https://github.com/open-telemetry/opentelemetry-helm-charts) for the collector chart
- [Dozzle](https://dozzle.dev/) for the real-time container log viewer
- [Harbor](https://goharbor.io/) for the open-source container registry
- [n8n](https://n8n.io/) for the workflow automation platform and [community-charts](https://github.com/community-charts/helm-charts) for its Helm chart
- [Qdrant](https://qdrant.tech/) for the vector database and its Helm chart
- [Speaches](https://speaches.ai/) for the OpenAI-compatible speech server
- [Astro](https://astro.build/) and [Starlight](https://starlight.astro.build/) for documentation tooling
- [Pandoc](https://pandoc.org/) for document conversion
