# Créditos y licencias

Todo lo que trae la app es de uso libre o propio. No se incluye ningún SDK de terceros.

## Código

| Componente | Autor | Licencia |
|---|---|---|
| Motor Godot 4.7 | Juan Linietsky, Ariel Manzur y colaboradores | MIT |
| GUT (tests, solo en desarrollo, no va en la app) | Butch Wesley y colaboradores | MIT |
| Rig de personajes (`src/cast/`) | Proyecto Nido (mismo autor) | Propio |

## Arte

| Recurso | Autor | Licencia |
|---|---|---|
| Elenco: Pipa, Sofi, Bubu, Fido, Tati (`art/cast/`) | Proyecto Nido (mismo autor) | Propio |
| Íconos de la interfaz, plaza, árbol, puertas (`art/ui/`) | Hechos para este proyecto | Propio |
| Arte provisorio de los cuentos (`stories/*/art/`) | Generado por `tools/art/placeholders.py` | Propio |

## Tipografías

| Fuente | Autor | Licencia |
|---|---|---|
| Nunito | Vernon Adams, Cyreal, Jacques Le Bailly | SIL Open Font License 1.1 (`fonts/OFL-Nunito.txt`) |
| Atkinson Hyperlegible | Braille Institute of America | SIL Open Font License 1.1 (`fonts/OFL-Atkinson.txt`) |

## Sonido

Todos los efectos y la música son **CC0 1.0 (dominio público)**: se pueden usar en una app paga
sin pedir permiso ni dar crédito (igual lo damos). Los archivos se recortaron, se pasaron a mono
(la música queda estéreo), se les hizo un fundido corto y se normalizaron (≈ -17/-18 LUFS, pico
máximo -1.5 dBFS) en ogg Vorbis.

| Archivo | Original | Autor | Fuente | Licencia |
|---|---|---|---|---|
| `sfx/brillo.ogg` (dino) | `magic_words.wav` (Magic Words / Healing sound effect) | Spring Spring | https://opengameart.org/content/magic-words-healing-sound-effect | CC0 1.0 |
| `sfx/campanita.ogg` (dino, granja) | `bell_ding2.wav` (Bell dings/chimes) | PWL | https://opengameart.org/content/bell-dingschimes | CC0 1.0 |
| `sfx/campanitas.ogg` (dino) | `wind_chimes_loop_1.wav` (Wind Chimes), tramo de 2 s | pmiller | https://opengameart.org/content/wind-chimes | CC0 1.0 |
| `sfx/puerta.ogg` (dino, granja) | `doorOpen_1.ogg` (pack RPG Audio) | Kenney (kenney.nl) | https://kenney.nl/assets/rpg-audio (copia: https://opengameart.org/content/50-rpg-sound-effects) | CC0 1.0 |
| `sfx/guau.ogg` (dino) | `dog_barking_mono.wav` (Dog barking), los dos primeros ladridos | HaelDB | https://opengameart.org/content/dog-barking-mono | CC0 1.0 (publicado con licencia doble OGA-BY 3.0 / CC0; se usa la CC0) |
| `sfx/miau.ogg` (granja) | `kitten_mew-1.wav` (Kitten Mew) | AntumDeluge | https://opengameart.org/content/kitten-mew | CC0 1.0 |
| `sfx/pio.ogg` (dino, granja) | `birdchirping071414.wav` (Bird chirping sounds), tramo de 1.2 s | syncopika | https://opengameart.org/content/bird-chirping-sounds | CC0 1.0 |
| `sfx/olfato.ogg` (dino) | `nose.ogg` ×2 (pack 80 CC0 creature SFX) | rubberduck | https://opengameart.org/content/80-cc0-creature-sfx | CC0 1.0 |
| `sfx/paso.ogg` (dino) | `footstep04.ogg` + `footstep09.ogg` (pack RPG Audio) | Kenney (kenney.nl) | https://kenney.nl/assets/rpg-audio (copia: https://opengameart.org/content/50-rpg-sound-effects) | CC0 1.0 |
| `sfx/hojas.ogg` (dino) | `rustle07.flac` (20 rustles, dry leaves) | qubodup | https://opengameart.org/content/20-rustles-dry-leaves | CC0 1.0 |
| `sfx/burbuja.ogg` (dino) | `bubble_01.ogg` (pack 40 CC0 water/splash/slime SFX) | rubberduck | https://opengameart.org/content/40-cc0-water-splash-slime-sfx | CC0 1.0 |
| `sfx/agua.ogg` (dino) | `loop_water_02.ogg` (mismo pack), tramo de 1.4 s | rubberduck | https://opengameart.org/content/40-cc0-water-splash-slime-sfx | CC0 1.0 |
| `sfx/aleteo.ogg` (dino) | `wings_flap_large.ogg` (Large wings flap), dos aleteos | AntumDeluge (a partir de "fast simple chop 5" de dave.des en Freesound, CC0) | https://opengameart.org/content/large-wings-flap | CC0 1.0 |
| `sfx/viento.ogg` (dino, granja) | `a_cold_wind.wav` (A Cold Wind), tramo de 2 s | Umplix | https://opengameart.org/content/a-cold-wind | CC0 1.0 |
| `sfx/abrazo.ogg` (dino) | `jingles_PIZZA10.ogg` (pack Music Jingles, pizzicato que sube) | Kenney (kenney.nl) | https://kenney.nl/assets/music-jingles (copia: https://opengameart.org/content/85-short-music-jingles) | CC0 1.0 |
| `sfx/rugido_suave.ogg` (dino) | `roar_01.ogg` (pack 80 CC0 creature SFX), con filtro pasabajos | rubberduck | https://opengameart.org/content/80-cc0-creature-sfx | CC0 1.0 |
| `audio/music/plaza.ogg` | `musicbox2_cute_tune.ogg` (4 Music Box Tracks), completa (64 compases, loop sin cambio de tempo) | Aureolus_Omicron | https://opengameart.org/content/4-music-box-tracks | CC0 1.0 |

El efecto `pop.ogg` de `test/fixtures/` (solo para tests, no va en la app) y las recetas de
`tools/sfx/make_sfx.py` son sintetizados por código, obra propia, CC0 1.0. Correr ese script con
`--force` pisaría los archivos de arriba con la versión sintetizada.

## Voces

| Recurso | Motor | Licencia del motor y de la voz |
|---|---|---|
| Relatos, palabras, opciones, títulos y frases de la interfaz (`stories/*/vo/`, `audio/ui/`) | Kokoro-82M (hexgrad), voz `ef_dora`, fonemas es-419 | Apache-2.0 |
| Alternativa configurable | Piper (rhasspy), voces `es_MX-claude-high` / `es_MX-ald-medium` | MIT (motor) / ver la ficha de cada voz en Hugging Face |

Los motores de voz se usan solo en la computadora del autor para generar los archivos;
no van dentro de la app.
