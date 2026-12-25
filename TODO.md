# TODO

La publicación es diaria y escalonada: una novedad probada en el juego por entrega. Ver [docs/ROADMAP.md](docs/ROADMAP.md).

## Alta prioridad

- Detectar bancos de peces (ahora solo se guardan los puntos donde se pesca).

## Media prioridad

- Pescar con el ratón: doble clic derecho en el agua para lanzar y clic derecho para recoger, opcional y desactivado por defecto.
- Configurar `luacheck`.

## Descartado

- Recoger con un clic en el botón flotador: este cliente no tiene `/interact` y un botón de addon no puede interactuar con el corcho.
- Aviso de picada por evento: el cliente no notifica la picada; `Modules/BiteWatch.lua` la reconoce por el sonido del corcho.
