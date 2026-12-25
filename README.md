# R2-D2

R2-D2 is my own config and setup on top of **Arch Linux** — a modern, opinionated desktop and tooling layer. It installs via a single curl command (no ISO). Use it for fresh installs, repairs, or a full reset:

```bash
curl -fsSL https://raw.githubusercontent.com/5kyguy/r2-d2/refs/heads/master/boot.sh | bash
```

R2-D2 was originally forked from [Omarchy](https://github.com/basecamp/omarchy) and has since diverged into its own distribution. Omarchy is Copyright (c) David Heinemeier Hansson and is used under the MIT License.

Releases are tagged `vX.Y.Z` with notes from [CHANGELOG.md](CHANGELOG.md); pushing a tag publishes the GitHub release in CI.

## Requirements and supported hardware

- **Base OS:** vanilla x86_64 Arch Linux installed with `archinstall` (no GNOME or KDE, Secure Boot off, PipeWire audio).
- **Disk and bootloader:** Btrfs root (compression recommended), LUKS disk encryption, and Limine bootloader.
- **Tested hardware:** HP ZBook Ultra G1a (AMD Strix Halo) is the primary tested machine; AMD CPU/GPU HP and Dell laptops are the target. Other hardware may need manual adjustments.
- **Language:** English only.

See [docs/INSTALL.md](docs/INSTALL.md) for the full `archinstall` table, install phases, and `r2-d2-update` details.

## What the installer changes

Running `boot.sh` clones this repository to `~/.local/share/r2-d2` and configures both system and user files:

- **Packages:** installs the pacman and AUR package sets listed in [docs/PACKAGE-LIST.md](docs/PACKAGE-LIST.md), plus desktop tools and bundled fonts/icons.
- **Sudoers drop-ins:** installs passwordless `sudoers` entries validated with `visudo` in `/etc/sudoers.d/` (`r2-d2-dns` for stock DNS toggles, `r2-d2-tzupdate` for timezone changes, and `r2-d2-watchcat` for `nethogs`). Temporary `first-run` and `99-r2-d2-installer-reboot` rules are removed after setup finishes.
- **Login and autologin:** enables SDDM with the `r2-d2` theme and writes `/etc/sddm.conf.d/autologin.conf` when that file is not already present, along with a passwordless `Default_keyring` for auto-unlock.
- **Firewall:** on first login, installs and enables `ufw` (`default deny incoming`, `default allow outgoing`, LocalSend `53317/tcp` and `53317/udp`, Docker DNS on `172.16.0.0/12` to `172.17.0.1:53`) and applies `ufw-docker`.
- **Timezone:** sets the timezone to `Asia/Kolkata`.
- **Desktop config and input:** copies managed dotfiles into `~/.config/` and `~/.bashrc`, configures `keyd` (Caps Lock mapped to Left Super, plus Copilot key remaps) and `makima` (Copilot key mapped to the R2-D2 menu), and switches networking to NetworkManager (retiring `iwd` and stock `systemd-networkd` files).
- **User services:** downloads the Voxtype `small.en` model and starts `voxtype.service`, and enables `r2-d2-battery-monitor.timer` on machines with a battery plus `elephant` on first login. `k2so` is enabled when K-2SO is installed.

## Recovery and rollback

- **Snapshots:** when Snapper and Limine are configured, `r2-d2-update` runs `r2-d2-snapshot create` before updating. You can pick an earlier snapshot directly from the Limine boot menu or run `r2-d2-snapshot restore` (`sudo limine-snapper-restore`).
- **Config and system backups:**
  - `r2-d2-refresh-pacman` saves `/etc/pacman.conf.bak` and `/etc/pacman.d/mirrorlist.bak`.
  - `r2-d2-refresh-config <path>` saves `~/.config/<path>.bak.<timestamp>` when replacing a changed file.
  - Retired stock `systemd-networkd` profiles are moved to `/etc/systemd/network/r2-d2-networkd-retired-<timestamp>/`.
- **Repairing configs or packages:** run `r2-d2-refresh-config <path>` for one file, `r2-d2-reinstall-configs` for all default configs, `r2-d2-reinstall-pkgs` for base packages, or re-run `boot.sh` to reset to repo defaults.

## Uninstall and reset

There is no automated uninstall script. To move off R2-D2 cleanly:

- **Roll back before install:** boot into a pre-install Snapper snapshot from Limine if one exists.
- **Reset to R2-D2 defaults:** re-run the `boot.sh` curl command above.
- **Remove manually:** delete `~/.local/share/r2-d2`, `~/.local/state/r2-d2`, and any `~/.config/` directories you do not want; remove `/etc/sudoers.d/r2-d2-*`, `/etc/sddm.conf.d/autologin.conf`, and `/etc/keyd/default.conf`; restore `/etc/pacman.conf.bak` and `/etc/pacman.d/mirrorlist.bak` if present; disable any services you no longer need (`ufw`, `sddm`, `keyd`, `voxtype`, etc.); then remove unwanted packages with `pacman -Rns`. For a completely clean slate, back up your personal files and reinstall vanilla Arch.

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
