# R2-D2

R2-D2 is my own config and setup on top of **Arch Linux** — a modern, opinionated desktop and tooling layer. It installs via a single curl command (no ISO). Use it for fresh installs, repairs, or a full reset:

```bash
curl -fsSL https://skyguy.dev/r2d2/install | bash
```

R2-D2 was originally forked from [Omarchy](https://github.com/basecamp/omarchy) and has since diverged into its own distribution. Omarchy is Copyright (c) David Heinemeier Hansson and is used under the MIT License.

Tagged `vX.Y.Z` releases are published in CI from [CHANGELOG.md](CHANGELOG.md) when a tag is pushed. Fresh installs and `r2-d2-update` default to the latest published release tag; set `R2D2_REF=master` (or another branch/tag) to opt in to `master`.

## Requirements and supported hardware

- **Base OS:** vanilla x86_64 Arch Linux installed with `archinstall` (no GNOME or KDE, Secure Boot off, PipeWire audio).
- **Disk and bootloader:** Btrfs root (compression recommended), LUKS disk encryption, and Limine bootloader. LUKS is recommended and is required for SDDM autologin and passwordless keyring auto-unlock; on unencrypted roots the installer uses a normal login screen.
- **Tested hardware:** HP ZBook Ultra G1a (AMD Strix Halo) is the primary tested machine; AMD CPU/GPU HP and Dell laptops are the target. Preflight warns on untested hardware, which may need manual adjustments.
- **Language:** English only.

See [docs/INSTALL.md](docs/INSTALL.md) for the full `archinstall` table, install phases, and `r2-d2-update` details.

## What the installer changes

Running `boot.sh` clones this repository to `~/.local/share/r2-d2` (the latest published release tag by default, or the branch or tag in `R2D2_REF` when set) and configures both system and user files:

- **Packages:** installs the pacman and AUR package sets listed in [docs/PACKAGE-LIST.md](docs/PACKAGE-LIST.md), plus desktop tools and bundled fonts/icons. CPU microcode, `linux-firmware` vendor splits, and GPU drivers (`vulkan-radeon`, `vulkan-intel`, `nvidia-open-dkms`, and related VA-API packages) install only when detected hardware needs them.
- **Sudoers drop-ins:** installs passwordless `sudoers` entries validated with `visudo` in `/etc/sudoers.d/` (`r2-d2-dns` for stock DNS toggles, `r2-d2-tzupdate` for timezone changes, and `r2-d2-watchcat` for `nethogs`). Temporary `first-run` and `99-r2-d2-installer-reboot` rules are removed after setup finishes.
- **Login and autologin:** enables SDDM with the `r2-d2` theme. On LUKS-encrypted roots it writes `/etc/sddm.conf.d/autologin.conf` when that file has no `[Autologin]` section, removes `pam_gnome_keyring.so` from `/etc/pam.d/sddm`, and sets up a passwordless `Default_keyring` for auto-unlock, keeping an existing custom default keyring. On unencrypted roots it skips autologin, uses a normal login screen, and leaves the existing login keyring untouched.
- **Firewall:** on first login, installs and enables `ufw` (`default deny incoming`, `default allow outgoing`, LocalSend `53317/tcp` and `53317/udp`, Docker DNS over UDP from `172.16.0.0/12` to `172.17.0.1:53`) and applies `ufw-docker`.
- **Timezone:** keeps the timezone chosen during `archinstall` and falls back to `tzupdate` only when it is unset or `UTC`/`Etc/UTC`.
- **Desktop config:** copies managed dotfiles into `~/.config/` and `~/.bashrc`. Personal Hyprland overrides in `~/.config/hypr/user.lua` are loaded last and are never overwritten by updates.
- **Input:** configures `keyd` (Caps Lock mapped to Left Super) and installs the Copilot remap `/etc/keyd/zbook-copilot` only on HP ZBook machines. `makima` (Copilot key mapped to the R2-D2 menu) is installed only when a keyboard reports `KEY_F23`.
- **Networking:** switches to NetworkManager, retiring `iwd` and stock `systemd-networkd` files.
- **User services:** enables the idle lock (`hypridle`) once on fresh installs via `~/.local/state/r2-d2/toggles/idle-lock` (preserving opt-outs on reinstall), and enables `r2-d2-watchcat.service` and `r2-d2-screentime.service`. It also enables `r2-d2-battery-monitor.timer` on machines with a battery plus `elephant` on first login. Voxtype is optional from **Install → Dictation**. When K-2SO is installed, `k2so` is installed under `~/.local` (`~/.local/bin/k2so`) and enabled.

## Recovery and rollback

- **Snapshots:** when Snapper and Limine are configured, `r2-d2-update` runs `r2-d2-snapshot create` before updating. You can pick an earlier snapshot directly from the Limine boot menu or run `r2-d2-snapshot restore` (`sudo limine-snapper-restore`).
- **Config and system backups:**
  - `r2-d2-refresh-pacman` saves `/etc/pacman.conf.bak` and `/etc/pacman.d/mirrorlist.bak`.
  - `r2-d2-refresh-config <path>` saves `~/.config/<path>.bak.<timestamp>` when replacing a changed file.
  - Retired stock `systemd-networkd` profiles are moved to `/etc/systemd/network/r2-d2-networkd-retired-<timestamp>/`.
  - `boot.sh` saves `/etc/pacman.d/mirrorlist` once to `/etc/pacman.d/mirrorlist.pre-r2d2` before seeding its own mirror, and moves an existing checkout to `~/.local/share/r2-d2.pre-boot.<timestamp>` (Unix seconds) instead of deleting it.
  - `r2-d2-config-sync-live` backs up each live config file that differs from the repo copy to `${XDG_STATE_HOME:-$HOME/.local/state}/r2-d2/config-backups/<YYYYmmdd-HHMMSS>/<relpath>` before replacing it, and skips `hypr/user.lua`.
  - On LUKS-encrypted roots, `default-keyring.sh` moves an existing `~/.local/share/keyrings/Default_Keyring.keyring` to `Default_Keyring.keyring.bak.<timestamp>` (Unix seconds, with a `.<n>` suffix if that name exists) instead of deleting it.
- **Repairing configs or packages:** run `r2-d2-refresh-config <path>` for one file, `r2-d2-reinstall-configs` for all default configs, `r2-d2-reinstall-pkgs` for base packages, or re-run `boot.sh` to reset to repo defaults.

## Uninstall and reset

Run `r2-d2-uninstall` from a terminal, or open **Remove → Uninstall R2-D2**. Type `UNINSTALL` to confirm. The command asks whether to also remove extra packages such as Chromium, Docker, and CLI tools.

Uninstall always removes the R2-D2 desktop, SDDM, Plymouth, keyd remaps, and R2-D2 boot branding, then reboots on its own. The password entered at the start stays valid until that reboot. The next boot is a TTY login. Limine, LUKS, Btrfs, NetworkManager, Snapper, and personal files in your home directory stay. Kernel, firmware, and other boot packages stay even if you choose to remove extras.

- **Preview:** `r2-d2-uninstall --dry-run` prints the actions and changes nothing.
- **Log:** uninstall appends its output to `/var/log/r2-d2-install.log`.
- **Return to R2-D2:** boot an existing Snapper snapshot from Limine, or re-run the `boot.sh` curl command above.
- **Reset to R2-D2 defaults:** re-run `boot.sh`, or use **Update → Reinstall**.

## Documentation

- [Install and update guide](docs/INSTALL.md)
- [Package list](docs/PACKAGE-LIST.md)
- [Keybindings](docs/KEYBINDINGS.md)
- [Menu reference](docs/MENU.md)
- [Visual contract](docs/VISUAL-CONTRACT.md)

## Reporting bugs and security issues

- **Bugs and feature requests:** open an issue in [GitHub Issues](https://github.com/5kyguy/r2-d2/issues) (include hardware, version tag, and `r2-d2-debug` output when relevant).
- **Security vulnerabilities:** see [SECURITY.md](SECURITY.md) — please do not open a public issue.

## License

R2-D2 is released under the [MIT License](LICENSE).
