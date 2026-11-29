# Guía didáctica — Alpine AutoInstalador C20

Esta guía esplica, pasu a pasu, qué fai cada cosu, cómo lleer l'informe y cómo afitar l'instalador pa un equipu vieyu o con pocu discu.

## 1. Por qué nun vale copiar los paquetes

L'equipu d'orixe tien Ubuntu con 544 paquetes instalaos a mano, snaps y flatpaks. Alpine usa otros formatos (`.apk`), otra biblioteca C (musl) y otros nomes. Por eso:

- Un `.deb` **nun se pue instalar** con `apk`.
- Un snap o un flatpak **nun funciona** tal cual ensin los sos runtime.
- La solución ye una **tabla d'equivalencies**: `firefox` → `firefox-esr`, `build-essential` → `build-base`, `ninja-build` → `ninja-build`.

Cuando nun hai equivalente (Steam, Discord, TeamViewer, Vagrant), el catálogu pon una alternativa real: `lutris`, `mautrix-discord`, un veceru web, `wine`, etc. L'instalador avisa nel informe en vez de fallar ensin dicir nada.

## 2. Inventariar l'equipu d'orixe

```sh
git clone https://github.com/BENDER35/alpine-autoinst-c20.git
cd alpine-autoinst-c20
./generar_inventario.sh
cat inventario_equipo.txt
```

`generar_inventario.sh` namás **lle**: nun instala nin borra nada. Anota los paquetes APT manuales, los snaps, los flatpaks, les entraes del menú y l'estáu del discu.

## 3. Instalar Alpine (resume)

1. Baxa la imaxe *standard* de <https://alpinelinux.org/downloads/>.
2. Grábala nun USB con `dd` o Rufus.
3. Arranca, entra como `root` y executa `setup-alpine`.
4. Escueye'l discu (`sys`) pa instalar dientro. Si l'equipu tien poca RAM, `data` (diskless) ye entá más llixeru, pero cambia les coses con `lbu commit`.

Dempués de reiniciar:

```sh
apk update
apk add git
git clone https://github.com/BENDER35/alpine-autoinst-c20.git
cd alpine-autoinst-c20
```

## 4. Primer analís, ensin riesgu

```sh
./instalar.sh --plan
```

Abre `informe_instalacion.txt`. Tien siete apartaos:

1. **Discu / partición**: dispositivu, sistema de ficheros, tamañu total, usáu, llibre y reserva.
2. **Ambiente**: si detectó Alpine, si hai GUI y qué perfil s'aplicó.
3. **Resume**: cuántos paquetes caben y cuántos se dexen pa depués.
4. **Escoyíos**: nome Alpine, nome orixinal y tamañu envaloráu coles dependencies.
5. **Diferíos por falta d'espaciu**.
6. **Non disponibles**: cola alternativa suxerida.
7. **Fuera de perfil / rique `--edge`**.

L'apartáu 3 amuesa'l comandu exactu `apk add --no-cache ...` que se executaría.

### Cómo se mide l'espaciu

- `df -Pk /` da total, usáu y llibre en KiB.
- `findmnt` diz el dispositivu y el tipu de sistema de ficheros.
- `apk add --simulate <paquete>` llista tolos paquetes que se tocaríen, incluyíes les dependencies.
- `apk info -s` da'l tamañu instaláu de caún; sumen tolos valores.
- Resta una reserva de seguridá (`--reserva`, 512 MiB por defectu) pa nun dexar el discu al llende.

Fuera d'Alpine nun hai `apk`: l'informe dizlo y usa namás los tamaños del catálogu. Ye una envaloración; la cifra exacta sáluese dientro d'Alpine.

## 5. Perfiles encamentaos

| Situación | Comandu | Qué instala |
|---|---|---|
| 512 MB–1 GB de RAM | `sudo ./instalar.sh --apply --perfil minimo --gui no` | Ferramientes de terminal, rede, compresión, Python. |
| 2–4 GB de RAM | `sudo ./instalar.sh --apply --perfil estandar --gui auto` | Lo anterior + navegador, oficina, corréu, multimedia. |
| 8 GB o más | `sudo ./instalar.sh --apply --perfil completo --gui si` | Añade desendolcu, xuegos y virtualización. |
| Ensin escritoriu pero con X11/Wayland remotu | `sudo ./instalar.sh --apply --perfil estandar --gui no --de none` | Namás CLI. |

