#!/bin/sh
# instalador.sh - Restaurador de aplicaciones para Alpine Linux
# Genera un plan de instalacion a partir de un catalogo de equivalencias,
# comprueba el espacio real del disco y (opcionalmente) instala con apk.
# Funciona en cualquier entorno de escritorio (o sin escritorio).
#
# Uso rapido:
#   ./instalar.sh --plan                 # solo informe, no instala
#   ./instalar.sh --apply --perfil estandar --gui auto
#   ./instalar.sh --apply --edge --perfil completo --gui si --de xfce4

VERSION="1.0.0"
SCRIPT_DIR=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
CATALOGO="${SCRIPT_DIR}/catalogo.tsv"
INFORME="${SCRIPT_DIR}/informe_instalacion.txt"
LOG="${SCRIPT_DIR}/instalacion.log"
TMP=$(mktemp -d "${TMPDIR:-/tmp}/alp-inst.XXXXXX") || exit 1
trap 'rm -rf "$TMP"' EXIT HUP INT TERM

PERFIL="estandar"
GUI="auto"
EDGE="no"
DE="none"
APLICAR="no"
DESTINO="/"
RESERVA_MIB=512
SIN_UPDATE="no"

log() {
    printf '%s\n' "$*" | tee -a "$LOG" 2>/dev/null || printf '%s\n' "$*"
}

die() {
    log "ERROR: $*"
    exit 1
}

ayuda() {
    cat <<EOF
Instalador automatico de aplicaciones para Alpine Linux v${VERSION}

Opciones:
  --plan                 Solo analiza y escribe el informe (por defecto).
  --apply                Ejecuta apk add con los paquetes viables.
  --perfil minimo|estandar|completo
                         minimo=nivel 1, estandar=1-2, completo=1-3.
  --gui auto|si|no       auto detecta DISPLAY/Wayland; no fuerza modo CLI.
  --de none|xfce4|lxqt|gnome|plasma|auto
                         Instala un meta-paquete de escritorio opcional.
  --edge                 Habilita edge/main, edge/community y edge/testing.
                         AVISO: mezclar edge con latest-stable puede romper el sistema.
  --destino RUTA         Punto de montaje a comprobar (por defecto /).
  --reserva MIB          Espacio libre a reservar (por defecto 512 MiB).
  --catalogo ARCHIVO     Catalogo TSV alternativo.
  --informe ARCHIVO      Ruta del informe.
  --sin-update           No ejecutar 'apk update' (usa indice en cache).
  --help                 Esta ayuda.

Ejemplos:
  ./instalar.sh --plan --destino / --reserva 1024
  sudo ./instalar.sh --apply --perfil minimo --gui no
  sudo ./instalar.sh --apply --perfil completo --gui si --de xfce4
EOF
}

# ---------------------------------------------------------------------
# Opciones
# ---------------------------------------------------------------------
while [ "$#" -gt 0 ]; do
    case "$1" in
        --plan) APLICAR="no"; shift ;;
        --apply) APLICAR="si"; shift ;;
        --perfil)
            [ $# -ge 2 ] || die "Falta valor para --perfil"
            PERFIL=$2; shift 2 ;;
        --gui)
            [ $# -ge 2 ] || die "Falta valor para --gui"
            GUI=$2; shift 2 ;;
        --de)
            [ $# -ge 2 ] || die "Falta valor para --de"
            DE=$2; shift 2 ;;
        --edge) EDGE="si"; shift ;;
        --destino)
            [ $# -ge 2 ] || die "Falta valor para --destino"
            DESTINO=$2; shift 2 ;;
        --reserva)
            [ $# -ge 2 ] || die "Falta valor para --reserva"
            RESERVA_MIB=$2; shift 2 ;;
        --catalogo)
            [ $# -ge 2 ] || die "Falta valor para --catalogo"
            CATALOGO=$2; shift 2 ;;
        --informe)
            [ $# -ge 2 ] || die "Falta valor para --informe"
            INFORME=$2; shift 2 ;;
        --sin-update) SIN_UPDATE="si"; shift ;;
        --help|-h) ayuda; exit 0 ;;
        *) die "Opcion desconocida: $1 (usa --help)" ;;
    esac
