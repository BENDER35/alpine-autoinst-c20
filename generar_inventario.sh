#!/bin/sh
# generar_inventario.sh - Captura el software instalado en un equipo Debian/Ubuntu
# y lo vuelca en inventario_equipo.txt para documentar el origen del catalogo.
# No instala ni modifica nada.

SALIDA=${1:-"$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)/inventario_equipo.txt"}
CATALOGO=${2:-"$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)/catalogo.tsv"}

{
    echo "================================================================"
    echo " INVENTARIO DE LA MAQUINA DE ORIGEN"
    echo " Generado: $(date '+%Y-%m-%d %H:%M:%S %Z')"
    echo "================================================================"
    echo
    echo "[SISTEMA]"
    if [ -r /etc/os-release ]; then
        grep -E '^(NAME|VERSION|ID|VERSION_ID|PRETTY_NAME)=' /etc/os-release
    fi
    uname -a
    echo "DE actual: ${XDG_CURRENT_DESKTOP:-${DESKTOP_SESSION:-desconocida}}"
    echo
    echo "[DISCO]"
    df -h / 2>/dev/null
    findmnt -no 'SOURCE,FSTYPE,SIZE,TARGET' / 2>/dev/null
    echo
    echo "[PAQUETES APT INSTALADOS MANUALMENTE]"
    if command -v apt-mark >/dev/null 2>&1; then
        apt-mark showmanual 2>/dev/null | sort | tr '\n' ' '
    else
        echo "(apt-mark no disponible)"
    fi
    echo
    echo
    echo "[SNAPS]"
    if command -v snap >/dev/null 2>&1; then
        snap list 2>/dev/null | awk 'NR>1 {print $1}' | sort | tr '\n' ' '
    else
        echo "(snap no disponible)"
    fi
    echo
    echo
    echo "[FLATPAKS]"
    if command -v flatpak >/dev/null 2>&1; then
        flatpak list --app --columns=application 2>/dev/null | sort | tr '\n' ' '
    else
        echo "(flatpak no disponible)"
    fi
    echo
    echo
    echo "[ENTRADAS .desktop (aplicaciones visibles en el menu)]"
    find /usr/share/applications ~/.local/share/applications /var/lib/snapd/desktop/applications \
        -maxdepth 1 -name '*.desktop' -printf '%f\n' 2>/dev/null | sort | tr '\n' ' '
    echo
    echo
    echo "[COBERTURA DEL CATALOGO]"
    if [ -f "$CATALOGO" ]; then
        echo "Filas del catalogo: $(awk 'END{print NR}' "$CATALOGO")"
        awk -F'\t' '{c[$7]++} END {for (k in c) printf "  %-16s %s\n", k, c[k]}' "$CATALOGO" | sort
    else
        echo "(catalogo no encontrado)"
    fi
} > "$SALIDA"

printf 'Inventario escrito en: %s\n' "$SALIDA"
