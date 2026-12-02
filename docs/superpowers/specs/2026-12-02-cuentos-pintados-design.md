# Cuentos pintados e integrados — diseño

Fecha: 2026-12-02 · Rama base: `feat/calidad-estudio` · Prueba previa: worktree `D:\Claude\cuentos-pipa-spike` (rama `spike/pintado-p6`, sin commits), video `D:\AI\shots\p6_comparacion.mp4`.

## Por qué

Luis rechazó los dibujos y la animación actuales: "parecen un recorte de mala calidad. Dije calidad gráfica profesional". Lo que quiere es que la app se vea **"animada e integrada igual a un cuento animado"**. La prueba en p6_pasos fue en esa dirección y él dijo "dale, avanzá".

## Objetivo

Que las 18 páginas (16 de dino y 2 de granja) se vean como un libro ilustrado en acuarela que se mueve. Para eso, personajes, criaturas y objetos tienen que:
- estar pintados con la misma pincelada y la misma luz que el fondo;
- estar apoyados en el piso de la escena;
- moverse con cuerpo: se estiran, se aplastan, se balancean, y las orejas y las alas siguen el movimiento.

**Éxito:** Luis ve el cuento completo y no encuentra ningún elemento que parezca "pegado".

### No-objetivos
- No se cambian las historias, los textos, las voces ni los tiempos (`cues`), salvo las posiciones `x`/`y` que hagan falta para apoyar a los personajes en el piso.
- No se hacen loops de video IA (Wan) en esta etapa.
- No se publica en Play: eso sigue del lado de Luis.

### Anti-objetivos (cosas que lo harían un fracaso aunque "ande")
- Personajes que flotan, o cuyo color no tiene nada que ver con el fondo.
- Nombres o carteles metidos en la imagen. Hoy los tienen los dibujos provisorios.
- Caras inventadas por la IA, que cambian de una página a otra.
- Que deje de andar el karaoke o el toque sobre los objetos.

## Inventario

| Grupo | Elementos | Estado tras la prueba |
|---|---|---|
| Elenco con rig | pipa, bubu (oso), fido (perro) | pintados ✔ |
| Elenco con rig | tati (gato, granja) | falta |
| Criaturas que actúan | mamá Ptera, ptera bebé, Rex, Brachi, Tina, Coco, Kiko | ptera y bebé pintadas en una sola pieza; resto pendiente |
| Objetos | huevo, nido ✔; puerta_verde, huella_dorada, huellas, helecho, burbuja, pez, cascada, piedra, arcoíris, árbol_canta, árbol_plaza, montaña, mariposa, nube, semilla, luna, granero, molino | 2 de 20 hechos |
| Fondos | 8 de dino y 1 de granja | ya pintados, se conservan |

## Enfoques considerados

1. **Pintar todo de nuevo, deformar con malla y shader, y dar movimiento secundario con resortes (elegido).**
   - Mismo método de pintura que la prueba.
   - Cada pieza pasa de un rectángulo rígido a una malla subdividida (`MeshInstance2D`). Un shader de vértices la dobla, la estira y la balancea.
   - En GDScript, unos resortes hacen que orejas, alas y colas lleguen un poco tarde al movimiento.
   - Sirve para todas las piezas sin animar a mano cada personaje.
2. **Esqueletos `Skeleton2D` + `Polygon2D` con pesos por personaje.**
   - La deformación es más fina.
   - Pero hay que armar y pesar a mano cada personaje y cada criatura (unas 10) y mantener los huesos sincronizados con las acciones.
   - Mucho más trabajo para una diferencia que en pantalla de teléfono casi no se nota.
3. **Videos IA por página.**
   - Se perderían la sincronía con cada palabra, los toques y los tres niveles de texto.
   - Además, en 16 GB de RAM no da.

Luis habló de resultados, no del cómo, así que el cómo lo decidí yo: enfoque 1.

## Diseño

### 1. Pintura (herramientas offline, ComfyUI con SDXL + ControlNet)
- **`tools/art/paint_cast.py`**, que hoy está en la prueba, se pasa a la rama. Hace esto:
  1. Pinta cada personaje entero, a partir de su vector sin contorno con ruido, con denoise 0,75 y canny 0,75.
  2. Lo corta en las piezas del rig.
  3. Rellena lo que quedaba tapado.
  4. Borra ojos y boca de la cabeza.
