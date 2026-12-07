# maze-gaming

Maze Linux's **gaming defaults**: the tuning gaming-focused distributions ship
out of the box, scoped so that nothing trades away `maze-hardening`'s security
posture outside of a running game.

## What it fixes

**"Processing Vulkan shaders" taking hours.** Steam pre-compiles shaders with
Fossilize using only a few threads by default. On NVIDIA, where Valve
distributes few pre-built shaders, that means hours on a big game.
`maze-gaming` sets `unShaderBackgroundProcessingThreads` in Steam's
`steam_dev.cfg` to all CPU threads at every login. A value you set yourself is
never overwritten, and if you delete the line it is not added back (delete
`~/.local/state/maze-gaming` to opt in again). Removing the package takes the
line out again wherever it still holds the value `maze-gaming` wrote.

The thread count is all CPU threads, capped at one per 2 GB of RAM (8 GB → 4,
16 GB → 8, 32 GB → 16): every worker holds a shader compiler in memory, and a
small laptop would otherwise start swapping.

**Shaders recompiling on every launch (NVIDIA).** The NVIDIA shader cache limit
is raised to 12 GB — a real limit: the driver still evicts old entries once it
is reached (`__GL_SHADER_DISK_CACHE_SKIP_CLEANUP` is deliberately not set). Steam gives every game its own cache directory but leaves
the size at the driver default, so big games evicted their own shaders. The
Mesa limit is raised too; Steam manages Mesa caches for its own games, so that
part mainly helps Lutris/Heroic games.

## Every GPU, every kernel

Nothing here is GPU-specific. The NVIDIA variables are read only by the NVIDIA
driver, the Mesa ones only by Mesa; Fossilize, GameMode and sched_ext do not
care which GPU is installed. Parts the system cannot use are skipped:
no `ntsync` module, a kernel without sched_ext, Steam not installed, or a user
not in `wheel` (no scheduler switch; GameMode still runs).

## What's inside

| Path | Contents |
| ---- | -------- |
| `usr/bin/maze-gaming` | `status`, `steam-tune`/`steam-untune` and the GameMode hooks |
| `usr/lib/maze-gaming/maze-gaming-scx` | Root side of the scheduler switch (run only by the unit below) |
| `usr/lib/maze-gaming/common.sh` | Config parser shared by both scripts |
| `usr/lib/systemd/system/maze-gaming-scx@.service` | Holds the gaming scheduler while `<user>` has a game running |
| `usr/lib/systemd/system/user@.service.d/50-maze-gaming.conf` | Ends a user's scheduler claim when their user manager stops |
| `usr/lib/systemd/user/maze-gaming-steam-tune.service` | Runs `steam-tune` at login (enabled for all users) |
| `usr/lib/environment.d/60-maze-gaming.conf` | Shader cache sizes for the whole session |
| `usr/lib/systemd/system/maze-gaming-ntsync.service` | Loads `ntsync` (Wine/Proton 10+); skipped if the kernel lacks it |
| `etc/gamemode.ini` | GameMode defaults + the sched_ext hook |
| `etc/maze-gaming.conf` | Scheduler and shader-thread settings |
| `usr/share/polkit-1/rules.d/50-maze-gaming.rules` | No password prompts for GameMode's helpers and your own `maze-gaming-scx@` unit — wheel, active local session only |

Pulled in: `gamemode`, `mangohud`, `scx-scheds`, `scx-tools`. The `lib32-`
variants and `gamescope` are optional (the ISO installs them): `lib32-` needs
`[multilib]`, and a hard dependency that fails on one machine would block
`pacman -Syu` for every Maze system through `maze-meta`.

## While a game runs

Add this to a game's Steam launch options:

```
gamemoderun %command%
```

For an FPS/frametime overlay, use `gamemoderun mangohud %command%`.

GameMode then switches the CPU governor to `performance`, lifts the split-lock
mitigation (some Windows games crawl under it), and starts the `scx_lavd`
sched_ext scheduler. When the last game exits, all of it is undone. If you
already run a sched_ext scheduler of your own, it is left alone; if you switch
scheduler while a game runs, yours is kept when the game exits. If the
scheduler cannot be started, the game starts normally anyway — never with a
password prompt. If sched_ext ever stalls, the kernel itself falls back to the
default scheduler.

### How the scheduler switch is secured

The GameMode hook does not talk to `scx_loader` itself. `scx_loader`'s single
polkit action also covers starting a scheduler with **arbitrary command-line
arguments as root** (`--btf-custom-path`, `--kconfig`, `--pin-root-path`, …),
so granting it without a password would hand that to every program running in
your session. Instead the hook starts `maze-gaming-scx@<you>.service`, a
sandboxed root unit that:

* takes the scheduler and mode **only** from the root-owned
  `/etc/maze-gaming.conf` (parsed, never executed; names must be `scx_<name>`
  and known to `scx_loader`);
* starts it only when no sched_ext scheduler is running;
* keeps it while any user still has a game running, and on the last exit stops
  it only if it is still the one it started;
* is cleaned up when your user manager stops (logout, crash).

Polkit lets a wheel user start only **their own** instance, only from an active
local session; stopping it needs no active session.

Change the scheduler, or turn it off, in `/etc/maze-gaming.conf`. Only plain
`KEY="value"` lines are read.

## Checking

```bash
maze-gaming status
```

## Installation

> **Part of Maze Linux.** Every Maze Linux system already has it (pulled in by `maze-meta`). It works on any Arch-based system with `[multilib]` enabled, but it is only tested on Maze.

### From the Maze repository

**On Maze Linux** the repository is already configured:

```bash
sudo pacman -S maze-gaming
```

**On Arch Linux and Arch-based distributions**, add the repository once:

1. Import and trust the Maze signing key:

   ```bash
   curl -O https://mazerepo.berkkucukk.com.tr/packages/mazelinux.gpg
   gpg --show-keys --with-fingerprint mazelinux.gpg
   sudo pacman-key --add mazelinux.gpg
   sudo pacman-key --lsign-key 7C4D515A6B930CB04794CEF6147C8159B3E2EE5F
   ```

   The fingerprint `gpg` prints must be `7C4D 515A 6B93 0CB0 4794  CEF6 147C 8159 B3E2 EE5F`.

2. Add the repository to the end of `/etc/pacman.conf`:

   ```ini
   [mazelinux]
   SigLevel = Required DatabaseOptional
   Server = https://mazerepo.berkkucukk.com.tr/packages
   ```

3. Sync and install:

   ```bash
   sudo pacman -Syu maze-gaming
   ```

Optionally install `mazelinux-keyring` as well; it keeps the signing key up to date through pacman.

Remove with `sudo pacman -Rns maze-gaming`.

### Build from source

```bash
sudo pacman -S --needed base-devel git
git clone https://github.com/berk-kucuk/maze-gaming.git
cd maze-gaming
makepkg -si
```

## Layout & building

```
maze-gaming/
├── PKGBUILD  build.sh  README.md  maze-gaming.install
└── maze-gaming/   # payload — verbatim mirror of the target filesystem
    ├── etc/...
    └── usr/...
```

```sh
./build.sh
./build.sh --repo ../MazeLinux/localrepo
```

## License

Copyright © 2026 Berk Küçük

Released under the GNU General Public License v3.0 — see [LICENSE](LICENSE).
