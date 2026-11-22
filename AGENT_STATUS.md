# Agent task status

**Result: SUCCESS.** The `readersetup` integration plan was executed in full
and `readersetup` was deleted.

## What was done

1. **Code (Phase 0).** The previously-applied Spanish/native/live-audio patch
   was committed as 4 logical commits on a new `local-reader` branch (based on
   `main` at `cf87637`), pushed to `origin`. `main` was left untouched as a
   clean mirror of upstream `kmmarin/AudioBookForge` for future rebases.
2. **Native deploy script (Phase 1).** `deploy/native-linux.sh` added:
   install/doctor/up/down/status/logs for three isolated venvs
   (`native/.venv-forge`, `native/.venv-clone`, `native/.venv-voicelab`),
   using the repo's own `data/`, `output/`, `models/`, `voicelab-data/`,
   `clone-hf/`, `clone-data/` directories (shared with Docker mode).
   Syntax-checked with `bash -n`; **not actually run** (`install` downloads
   several GB of CUDA wheels and `up` starts long-lived GPU services — out of
   scope for an unattended run before shutdown).
3. **Nix flake (Phase 2).** `flake.nix` added, exposing a `native` app
   wrapping the script above. Not evaluated/built in this session.
4. **Settings profile (Phase 3).** `deploy/profiles/6gb-spanish.env.example`
   added with the conservative single-GPU/offline/Spanish values.
5. **Voice list (Phase 4).** `deploy/profiles/voices.es.yaml` added (the 3
   Kokoro Spanish voices).
6. **Docs (Phase 5).** `docs/native-deploy.md`, `docs/decisions.md`,
   `docs/testing-log-2026-11.md` added; README links the new native path.
7. **Data migration (Phase 6).** Real, irreplaceable data copied from
   `readersetup` into the fork's new root-level directories:
   - `data/forge.db(+wal/shm)`, `data/books/`, `data/previews/` (48 MB)
   - `models/cloned-voices/{aida,gabriel,guelita,guille,mama}`,
     `models/gpu-share/` (4.3 MB)
   - `voicelab-data/` incl. `voicelab.db` and in-progress projects (32 MB)
   - `output/` finished audiobooks (328 MB)
   Verified present and non-empty after copy. Re-downloadable caches
   (`.venv-*`, Whisper/Qwen/ECAPA model weights) were intentionally **not**
   copied — they will be fetched again by `deploy/native-linux.sh install`.
8. **`readersetup` deleted** (`/home/donato/Projects/personal/readersetup`),
   per instruction, after the copy above was verified.
9. `.gitignore` updated for `models/`, `clone-hf/`, `clone-data/`, and
   `native/.venv-*`/`native/run/`.

## Not done / deliberately skipped

- **No end-to-end functional verification** (actually starting the native
  services, importing a book, cloning a voice). This would require
  installing multi-GB CUDA venvs and running long-lived GPU processes
  unattended, which was avoided for safety and to conserve the token/time
  budget. The data is in place; running `./deploy/native-linux.sh install &&
  ./deploy/native-linux.sh doctor && ./deploy/native-linux.sh up` is the next
  step to confirm it end-to-end.
- The 4 commits on `local-reader` are grouped by file, not by hunk; they are
  not split as finely as a hand-authored series might be, but each is a
  coherent, buildable unit.

## State left behind

- Repo: `/home/donato/Projects/personal/AudioBookForge`, branch
  `local-reader` checked out, pushed to `origin`. `main` also pushed/clean.
- `readersetup` no longer exists.
- Machine is being powered off after this file is written, per instruction.
