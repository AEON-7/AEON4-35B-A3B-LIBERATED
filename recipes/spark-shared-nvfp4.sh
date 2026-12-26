#!/usr/bin/env bash
# AEON4-35B-A3B-LIBERATED-NVFP4: Shared 1x DGX Spark that also runs ComfyUI or other apps (optional; dedicated stays the default).
# DISCLAIMER: performance and capacity are lower than the dedicated profile, to leave room for the other apps.
# Measured on gb10-01, 2026-12-16: about 49 GiB free at idle (dedicated about 17 GiB); KV 676,295 tokens; max 32 requests.
set -euo pipefail

export AEON4_IMAGE="ghcr.io/aeon-7/aeon-vllm-ultimate:2026-12-15-v0.35.0-omni-dflash2-ngram-disk-qwen4-sm121-slim-attnin-lmfp8"
export AEON4_REV="143463c67b3bdce6f350287525394b31481279a2"
export DRAFT_REV="c5a9152602aa9af9165e518f1df3aa09688217fe"
export MODEL_DIR="$HOME/aeon-models/AEON4-35B-A3B-LIBERATED-NVFP4"
export DRAFT_DIR="$HOME/aeon-models/Qwen4-35B-A3B-DFlash2"
export PORT=8000

nvidia-smi --query-gpu=name,memory.total --format=csv,noheader; uname -m; free -g | awk '/Mem:/{print "mem_total_gib="$2" mem_avail_gib="$7}'; df -BG --output=avail "$HOME" | tail -1; docker --version

docker pull "$AEON4_IMAGE"

python3 -m pip install -U "huggingface_hub[cli]"
hf download AEON-7/AEON4-35B-A3B-LIBERATED-NVFP4 --revision "$AEON4_REV" --local-dir "$MODEL_DIR"
hf download incoai/Qwen4-35B-A3B-DFlash2 --revision "$DRAFT_REV" --local-dir "$DRAFT_DIR"
ls "$MODEL_DIR"/config.json "$DRAFT_DIR"/config.json

# This publishes the port on 127.0.0.1 only, so only this Spark can reach it. LAN variant, only if the owner asks for LAN access: set a long random key in AEON4_API_KEY, replace -p "127.0.0.1:$PORT":8000 with -p "$PORT":8000, and add -e VLLM_API_KEY="$AEON4_API_KEY" before --entrypoint. Clients must then send Authorization: Bearer <key>.
docker run -d --name aeon4 --restart unless-stopped --gpus all --ipc host --shm-size 16g \
  -p "127.0.0.1:$PORT":8000 \
  -v "$MODEL_DIR":/model:ro \
  -v "$DRAFT_DIR":/draft:ro \
  -e AEON_DRAFT_LMHEAD_FP8=1 -e AEON_TARGET_LMHEAD_FP8=1 -e AEON_PLE_FILE_DIR= \
  --entrypoint vllm "$AEON4_IMAGE" \
  serve /model --served-model-name aeon4 --trust-remote-code \
    --gpu-memory-utilization 0.55 --max-model-len 262144 \
    --max-num-seqs 32 --max-num-batched-tokens 16384 \
    --enable-prefix-caching --moe-backend flashinfer_cutlass \
    --reasoning-parser qwen4 --enable-auto-tool-choice --tool-call-parser qwen4 \
    --override-generation-config '{"temperature":0.6,"top_p":0.95,"top_k":20,"min_p":0.0,"presence_penalty":0.5,"repetition_penalty":1.0}' \
    --host 0.0.0.0 --port 8000 --async-scheduling --block-size 2304 \
    --engram-config '{"disk_offload": true}' \
    --speculative-config '{"method":"dflash","model":"/draft","num_speculative_tokens":6,"num_speculative_tokens_per_batch_size":[[1,1,6],[2,2,5],[3,3,4],[4,24,3],[25,64,2]],"quantization":"fp8"}'

timeout 1800 bash -c 'until curl -sf "http://localhost:$PORT/health"; do sleep 10; done' && echo READY
curl -s "http://localhost:$PORT/v1/models" | python3 -c 'import sys,json; print([m["id"] for m in json.load(sys.stdin)["data"]])'

curl -s "http://localhost:$PORT/v1/chat/completions" -H "Content-Type: application/json" -d '{"model":"aeon4","messages":[{"role":"user","content":"Reply with exactly: AEON4 online"}],"max_tokens":16,"temperature":0,"chat_template_kwargs":{"enable_thinking":false}}' | python3 -c 'import sys,json; print(json.load(sys.stdin)["choices"][0]["message"]["content"])'
