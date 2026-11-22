# Native (no Docker) deployment

For a host where Docker can't reach the GPU (no NVIDIA Container Toolkit/CDI
configured), or where you'd rather not run Docker at all, `deploy/native-linux.sh`
runs Forge, the Qwen clone server and VoiceLab as three isolated native Python
processes instead of containers.

## Install

```bash
cp deploy/profiles/6gb-spanish.env.example .env   # or start from .env.example directly
./deploy/native-linux.sh install   # creates native/.venv-{forge,clone,voicelab}; downloads several GB of CUDA wheels
./deploy/native-linux.sh doctor    # verifies CUDA with PyTorch in each venv; no Docker/CDI involved
./deploy/native-linux.sh up
```

With the Nix flake (reproducible system + Python tooling, useful on NixOS):

```bash
nix run .#native -- install
nix run .#native -- doctor
nix run .#native -- up
```

## Layout

| Path | What's there |
|---|---|
| `data/`, `output/`, `models/`, `voicelab-data/`, `clone-hf/`, `clone-data/` | Persistent data, the **same** directories the Docker compose files bind/volume. Native and Docker mode can share one dataset. |
| `native/.venv-forge`, `native/.venv-clone`, `native/.venv-voicelab` | Isolated Python 3.11 environments. Qwen needs an older Transformers than Forge/Kokoro, so each service gets its own venv. |
| `native/run/` | PID files and logs for each process. |

Only the web process binds to the LAN (`0.0.0.0:${PORT}`); the Qwen clone
server and VoiceLab bind to `127.0.0.1` only.

## Commands

```bash
./deploy/native-linux.sh up       # doctor, then start web, worker, clone, voicelab
./deploy/native-linux.sh status   # pid or stopped, per process
./deploy/native-linux.sh logs     # tail -F native/run/*.log
./deploy/native-linux.sh down     # stop services and any orphaned processes from this checkout
```

`up` is idempotent: an already-running service is left alone. Set
`VOICELAB=false` in `.env` to skip the voice creator.

## Health checks

```bash
curl -fsS http://127.0.0.1:8080/api/health
curl -fsS http://127.0.0.1:8100/api/health          # clone server
curl -fsS http://127.0.0.1:8001/createvoice/api/health
```

## Troubleshooting

| Symptom | Where to look |
|---|---|
| `missing <venv>; run: ./deploy/native-linux.sh install` | the venv wasn't created yet |
| `<service> exited during startup` | the command prints the log; also check `native/run/<service>.log` |
| `doctor` fails on CUDA | NVIDIA driver / `nvidia-smi`; native mode never touches Docker or CDI |
| Qwen returns 507 or OOM | lower `CLONE_GPU_SHARE` (e.g. to 0.65); don't use the 1.7B model on 6 GB |
| Generation slow or stalled | `native/run/worker.log`; a book stuck `voicing` resumes when the worker restarts |

PyTorch `weight_norm` warnings and leaked `multiprocessing` semaphore
messages on shutdown are expected noise, not failures.
