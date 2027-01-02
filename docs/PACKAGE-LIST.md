# Package list and purposes

This document lists what is installed during the R2-D2 install and what can be installed from the **Install** menu (`r2-d2-menu install`). Use it to see defaults vs optionals and the purpose of each package.

---

## 1. Install process – what gets installed

### 1.1 Preflight (`install/preflight/`)

- **pacman.sh** — Installs **base-devel**; copies pacman.conf and mirrorlist; full sync and upgrade (`pacman -Syyuu`).
- All desktop and app packages are in **`install/r2-d2-base.packages`** (pacman) and **`install/r2-d2-base.aur.packages`** (AUR).

### 1.2 Packaging – base packages (`install/packaging/base.sh`)

- **Pacman:** All packages from **`install/r2-d2-base.packages`** are installed (see categorized list below).
- **AUR:** Packages from **`install/r2-d2-base.aur.packages`** are installed via yay. The helper is bootstrapped with prebuilt **`yay-bin`** (walker/elephant, limine helpers, localsend, and other AUR-only deps). **`xdg-terminal-exec`** is installed from the official repos.
- **SSH:** `openssh` is installed so the SSH server is available, but `sshd` is **not** enabled by default. Enable it manually when needed (`sudo systemctl enable --now sshd`).
- **Voxtype:** Optional from **Install → Dictation** (`r2-d2-install-voxtype`). That installs `voxtype-bin`, downloads the `small.en` model, and enables the user service. Change the model from **Setup → Dictation → Model**. `wtype` stays in the base list because the emoji picker uses it.

### 1.3 Packaging – other steps

| Script | What |
| ------ | ---- |
| **fonts.sh** | Copies **r2-d2.ttf** and **manrope-variable.ttf** from `default/config/` to `~/.local/share/fonts`, runs `fc-cache`. |
| **icons.sh** | Copies bundled PNG icons to `~/.local/share/applications/icons`. |
| **webapps.sh** | No-op. The **WhatsApp**, **YouTube**, **X**, and **Telegram** web apps are optional (`r2-d2-install-default-webapps`). |
| **tuis.sh** | Installs no TUI shortcuts. |

### 1.4 Config – keyboard (keyd)

| Script | What |
| ------ | ---- |
| **keyd.sh** | Deploy `default/keyd/default.conf` to `/etc/keyd/`; enable **keyd** service. Maps Caps Lock → Super (Caps Lock disabled) so Hyprland Super bindings use the Caps key. On HP ZBook (`r2-d2-hw-zbook`) also installs the Copilot Shift+Meta remap. |

### 1.5 Config – conditional packages

| Script | Condition | Packages |
| ------ | --------- | -------- |
| **config/hardware/microcode.sh** | AuthenticAMD / GenuineIntel | **amd-ucode** / **intel-ucode** |
| **config/hardware/firmware.sh** | CPU vendor, PCI, and USB devices | **linux-firmware-other**, **-cirrus**, and **-ti** always, plus matching **linux-firmware-*** splits (amd, amdgpu, radeon, intel, nvidia, mediatek, atheros, broadcom, realtek) |
| **config/hardware/vulkan.sh** | GPU vendor (PCI) | **vulkan-radeon** + **libva-mesa-driver** (AMD), **vulkan-intel** + **intel-media-driver** (Intel), **nvidia-open-dkms** + **nvidia-utils** (NVIDIA Turing or newer) |
| **config/makima.sh** | Keyboard reports KEY_F23 (`r2-d2-hw-copilot`) | **makima-bin** |

### 1.6 Login

| Script | What |
| ------ | ---- |
| **login/limine-snapper.sh** | If **limine** is present: **limine-snapper-sync**, **limine-mkinitcpio-hook** (and mkinitcpio/snapper config). |

### 1.7 boot.sh (curl install)

- Installs **git**, then clones the latest published release tag (or `R2D2_REF=master` / `<branch|tag>`) and runs `install.sh`. Used for install, update, and repair from a running Arch system (no ISO).

---

## 2. Base packages by purpose (`install/r2-d2-base.packages`)

The following lists every package in **`install/r2-d2-base.packages`**, grouped by purpose. Total: **145** packages (pacman only; AUR base via `install/r2-d2-base.aur.packages`). CPU microcode and firmware splits are installed separately by `install/config/hardware/microcode.sh` and `install/config/hardware/firmware.sh`.

### System and base

