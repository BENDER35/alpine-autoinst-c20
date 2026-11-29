# Changelog

## v1.0.0 (2026-11-29)

- `instalar.sh`: planificador idempotente con perfiles `minimo`/`estandar`/`completo`.
- Detección automática de partición, filesystem y espacio libre (`df`, `findmnt`).
- Verificación de paquetes con `apk search -x` y cálculo de dependencias con `apk add --simulate` + `apk info -s`.
- Reserva de espacio configurable y deferimiento de paquetes que no caben.
- Soporte independiente del escritorio (`--gui auto|si|no`, `--de`).
- Soporte opcional de `edge` con copia de seguridad de repositorios.
- `catalogo.tsv` con 250 equivalencias desde Ubuntu/XFCE a Alpine.
- `generar_inventario.sh` para registrar el software de la máquina de origen.
- Guías didácticas en español, inglés y bable/Asturianu.
- Mirror bidireccional GitHub ↔ GitLab y release en zip.