done

case "$PERFIL" in minimo) NIVEL_MAX=1 ;; estandar) NIVEL_MAX=2 ;; completo) NIVEL_MAX=3 ;; *) die "Perfil invalido: $PERFIL" ;; esac
case "$GUI" in auto|si|no) ;; *) die "Valor de --gui invalido: $GUI" ;; esac
case "$DE" in none|auto|xfce4|lxqt|gnome|plasma) ;; *) die "Valor de --de invalido: $DE" ;; esac
case "$RESERVA_MIB" in ''|*[!0-9]*) die "--reserva debe ser un entero" ;; esac
[ -f "$CATALOGO" ] || die "No se encontro el catalogo: $CATALOGO"
[ -e "$DESTINO" ] || die "El destino no existe: $DESTINO"

# ---------------------------------------------------------------------
# Entorno y deteccion de disco
# ---------------------------------------------------------------------
ES_ALPINE="no"
[ -f /etc/alpine-release ] && ES_ALPINE="si"
HAY_APK="no"
command -v apk >/dev/null 2>&1 && HAY_APK="si"
ID=$(id -u 2>/dev/null || echo 1)

HAY_GUI="no"
if [ -n "${DISPLAY:-}" ] || [ -n "${WAYLAND_DISPLAY:-}" ] || \
   [ -n "${XDG_CURRENT_DESKTOP:-}" ] || [ -n "${XDG_SESSION_TYPE:-}" ] || \
   [ -d /tmp/.X11-unix ]; then
    HAY_GUI="si"
fi
DE_DETECTADO=$(printf '%s' "${XDG_CURRENT_DESKTOP:-${DESKTOP_SESSION:-}}" | tr '[:upper:]' '[:lower:]')

log "=== Planificador Alpine v${VERSION} ==="
log "Sistema: $(uname -s) $(uname -m) | Alpine=${ES_ALPINE} | apk=${HAY_APK} | GUI detectada=${HAY_GUI} | DE=${DE_DETECTADO:-desconocido}"

