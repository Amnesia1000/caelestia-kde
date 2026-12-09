<div align="center">

<img src="assets/animatedlogo.svg" width="80" alt="Caelestia logo" />

# caelestia-kde

[![Arch Linux](https://img.shields.io/badge/Arch_Linux-1793d1?logo=arch-linux&logoColor=white&style=for-the-badge&labelColor=101418)](https://archlinux.org)
[![Fedora](https://img.shields.io/badge/Fedora-51A2DA?logo=fedora&logoColor=white&style=for-the-badge&labelColor=101418)](https://fedoraproject.org)
[![Ubuntu](https://img.shields.io/badge/Ubuntu-E95420?logo=ubuntu&logoColor=white&style=for-the-badge&labelColor=101418)](https://ubuntu.com)
[![KDE Plasma](https://img.shields.io/badge/Plasma_6-1D99F3?logo=kde&logoColor=white&style=for-the-badge&labelColor=101418)](https://kde.org/plasma-desktop)
[![License: GPL-3.0-or-later](https://img.shields.io/badge/License-GPL--3.0--or--later-9bd0cc?style=for-the-badge&labelColor=101418)](LICENSE)

[![Discord](https://img.shields.io/badge/Discord-5865F2?logo=discord&logoColor=white&style=for-the-badge&labelColor=101418)](https://discord.gg/qTkpHrHp5H)

</div>

<!-- markdownlint-disable-next-line MD034 -- a bare URL is what GitHub turns into an inline video player -->
https://github.com/user-attachments/assets/38b24e7f-fdd9-43db-872b-8c0ac23a44fd

> [!NOTE]
> This repo is the KDE Plasma port of [`caelestia-dots/shell`](https://github.com/caelestia-dots/shell).
> For the original
> Hyprland dotfiles, see [`caelestia-dots/caelestia`](https://github.com/caelestia-dots/caelestia).

> Please do not contact the official Caelestia hyprland developers with questions regarding this KDE port.

> [!TIP]
> Questions, setups, or want to contribute? Join the [Discord](https://discord.gg/qTkpHrHp5H).

## Installation

**Requirements:** Arch-based, Fedora, or Debian/Ubuntu with systemd - KDE Plasma 6 on Wayland, Qt 6.9+

```bash
curl -fsSL https://raw.githubusercontent.com/caelestia-kde/caelestia/main/install.sh | sh
```

### Updating

- **Installer TUI:** run the installer and choose *Update*
- **GUI:** Nexus -> Updates -> select branch -> Install Updates
- **CLI:** `bash update.sh` and choose `main` (stable) or `dev` (bleeding edge)

Shell settings are preserved across updates.

### Uninstalling

Open *Settings*, go to the *About* page, and choose *Uninstall Caelestia*. That opens
the uninstaller in a terminal, where it asks for confirmation of its own.

You can also choose *Uninstall* from the installer TUI, or run the script from the
checkout directly:

```bash
bash ./uninstall.sh      # or: bash install.sh --uninstall
```

<a href="https://www.star-history.com/?repos=caelestia-kde%2Fcaelestia&type=date&legend=top-left">
 <picture>
   <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/chart?repos=caelestia-kde/caelestia&type=date&theme=dark&legend=top-left&sealed_token=NFI4jXcoZAI26MlGX2jEasHMRd1PIS09clm_CVDS7SFGajH3wiHlN72P8WzuOQT2k2F71ZOCGl_xoy8eVpWlWtA0ACY3koK0NIS1-vLecN0vbvYgrZDN9kp8sQn7NT2xPNeilgrmzYWTzgdQYgskaDMGophAKmy6r6LUfQj8iFjy-Gunuqnte3EY14fX" />
   <source media="(prefers-color-scheme: light)" srcset="https://api.star-history.com/chart?repos=caelestia-kde/caelestia&type=date&legend=top-left&sealed_token=NFI4jXcoZAI26MlGX2jEasHMRd1PIS09clm_CVDS7SFGajH3wiHlN72P8WzuOQT2k2F71ZOCGl_xoy8eVpWlWtA0ACY3koK0NIS1-vLecN0vbvYgrZDN9kp8sQn7NT2xPNeilgrmzYWTzgdQYgskaDMGophAKmy6r6LUfQj8iFjy-Gunuqnte3EY14fX" />
   <img alt="Star History Chart" src="https://api.star-history.com/chart?repos=caelestia-kde/caelestia&type=date&legend=top-left&sealed_token=NFI4jXcoZAI26MlGX2jEasHMRd1PIS09clm_CVDS7SFGajH3wiHlN72P8WzuOQT2k2F71ZOCGl_xoy8eVpWlWtA0ACY3koK0NIS1-vLecN0vbvYgrZDN9kp8sQn7NT2xPNeilgrmzYWTzgdQYgskaDMGophAKmy6r6LUfQj8iFjy-Gunuqnte3EY14fX" />
 </picture>
</a>

## Thanks to our talented community!

- [caelestia-dots/shell](https://github.com/caelestia-dots/shell) and the [Caelestia dotfiles](https://github.com/caelestia-dots/caelestia) by [@soramanew](https://github.com/soramanew) - the design language, shell and dotfiles this port is built on
- [ladybug-me](https://github.com/ladybug-me) - KDE port lead
- [0xSolanaceae](https://github.com/0xSolanaceae) - Head maintainer
- [Bali10050](https://github.com/Bali10050/Darkly) - Darkly Qt
- [wrymt](https://github.com/wrymt/darkly-gtk) - Darkly GTK
- [Haidir](https://bitbucket.org/dirn-typo/yet-another-monochrome-icon-set) - icon set
- [liixini](https://github.com/liixini/skwd-wall) - skwd-wall
- [luisbocanegra](https://github.com/luisbocanegra/plasma-audio-visualizer) - plasma-audio-visualizer
- [dim-ghub](https://github.com/dim-ghub/caelestia-shell) - v2.0.0 features
- [dharmx](https://github.com/dharmx/walls) - default wallpapers
- [ItsXyzzy](https://github.com/ItsXyzzy) - https://mods.craigdowdall.dev/ - Desktop Tabs & Battery popout

## License

GPL-3.0-or-later - see [LICENSE](LICENSE).
