# ☕ mug

A minimal, cozy system fetch written in Odin with an animated steaming mug of tea.
Inspired by [calmy](https://github.com/slntly/calmy).

Reports OS, CPU, memory, and available GPU details using Odin's system-info APIs and Linux DRM metadata, with terminal-aware color.
Dynamic memory, disk, and package totals refresh once per second. Use `mug -version` to print the app version.
Package counts support pacman, APK, dpkg/APT, RPM, Portage, Flatpak, snap, Nix, Homebrew, MacPorts, BSD pkg, winget, Chocolatey, and Scoop.

<div align="center">
    <img src="assets/preview.png" style="width: 75%; height: auto;"/>
</div>

## Install

You can use [Mimir](https://github.com/rivethorn/mimir) for the best experience:

```bash
curl -fsSL https://raw.githubusercontent.com/rivethorn/mimir/main/scripts/install.sh | bash
```

```bash
mimir install github.com/rivethorn/mug
```

## Local Development

```bash
git clone https://github.com/rivethorn/mug.git
cd mug

mimir run       # Build and run
mimir build     # Compile to binary
mimir install . # Install locally
```

### License

MIT licensed. Built with love and a little bit of Odin.
