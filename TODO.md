# TODO

La publicación es diaria y escalonada: una novedad probada en el juego por entrega. Ver [docs/ROADMAP.md](docs/ROADMAP.md).

## Alta prioridad

- Panel de opciones (sonido, botín directo, botón, minimapa, avisos).
- Detectar bancos de peces (ahora solo se guardan los puntos donde se pesca).
- Capturas del juego para CurseForge (pestaña Images) y los README: botón flotador pescando, botón de cebo, ventana de sesión, panel de opciones, avisos y `/ff zone`.
- Datos de pesca de Tierras Inhóspitas, Tierras Devastadas, La Garganta de Fuego y las ciudades: no están en la tabla de origen y el asesor dice «sin datos».

## Media prioridad

- Registrar el id del objeto de los bancos de peces cuando el addon los ve, para que `bancos.objeto_id` de la exportación a wowdata deje de ser `null`.

- Pescar con el ratón: doble clic derecho en el agua para lanzar y clic derecho para recoger, opcional y desactivado por defecto.
- Configurar `luacheck`.

## Descartado

- Recoger con un clic en el botón flotador: este cliente no tiene `/interact` y un botón de addon no puede interactuar con el corcho.
- Aviso de picada por evento: el cliente no notifica la picada; se sustituye por el realce de sonido y el anillo de tiempo.