leer_df() {
    df -Pk "$DESTINO" 2>/dev/null | awk 'NR==2 {print $2, $3, $4, $5, $6}'
}
# shellcheck disable=SC2046  # df devuelve exactamente cinco campos
set -- $(leer_df)
[ $# -eq 5 ] || die "No se pudo leer df para $DESTINO"
DISCO_TOTAL_KIB=$1
DISCO_USADO_KIB=$2
DISCO_LIBRE_KIB=$3
DISCO_USO_PCT=$4
DISCO_MONTaje=$5

DISCO_ORIGEN=$(findmnt -no SOURCE -T "$DESTINO" 2>/dev/null || printf 'desconocido')
DISCO_FS=$(findmnt -no FSTYPE -T "$DESTINO" 2>/dev/null || printf 'desconocido')
DISCO_TAMANO=$(findmnt -no SIZE -T "$DESTINO" 2>/dev/null || printf 'desconocido')

a_gib() { awk -v k="${1:-0}" 'BEGIN{printf "%.2f", k/1048576}'; }
a_gb()  { awk -v k="${1:-0}" 'BEGIN{printf "%.2f", (k*1024)/1000000000}'; }

DISCO_LIBRE_GIB=$(a_gib "$DISCO_LIBRE_KIB")
DISCO_TOTAL_GIB=$(a_gib "$DISCO_TOTAL_KIB")
DISCO_LIBRE_GB=$(a_gb "$DISCO_LIBRE_KIB")
RESERVA_KIB=$((RESERVA_MIB * 1024))
DISCO_UTIL_KIB=$((DISCO_LIBRE_KIB - RESERVA_KIB))
[ "$DISCO_UTIL_KIB" -gt 0 ] || DISCO_UTIL_KIB=0

log "Disco: ${DISCO_ORIGEN} (${DISCO_FS}) montado en ${DISCO_MONTaje}"
log "Tamano particion: ${DISCO_TAMANO} | total ${DISCO_TOTAL_GIB} GiB | libre ${DISCO_LIBRE_GIB} GiB (${DISCO_LIBRE_GB} GB) | uso ${DISCO_USO_PCT}"
log "Reserva: ${RESERVA_MIB} MiB -> espacio utilizable ${DISCO_UTIL_KIB} KiB"

# ---------------------------------------------------------------------
# Repositorios
# ---------------------------------------------------------------------
# shellcheck disable=SC2120  # 'die' usa "$*", pero esta funcion no recibe argumentos
asegurar_repos() {
    [ "$ES_ALPINE" = "si" ] || { log "AVISO: no se modifican repositorios fuera de Alpine."; return 0; }
    [ "$ID" -eq 0 ] || die "Se requiere root para modificar /etc/apk/repositories"
    REPOS=/etc/apk/repositories
    [ -f "$REPOS" ] || die "No existe $REPOS"
    cp "$REPOS" "${REPOS}.bak.$(date +%Y%m%d%H%M%S)" || die "No se pudo respaldar $REPOS"
    BASE=$(awk '!/^[[:space:]]*#/ && NF {print; exit}' "$REPOS" | sed 's#/main$##')
    [ -n "$BASE" ] || BASE="https://dl-cdn.alpinelinux.org/alpine/latest-stable"
    for r in main community; do
        if ! grep -Eq "^[[:space:]]*${BASE}/${r}[[:space:]]*$|^[[:space:]]*#.*${BASE}/${r}" "$REPOS"; then
            printf '%s/%s\n' "$BASE" "$r" >> "$REPOS"
        else
            sed -i -E "s#^[[:space:]]*#[[:space:]]*(${BASE}/${r})([[:space:]]*)$#\1\2#" "$REPOS"
        fi
    done
    if [ "$EDGE" = "si" ]; then
        log "AVISO: habilitando repositorios edge (inestable)."
        for r in main community testing; do
            grep -Eq "^[[:space:]]*https://dl-cdn.alpinelinux.org/alpine/edge/${r}[[:space:]]*$" "$REPOS" || \
                printf 'https://dl-cdn.alpinelinux.org/alpine/edge/%s\n' "$r" >> "$REPOS"
        done
    fi
}

preparar_apk() {
    [ "$HAY_APK" = "si" ] || return 1
    if [ "$ID" -eq 0 ]; then
        asegurar_repos
        [ "$SIN_UPDATE" = "si" ] || apk update >>"$LOG" 2>&1 || die "apk update fallo; revisa $LOG"
    else
        log "AVISO: sin root no se pueden actualizar repositorios; se usa el indice actual."
    fi
    return 0
}

# ---------------------------------------------------------------------
# Seleccion del catalogo
# ---------------------------------------------------------------------
MAXGUI="no"
if [ "$GUI" = "si" ] || { [ "$GUI" = "auto" ] && [ "$HAY_GUI" = "si" ]; }; then
    MAXGUI="si"
fi

# Columnas: origen, original, alpine, categoria, nivel, gui, repo, kib, alt, notas
awk -F'\t' -v lvl="$NIVEL_MAX" -v gui="$MAXGUI" -v edge="$EDGE" '
    ($5+0) <= lvl && ($6 == "no" || gui == "si") && $3 != "-" && $3 != "" {
        if ($7 ~ /^edge\// && edge != "si") next
        print
    }
' "$CATALOGO" | sort -t'	' -k5,5n -k8,8n > "$TMP/candidatos.tsv"

awk -F'\t' -v lvl="$NIVEL_MAX" -v gui="$MAXGUI" -v edge="$EDGE" '
    !(($5+0) <= lvl && ($6 == "no" || gui == "si")) { print "fuera-de-perfil" "\t" $0; next }
    $3 == "-" || $3 == "" { print "sin-paquete-oficial" "\t" $0; next }
    ($7 ~ /^edge\// && edge != "si") { print "requiere-edge" "\t" $0; next }
' "$CATALOGO" > "$TMP/excluidos.tsv"

# Agregar meta-paquete de escritorio si se pidio
DE_PAQUETE=""
case "$DE" in
    xfce4) DE_PAQUETE="xfce4" ;;
    lxqt) DE_PAQUETE="lxqt-session" ;;
    gnome) DE_PAQUETE="gnome" ;;
    plasma) DE_PAQUETE="plasma-desktop" ;;
    auto)
        case "$DE_DETECTADO" in
            *xfce*) DE_PAQUETE="xfce4" ;;
            *lxqt*) DE_PAQUETE="lxqt-session" ;;
            *gnome*) DE_PAQUETE="gnome" ;;
            *plasma*|*kde*) DE_PAQUETE="plasma-desktop" ;;
        esac ;;
