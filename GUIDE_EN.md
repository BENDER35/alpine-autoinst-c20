# Didactic Guide — Alpine AutoInstalador C20

This guide explains what every step does, how to read the report, and how to tune the installer for an old or disk-constrained machine.

## 1. Why packages cannot simply be copied

The source machine runs Ubuntu with 544 manually installed packages, snaps and flatpaks. Alpine uses `.apk` packages, musl libc and different package names:

- `.deb` files **cannot** be installed with `apk`.
- Snaps and flatpaks **cannot** run as-is without their proprietary runtimes.
- The right approach is a **translation table**: `firefox` → `firefox-esr`, `build-essential` → `build-base`, `ninja-build` → `ninja-build`.

When no equivalent exists (Steam, Discord, TeamViewer, Vagrant), the catalog records a real alternative: `lutris`, `mautrix-discord`, a web client, `wine`, etc. The installer reports it instead of failing silently.

## 2. Inventory on the source machine

```sh
git clone https://github.com/BENDER35/alpine-autoinst-c20.git
cd alpine-autoinst-c20
./generar_inventario.sh
cat inventario_equipo.txt
```

The generator is read-only. It records manual APT packages, snaps, flatpaks, `.desktop` entries and disk status.

## 3. Install Alpine (summary)

1. Download the *standard* image from <https://alpinelinux.org/downloads/>.
2. Write it to USB with `dd` or Rufus.
3. Boot, log in as `root`, run `setup-alpine`.
4. Choose `sys` to install on the internal disk. For very low RAM, `data` (diskless) is even lighter, but changes require `lbu commit`.

Then:

```sh
apk update
apk add git
git clone https://github.com/BENDER35/alpine-autoinst-c20.git
cd alpine-autoinst-c20
```

## 4. First, a risk-free plan

```sh
./instalar.sh --plan
```

Read `informe_instalacion.txt`. It has seven sections:

1. **Disk / partition**: device, filesystem, total size, used, free and reserve.
2. **Environment**: Alpine detected, GUI detection, selected profile.
3. **Summary**: how many packages fit and how many are deferred.
4. **Selected**: Alpine name, original name, size including dependencies.
5. **Deferred due to space**.
6. **Unavailable**: with the suggested alternative.
7. **Out of profile / needs `--edge`**.

Section 3 prints the exact `apk add --no-cache ...` command that would run.

### How space is measured

- `df -Pk /` gives total, used and free in KiB.
- `findmnt` reports the device and filesystem.
- `apk add --simulate <pkg>` lists every package that would be touched, including dependencies.
- `apk info -s` provides the installed size of each one; all values are summed.
- A safety reserve (`--reserva`, 512 MiB by default) is subtracted.

Outside Alpine there is no `apk`: the report says so and falls back to catalog sizes only. That is an estimate; the exact figure comes from running inside Alpine.

## 5. Recommended profiles

| Situation | Command | What it installs |
|---|---|---|
| 512 MB–1 GB RAM | `sudo ./instalar.sh --apply --perfil minimo --gui no` | CLI tools, network, compression, Python. |
| 2–4 GB RAM | `sudo ./instalar.sh --apply --perfil estandar --gui auto` | Above + browser, office, mail, multimedia. |
| 8 GB+ | `sudo ./instalar.sh --apply --perfil completo --gui si` | Adds development, games and virtualization. |
| No desktop but remote X11/Wayland | `sudo ./instalar.sh --apply --perfil estandar --gui no --de none` | CLI only. |

`--gui auto` checks `DISPLAY`, `WAYLAND_DISPLAY`, `XDG_CURRENT_DESKTOP` and `/tmp/.X11-unix`. If none exist, graphical packages are skipped automatically — the same script works on servers and desktops.

For a full desktop:

```sh
sudo ./instalar.sh --apply --de xfce4    # or lxqt, gnome, plasma
```

## 6. Edge packages

The catalog marks 27 entries available only in `edge/testing`: `calibre`, `lutris`, `signal-desktop`, `rustdesk-server`, `winetricks`, `timeshift`, etc. They are skipped unless you use:

```sh
sudo ./instalar.sh --apply --edge --perfil completo --gui si
```

The script backs up `/etc/apk/repositories` before changing it. **Do not mix edge with production**: it is Alpine's development branch. For a daily-driver old PC, stay on `latest-stable` and accept the alternatives.

## 7. Report states

- `ok`: package verified and fits.
- `sustituido`: original name unavailable; an alternative was installed.
- `diferido-space`: package exists but does not fit with the current reserve.
- `no-disponible`: no package or alternative in the enabled repositories.

To save space, raise `--reserva` or switch to `--perfil minimo`. The installer is **idempotent**: re-running it does not duplicate anything; `apk` installs only what is missing.

## 8. Advantages on old hardware

Alpine is specifically recommended for old and low-resource machines:

- **Tiny footprint**: a base install is roughly 100–150 MB versus several GB for a full desktop distribution. More disk remains for data.
- **Low RAM**: no systemd or heavy services; 256–512 MB is enough in terminal mode.
- **musl libc**: lighter and less overhead than glibc; faster boot times.
- **Fast apk**: dependency resolution and installation take seconds, even on slow spinning disks.
- **Fewer background processes**: less CPU and less heat; ideal for netbooks, mini-PCs and noisy fans.
- **Predictable upgrades**: `apk upgrade` is deterministic and does not drag in huge package sets.
- **Diskless/LBU**: with `setup-alpine` in `data` mode the system lives in RAM and only changes are committed; this extends the life of old disks and reduces I/O.
- **No snap/flatpak overhead**: native packages only, no extra daemon or container runtime.

With this installer, a Pentium or Celeron with 2 GB can run a browser, office suite, mail client, VLC and network tools without reaching 2 GB of used space.

## 9. Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| `ERROR: --apply requiere root` | Missing privileges | `sudo ./instalar.sh --apply ...` |
| `apk update failed` | No network/DNS | Check `ping dl-cdn.alpinelinux.org` and `/etc/apk/repositories`. |
| Many `no-disponible` | Repos disabled | Enable `community` or use `--edge` carefully. |
| `diferido-space` | Low disk space | `--perfil minimo --gui no` or increase `--reserva`. |
| Browser will not open | No GUI | Install `--de xfce4` or run with `--gui no`. |
| Proprietary package fails | No Alpine build | Use the reported alternative or a web app. |

## 10. Mirrors and release

Every `push` to GitHub triggers `.github/workflows/mirror-gitlab.yml`, which syncs to GitLab. Every push to GitLab runs `.gitlab-ci.yml`, syncing back. There is no loop: an identical push creates no new commit.

```sh
git log --oneline -3
gh run list --workflow mirror-gitlab.yml
glab ci status
```

Releases are published as zip archives at https://github.com/BENDER35/alpine-autoinst-c20/releases.