- Se suma **tati**.
- **`tools/art/paint_props.py`** pinta de cero, en txt2img y en acuarela "plush toy para chicos chicos", y saca el fondo con rembg (isnet-general-use).
- Para cada elemento se generan 3 semillas. Elijo una mirando la hoja de contacto, y la elección queda escrita en `tools/art/picks.json` para que se pueda reproducir.
- **Criaturas que actúan:** se pintan en una sola imagen, igual que el elenco, y se cortan en 3 a 5 piezas (cuerpo, cabeza, alas o patas, cola).
  - Cada una recibe una definición en `CharacterDefs` y entra al mismo `CharacterRig`. Así mamá Ptera aletea y Rex mueve la cola.
  - Para que el corte salga bien, el prompt se arma desde un vector guía simple de las piezas (ControlNet). La forma la doy yo y la IA solo pinta.
- **Ojos y bocas:** siguen siendo vectoriales, porque se cambian según la expresión y tienen que ser iguales en todas las páginas. Se les quita el contorno duro y pasan por el shader pintado, así no se ven planos.

### 2. Integración en la escena
- **Tinte de escena:** el color medio del fondo se aplica a todo lo que se dibuja encima: personajes, criaturas y objetos tocables. Hoy los tocables no lo reciben.
- **Sombra de contacto:** el degradé radial suave de la prueba se usa en personajes y criaturas que están en el piso, no en las que vuelan.
- **Línea de piso por fondo:** cada fondo declara en `story.json` en qué `y` está el piso.
  - Un test de contenido avisa si un personaje con `y` fuera de ese rango queda flotando. Cuentan como excepción los que vuelan o los que tienen la marca `floating: true`.
  - Cuando el texto tapa el piso, el texto va arriba (`text_position: "top"`), como en p6.

### 3. Movimiento "de dibujo animado"
- **Malla deformable:** cada parte del rig se dibuja como una malla de unos 6×6, con el shader `painted` más un vértice que admite:
  - `bend`: curva a lo largo del eje de la pieza;
  - `squash`: aplastar y estirar conservando el área;
  - `sway`: balanceo que sube del pie a la punta.
- **Resortes secundarios:** cada pieza marcada como `follow` (orejas, alas, cola, pelo) tiene un resorte amortiguado que reacciona a la velocidad del cuerpo y empuja su `bend`.
- **Respiración e idle:** un `squash` mínimo y periódico en el cuerpo, con el desfase cambiado en cada personaje.
- **Aleteo:** las alas de las criaturas que vuelan oscilan con `bend` y rotación mientras dura `fly_to`.
- **Acciones existentes:** `hop`, `land`, `bump` y `surprise` agregan anticipación (aplastar antes) y rebote (estirar y asentar). El catálogo de acciones y el formato de `cues` no cambian.
- **Ambiente leve, solo shader:** brillo de agua y movimiento de pasto en los fondos que tienen máscara. Cada máscara se pinta a mano una sola vez por fondo y es opcional.

### 4. Validación
- Tests GUT:
  - el shader y la malla cargan;
  - el resorte converge;
  - el tinte llega a los tocables;
  - el test de piso;
  - que ningún PNG de `stories/*/art` tenga texto, con un chequeo simple: que no haya un rectángulo blanco de etiqueta abajo.
- Para cada página:
  - una hoja de capturas con `Capture.tscn` a 6 tiempos;
  - un video final `dino_cuento.mp4` con el cuento completo y `granja.mp4`.
- Luis aprueba mirando el video.

## Restricciones
- Godot 4.7.1, Android. Todo el arte se pinta offline y se publica en PNG, sin IA en el dispositivo.
- Con 16 GB de RAM, ComfyUI y el TTS no se corren a la vez, y ComfyUI se lanza con `--disable-pinned-memory`.
- Las licencias tienen que permitir uso comercial: SDXL base (OpenRAIL++), ControlNet union y rembg/isnet (MIT/Apache).
- El tamaño del APK hay que vigilarlo. Los PNG nuevos van a 1024 px de lado como máximo, comprimidos con la importación de Godot.

## Decisiones mías (Luis puede corregirlas)
- Enfoque 1 en vez de esqueletos con pesos.
- Criaturas con piezas en lugar de una sola imagen, para que puedan aletear y mover la cola.
- Ojos vectoriales suavizados en lugar de ojos pintados.
- Ambiente solo con shader, sin video IA.
- Orden de trabajo:
  1. pasar la prueba a la rama, con tests;
  2. malla y resortes;
  3. pintar las criaturas;
  4. pintar los objetos;
  5. ubicar y apoyar cada página;
  6. granja;
  7. video final.

## Lo que queda a criterio de quien lo construya
- Los parámetros finos de resortes y shader, ajustados mirando los videos.
- La semilla que se elige para cada elemento.
- Los ajustes de `x`/`y` de cada página.
