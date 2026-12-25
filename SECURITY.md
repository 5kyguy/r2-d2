# Security policy

## Supported versions

R2-D2 is a personal Arch Linux configuration repository. Once tagged `vX.Y.Z` releases are published, security fixes target the latest tagged release and `master`.

| Version | Supported |
| --- | --- |
| Latest `v*` release tag | Yes |
| `master` | Yes |
| Older `v*` tags | No |

## Reporting a vulnerability

Do not open a public GitHub issue for security bugs.

Report vulnerabilities privately through GitHub Security Advisories:

- [Open a private security advisory](https://github.com/5kyguy/r2-d2/security/advisories/new)

Include what you can:

- Affected file, script, or commit/tag
- Steps to reproduce or proof of concept
- Impact (privilege escalation, secret exposure, arbitrary command execution, etc.)

If GitHub private advisories are unavailable, reach out to the maintainer (`5kyguy`) directly via GitHub profile contact links.

## Scope

In scope:

- Installer, update, migration, and `bin/r2-d2-*` scripts (sudoers, temp files, permissions, command injection, secret handling)
- Default system configs under `default/` and `config/` shipped by this repo
- Quickshell plugins and QML components under `shell/`

Out of scope:

- Vulnerabilities solely in upstream Arch Linux packages, the kernel, Hyprland, Quickshell, or AUR packages (report those upstream)
- Issues requiring changes outside this repo on a customized local install