base, base-devel, linux, linux-headers, btrfs-progs, snapper, limine, dkms, kernel-modules-hook, zram-generator, keychain, keyd

### Compositor and session

hyprland, hypridle, hyprpicker, hyprsunset, hyprland-guiutils, swaybg, quickshell, uwsm, sddm, plymouth, egl-wayland, gtk4-layer-shell, qt5-wayland, qt6-wayland

### Shell and CLI

bash-completion, bat, eza, fd, fzf, less, ripgrep, starship, tmux, zoxide, tldr, gum, expac, man-db, wget, nano, inotify-tools

### Terminal

alacritty. Alacritty is the default terminal (`default/config/xdg-terminals.list`; terminal `.desktop` files come from `applications/` via `r2-d2-refresh-applications` in `mimetypes.sh`).

### Audio

pipewire, pipewire-alsa, pipewire-jack, pipewire-pulse, wireplumber, pamixer, wiremix, libpulse, gst-plugin-pipewire, alsa-utils, playerctl

### Network and discovery

networkmanager, avahi, nss-mdns, inetutils, net-tools, nethogs, qrencode

### Fonts and icons

fontconfig, noto-fonts, noto-fonts-cjk, noto-fonts-emoji, ttf-cascadia-mono-nerd, ttf-jetbrains-mono-nerd, woff2-font-awesome

### Secrets and session

gnome-keyring, polkit-gnome, libsecret

### Portals and XDG

xdg-desktop-portal-gtk, xdg-desktop-portal-hyprland

### Screenshot, capture, sharing

grim, slurp, imagemagick, gpu-screen-recorder, wl-clipboard, ffmpegthumbnailer, zbar, tesseract, tesseract-data-eng

### File manager and archives

file-roller, webp-pixbuf-loader, udiskie

### Browsers and default apps

`chromium` is the default browser on a fresh install. **Brave Origin** (AUR package `brave-origin-nightly-bin`) is optional (`r2-d2-install-brave`) and becomes the default browser when installed from the menu.

### Containers and Docker

docker, docker-buildx, docker-compose

### Development and runtimes (base list)

git, github-cli, clang, llvm, python-pip, python-poetry-core, python-gobject, luarocks, pnpm, yarn, just, tree, jq, libyaml, xmlstarlet, mariadb-libs, postgresql-libs, libqalculate

### System info and monitoring

btop, inxi, fastfetch, usage, brightnessctl, ddcutil

### Printing

cups, cups-browsed, cups-filters, cups-pdf, system-config-printer

### Power and hardware

power-profiles-daemon, bolt, wireless-regdb, socat

### Package tools

pacman-contrib

### Shell

quickshell draws the bar, panels, on-screen display, and lock screen.

den-den-mushi draws notification cards. `r2-d2-install-den-den-mushi` downloads the GitHub release (verified against `SHA256SUMS`) into `~/.local/bin/den-den-mushi`, install and the migration run it, and Hyprland starts it with `--replace`. Deps (`gtk4-layer-shell`, `ttf-jetbrains-mono-nerd`) are in the pacman list. Run the installer again to upgrade; a running session is replaced immediately. Do-not-disturb is `den-den-mushi dnd` (**Super+Shift+N**), the history panel is **Super+Alt+N**, and **Super+Ctrl+N** dismisses all cards. Its settings are a shell panel, the den-den-mushi widget beside power (`r2-d2.den-den-mushi`, `r2-d2-shell shell toggle r2-d2.den-den-mushi`), which reads and writes the daemon's control API through `r2-d2-notification-settings`. The launcher entry `applications/den-den-mushi.desktop` opens the history panel. Colors come from `config/theme/templates/den-den-mushi.css`, rendered to `config/den-den-mushi/style.css`.

Robin is the file manager and media viewer (Rust + Slint, the R2-D2 theme). `r2-d2-install-robin` downloads the GitHub release (verified against `SHA256SUMS`) into `~/.local/bin/robin`; `poppler` is added for PDF thumbnails when missing. Directories (**Super+N**), images, video, and audio open in Robin — it replaced Thunar and Omaroll, which are no longer installed. PDFs still open in Zathura and archives in File Roller.

### Apps and tools (user-facing)

qalculate-gtk, gnome-themes-extra, kvantum-qt5, zathura, zathura-pdf-mupdf, pinta, kdenlive, obs-studio

Omaroll is gone; Robin is the image and video viewer. Screenshots open in Tensaku (`tensaku-bin` on the AUR list).

