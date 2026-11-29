# Guía didáctica — Alpine AutoInstalador C20

Esta guía explica **qué hace cada paso**, cómo leer el informe y cómo adaptar el instalador a un equipo antiguo o con poco espacio.

## 1. Idea previa: por qué no basta con copiar los paquetes

El equipo de origen tiene Ubuntu con 544 paquetes instalados manualmente, snaps y flatpaks. Alpine usa otro formato (`.apk`), otra biblioteca C (musl) y otros nombres de paquete. Por tanto:

- Un `.deb` **no se puede instalar** con `apk`.
- Un snap o flatpak **no se puede ejecutar** tal cual en Alpine sin sus runtime proprietarios.
- La solución es una **tabla de equivalencias**: `firefox` → `firefox-esr`, `build-essential` → `build-base`, `ninja-build` → `ninja-build`, etc.

Cuando no existe equivalente (por ejemplo `steam`, `discord`, `teamviewer`), el catálogo propone una alternativa real: `lutris`, `mautrix-discord`, cliente web, `wine`, etc. El instalador lo comunica en el informe en vez de fallar silenciosamente.

## 2. Preparar el equipo de origen

```sh
git clone https://github.com/BENDER35/alpine-autoinst-c20.git
cd alpine-autoinst-c20
./generar_inventario.sh
cat inventario_equipo.txt
```

`generar_inventario.sh` solo **lee**: no instala ni borra nada. Guarda paquetes APT manuales, snaps, flatpaks, entradas del menú y el estado del disco.

## 3. Instalar Alpine (resumen)

1. Descargar la imagen *standard* desde <https://alpinelinux.org/downloads/>.
2. Grabar en USB con `dd` o Rufus.
3. Arrancar, iniciar sesión como `root` y ejecutar `setup-alpine`.
4. Elegir disco (`sys`) para instalar en el disco interno. Para equipos con poca RAM, `data` (diskless) es aún más ligero, pero se pierden cambios al reiniciar salvo que se guarde `lbu commit`.

Tras reiniciar:

```sh
apk update
apk add git
git clone https://github.com/BENDER35/alpine-autoinst-c20.git
cd alpine-autoinst-c20
```

## 4. Primer análisis sin riesgo

```sh
./instalar.sh --plan
```

Abre `informe_instalacion.txt`. Verás siete apartados:

1. **Disco / partición**: dispositivo (`/dev/sda2`, etc.), sistema de archivos, tamaño total, usado, libre y reserva.
2. **Entorno**: si se detectó Alpine, si hay GUI y qué perfil se aplicó.
3. **Resumen**: cuántos paquetes caben y cuántos se difieren.
4. **Seleccionados**: nombre Alpine, nombre original y tamaño estimado con dependencias.
5. **Diferidos por espacio**.
6. **No disponibles**: con la alternativa sugerida.
7. **Fuera de perfil / requiere `--edge`**.

El apartado 3 incluye el comando exacto `apk add --no-cache ...` que se ejecutaría.

### Cómo se mide el espacio

- `df -Pk /` entrega total, usado y libre en KiB.
- `findmnt` indica el dispositivo y el tipo de sistema de archivos.
- `apk add --simulate <paquete>` lista todos los paquetes que se tocarían, incluidas dependencias.
- `apk info -s` da el tamaño instalado de cada uno; se suman todos.
- Se descuenta la reserva (`--reserva`, 512 MiB por defecto) para no dejar el disco al límite.

Si el instalador se ejecuta fuera de Alpine (como en la máquina de origen), no hay `apk`: el informe lo indica y usa solo los tamaños del catálogo. Es una previsión orientativa; la cifra exacta se obtiene dentro de Alpine.

## 5. Perfiles recomendados

| Situación | Comando | Qué instala |
|---|---|---|
| Equipo con 512 MB-1 GB de RAM | `sudo ./instalar.sh --apply --perfil minimo --gui no` | Herramientas de terminal, red, compresión, Python. |
| Equipo con 2-4 GB de RAM | `sudo ./instalar.sh --apply --perfil estandar --gui auto` | Lo anterior + navegador, oficina, correo, multimedia. |
| Equipo con 8 GB o más | `sudo ./instalar.sh --apply --perfil completo --gui si` | Añade desarrollo, juegos y virtualización. |
| Sin escritorio pero con X11/Wayland remoto | `sudo ./instalar.sh --apply --perfil estandar --gui no --de none` | Solo CLI. |