esac
if [ -n "$DE_PAQUETE" ]; then
    printf 'cli\tescritorio(elegido)\t%s\tescritorio\t3\tsi\tcommunity\t0\t\tMeta-paquete seleccionado con --de\n' "$DE_PAQUETE" >> "$TMP/candidatos.tsv"
fi

# Quitar duplicados por nombre de paquete, conservando el primero (nivel mas bajo)
awk -F'\t' '!visto[$3]++' "$TMP/candidatos.tsv" > "$TMP/unico.tsv"
mv "$TMP/unico.tsv" "$TMP/candidatos.tsv"

CANDIDATOS=$(wc -l < "$TMP/candidatos.tsv" | tr -d ' ')
log "Candidatos tras filtros: ${CANDIDATOS} paquetes (perfil=${PERFIL}, gui=${MAXGUI}, de=${DE}, edge=${EDGE})"

# ---------------------------------------------------------------------
# Verificacion con apk y calculo de espacio
# ---------------------------------------------------------------------
modo_calculo="catalogo"
if preparar_apk; then
    modo_calculo="apk"
fi

sumar_kib_de_info() {
    awk '
        /installed size:/ { next }
        NF >= 2 {
            v=$1; u=$2
            if (u == "KiB") k=v
            else if (u == "MiB") k=v*1024
            else if (u == "GiB") k=v*1048576
            else if (u == "B") k=v/1024
            else k=v
            t+=k
        }
        END { printf "%.0f\n", t+0 }
    '
}

paquetes_de_simulacion() {
    sed -n 's/.*[ )]Installing \([^][ ]*\) (.*/\1/p' | sort -u
}

simular_kib() {
    p=$1
    if [ "$modo_calculo" != "apk" ]; then
        printf '0'
        return 0
    fi
    salida=$(apk add --simulate "$p" 2>&1)
    rc=$?
    if [ "$rc" -ne 0 ]; then
        printf 'NO_DISPONIBLE'
        return 1
    fi
    nombres=$(printf '%s\n' "$salida" | paquetes_de_simulacion)
    if [ -z "$nombres" ]; then
        printf '0'
        return 0
    fi
    printf '%s\n' "$nombres" | xargs -r -n 40 apk info -s 2>/dev/null | sumar_kib_de_info
}

: > "$TMP/plan.tsv"
: > "$TMP/no_disponibles.tsv"
ACUM_KIB=0

