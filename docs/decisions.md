# Decisions behind this fork's native/Spanish setup

This fork adds, on top of upstream `kmmarin/AudioBookForge` (branch
`local-reader`, based on `main`):

1. **Progressive/live audio** while a book is still being voiced
   (`app/main.py`, `app/static/read.js`): the reader can stream the
   contiguous prefix already generated instead of waiting for the whole book.
2. **Clone-server VRAM-exhaustion recovery** (`app/clone.py`, `app/tts.py`,
   `clone/server.py`): a 507 signals "full even for a short phrase"; the
   worker retries, and the server splits an overly long sentence at
   punctuation/word boundaries rather than failing the chapter.
3. **GPU step-aside for small cards** (`app/worker.py`): on a single consumer
   GPU, the local Kokoro/Piper pool shuts down while Qwen clone work is
   pending, and cloned-book units stay in reading order so the live prefix
   plays from the start.
4. **Spanish as a first-class clone/training language**
   (`app/voices.py`, `voicelab/lab/*`): `VOICE_LANGUAGE` drives Qwen previews,
   voice profiles, VoiceLab's readiness scoring (a Spanish phoneme inventory
   alongside the English one) and its UI copy.
5. **A native (non-Docker) deployment path** (`deploy/native-linux.sh`,
   `flake.nix`) for hosts where Docker can't reach the GPU, or where Docker
   just isn't wanted: three isolated Python venvs instead of containers.
6. **A conservative settings profile** (`deploy/profiles/6gb-spanish.env.example`,
   `deploy/profiles/voices.es.yaml`) for a single 6-8 GB consumer GPU, fully
   offline (no metadata lookup, no Project Gutenberg), with Qwen3-TTS 0.6B as
   the only clone model and Spanish as the default voice language.

## Why AudioBookForge

Evaluated against the project's own needs (self-hosted, offline-first,
audiobook generation with a read-along reader and the ability to clone a
consented voice recording): AudioBookForge already implements import, a
synced reader, per-device progress, content/voice-keyed caching, progressive
assembly, MP3/M4B export and a voice creator, needing the least amount of new
code to reach a working Spanish, single-GPU deployment.

## TTS engines considered

| Engine | License | Decision |
|---|---|---|
| Qwen3-TTS | Apache-2.0 | Used: the clone server already measures ~3 GB for 0.6B bf16, within a 6 GB budget. |
| Piper | GPL-3.0 | Used for the stock voices; not zero-shot, so not the clone path. |
| XTTS-v2 | code MPL-2.0, weights CPML (non-commercial) | Not enabled: license restricts use, and GPU passthrough into Docker was not validated. |
| F5-TTS | code MIT, base weights CC-BY-NC | Not installed. |
| Chatterbox | MIT | Not installed: no upstream integration, VRAM/Spanish untested at 6 GB. |

Kokoro-82M (Apache-2.0) supplies the initial Spanish voices
(`ef_dora`, `em_alex`, `em_santa`). Voice/clone quality is subjective; no
identity match with a reference speaker is promised.

## Known limitations

1. A full clone-to-book run still requires your own or consented reference
   recording; this configuration doesn't ship one.
2. No OCR for scanned PDFs — only PDFs with a text layer.
3. This setup serves plain HTTP on the LAN; see `../https-setup.sh` for TLS.
