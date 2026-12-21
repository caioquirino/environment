# My environment config

On a new machine, download `setup.sh` from this repo's GitHub page and run it:

```sh
bash setup.sh
```

It installs 1Password, its CLI and chezmoi, walks you through the manual
1Password steps, then clones this repo and applies it. It is safe to re-run.
Use `bash setup.sh --check` to only see what is missing.

## CachyOS

On a native (non-WSL) Arch machine, `chezmoi init` asks "Use CachyOS repos and
tuning". It defaults to yes when the machine already runs CachyOS or has the
CachyOS repos in `/etc/pacman.conf`. When enabled, `chezmoi apply`:

- adds the CachyOS repositories with CachyOS's official installer
  (`run_once_07`). It asks for confirmation and runs a full `pacman -Syu`, so
  apply from an interactive shell. It is skipped if the repos are already there.
- installs the tuning packages from `.chezmoidata/cachyos.yaml`:
  `cachyos-settings`, `scx-scheds`, `scx-tools`, `ananicy-cpp`, `tlp`, and
  marks the dependencies listed under `keep` as explicitly installed so
  `pacman -Qdtq` never offers them as orphans (`run_onchange_15`).
- installs `system/scx_loader.toml` to `/etc/scx_loader/config.toml` (the
  `scx_lavd` scheduler) and enables `ananicy-cpp`, `scx_loader` and, on
  machines with a battery, `tlp` (`run_onchange_16`).

The kernel and bootloader are deliberately not managed here: `linux-cachyos`
and its systemd-boot entry are set up by hand.

## Chezmoi files

`$HOME/share/chezmoi`

Install korganizer to get KDE to work with calendar