while IFS=$(printf '\t') read -r orig original pkg cat nivel _gui repo kib alt _notas; do
    [ -n "$pkg" ] || continue
    nombre="$pkg"
    estado="ok"
    delta=$kib

    if [ "$modo_calculo" = "apk" ]; then
        valor="NO_DISPONIBLE"
        if apk search -x --quiet "$pkg" >/dev/null 2>&1; then
            valor=$(simular_kib "$pkg")
        fi
        # Se prueba una alternativa si el paquete no existe O si sus
        # dependencias no se pueden resolver (paquete roto en el indice).
        if [ "$valor" = "NO_DISPONIBLE" ] && [ -n "$alt" ]; then
            viejo_IFS=$IFS
            IFS=';'
            for cand in $alt; do
                [ -z "$cand" ] && continue
                if apk search -x --quiet "$cand" >/dev/null 2>&1; then
                    valor_cand=$(simular_kib "$cand")
                    if [ "$valor_cand" != "NO_DISPONIBLE" ]; then
                        nombre="$cand"; estado="sustituido"; valor=$valor_cand
                        break
                    fi
                fi
            done
            IFS=$viejo_IFS
        fi
        if [ "$valor" = "NO_DISPONIBLE" ]; then
            printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$orig" "$original" "$pkg" "$cat" "$repo" "$alt" >> "$TMP/no_disponibles.tsv"
            continue
        fi
        delta=$valor
    fi

    # Una alternativa puede coincidir con otro paquete ya seleccionado.
    grep -q "^${nombre}[[:space:]]" "$TMP/plan.tsv" && continue

    if [ $((ACUM_KIB + delta)) -le "$DISCO_UTIL_KIB" ]; then
        ACUM_KIB=$((ACUM_KIB + delta))
        printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
            "$nombre" "$original" "$cat" "$nivel" "$estado" "$delta" "$ACUM_KIB" "$repo" "$alt" >> "$TMP/plan.tsv"
    else
        printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
            "$nombre" "$original" "$cat" "$nivel" "diferido-space" "$delta" "$repo" "$alt" >> "$TMP/diferidos.tsv"
    fi
done < "$TMP/candidatos.tsv"

# ---------------------------------------------------------------------
# Informe
# ---------------------------------------------------------------------
TOTAL_PLAN=$(wc -l < "$TMP/plan.tsv" | tr -d ' ')
TOTAL_DIF=$( [ -f "$TMP/diferidos.tsv" ] && wc -l < "$TMP/diferidos.tsv" | tr -d ' ' || echo 0 )
TOTAL_NODISP=$( [ -f "$TMP/no_disponibles.tsv" ] && wc -l < "$TMP/no_disponibles.tsv" | tr -d ' ' || echo 0 )
TOTAL_EXC=$(wc -l < "$TMP/excluidos.tsv" | tr -d ' ')

