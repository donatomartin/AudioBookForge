# Testing log (archived from readersetup, 2026-11-21)

This is a point-in-time validation log from the `readersetup` deployment
wrapper that preceded this fork's native deploy support. Kept for history;
not living documentation. Original language (Spanish) preserved.

## Verificado

| Prueba | Resultado |
|---|---|
| Host | NixOS x86_64, Nix 2.34.9. |
| GPU host | `nvidia-smi`: NVIDIA RTX 3060 Laptop, driver 595.71.05, 6144 MiB, compute capability 8.6. |
| Recursos | 15 GiB RAM, ~6.3 GiB disponibles durante la prueba; 75 GiB de disco libre. |
| Docker | Docker 29.9.1 y Compose 5.4.0 disponibles. |
| Revisión | AudioBookForge clonado y revisado en `cf8763782a89c45f0dd14de17bd1cc3a181e2ea9` (now commits on this fork's `local-reader` branch). |
| Modo nativo | Entornos Python 3.11 aislados instalados para Forge (PyTorch 2.7.1+cu126), Qwen (2.7.1+cu126) y VoiceLab (2.6.0+cu124). |
| CUDA nativo | PyTorch detectó `NVIDIA GeForce RTX 3060 Laptop GPU` en los entornos Forge y Qwen. |
| Servicios | Web `0.0.0.0:8080`, clonador `127.0.0.1:8100` y VoiceLab `127.0.0.1:8001` respondieron correctamente a sus endpoints de salud. |
| Prueba funcional | Se importó un TXT español, se generó con `kokoro-ef_dora` en GPU y se ensambló un MP3 de 10.47 s (RTF 0.3). |
| Voces propias españolas | VoiceLab confirmó `VOICE_LANGUAGE=Spanish`; Qwen aparece como "Spanish clone", Piper como "English bases only". |
| Fonética española Qwen | El informe de disponibilidad distingue Qwen de Piper; usa 23 sonidos prácticos del español. Proyecto Aida: 3.4 min útiles, "Buena referencia". |
| Clonación Qwen real | Aida generó cuatro muestras Qwen 0.6B con referencias españolas, validadas como WAV PCM mono 24 kHz. |
| Recuperación de VRAM Qwen | El clonador fuerza lote 1 en GPUs menores de 8 GB, reserva el 90% de la tarjeta al cargar y divide una frase larga por puntuación/palabras tras OOM. El libro "Las gratitudes" avanzó con Qwen usando ~3.2-3.5 GB sin repetir el OOM. |
| Lectura mientras genera | `GET /api/books/<id>/audio` devuelve el prefijo **contiguo** ya generado por la voz actual; verificado creciendo de 16.9 MB a 19.6 MB sin recopiar. |

## Bloqueos observados

1. La prueba de GPU en Docker falló (`failed to discover GPU vendor from CDI`):
   falta NVIDIA Container Toolkit/CDI en este host. El modo nativo no depende
   de ese runtime. Resuelto en este fork con `deploy/native-linux.sh`.
2. Una compilación CPU de humo falló al descargar `en_core_web_sm-3.8.0`
   (timeouts de red durante `python -m spacy download`); no bloqueante, solo
   requiere reintentar.

## Plan de aceptación pendiente (a repetir contra este fork)

1. Abrir la IP LAN desde móvil/tablet y comprobar el progreso persistente
   entre dispositivos.
2. Repetir con EPUB, PDF digital y DOCX; comprobar capítulos, portada y texto.
3. Subir una grabación propia consentida, crear un perfil Qwen 0.6B y generar
   una muestra española; vigilar VRAM con `nvidia-smi`.
4. Generar un capítulo y un libro corto; cancelar/reiniciar y comprobar que
   las unidades completas no se regeneran; descargar MP3 y M4B.
5. Verificar que el mismo usuario retoma la posición desde dos dispositivos LAN.
