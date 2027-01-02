# Changelog

All notable changes to **R2-D2** are documented here.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

GitHub Releases for each version are published from the matching section below;
see the [Releases page](https://github.com/5kyguy/r2-d2/releases).

Versioning starts at 0.1.0 under R2-D2's own identity. The `v2`/`v3` tags in
the history are Omarchy's, inherited from the fork.

## [0.2.6] - 2027-01-02

### Added

- **Hardware-matched firmware and GPU packages**: `install/config/hardware/firmware.sh` installs `linux-firmware-*` splits from PCI and USB detection. Intel and NVIDIA GPU drivers join the existing AMD Vulkan/VA-API gating. Install, `r2-d2-update`, and reinstall run the same probes. A migration drops the `linux-firmware` meta package and the firmware sets this hardware does not use.
- **Agents panel**: signed-out subscriptions hide behind **Show signed-out** by default.

### Changed

- **Den-den-mushi bar icon**: white glyph on the dark bar (no white plate).
- **Update copy**: the confirm dialog and About channel line match the release-tag update flow. `r2-d2-version` reads the git tag or branch.
- **`r2-d2-action` notifications**: marked transient so den-den-mushi does not keep them in history.
- **Login monitor layout**: autostart applies `external-left` quietly; manual layout presets still notify.

### Fixed

- **WatchCat**: bandwidth alerts dismiss after a timeout instead of staying until dismissed manually.

## [0.2.5] - 2026-12-30

### Fixed

- **Clipboard history**: stop chmod on every load from retriggering the history watcher. That loop pinned a CPU core and spawned hundreds of processes per second.

## [0.2.4] - 2026-12-29

### Added

- **Install telemetry**: after a successful install, the installer may POST install duration in seconds and CPU model to `https://skyguy.dev/api/r2d2/install`. On failure it may POST CPU model and a short failure reason to `https://skyguy.dev/api/r2d2/fail`. Set `R2D2_TELEMETRY=0` to skip. Telemetry errors never block install or uninstall.

## [0.2.3] - 2026-12-29

### Added

- **Uninstall**: `r2-d2-uninstall` and **Remove → Uninstall R2-D2** remove the desktop, SDDM, Plymouth, and R2-D2 boot branding, then reboot to a TTY login. Session packages always go. Extra packages stay unless you confirm their removal. Limine, LUKS, Btrfs, NetworkManager, and personal files stay.

### Changed

- **Optional Voxtype**: a fresh install no longer downloads Voxtype or the Whisper model. Install it later from **Install → Dictation**. Machines that already have Voxtype keep it.

### Fixed

- **Uninstall reboot**: `r2-d2-uninstall` hands the reboot to systemd when teardown finishes, so a dying terminal cannot cancel it. After the desktop files are gone, Hyprland bindings no longer work, so a reboot prompt cannot be answered.
- **Uninstall hangup**: after confirmation, uninstall continues in a detached session. Pacman is no longer killed with `Hangup signal received` when Alacritty or Hyprland goes away during package removal.
- **Uninstall reboot after package removal**: uninstall now runs the rest of teardown as a system service. Leaving the graphical session no longer kills the script after pacman finishes, so the reboot commands still run.
- **Uninstall log**: uninstall appends its output to `/var/log/r2-d2-install.log`.
- **Install monitor**: each status and log row is drawn at a fixed column. A newline no longer depends on the terminal returning the cursor, so the live install screen stays aligned and the logo stays put.
- **Install log reset**: install removes `/var/log/r2-d2-install.log` before it starts. A leftover log is no longer painted onto the live monitor, so old rolling text cannot push the logo off the screen.
- **Install progress bar**: the status line is centered under the logo instead of stretching from the logo's left edge to the right side of the screen.
- **Install false failure**: limine-snapper no longer logs a red `command failed` when there is no leftover `Arch Linux Limine` EFI entry to remove.
- **Install sudo failure**: the error screen now shows the real exit code, Retry replaces the failed install instead of continuing it, and the terminal is restored before the next password prompt. A leftover install log is removed before sudo so an old failure cannot be shown as the current one.
- **Uninstall sudo PAM**: uninstall removes the fingerprint and FIDO2 lines that R2-D2 adds to sudo and polkit, so the TTY login can authenticate with the password again.
- **Install AUR bootstrap**: install bootstraps **`yay-bin`** instead of compiling **`yay`** from source, so a fresh install does not need Go. **`xdg-terminal-exec`** installs from the official repos.
- **Install sudo ticket**: the password entered at the start stays valid until the install finishes. A logged `makepkg` or `pacman` step no longer stops on an unseen sudo prompt that times out.
- **Install makepkg sudo**: `makepkg` no longer runs `sudo -k` during install. That flag was discarding the saved password before `pacman -U`, so `yay-bin` built and then timed out waiting for a password the install screen never showed.
- **Uninstall sudo ticket**: the password entered at the start of uninstall stays valid until reboot. Package removal and the final reboot no longer stop on `sudo: a password is required` after the default 5-minute ticket expires. If reboot still cannot start, the failsafe reboot stays scheduled.
- **Sudo refresh**: install and uninstall refresh the ticket with `sudo true` instead of `sudo -v`. `sudo -v` asks for a password even when sudo is `NOPASSWD`, which stalled uninstall over SSH.
- **Install sudo check**: each logged install step now checks the ticket with `sudo true`. The previous `sudo -n -v` check failed under `NOPASSWD` and stopped install on the first pacman step.
- **Den-den-mushi bar icon**: the near-black pixel icon was invisible on the
  dark bar. It now sits on a faint white plate in the bar and the panel header.
- **Den-den-mushi and Robin menu icons**: both sit on a white rounded tile so
  they read on the dark menu.

## [0.2.2] - 2026-12-27

### Added

- **Den-den-mushi icon**: the bar widget and its settings panel use the
  16×16 pixel icon, and `applications/den-den-mushi.desktop` opens the
  notification panel with `Icon=den-den-mushi`.
- **Robin icon**: `applications/icons/robin.png` is the 16×16 pixel mark,
  scaled with nearest neighbor for the menu.

## [0.2.1] - 2026-12-25

### Added

- **Robin icon**: `applications/icons/robin.png` ships with the desktop entries, and `robin.desktop` uses `Icon=robin` instead of the stock `system-file-manager` glyph.

### Changed

- **`inotify-tools` in the base install**: fresh installs get `inotifywait` so local plugin hot reload works (#23).

### Fixed

- **Git and XCompose identity**: fresh installs prompt for name and email, store them in `~/.config/git/user`, and include that file from the shipped git config instead of a hardcoded identity (#22).
- **Shell UI on Quickshell 0.3.2**: CPU, memory, and temperature bar widgets load live values; the power panel stays closed on machines without a battery; den-den-mushi settings rows show a dash while the daemon is down; the command bar treats empty `hyprctl clients` output as an empty window list (#23).
- **den-den-mushi controls**: `r2-d2-notification-settings` talks to `com.skyguy.DenDenMushi` first and falls back to `org.freedesktop.Notifications` for v0.3.0 and older; a failed DND toggle now errors instead of showing a success toast; the shipped stylesheet and theme template match den-den-mushi `main` (#24).

## [0.2.0] - 2026-12-25

### Added

- **Agents bar panel** (**Super + Alt + U**): rate-limit meters, reset
  times, and token usage for the machine's AI coding subscriptions
  (Claude, Codex, Cursor, Grok, OpenCode, Z.ai), refreshed every 15
  minutes by `r2-d2-agent-usage-update`. An agent without numbers stays
  hidden; one close to its limit turns the bar glyph urgent. Ported from
  Omarchy's agents panel — see `docs/AGENTS-PANEL.md`.
- **Personal Hyprland overrides (`~/.config/hypr/user.lua`)**: loaded last
  from `config/hypr/hyprland.lua` and excluded from live config syncs so
  updates leave it untouched (#19).
- **Security policy, issue templates, and CI checks**: added `SECURITY.md`,
  `.github/ISSUE_TEMPLATE/`, expanded `README.md` (#14), and added
  `.github/workflows/ci.yml` covering shell, Python, TOML, Markdown, and
  lock-PAM checks (#18).

### Changed

- **Release-tag update default (`boot.sh`, `r2-d2-update-git`)**: fresh
  installs and updates now follow the latest published GitHub release tag
  via the `/releases/latest` redirect instead of tracking `master` (avoiding
  inherited Omarchy `v2`/`v3` tags). Set `R2D2_REF=master` (or another
  branch/tag) to opt back in (#19).
- **Helper count:** `bin/` now ships **249** `r2-d2-*` helpers (up from
  241 at `v0.1.0`).
- **Optional apps trimmed from base install**: Steam, Brave Origin, Grok
  Build, and the default web apps are now optional from the Install menu (#11).
- **Timezone preserves `archinstall` selection**: `timezones.sh` keeps the
  chosen timezone instead of hardcoding `Asia/Kolkata`, falling back to
  `tzupdate` only when unset or UTC (#6).
- **Hardware gating**: `keyd`'s ZBook Copilot remap (`zbook-copilot`),
  `makima` (gated on `KEY_F23`), and CPU microcode (`amd-ucode` /
  `intel-ucode`) now install conditionally; non-ZBook installs warn in
  preflight (#17).

### Fixed

- **LUKS-gated autologin and keyring backup**: SDDM autologin and the
  passwordless `Default_keyring` apply only on LUKS-encrypted roots;
  non-LUKS systems use a normal login screen and keep their existing login
  keyring. Existing `Default_Keyring` files are backed up with a timestamp
  and custom default keyrings are preserved (#13).
- **Idle lock enabled by default on fresh installs** via
  `~/.local/state/r2-d2/toggles/idle-lock` with a one-time marker so opting
  out persists across reinstalls (#16).
- **Pre-launch security and hardening**: hardened lock-screen PAM,
  first-run sudoers, temp paths, clipboard history mode (#6, #7), K-2SO
  `open_application` and user `mcp.toml` (#15), and update hooks / orphan
  removal / Limine cmdline / git reinstall (#12).
- **Safer bootstrap, downloads, and sync**: `boot.sh` backs up
  `/etc/pacman.d/mirrorlist` once to `mirrorlist.pre-r2d2`, clones into a
  temp dir, and moves prior checkouts to `r2-d2.pre-boot.<ts>`;
  `r2-d2-config-sync-live` backs up changed files to
  `~/.local/state/r2-d2/config-backups/<timestamp>/`; Robin and
  den-den-mushi install via direct release `SHA256SUMS` downloads (no API
  quota or `jq`); WatchCat and Screen Time user services enable on fresh
  installs; `k2so` installs under `~/.local` (#19).
- **Shell UI accessibility and polling**: improved `FileView`/bar-hidden
  handling and bar button `Accessible.name`/`Accessible.role` defaults (#8).

## [0.1.0] - 2026-11-12

First R2-D2 version: the desktop as it works today, daily-driven.

### The system

- **Arch Linux + Hyprland (Lua config), installed by one curl script** — no
  ISO. Fresh installs, repairs, and resets run the same pipeline;
  in-session updates sync `config/` and run one-shot `migrations/`.
- **Shell and services.** quickshell draws the bar, panels, OSD, and lock
  screen; den-den-mushi renders notification cards on a layer-shell overlay.
  Both follow the live theme.
- **Robin is the file manager and media viewer** (v0.1.0): directories,
  images, video, and audio open in it. PDFs open in Zathura, archives in File Roller.
- **K-2SO**, the background agent daemon (`k2so` on npm), runs an OpenCode
  session with `r2d2-mcp` tools and its own memory MCP; R2-D2 ships the
  hotkeys, voice ingress, and the integration doc.
- **One theme, every surface.** A single `theme.json` (palette + wallpaper)
  drives Alacritty, GTK 3/4, quickshell, den-den-mushi, walker, elephant,
  btop, and the rest through templates and live sync.
- **A wrapped desktop.** 241 `r2-d2-*` helpers cover packages (pacman +
  AUR), notifications, screenshots, OCR, theme, power, and the update flow;
  Hyprland rules and binds live in 23 Lua modules.

[0.2.0]: https://github.com/5kyguy/r2-d2/releases/tag/v0.2.0
[0.1.0]: https://github.com/5kyguy/r2-d2/releases/tag/v0.1.0