`--gui auto` mira `DISPLAY`, `WAYLAND_DISPLAY`, `XDG_CURRENT_DESKTOP` y `/tmp/.X11-unix`. Si nun hai nada, omite los paquetes gráficos automáticamente: por eso'l mesmu script sirve en sirvidores y n'escritorios.

Si quies un escritoriu completu:

```sh
sudo ./instalar.sh --apply --de xfce4    # o lxqt, gnome, plasma
```

## 6. Paquetes `edge`

El catálogu marca 27 entraes que tan namás en `edge/testing`: `calibre`, `lutris`, `signal-desktop`, `rustdesk-server`, `winetricks`, `timeshift`, etc. Omítense sacantes que uses:

```sh
sudo ./instalar.sh --apply --edge --perfil completo --gui si
```

L'instalador fai una copia de `/etc/apk/repositories` enantes de tocalo. **Cuidáu con edge**: ye la rama de desendolcu d'Alpine. Pa un equipu vieyu que s'usa tolos díes, meyor quedase en `latest-stable` y aceutar les alternatives.

## 7. Estado del informe

- `ok`: paquete verificáu y con espaciu.
- `sustituido`: el nome orixinal nun esiste; instalóse una alternativa.
- `diferido-space`: hai paquete, pero nun cabe cola reserva indicada.
- `no-disponible`: nun hai paquete nin alternativa nos repositorios activos.

Pa aforrar espaciu, xuba `--reserva` o pase a `--perfil minimo`. L'instalador ye **idempotente**: repitilo nun duplica nada; `apk` instala namás lo que falta.

## 8. Ventayes n'equipos antiguos

Alpine ta encamentáu especialmente pa hardware vieyu y con pocos recursos:

- **Ocupa poco**: una instalación base ronda los 100–150 MB, frente a los varios GB d'otres distribuciones. Queda discu pa los datos.
- **Poca RAM**: nun necesita systemd nin servicios pesaos; con 256–512 MB abasta en terminal.
- **musl libc**: más llixera y con menos carga que glibc; arranque más rápido.
- **apk ye bien rapidu**: resuelve dependencies ya instala en segundos, inclusive en discos mecánicos lentos.
- **Menos procesos en segundu planu**: menos CPU y menos calor; ideal pa netbooks, mini-PCs y ventiladores ruidosos.
- **Actualizaciones previstes**: `apk upgrade` ye determinista y nun arrastra conxuntos enormes de paquetes.
- **Diskless/LBU**: con `setup-alpine` en mou `data`, el sistema vive na RAM y namás se guarda lo que camuda; allarga la vida de los discos vieyos y reduce les E/S.
- **Ensin snaps nin flatpaks pesaos**: paquetes nativos, ensin daemon extra nin contenedores.

Con esti instalador, un Pentium o un Celeron con 2 GB pue tener navegador, oficina, corréu, VLC y ferramientes de rede ensin llegar a 2 GB d'espaciu usáu.

## 9. Problemes comunes

| Síntoma | Causa | Solución |
|---|---|---|
| `ERROR: --apply requiere root` | Falta permisu | `sudo ./instalar.sh --apply ...` |
| `apk update fallo` | Nun hai rede o DNS | Mira `ping dl-cdn.alpinelinux.org` y `/etc/apk/repositories`. |
| Munchos `no-disponible` | Repos desactivaos | Activa `community` o usa `--edge` con cuidáu. |
| `diferido-space` | Poco discu | `--perfil minimo --gui no` o xuba `--reserva`. |
| El navegador nun abre | Falta GUI | Instala `--de xfce4` o usa `--gui no`. |
| Un paquete privativu nun funciona | Nun hai compilación pa Alpine | Usa l'alternativa del informe o un veceru web. |

## 10. Espeyos y release

Cada `push` a GitHub dispara `.github/workflows/mirror-gitlab.yml`, que sincroniza con GitLab. Cada `push` a GitLab executa `.gitlab-ci.yml`, que sincroniza de vuelta. Nun hai bucle: un push idénticu nun crea commits nuevos.

```sh
git log --oneline -3
gh run list --workflow mirror-gitlab.yml
glab ci status
```

Les versiones publíquense como zip en https://github.com/BENDER35/alpine-autoinst-c20/releases.
