# FishForever

[English](README.en.md)

Addon de pesca para **WoW Forever**: botón flotador de un toque, caja de aparejos con temporizador de cebos, estadísticas y mapa colaborativo de bancos de peces.

> **Estado:** 0.4.0. Cada día se van añadiendo novedades ya probadas en el juego.

## Qué hace

- **Modo pesca:** equipa la caña de tus bolsas y al salir devuelve tu arma y escudo. En combate espera a que termine.
- **Una tecla para lanzar y recoger:** una pulsación = una acción. No es un bot: nunca lanza ni recoge solo.
- **El botín va directo a las bolsas.**
- **Cebos con una pulsación:** el botón de cebo (o su tecla) pone el mejor cebo de tus bolsas y muestra su tiempo restante; avisa cuando se acaba.
- **Ve la picada:** cuando pica un pez, el botón flotador cambia de icono y de color y parpadea, también si estás en otra ventana. El sonido del juego y los efectos tienen que estar activados, aunque el volumen sea muy bajo. No recoge por ti.
- **Oye la picada:** al pescar suben los efectos de sonido y se silencian la música, el ambiente y las voces.
- **Aspecto nativo:** botones de acción como los de tus barras (tecla, barrido de tiempo, destello al capturar), y **botón en el minimapa**.
- **Tres estilos de botón:** anillo, barra y cuadrado minimalista, con el botón del cebo integrado en cada uno (en Opciones o con `/ff style`).
- **Asesor de zona y nivel** (`/ff zone`): si puedes pescar donde estás y qué zonas probar.
- **Panel de opciones** nativo (`/ff options`) con todos los ajustes.
- **Aviso de bolsas** al lanzar con pocos huecos libres.
- **Registro local de capturas:** qué pescas y dónde.

- **Estadísticas de la sesión:** tiempo, capturas y oro por hora, éxito y lo pescado por rareza.

Próximamente: asesor de zona y mapa colaborativo de bancos. La hoja de ruta completa está en [docs/ROADMAP.md](docs/ROADMAP.md).

## Requisitos

- Cliente de WoW Forever.

## Instalación

- **CurseForge:** busca FishForever en la app de CurseForge o en https://www.curseforge.com/wow/addons/fishforever.
- **Manual:** descomprime la carpeta `FishForever` en `World of Warcraft\_forever_\Interface\AddOns\` y reinicia el juego.

## Uso

1. Asigna una tecla en **Atajos de teclado > Accesorios > FishForever > Lanzar / recoger**.
2. Clic derecho en el botón del minimapa para entrar en el modo pesca (equipa la caña).
3. Pulsa la tecla para lanzar y, cuando pique, otra vez para recoger. También puedes recoger con clic derecho sobre el corcho.
4. Para poner el cebo, asigna una tecla en **Accesorios > FishForever > Poner cebo** o haz clic en el botón pequeño de la esquina del botón flotador.
5. Clic derecho en el botón del minimapa para volver a tu arma y escudo.

El clic izquierdo en el botón del minimapa abre la ventana de la sesión, con botones para ver las zonas, compartir lo pescado y abrir las opciones. Con Mayús + clic izquierdo se muestra u oculta el botón flotador, y con Mayús + arrastrar lo mueves.

No hace falta ningún comando; estos son por si los prefieres:

| Comando | Qué hace |
|---|---|
| `/ff` | Ayuda |
| `/ff fish` | Activa o desactiva el modo pesca |
| `/ff button` | Muestra u oculta el botón flotador |
| `/ff lock` | Bloquea o desbloquea su posición |
| `/ff style` anillo, barra o cuadrado | Cambia el estilo del botón flotador (también en Opciones) |
| `/ff sound` | Activa o desactiva el realce de sonido |
| `/ff minimap` | Muestra u oculta el botón del minimapa |
| `/ff zone` | Consejo de pesca para la zona actual según tu nivel |
| `/ff options` | Abre el panel de opciones (también Mayús + clic derecho en el minimapa) |
| `/ff guide` | Muestra la dirección de la guía con imágenes |
| `/ff share` | Prepara el enlace para compartir lo que has pescado |
| `/ff stats` | Ventana de la sesión de pesca (también clic izquierdo en el minimapa) |

## Privacidad

FishForever no se conecta a internet: lo que pescas se guarda solo en tu equipo. Lo único que dice a otros jugadores, los de tu hermandad y tu grupo, es su número de versión, para que todos sepan cuándo hay una más nueva; se apaga en las opciones. Si quieres ayudar a mejorarlo, el botón «Compartir» prepara un enlace; al pegarlo en tu navegador ves en un mapa lo que lleva y decides si lo envías. Solo lleva **datos no personales**: qué se pesca, dónde, cuánto y con qué habilidad, y un número al azar para no contar dos veces lo mismo. El nombre de tu personaje solo se envía si eliges salir en el ranking de la web. Nunca tu cuenta, tu reino ni fechas.

## Créditos y licencia

**FishForever** está desarrollado y mantenido por **WarCrafted**.
Copyright (C) 2026 WarCrafted.

Licencia [WNCL-1.0](LICENSE): puedes usarlo, estudiarlo, modificarlo y compartirlo gratis con fines no comerciales. Venderlo o cualquier uso comercial requiere permiso por escrito.

Las copias y los forks deben conservar esta atribución y enlazar a https://github.com/warcrafted-server/fishforever.

### Material de terceros

Este proyecto no contiene material de terceros.

Web: https://campfire.techmarc.es/fishforever