### Firewall and security

ufw, openssh (sshd is installed but **not** enabled by default)

### Bluetooth

bluez, bluez-utils, bluez-tools

### App launcher and helpers

flatpak

### Misc

plocate, whois, unzip, exfatprogs, fuse2, wtype

### AUR base (`install/r2-d2-base.aur.packages`)

walker, elephant, hyprland-preview-share-picker-git, limine-mkinitcpio-hook, limine-snapper-sync, localsend, matugen-bin, python-terminaltexteffects, tensaku-bin, tzupdate, ufw-docker, yaru-icon-theme, yay-bin

elephant-desktopapplications, elephant-websearch, elephant-menus, elephant-symbols, elephant-clipboard, elephant-calc, elephant-providerlist, elephant-files, elephant-runner, elephant-bluetooth, elephant-todo, elephant-unicode

---

## 3. Install menu – what can be installed from the menu

Everything below is **optional** from the menu (Install → …). No pacman package is added unless the user picks an option.

| Menu entry | What |
| ---------- | ---- |
| **Package** | `r2-d2-pkg-install` — pick any package from official repos. |
| **AUR** | `r2-d2-pkg-aur-install` — pick any package from AUR. |
| **Web App** | `r2-d2-webapp-install` — create a web app shortcut (any URL). |
| **AppImage** | `r2-d2-appimage-install` — name and URL. Saves to `~/Applications` and uses the icon inside the AppImage. |
| **Development** | Node.js, Go, Python, Rust. |
| **Editor** | Grok Build, VS Code, T3 Code, OpenCode, Hermes. Grok Build is optional. Remove lists only editors that are installed. Removing Grok Build stays off on later updates until you install it again. Installing K-2SO still installs OpenCode when it is missing. |
| **K-2SO (companion)** | Install K-2SO background agent, clone/build from GitHub, enable `k2so.service` (`r2-d2-install-k2so`). |
| **Brook** | `r2-d2-install-brook` — offline music player from GitHub releases. The AppImage goes in `~/Applications`. **Super + M** starts it with no window, and quits it when it is already running. **Update → Brook** runs `brook --update`. |
| **Dropbox** | `r2-d2-install-dropbox` |
| **Tailscale** | `r2-d2-install-tailscale` |
| **Steam** | `r2-d2-install-steam` |
| **Brave Origin** | `r2-d2-install-brave` — installs `brave-origin-nightly-bin` and makes it the default browser. |
| **Default Web Apps** | `r2-d2-install-default-webapps` — WhatsApp, YouTube, X, and Telegram shortcuts. |
| **Dictation** | `r2-d2-install-voxtype` — Voxtype (`voxtype-bin`), the `small.en` model, and the user service. |

Background/wallpaper and accent theme are set via the background selector (**Super + Ctrl + Space**), not via the Install menu.

---

## 4. Summary

- **Base pacman packages:** 145 (from `install/r2-d2-base.packages`), including **`xdg-terminal-exec`** from extra.
- **Base AUR packages:** 25 (from `install/r2-d2-base.aur.packages`) — walker/elephant stack, limine helpers, localsend, tensaku, **`yay-bin`**, and related AUR-only deps.
- **Robin:** file manager and media viewer, installed from GitHub releases by `r2-d2-install-robin`.
- **SSH:** `openssh` installed; `sshd` not enabled by default.
- **Conditional:** amd-ucode / intel-ucode (CPU vendor); linux-firmware-* splits and GPU drivers from `firmware.sh` / `vulkan.sh`; makima-bin (Copilot KEY_F23); limine-snapper-sync + limine-mkinitcpio-hook also applied from login when limine is present.
- **Optional web apps:** WhatsApp, YouTube, X, Telegram (`r2-d2-install-default-webapps`).
- **Optional editors:** Grok Build (AUR `cursor-bin`, the pre-rename package name), VS Code, T3 Code, OpenCode, Hermes.
- **Optional dictation:** Voxtype (`r2-d2-install-voxtype`).
- **Menu-installable:** Package (any), AUR (any), Web App, AppImage, Development runtimes, Editor (Grok Build, VS Code, T3 Code, OpenCode, Hermes), K-2SO, Brook, Dropbox, Tailscale, Steam, Brave Origin, Default Web Apps, Dictation.

Use this list to adjust `install/r2-d2-base.packages` and menu entries when moving items between defaults and optionals.
