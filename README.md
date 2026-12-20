# Mirror Status
- GitHub: https://github.com/BENDER35/sc_autoinst_alp_C20
- GitLab: https://gitlab.com/BENDER_5000/sc_autoinst_alp_C20

This project is mirrored between GitHub and GitLab for backup and accessibility.


Restaurador semiautomático de aplicaciones para **Alpine Linux** a partir del software instalado en un equipo de origen (Ubuntu 26.04 XFCE en este repositorio). No depende del entorno de escritorio: funciona con XFCE, GNOME, Plasma, LXQt, Wayland, terminal pura o sin servidor gráfico.

> El objetivo no es clonar paquetes `.deb` en Alpine (no son compatibles), sino **traducir** cada aplicación a su equivalente real en `apk`, verificar que existe en los repositorios y comprobar que cabe en el disco antes de instalar.

## Qué hace

1. Inventaría el equipo de origen: `apt-mark showmanual`, snaps, flatpaks y entradas `.desktop` (`generar_inventario.sh` → `inventario_equipo.txt`).
2. Traduce cada aplicación a un paquete Alpine usando `catalogo.tsv` (250 equivalencias, con alternativas cuando no existe versión oficial).
3. Detecta el dispositivo, sistema de archivos, tamaño y espacio libre de la partición de destino (`df`, `findmnt`).
4. Verifica cada paquete contra el índice oficial con `apk search -x` y calcula el espacio real **con dependencias** mediante `apk add --simulate` + `apk info -s`.
5. Aplica una reserva de seguridad y descarta o difiere lo que no cabe, dejando constancia en `informe_instalacion.txt`.
6. Opcionalmente instala con `apk add --no-cache`, de forma idempotente.

## Inicio rápido

```sh
# 1) Solo análisis (no instala nada; se puede ejecutar incluso fuera de Alpine)
./instalar.sh --plan

# 2) En Alpine, instalación mínima en equipos con poca RAM/disco
sudo ./instalar.sh --apply --perfil minimo --gui no

# 3) Perfil estándar, decidiendo GUI según DISPLAY/Wayland
sudo ./instalar.sh --apply --perfil estandar --gui auto

# 4) Perfil completo con escritorio XFCE y paquetes edge/testing
sudo ./instalar.sh --apply --perfil completo --gui si --de xfce4 --edge
```

Siempre se genera `informe_instalacion.txt` con: disco, partición, método de cálculo, seleccionados, diferidos por espacio, no disponibles y el comando `apk add` sugerido.

## Opciones principales

| Opción | Valores | Descripción |
|---|---|---|
| `--plan` / `--apply` | — | Analizar / analizar e instalar. |
| `--perfil` | `minimo`, `estandar`, `completo` | Niveles 1, 1-2 o 1-3 del catálogo. |
| `--gui` | `auto`, `si`, `no` | `auto` detecta `DISPLAY`/Wayland; `no` fuerza modo CLI. |
| `--de` | `none`, `auto`, `xfce4`, `lxqt`, `gnome`, `plasma` | Meta-paquete de escritorio opcional. |
| `--edge` | — | Habilita `edge/main`, `edge/community`, `edge/testing`. **Precaución**: mezclar edge con `latest-stable` puede romper el sistema. |
| `--destino` | ruta | Punto de montaje cuyo espacio se comprueba (por defecto `/`). |
| `--reserva` | MiB | Espacio libre que se deja intacto (por defecto 512). |
| `--catalogo`, `--informe`, `--sin-update` | — | Personalización de rutas y refrigeración del índice. |

## Formato de `catalogo.tsv`

Columnas separadas por tabulador:

```
origen | original | paquete_alpine | categoria | nivel | gui | repo | kib | alternativas | notas
```

- `nivel`: 1 esencial, 2 recomendado, 3 opcional/pesado.
- `gui`: `si` requiere servidor gráfico; `no` funciona en terminal.
- `repo`: `main`, `community`, `edge/*` o `ninguno`.
- `kib`: tamaño instalado del paquete según `APKINDEX` (solo el paquete, sin dependencias; `apk` las añade en tiempo de ejecución).
- `alternativas`: lista separada por `;` que se prueba si el paquete principal no existe.

Los elementos sin equivalente oficial (Steam, Discord, Vagrant, TeamViewer, etc.) se marcan con `-` y se documentan con su alternativa: cliente web, `wine`, `lutris`, `mautrix-discord`, etc.

## Verificación del disco

El informe distingue tres situaciones:

- **Instalable**: `apk add --simulate` resuelve el paquete y la suma de dependencias cabe tras la reserva.
- **Diferido por espacio**: existe, pero se pospone para no agotar la partición.
- **No disponible**: no hay paquete en los repositorios habilitados (o requiere `--edge`).

En equipos pequeños use `--perfil minimo --gui no --reserva 256`; en máquinas con 2-4 GB de RAM el perfil `estandar` (≈800 MiB con dependencias) suele ser suficiente.

## Documentación

- [Guía didáctica en español](GUIA_ES.md)
- [English guide](GUIDE_EN.md)
- [Guía didáctica en bable/Asturianu](GUIA_AST.md)
- [Inventario de la máquina de origen](inventario_equipo.txt)

## Sincronización y release