`--gui auto` detecta `DISPLAY`, `WAYLAND_DISPLAY`, `XDG_CURRENT_DESKTOP` o `/tmp/.X11-unix`. Si no hay nada de eso, omite los paquetes gráficos automáticamente: por eso el mismo script sirve en servidores y en escritorios.

Si quieres un escritorio completo:

```sh
sudo ./instalar.sh --apply --de xfce4    # o lxqt, gnome, plasma
```

## 6. Paquetes `edge`

El catálogo marca 27 entradas que solo están en `edge/testing`: `calibre`, `lutris`, `signal-desktop`, `rustdesk-server`, `winetricks`, `timeshift`, etc. Se omiten salvo que se use:

```sh
sudo ./instalar.sh --apply --edge --perfil completo --gui si
```

El script hace una copia de seguridad de `/etc/apk/repositories` antes de tocarlo. **No mezclar edge con producción**: es la rama de desarrollo de Alpine. Para un equipo antiguo que se usa a diario, mejor quedarse en `latest-stable` y aceptar las alternativas.

## 7. Leer los estados del informe

- `ok`: paquete verificado y con espacio.
- `sustituido`: el nombre original no existe; se instaló una alternativa.
- `diferido-space`: hay paquete, pero no cabe con la reserva indicada.
- `no-disponible`: no hay paquete ni alternativa en los repositorios actuales.

Si quieres reducir consumo, vuelve a ejecutar con un `--reserva` mayor o cambia a `--perfil minimo`. El instalador es **idempotente**: repetirlo no duplica nada; `apk` solo instala lo que falta.

## 8. Ventajas en equipos antiguos

Alpine está especialmente recomendado para hardware viejo y de bajos recursos:

- **Huella mínima**: una instalación base ocupa alrededor de 100-150 MB, frente a los varios GB de una distribución completa. Queda disco para los datos.
- **Poca RAM**: no necesita systemd ni servicios pesados; funciona con 256-512 MB en modo terminal.
- **musl libc**: más ligera y con menos sobrecarga que glibc; mejores tiempos de arranque.
- **apk es muy rápido**: resuelve dependencias e instala en segundos, incluso en discos mecánicos lentos.
- **Menos procesos en segundo plano**: menos CPU y menos calor; ideal para netbooks, mini-PCs y equipos con ventilador ruidoso.
- **Actualizaciones predecibles**: `apk upgrade` es determinista y no arrastra grandes conjuntos de paquetes.
- **Diskless/LBU**: con `setup-alpine` en modo `data`, el sistema vive en RAM y se guarda solo lo cambiado; alarga la vida de discos antiguos y reduce E/S.
- **Sin sorpresas con snap/flatpak**: aquí se usan paquetes nativos, sin daemon extra ni ontologías de contenedor.

Con este instalador, un Pentium o un Celeron con 2 GB puede tener navegador, oficina, correo, VLC y herramientas de red sin llegar a los 2 GB de espacio ocupado.

## 9. Resolución de problemas

| Síntoma | Causa | Solución |
|---|---|---|
| `ERROR: --apply requiere root` | Falta privilegio | `sudo ./instalar.sh --apply ...` |
| `apk update fallo` | Sin red o DNS | Comprobar `ping dl-cdn.alpinelinux.org` y `/etc/apk/repositories`. |
| Muchos `no-disponible` | Repos no habilitados | Verificar `community` o usar `--edge` con cuidado. |
| `diferido-space` | Poco espacio | `--perfil minimo --gui no` o ampliar `--reserva`. |
| El navegador no abre | Falta GUI | Instalar `--de xfce4` o ejecutar con `--gui no`. |
| Paquete propietario no funciona | No hay build Alpine | Usar la alternativa del informe o un contenedor/web. |

## 10. Mirrors y release

Cada `push` a GitHub dispara `.github/workflows/mirror-gitlab.yml`, que sincroniza con GitLab. Cada `push` a GitLab ejecuta `.gitlab-ci.yml`, que sincroniza de vuelta. Para comprobarlo:

```sh
git log --oneline -3
gh run list --workflow mirror-gitlab.yml
glab ci status
```

Las versiones se publican como zip en https://github.com/BENDER35/alpine-autoinst-c20/releases.
