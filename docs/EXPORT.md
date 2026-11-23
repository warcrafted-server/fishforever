# Exportación para wowdata

`tools/exportar_wowdata.py` genera `datos/export/fishforever.json`, la entrada de FishForever en wowdata. No pregunta nada y solo escribe en `datos/export/`.

```
python tools/exportar_wowdata.py [--savedvariables ARCHIVO ...]
```

Salida: una línea JSON `{"ok", "zonas" (filas exportadas), "zonas_distintas" (`ui_map_id` distintos de esas filas), "bancos", "capturas", "avisos", "ultima_captura"}`. Código de salida 0 si va bien; 1 si falla, con el motivo en stderr.

## Fuentes

- `Data/Zones.lua` (tabla de WoW Classic sin verificar), `Data/PoolsDB.lua` (bancos distribuidos con el addon) y `Modules/Lure.lua` (cebos).
- SavedVariables `FishForever.lua` de la cuenta de WoW (por defecto `C:\Wow\World of Warcraft\_forever_\WTF\Account\*\SavedVariables\`; se puede cambiar con la variable `FISHFOREVER_SAVEDVARIABLES` o con `--savedvariables`). Dos archivos con el mismo `installId` no se suman.
- `datos/exportaciones/*.txt`: cadenas de otros jugadores (se suman). La de `warcrafted` se omite si hay SavedVariables, porque es una copia de ellos.
- Nombres de zonas y objetos: tablas de wowdata (`datos/db2/`), si el proyecto está en `../../wowdata` (o en `WOWDATA_DIR`). Si no está, los nombres quedan en `null` y se avisa.

## Esquema (`version_esquema` 2)

Cabecera: `version_esquema`, `generado` (UTC), `version_addon`, `ultima_captura` (la última vez que se registró una captura, de los SavedVariables; `null` si no hay), `fuentes`, `avisos`.

Toda fila lleva `origen` (`observado`, `classic` o `manual`), `fecha` y `muestras`. Un dato observado y uno de Classic nunca comparten campo: viven en tablas distintas.

| Tabla | Contenido | Origen |
|---|---|---|
| `zonas` | `ui_map_id`, `nombre_esES`, `nombre_enUS`, `subzona_esES`, `subzona_enUS` (nombres oficiales de AreaTable de wowdata; `null` y aviso si no hay), `tipo_agua`, `habilidad_minima`, `habilidad_sin_perdidas` (mínima + margen de 95). Las subzonas más exigentes son filas aparte con `subzona_*` | `classic` |
| `bancos` | `objeto_id`, `nombre_esES`, `nombre_enUS`, `ui_map_id`, `x`, `y` (0-100), `veces_visto`, `ultima_fecha` | `observado` |
| `lanzamientos_habilidad` | por zona, nivel de pesca y cebo: `lanzamientos`, `capturas`, `escapes`, `cebo`, `cebo_encantamiento_id` | `observado` |
| `capturas_zona` | `ui_map_id`, `item_id`, nombres, `veces_capturado`, `lanzamientos_zona` (total de la zona, no del objeto), `habilidad_min`, `habilidad_max`, `con_cebo` | `observado` |
| `cebos` | `item_id`, nombres, `bonificacion_pesca`, `duracion_segundos` | `classic`; `id_verificado_forever` indica si el ID está comprobado en el cliente (solo el 6529), sin cambiar el origen de bonificación y duración |
| `capturas_banco`, `peces_por_hora`, `misiones_eventos`, `instructores`, `vendedores`, `recetas_pescado` | vacías: el addon no las registra todavía | |

Límites conocidos, que se dejan en `null` en lugar de inventarlos:

- `bancos.objeto_id` y `nombre_enUS`: el addon guarda solo el nombre en el idioma del cliente, y las tablas de wowdata no traen los bancos de peces.
- `capturas_zona.habilidad_min`, `habilidad_max` y `con_cebo`: las capturas por objeto no se guardan por nivel de pesca ni por cebo. El rango de habilidad está en `lanzamientos_habilidad`, por zona.
- `tipo_agua`: la tabla de origen no lo distingue.
- `fecha` de `lanzamientos_habilidad`: no se guarda. La de `capturas_zona` es la de la última captura en esa zona.

## Historial del esquema

- 1: versión inicial.
- 2: `zonas.subzona` pasa a `subzona_esES` y `subzona_enUS`; `cebos` añade `id_verificado_forever` y el 6529 pasa de `manual` a `classic`; el resumen cuenta filas en `zonas` y añade `zonas_distintas`.