- GitHub: https://github.com/BENDER35/alpine-autoinst-c20
- GitLab (mirror): https://gitlab.com/BENDER_5000/alpine-autoinst-c20
- `.github/workflows/mirror-gitlab.yml` empuja cada cambio a GitLab.
- `.gitlab-ci.yml` empuja de vuelta a GitHub (mirror bidireccional). No hay bucle: un push idéntico no crea commits nuevos.
- Los zip de cada versión se publican en la pestaña *Releases* de GitHub.

## Licencia

MIT. Véase [LICENSE](LICENSE).

## Uso en Windows

- **WSL2 (recomendado):** `wsl --install`, después abre Ubuntu y ejecuta los scripts `.sh` como en Linux.
- **PowerShell nativo:** los scripts de espejo tienen versión `.ps1` en `scripts/`:

```powershell
$env:GITLAB_TOKEN = "tu-token-de-gitlab"
.\scripts\mirror-to-gitlab.ps1
$env:GH_TOKEN = "tu-token-de-github"
.\scripts\mirror-to-github.ps1
```

- Si el script principal solo existe en Bash, ejecútalo desde WSL o Git Bash.


## Uso en Android

- **Termux (recomendado):** instala Termux desde F-Droid y ejecuta `pkg update && pkg install git openssh`; después clona el repositorio con `git clone <url>`.
- **Scripts de espejo para Termux:** están en `scripts/` con el sufijo `.termux.sh`:

```bash
export GITLAB_TOKEN="tu-token-de-gitlab"
./scripts/mirror-to-gitlab.termux.sh
export GH_TOKEN="tu-token-de-github"
./scripts/mirror-to-github.termux.sh
```

- Los scripts `.sh` originales también funcionan en Termux. Si alguna herramienta requiere escritorio, usa `proot-distro install ubuntu`.


## Versión Windows (.NET)

El espejo también está implementado en C#/.NET 10 en `dotnet/MirrorNet`:

```powershell
cd dotnet\MirrorNet
dotnet publish -c Release -r win-x64 --self-contained false
$env:GITLAB_TOKEN = "tu-token-de-gitlab"
.\bin\Release\net10.0\win-x64\publish\MirrorNet.exe --to=gitlab
$env:GH_TOKEN = "tu-token-de-github"
.\bin\Release\net10.0\win-x64\publish\MirrorNet.exe --to=github
```

Los repositorios de destino ya vienen configurados en `mirror.json`; también puedes indicarlos con `--repo=owner/name.git`.

<!-- PLATAFORMAS:INICIO -->
## Plataformas: Windows · Android (APK) · Termux y espejo GitHub <-> GitLab

| Plataforma | Versión en este repo | Uso |
|---|---|---|
| Linux | Programa principal del repo (`generar_inventario.sh`) | Ejecuta el programa como indica el README principal |
| Windows | `windows/alpine-autoinst-c20.cmd` / `windows/alpine-autoinst-c20.ps1` | `powershell -ExecutionPolicy Bypass -File windows\alpine-autoinst-c20.ps1 --list` · `windows\alpine-autoinst-c20.cmd` |
| Android (APK) | `android/alpine-autoinst-c20.apk` (WebView + puente a Termux) | Instala el APK y pulsa «Ejecutar en Termux» (requiere Termux de F-Droid) |
| Termux | `termux/alpine-autoinst-c20.sh` | `bash termux/alpine-autoinst-c20.sh --install` · `bash termux/alpine-autoinst-c20.sh --list` · `bash termux/alpine-autoinst-c20.sh --run 1` |

- **Espejo bidireccional automático:** GitHub: https://github.com/BENDER35/alpine-autoinst-c20 · GitLab: https://gitlab.com/BENDER_5000/alpine-autoinst-c20
- GitLab → GitHub: *push mirror* nativo de GitLab (Settings → Repository → Mirroring) + respaldo `mirror-pull-gitlab.yml`.
- GitHub → GitLab: workflow `mirror-to-gitlab.yml` + `scripts/mirror.sh --to gitlab` (sin `--force`; si diverge, avisa).
- Verificar sin escribir: `bash scripts/mirror.sh --to gitlab --verify` y `bash scripts/mirror.sh --to github --verify`.
- Detalle completo y comandos de compilación: [`PLATAFORMAS.md`](PLATAFORMAS.md).
<!-- PLATAFORMAS:FIN -->

---

## Versión para Linux de bajos recursos / equipos antiguos (release aparte)

Se publica una release separada **`v2026.12.20-lowres`** pensada para equipos con pocos recursos o hardware antiguo.

### Artefactos (según el proyecto)
- `*-linux-portable.zip` / `.tar.gz`: paquete portable para Linux (scripts/JAR/binarios incluidos cuando aplica).
- `*_all.deb` / `*_amd64.deb`: paquete Debian/Ubuntu.
- `*-windows-x64.zip`: ejecutable/paquete para Windows x64 (cuando aplica).
- `*-linux-x64.zip`, `*-linux-arm64.zip`, `*-linux-armhf.zip`: binarios Linux (cuando aplica).
- `*.jar`: ejecutable Java (requiere JRE 8+), opción ligera para equipos antiguos.

### Recomendaciones para equipos antiguos / bajos recursos
- Preferir el binario/script/ JAR más simple (menor RAM/CPU).
- En Linux usar `.deb` o el paquete portable `.tar.gz`.
- Evitar modos con historial completo o ejecución paralela masiva; usar opciones de límite cuando existan.
- No requiere GPU ni servicios en segundo plano.