{
    echo "================================================================"
    echo " INFORME DE VIABILIDAD - INSTALADOR ALPINE v${VERSION}"
    echo " Fecha: $(date '+%Y-%m-%d %H:%M:%S %Z')"
    echo "================================================================"
    echo
    echo "1) DISCO / PARTICION"
    echo "   Destino analizado : ${DESTINO}"
    echo "   Dispositivo       : ${DISCO_ORIGEN}"
    echo "   Sistema de ficheros: ${DISCO_FS}"
    echo "   Tamano particion  : ${DISCO_TAMANO}"
    echo "   Total             : ${DISCO_TOTAL_KIB} KiB (${DISCO_TOTAL_GIB} GiB / $(a_gb "$DISCO_TOTAL_KIB") GB)"
    echo "   Usado             : ${DISCO_USADO_KIB} KiB (${DISCO_USO_PCT})"
    echo "   Libre             : ${DISCO_LIBRE_KIB} KiB (${DISCO_LIBRE_GIB} GiB / ${DISCO_LIBRE_GB} GB)"
    echo "   Reserva           : ${RESERVA_KIB} KiB (${RESERVA_MIB} MiB)"
    echo "   Utilizable        : ${DISCO_UTIL_KIB} KiB"
    echo
    echo "2) ENTORNO"
    echo "   Alpine detectado  : ${ES_ALPINE}"
    echo "   Metodo de calculo : ${modo_calculo} (apk simula dependencias reales; catalogo = solo paquete)"
    echo "   Perfil            : ${PERFIL} (niveles 1..${NIVEL_MAX})"
    echo "   GUI               : ${GUI} -> se instalan paquetes GUI: ${MAXGUI}"
    echo "   escritorio        : ${DE}${DE_PAQUETE:+ (${DE_PAQUETE})}"
    echo
    echo "3) RESUMEN"
    echo "   Candidatos        : ${CANDIDATOS}"
    echo "   Instalables       : ${TOTAL_PLAN}"
    echo "   Diferidos por espacio: ${TOTAL_DIF}"
    echo "   Sin paquete oficial / no disponibles: ${TOTAL_NODISP}"
    echo "   Fuera de perfil   : ${TOTAL_EXC}"
    echo "   Espacio estimado  : ${ACUM_KIB} KiB ($(a_gib "$ACUM_KIB") GiB)"
    echo "   Margen restante   : $((DISCO_UTIL_KIB - ACUM_KIB)) KiB ($(a_gib "$((DISCO_UTIL_KIB - ACUM_KIB))") GiB)"
    echo
    echo "4) PAQUETES SELECCIONADOS (orden por prioridad y tamano)"
    printf '   %-34s %-22s %-16s %-16s %10s\n' PAQUETE ORIGINAL CATEGORIA ESTADO KIB
    while IFS=$(printf '\t') read -r nombre original cat nivel estado delta _acum repo alt; do
        printf '   %-34s %-22s %-16s %-16s %10s\n' "$nombre" "$original" "$cat" "$estado" "$delta"
    done < "$TMP/plan.tsv"
    echo
    echo "5) DIFERIDOS POR FALTA DE ESPACIO"
    if [ "$TOTAL_DIF" -eq 0 ]; then echo "   (ninguno)"; else
        while IFS=$(printf '\t') read -r nombre original cat nivel estado delta repo alt; do
            printf '   %-34s %-22s %10s KiB  alt=%s\n' "$nombre" "$original" "$delta" "$alt"
        done < "$TMP/diferidos.tsv"
    fi
    echo
    echo "6) NO DISPONIBLES EN LOS REPOSITORIOS ACTUALES"
    if [ "$TOTAL_NODISP" -eq 0 ]; then echo "   (ninguno)"; else
        while IFS=$(printf '\t') read -r orig original pkg cat repo alt; do
            printf '   %-24s %-26s alt=%s\n' "$original" "$pkg" "$alt"
        done < "$TMP/no_disponibles.tsv"
    fi
    echo
    echo "7) FUERA DE PERFIL / REQUIERE --EDGE"
    if [ "$TOTAL_EXC" -eq 0 ]; then echo "   (ninguno)"; else
        awk -F'\t' '{printf "   %-20s %s\n", $1, $3}' "$TMP/excluidos.tsv" | sort | uniq -c | head -40
    fi
    echo
    echo "----------------------------------------------------------------"
    echo "Comando sugerido:"
    printf 'apk add --no-cache %s\n' "$(awk '{printf "%s%s", (NR>1?" ":""), $1}' "$TMP/plan.tsv")"
    echo "----------------------------------------------------------------"
} > "$INFORME"

log "Informe escrito en: ${INFORME}"

if [ "$APLICAR" = "si" ]; then
    [ "$ES_ALPINE" = "si" ] && [ "$HAY_APK" = "si" ] || die "--apply solo se puede ejecutar en Alpine con apk"
    [ "$ID" -eq 0 ] || die "--apply requiere root (sudo)"
    [ "$TOTAL_PLAN" -gt 0 ] || die "No hay paquetes instalables; no se ejecuta nada"
    PAQUETES=$(awk '{printf "%s%s", (NR>1?" ":""), $1}' "$TMP/plan.tsv")
    log "Instalando ${TOTAL_PLAN} paquetes con apk..."
    # shellcheck disable=SC2086  # la lista de paquetes debe expandirse
    apk add --no-cache $PAQUETES >>"$LOG" 2>&1 || die "apk add fallo; revisa $LOG"
    log "Instalacion finalizada. Log: $LOG"
else
    log "Modo plan: no se instalo nada. Usa --apply para ejecutar."
fi

exit 0
