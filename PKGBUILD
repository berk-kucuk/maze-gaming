# Maintainer: Berk Küçük <berkkucukk@proton.me>
#
# maze-gaming — Maze Linux's gaming defaults: the tuning CachyOS-style distros
# ship out of the box, done in a way that keeps maze-hardening's posture.
#
#   * Steam shader pre-compilation on all CPU threads. Steam's Fossilize
#     replay ("Processing Vulkan shaders") uses only a few threads by default,
#     which is why it can take hours — especially on NVIDIA, where Valve ships
#     few pre-built shaders. A user service sets
#     unShaderBackgroundProcessingThreads in steam_dev.cfg at every login —
#     all CPU threads, capped at one per 2 GB of RAM so small laptops do not
#     swap — never overwriting a value the user set by hand.
#   * Larger driver shader caches (NVIDIA + Mesa) via environment.d, so big
#     games stop evicting and recompiling their own shaders.
#   * ntsync loaded at boot (Wine/Proton 10+), by a unit that skips kernels
#     without the module instead of failing systemd-modules-load.
#   * GameMode with Maze defaults (/etc/gamemode.ini): performance governor,
#     and split-lock mitigation lifted ONLY while a game runs — it stays on
#     system-wide otherwise.
#   * A sched_ext gaming scheduler (scx_lavd by default) for the duration of a
#     game: the GameMode hook starts the root unit maze-gaming-scx@<user>, which
#     takes the scheduler from /etc/maze-gaming.conf only and stops it when the
#     last game (of any user) exits — if it is still the one it started.
#   * A polkit rule so the above works without a password prompt — only for
#     wheel users in an active local session, only GameMode's narrow helpers and
#     the user's OWN maze-gaming-scx@ unit. scx_loader itself is NOT opened up
#     (its polkit action also allows arbitrary scheduler arguments as root).
#   * MangoHud.
#
# Deliberately NOT done:
#   * No global sysctl relaxations. Everything that trades security for speed
#     is scoped to a running game by GameMode and undone when it exits.
#   * Steam itself is not a dependency (the ISO lists it; nobody should get
#     ~1 GB of Steam by upgrading maze-meta).
#   * No GPU overclock/power settings ([gpu] in gamemode.ini stays off).

pkgname=maze-gaming
pkgver=1.0.1
pkgrel=1
pkgdesc="Maze Linux gaming defaults (fast Steam shader compile, shader caches, GameMode + sched_ext, ntsync, MangoHud)"
arch=('any')
url="https://mazelinux.berkkucukk.com.tr"
license=('GPL3')
# Everything here comes from [extra] and nothing is GPU- or kernel-specific:
# maze-meta depends on this package, so a dependency that is missing on SOME
# machine would stop `pacman -Syu` on all of them. That is why:
#   * the lib32-* halves are optdepends — they need [multilib], which a user
#     who removed Steam may have disabled. The ISO installs them next to steam.
#   * ntsync-autoload is not used: it depends on NTSYNC-MODULE, which a custom
#     kernel may not provide. maze-gaming-ntsync.service does the same job.
depends=(
  'bash'
  'coreutils'
  'util-linux'
  'systemd'
  'polkit'
  'gamemode'
  'mangohud'
  'scx-scheds'
  'scx-tools'
)
optdepends=(
  'steam: Steam client'
  'lib32-gamemode: GameMode for 32-bit native games'
  'lib32-mangohud: MangoHud overlay for 32-bit games'
  'gamescope: SteamOS session compositor (upscaling, HDR, frame limiting)'
  'umu-launcher: run non-Steam games with Proton (Lutris, Heroic, ...)'
)
install="${pkgname}.install"
backup=(
  'etc/maze-gaming.conf'
  'etc/gamemode.ini'
)
source=()

package() {
  # --no-preserve=ownership: files belong to root, not to whoever built them.
  cp -a --no-preserve=ownership "${startdir}/maze-gaming/etc" "${pkgdir}/etc"
  cp -a --no-preserve=ownership "${startdir}/maze-gaming/usr" "${pkgdir}/usr"
  chmod 0755 "${pkgdir}/usr/bin/maze-gaming" \
             "${pkgdir}/usr/lib/maze-gaming/maze-gaming-scx"
  chmod 0644 "${pkgdir}/usr/lib/maze-gaming/common.sh"
}

check() {
  local f
  for f in usr/bin/maze-gaming usr/lib/maze-gaming/maze-gaming-scx \
           usr/lib/maze-gaming/common.sh; do
    bash -n "${startdir}/maze-gaming/${f}"
  done
  if command -v shellcheck >/dev/null 2>&1; then
    shellcheck "${startdir}/maze-gaming/usr/bin/maze-gaming" \
      "${startdir}/maze-gaming/usr/lib/maze-gaming/maze-gaming-scx" \
      "${startdir}/maze-gaming/usr/lib/maze-gaming/common.sh"
    shellcheck -s sh "${startdir}/maze-gaming.install"
  fi
  # A polkit rule with a syntax error is silently ignored by polkitd.
  if command -v node >/dev/null 2>&1; then
    node --check "${startdir}/maze-gaming/usr/share/polkit-1/rules.d/50-maze-gaming.rules"
  fi
}
