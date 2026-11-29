#!/usr/bin/env bash
# Run Forge and its Qwen clone server as native, isolated Python processes,
# in this checkout. Docker is deliberately not used for CUDA in this mode.
# Native venvs, PIDs and logs live under native/; persistent data lives in
# the same data/, output/, models/, voicelab-data/, clone-hf/ and clone-data/
# directories the Docker compose files already bind/volume, so you can switch
# between native and Docker mode without moving anything.
set -euo pipefail

export UV_HTTP_TIMEOUT="${UV_HTTP_TIMEOUT:-180}"

die() { printf 'error: %s\n' "$*" >&2; exit 1; }
note() { printf '%s\n' "$*"; }

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# When run via `nix run`/`nix run .#native`, BASH_SOURCE[0] points into the
# read-only Nix store (a copy of this repo, not the checkout itself). Fall
# back to the invoking directory so data/, .env, venvs, etc. land in the
# actual checkout instead of failing to write into the store.
case "$ROOT" in
  /nix/store/*) ROOT="$PWD" ;;
esac
[[ -f "$ROOT/.env.example" ]] || die "run this from the AudioBookForge checkout (expected $ROOT/.env.example); cd there first if using nix run"
NATIVE="$ROOT/native"
RUN_DIR="$NATIVE/run"
FORGE_VENV="$NATIVE/.venv-forge"
CLONE_VENV="$NATIVE/.venv-clone"
LAB_VENV="$NATIVE/.venv-voicelab"

ensure_env() {
  if [[ ! -f "$ROOT/.env" ]]; then
    cp "$ROOT/.env.example" "$ROOT/.env"
    sed -i \
      -e "s|^PUID=.*|PUID=$(id -u)|" \
      -e "s|^PGID=.*|PGID=$(id -g)|" \
      "$ROOT/.env"
    local token
    token="$(od -An -N24 -tx1 /dev/urandom | tr -d ' \n')"
    if grep -q '^CLONE_TOKEN=' "$ROOT/.env"; then
      sed -i "s|^CLONE_TOKEN=.*|CLONE_TOKEN=$token|" "$ROOT/.env"
    else
      printf 'CLONE_TOKEN=%s\n' "$token" >>"$ROOT/.env"
    fi
    chmod 600 "$ROOT/.env"
    note "Created $ROOT/.env; review it (especially a settings profile from deploy/profiles/) before install."
  fi
}

load_env() {
  ensure_env
  set -a
  # shellcheck disable=SC1091
  source "$ROOT/.env"
  set +a
}

mkdirs() {
  mkdir -p "$RUN_DIR" "$ROOT"/{data,output,models,voicelab-data,clone-hf,clone-data}
}

uv_python() { local venv="$1"; [[ -x "$venv/bin/python" ]] || die "missing $venv; run: $0 install"; printf '%s\n' "$venv/bin/python"; }

# CUDA wheels keep cuBLAS, cuDNN and friends under site-packages instead of a
# system CUDA installation. PyTorch locates those itself, whereas CTranslate2
# (used by VoiceLab's Whisper) uses the dynamic loader and needs these paths.
cuda_library_path() {
  local venv="$1" site
  site="$("$venv/bin/python" -c 'import site; print(site.getsitepackages()[0])')"
  [[ -d "$site/nvidia" ]] || return 0
  find "$site/nvidia" -mindepth 2 -maxdepth 2 -type d -name lib -print | paste -sd: -
}

install_forge() {
  note "Creating isolated Forge environment (PyTorch CUDA 12.6)…"
  [[ -x "$FORGE_VENV/bin/python" ]] || uv venv --python python3.11 "$FORGE_VENV"
  uv pip install --python "$FORGE_VENV/bin/python" \
    --index-url https://download.pytorch.org/whl/cu126 'torch==2.7.1' 'torchaudio==2.7.1'
  uv pip install --python "$FORGE_VENV/bin/python" -r "$ROOT/requirements.txt"
  uv pip uninstall --python "$FORGE_VENV/bin/python" onnxruntime || true
  uv pip install --python "$FORGE_VENV/bin/python" 'onnxruntime-gpu==1.22.0'
  VIRTUAL_ENV="$FORGE_VENV" "$FORGE_VENV/bin/python" -m spacy download en_core_web_sm
}

install_clone() {
  note "Creating isolated Qwen3-TTS clone environment…"
  [[ -x "$CLONE_VENV/bin/python" ]] || uv venv --python python3.11 "$CLONE_VENV"
  uv pip install --python "$CLONE_VENV/bin/python" \
    --index-url https://download.pytorch.org/whl/cu126 'torch==2.7.1' 'torchaudio==2.7.1'
  uv pip install --python "$CLONE_VENV/bin/python" \
    'qwen-tts==0.1.1' 'fastapi==0.162.0' 'uvicorn==0.54.0' 'soundfile==0.14.0'
}

install_voicelab() {
  note "Creating VoiceLab environment…"
  [[ -x "$LAB_VENV/bin/python" ]] || uv venv --python python3.11 "$LAB_VENV"
  uv pip install --python "$LAB_VENV/bin/python" \
    --index-url https://download.pytorch.org/whl/cu124 'torch==2.6.0' 'torchaudio==2.6.0'
  uv pip install --python "$LAB_VENV/bin/python" -r "$ROOT/voicelab/requirements.txt"
  local site tmp ref=fee9b9cefae4ebf9e196cfe994dea418f051506c
  site="$("$LAB_VENV/bin/python" -c 'import os, piper; print(os.path.dirname(piper.__file__))')"
  tmp="$(mktemp -d)"
  curl -fsSL "https://github.com/OHF-Voice/piper1-gpl/archive/$ref.tar.gz" | tar -xz -C "$tmp"
  mkdir -p "$site/train"
  cp -R "$tmp/piper1-gpl-$ref/src/piper/train/vits" "$site/train/vits"
  cp "$tmp/piper1-gpl-$ref/COPYING" "$site/train/COPYING"
  ( cd "$site/train/vits/monotonic_align" && "$LAB_VENV/bin/cythonize" -i core.pyx && mkdir -p monotonic_align && mv core*.so monotonic_align/ )
  "$LAB_VENV/bin/python" -c 'from piper.train.vits.monotonic_align import maximum_path; from piper.train.vits.lightning import VitsModel'
  rm -rf "$tmp"
}

install() {
  command -v uv >/dev/null || die "uv is required"
  command -v python3.11 >/dev/null || die "Python 3.11 is required"
  mkdirs
  install_forge
  install_clone
  load_env
  if [[ "${VOICELAB:-true}" == "true" ]]; then install_voicelab; fi
  note "Native environments installed. Run: $0 doctor"
}

doctor() {
  load_env
  command -v nvidia-smi >/dev/null || die "nvidia-smi is required"
  for tool in ffmpeg espeak-ng pdftotext sox; do command -v "$tool" >/dev/null || die "$tool is required"; done
  nvidia-smi --query-gpu=name,driver_version,memory.total,compute_cap --format=csv,noheader
  local missing=0 env
  for env in "$FORGE_VENV" "$CLONE_VENV"; do [[ -x "$env/bin/python" ]] || { printf 'Missing environment: %s\n' "$env" >&2; missing=1; }; done
  [[ "$missing" == 0 ]] || return 2
  "$FORGE_VENV/bin/python" -c 'import torch; assert torch.cuda.is_available(), "PyTorch cannot see CUDA"; print("Forge CUDA:", torch.__version__, torch.cuda.get_device_name(0))'
  "$CLONE_VENV/bin/python" -c 'import torch; assert torch.cuda.is_available(), "PyTorch cannot see CUDA"; print("Clone CUDA:", torch.__version__, torch.cuda.get_device_name(0))'
  note "Native CUDA checks passed; no Docker GPU runtime is used."
}

alive() { [[ -f "$RUN_DIR/$1.pid" ]] && kill -0 "$(cat "$RUN_DIR/$1.pid")" 2>/dev/null; }

start_bg() {
  local name="$1"; shift
  if alive "$name"; then note "$name already running (pid $(cat "$RUN_DIR/$name.pid"))"; return; fi
  rm -f "$RUN_DIR/$name.pid"
  ( "$@" ) >"$RUN_DIR/$name.log" 2>&1 &
  echo $! >"$RUN_DIR/$name.pid"
  sleep 1
  alive "$name" || { cat "$RUN_DIR/$name.log" >&2; die "$name exited during startup"; }
}

common_env() {
  exec env \
    DATA_DIR="$ROOT/data" OUTPUT_DIR="$ROOT/output" MODELS_DIR="$ROOT/models" \
    HF_HOME="$ROOT/models/hf" VOICES_FILE="${VOICES_FILE:-$ROOT/app/voices.yaml}" \
    PYTHONPATH="$ROOT" \
    DEVICE=cuda TTS_WORKERS="${TTS_WORKERS:-1}" BOOK_CONCURRENCY="${BOOK_CONCURRENCY:-1}" \
    UNIT_CHARS="${UNIT_CHARS:-900}" GPU_MEM_PER_WORKER_GB="${GPU_MEM_PER_WORKER_GB:-1.5}" \
    GPU_RESERVE_GB="${GPU_RESERVE_GB:-1.25}" WHISPER_DEVICE="${WHISPER_DEVICE:-cpu}" \
    QA_DEFAULT="${QA_DEFAULT:-false}" METADATA_LOOKUP="${METADATA_LOOKUP:-false}" \
    CLONE_URL=http://127.0.0.1:8100 CLONE_TOKEN="${CLONE_TOKEN:-}" \
    VOICELAB_URL=http://127.0.0.1:8001 GPU_SHARE="${GPU_SHARE:-auto}" "$@"
}

up() {
  load_env
  doctor
  mkdirs
  start_bg clone env HF_HOME="$ROOT/clone-hf" CLONE_DATA="$ROOT/clone-data" CLONE_TOKEN="${CLONE_TOKEN:-}" \
    CLONE_GPU_SHARE="${CLONE_GPU_SHARE:-0.75}" CLONE_BATCH="${CLONE_BATCH:-1}" CLONE_DTYPE="${CLONE_DTYPE:-bfloat16}" \
    "$CLONE_VENV/bin/python" -m uvicorn server:app --app-dir "$ROOT/clone" --host 127.0.0.1 --port 8100
  if [[ "${VOICELAB:-true}" == "true" ]]; then
    [[ -x "$LAB_VENV/bin/python" ]] || die "VoiceLab environment missing; run: $0 install"
    local lab_cuda_libs
    lab_cuda_libs="$(cuda_library_path "$LAB_VENV")"
    start_bg voicelab env PYTHONPATH="$ROOT:$ROOT/voicelab" FORGE_CSS="$ROOT/app/static/app.css" LAB_DATA="$ROOT/voicelab-data" MODELS_DIR="$ROOT/models" HF_HOME="$ROOT/models/hf" \
      CLONE_URL=http://127.0.0.1:8100 CLONE_TOKEN="${CLONE_TOKEN:-}" TRAIN_DEVICE="${TRAIN_DEVICE:-cuda}" \
      LAB_WHISPER_DEVICE="${LAB_WHISPER_DEVICE:-cpu}" GPU_SHARE="${GPU_SHARE:-auto}" VOICE_LANGUAGE="${VOICE_LANGUAGE:-Spanish}" \
      LD_LIBRARY_PATH="$lab_cuda_libs${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
      "$LAB_VENV/bin/python" -m uvicorn lab.main:app --app-dir "$ROOT/voicelab" --host 127.0.0.1 --port 8001
  fi
  # TLS_CERT and TLS_KEY serve Forge over HTTPS, which browsers need before they
  # will install it as an app from another device (see docs/pwa.md).
  local tls=() scheme=http
  if [[ -n "${TLS_CERT:-}" && -n "${TLS_KEY:-}" ]]; then
    [[ -r "$TLS_CERT" && -r "$TLS_KEY" ]] || die "TLS_CERT/TLS_KEY not readable: $TLS_CERT $TLS_KEY"
    tls=(--ssl-certfile "$TLS_CERT" --ssl-keyfile "$TLS_KEY")
    scheme=https
  fi
  start_bg web common_env "$FORGE_VENV/bin/python" -m uvicorn app.main:app --app-dir "$ROOT" --host 0.0.0.0 --port "${PORT:-8080}" --proxy-headers "${tls[@]}"
  start_bg worker common_env "$FORGE_VENV/bin/python" -m app.worker
  note "Reader available on LAN at $scheme://$(hostname -I 2>/dev/null | awk '{print $1}'):${PORT:-8080}"
}

down() {
  for name in worker web voicelab clone; do
    if alive "$name"; then kill "$(cat "$RUN_DIR/$name.pid")"; fi
    rm -f "$RUN_DIR/$name.pid"
  done
  local pid stale=() argv=()
  for pid in /proc/[0-9]*; do
    pid="${pid##*/}"
    [[ "$pid" == "$$" || "$pid" == "$PPID" ]] && continue
    mapfile -d '' -t argv <"/proc/$pid/cmdline" 2>/dev/null || continue
    [[ "${argv[0]:-}" == "$NATIVE"/.venv-*/bin/python* ]] && stale+=("$pid")
  done
  ((${#stale[@]})) || return
  kill "${stale[@]}" 2>/dev/null || true
  sleep 2
  for pid in "${stale[@]}"; do kill -0 "$pid" 2>/dev/null && kill -KILL "$pid" 2>/dev/null || true; done
}

status() {
  for name in clone voicelab web worker; do
    if alive "$name"; then printf '%-10s running pid=%s\n' "$name" "$(cat "$RUN_DIR/$name.pid")"; else printf '%-10s stopped\n' "$name"; fi
  done
}

case "${1:-}" in
  install) install ;;
  doctor) doctor ;;
  up) up ;;
  down) down ;;
  status) status ;;
  logs) load_env; tail -F "$RUN_DIR"/*.log ;;
  *) cat <<EOF
Usage: $(basename "$0") {install|doctor|up|down|status|logs}

Native mode does not use Docker for CUDA. Only the web process binds to LAN;
Qwen clone and VoiceLab bind to 127.0.0.1. Data lives in data/, output/,
models/, voicelab-data/, clone-hf/ and clone-data/ at the repo root, shared
with the Docker compose files. Venvs, PIDs and logs live under native/.
EOF
     exit 64 ;;
esac
