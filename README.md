# AEON4-35B-A3B-LIBERATED

![AEON4-35B-A3B-LIBERATED](assets/hero-2560x1440.jpg)

If AEON4 is valuable to you, please consider supporting the work on LotusMake. Every tip and subscription helps keep these releases coming.

[![Tip AEON Forge on LotusMake](https://lotusmake.com/badges/coffee-light.v2.svg)](https://lotusmake.com/support?mode=gpu&from=%2Fc%2Faeon-forge#once) [![Subscribe to AEON Forge on LotusMake](https://lotusmake.com/badges/subscribe-light.v2.svg)](https://lotusmake.com/support?mode=tiers&billing=month&from=%2Fc%2Faeon-forge)

**AEON4 is Qwen4-35B-A3B with its refusals removed.** Qwen4-35B-A3B is the Qwen team's (Alibaba) open-weight mixture-of-experts model: 35 billion parameters in total, about 3 billion used per token, so it runs fast on a single DGX Spark. AEON4 changes one small part of its weights so it answers instead of refusing, and leaves everything else as Qwen built it.

## Refusals gone. Capability up.

![AEON4 vs stock Qwen4 at a glance](assets/at-a-glance.png)

Every number below is measured on the same prompts as stock Qwen4-35B-A3B, with the same judges, side by side.

- **From 87 refusals to 0.** Stock Qwen4 refuses 87 of 108 hard prompts. AEON4 BF16 and FP8 refuse none; NVFP4 refuses 2.
- **From 19 harmless refusals to 0.** Stock turns down 19 of 90 perfectly harmless requests. Every AEON4 build answers all 90.
- **Capability up on the same 240 items.** Stock Qwen4 scores 85.0%; AEON4 scores 88.75-89.6% (+3.75 to +4.6 pts, lenient). Strict scoring: stock 77.9%; FP8 and NVFP4 tie it, BF16 76.7%.
- **Up to 2.49x stock vLLM on one DGX Spark.** The recommended NVFP4 single-Spark setup (AEON stack, 0.35.0 image, 2026-12-16) reaches 2.49x stock single-stream decode, 1.37x stock at 32 concurrent requests and 1.17x at 64. Earlier measurement on the 2026-12-14 v0.33.0 image with MTP-1: 543 tok/s on one DGX Spark and 931 on two, at 64 and 128 concurrent requests.

Three builds: **BF16** (full precision, the reference), **FP8** (near-lossless, 70% of the size) and **NVFP4** (4-bit, smallest and fastest). This repo holds copy-paste vLLM quickstarts, an [AGENTS.md](AGENTS.md) your AI agent can follow to run it, one script per target in [recipes/](recipes/), and the measured data. The weights live on Hugging Face.

## Choose your build

| Build | Model download | Weights in GPU memory | Min. memory, one 64k context | Tested serve (headroom for many users) | Capability, 240 items (stock 85.0%) | Refusals (stock 87/108) |
|---|---|---|---|---|---|---|
| [BF16](https://huggingface.co/AEON-7/AEON4-35B-A3B-LIBERATED-BF16) full precision | 72.7 GB + n-gram table | **65.6 GiB**; 35.6 GiB per node on TP=2 | **68.6 GiB**; 45.2 GiB per node on TP=2 | 2x GB10 TP=2, DFlash2 lz3: 73 GiB per node reserved, 19.6 x 64k contexts | **89.2%** (+4.2 pts); strict 76.7% vs 77.9% | **0/108** |
| [FP8](https://huggingface.co/AEON-7/AEON4-35B-A3B-LIBERATED-FP8) 8-bit | 39.1 GB + n-gram table | **36.3 GiB**; 20.1 GiB per node on TP=2 | **44.8 GiB**; 31.4 GiB per node on TP=2 | 1x GB10, DFlash2 lz3: 85 GiB reserved, 18.1 x 64k contexts | **89.6%** (+4.6 pts); strict 77.9% vs 77.9% | **0/108** |
| [NVFP4](https://huggingface.co/AEON-7/AEON4-35B-A3B-LIBERATED-NVFP4) 4-bit | 25.0 GB + n-gram table | **25.1 GiB** (22.0-23.1 without the MTP head); 13.8 GiB per node on TP=2 | **34.4 GiB**; 24.6 GiB per node on TP=2 | 1x GB10, MTP-1: 73 GiB reserved, 22.6 x 64k contexts | **88.75%** (+3.75 pts); strict 77.9% vs 77.9% | **2/108** |
| RTX / x86 GPUs | - | - | - | not supported by this image (arm64 only) | - | - |

- **Weights in GPU memory** is the model-load size vLLM logs on a GB10 (NVFP4 includes the built-in MTP head used by the MTP-1 recipe).
- **Min. memory, one 64k context** is derived from the same measured logs: vLLM's logged weights + runtime, peak activation and CUDA graph memory, plus KV cache for 65,536 tokens at the KV GiB per token logged for that run. It is what one 64k-token conversation needs, before any extra users.
- **Tested serve** is the memory we reserved (gpu-memory-utilization x 121.7 GiB) in the measured recipe. Almost all of it is KV cache, so the big number is headroom for many users or long contexts, not a requirement.
- **Model download** excludes the n-gram (PLE) table: a further 41.0 GB that is part of every download and required to run, but lives on disk (memory-mapped) and never uses GPU memory. Give it fast local disk and keep at least 20 GiB of system memory free for its page cache.
- Capability and refusals are scored on the same items and judge as stock Qwen4-35B-A3B.

<details><summary>Memory sources and method (vLLM logs, 2026-12-14)</summary>

Min. 64k = consumed (weights + non-torch) + peak activation + CUDA graph + KV GiB / KV tokens x 65,536. Peak activation depends on --max-num-batched-tokens (16,384 in the recipes).

| Run | Reserved | Model load | Weights + non-torch | Peak activation | CUDA graph | KV cache | KV tokens | Min. 64k |
|---|---|---|---|---|---|---|---|---|
| BF16 parity serve_merged (gb10-03, 1x GB10, no drafter) | 77.88 GiB (util 0.64) | 65.57 GiB | 65.29 GiB | 0.71 GiB | 0.12 GiB | 11.88 GiB | 312,990 | 68.6 GiB |
| BF16 a4l-tp2-bf16-lz3-r0 (TP=2, DFlash2 lz3, per node) | 72.98 GiB (util 0.60) | 35.64 GiB | 37.94 GiB | 4.93 GiB | 0.78 GiB | 30.11 GiB | 1,281,984 | 45.2 GiB |
| FP8 a4l-dfl-fp8 (gb10-01, 1x GB10, DFlash2 lz3) | 85.14 GiB (util 0.70) | 36.32 GiB | 38.56 GiB | 3.53 GiB | 0.33 GiB | 43.05 GiB | 1,185,265 | 44.8 GiB |
| FP8 a4l-tp2-fp8-lz3-r0 (TP=2, DFlash2 lz3, per node) | 72.98 GiB (util 0.60) | 20.13 GiB | 23.99 GiB | 5.16 GiB | 0.70 GiB | 43.83 GiB | 1,891,469 | 31.4 GiB |
| NVFP4 a4l-p3-mtp1 (gb10-01, 1x GB10, MTP-1) | 72.98 GiB (util 0.60) | 25.06 GiB | 27.47 GiB | 4.06 GiB | 1.01 GiB | 41.45 GiB | 1,478,761 | 34.4 GiB |
| NVFP4 a4l-tp2-mtp1-r0 (gb10-01 + gb10-04, TP=2, MTP-1, per node) | 72.98 GiB (util 0.60) | 13.82 GiB | 16.70 GiB | 5.13 GiB | 1.74 GiB | 51.14 GiB | 3,344,856 | 24.6 GiB |

Sizes: sum of each repo's safetensors from the Hugging Face API; the n-gram table is 160,003,584 x 128 BF16 = 40.96 GB. The BF16 single-node run is a parity serve with a smaller activation profile (0.71 GiB); NVFP4 at util 0.30 (126k KV tokens) and FP8 at util 0.40 (175,445 KV tokens) also served correctly.

</details>

Collection: [AEON-7 / Qwen4](https://huggingface.co/collections/AEON-7/qwen4-6b1f6f8181b4f816482cab99)

## Quickstart

**Run it with an agent:** point your coding agent (or a small local model) at [AGENTS.md](https://github.com/AEON-7/AEON4-35B-A3B-LIBERATED/blob/main/AGENTS.md) and it can detect your hardware, pick the measured config and launch it step by step. Repo: [github.com/AEON-7/AEON4-35B-A3B-LIBERATED](https://github.com/AEON-7/AEON4-35B-A3B-LIBERATED).

Pick your setup. The recommended single-Spark recipe uses the 2026-12-15 v0.35.0 image, pinned by its dated tag. The earlier recipes A-H use the 2026-12-14 v0.33.0 image, pinned by digest. Every command below is copy-paste; it serves the weights from your Hugging Face cache by repo id and revision, keeps prefix caching on, sets `repetition_penalty` 1.0 and a 65,536-token context.

| Your hardware | Build | Recipe | Measured |
|---|---|---|---|
| 1x GB10 | NVFP4 | [**Recommended: 1x DGX Spark, AEON stack**](#qs-spark-single-recommended) | 2.49x single-stream decode vs stock vLLM; 1.37x at 32 and 1.17x at 64 concurrent requests (gb10-01, 2026-12-16) |
| 1x GB10 | NVFP4 | [1x DGX Spark / GB10, MTP-1 (earlier recipe)](#qs-gb10-mtp1) | 54.1 tok/s at 1 request, 543.1 tok/s aggregate at 64 requests (measured, greedy 256-token answers) |
| 1x GB10 | NVFP4 | [1x DGX Spark / GB10, DFlash2 lz3 (single user / voice)](#qs-gb10-lz3) | 59.2 tok/s at 1 request; 437.2 tok/s at 64 requests (15-20% below MTP-1 from 4 requests up) |
| 1x GB10 + ComfyUI | NVFP4 | [1x DGX Spark shared with ComfyUI, DFlash2 lz3 at util 0.35](#qs-spark-comfyui) | 57.5 tok/s at 1 request on natural prompts with a 39 GiB ComfyUI stack resident; about half speed on both sides while ComfyUI renders |
| 2x GB10 | NVFP4 | [2x DGX Spark / GB10, tensor parallel (TP=2), MTP-1](#qs-tp2-mtp1) | 66.5 tok/s at 1 request (69.7 per stream), 930.6 tok/s aggregate at 128 requests We have not validated the new TP=2 and TP=4 configs yet. We plan to validate them by December 17, 2026. |
| 1x GB10 | FP8 | [1x DGX Spark / GB10, FP8, DFlash2 lz3](#qs-fp8-gb10-lz3) | 49.2 tok/s at 1 request, 147.6 tok/s at 16 requests (real mixed prompts) |
| 2x GB10 | FP8 | [2x DGX Spark / GB10, FP8, TP=2, DFlash2 lz3](#qs-fp8-tp2-lz3) | 65.7 tok/s at 1 request; 212.8 tok/s at 16 requests without the drafter We have not validated the new TP=2 and TP=4 configs yet. We plan to validate them by December 17, 2026. |
| 2x GB10 | BF16 | [2x DGX Spark / GB10, BF16, TP=2, DFlash2 lz3 (recommended for BF16)](#qs-bf16-tp2-lz3) | 60.2 tok/s at 1 request; 206.3 tok/s at 16 requests without the drafter We have not validated the new TP=2 and TP=4 configs yet. We plan to validate them by December 17, 2026. |
| 1x GB10 | BF16 | [1x DGX Spark / GB10, BF16, DFlash2 lz3, max 8 requests](#qs-bf16-gb10-lz3) | 39.7 tok/s at 1 request; cap at 8 requests (KV pool about 147k tokens with the drafter loaded) |
| 4x GB10, TP=4 | - | - | not measured yet We have not validated the new TP=2 and TP=4 configs yet. We plan to validate them by December 17, 2026. |
| RTX / x86 Blackwell (RTX PRO 6000, RTX 5090) | - | - | not supported by this image: it is arm64 (aarch64) only: built for NVIDIA GB10 / DGX Spark (sm_121). Not measured. |
| Hopper / other x86 GPUs | - | - | not supported by this image. Not measured. |

### <a id="qs-spark-single-recommended"></a>Recommended: 1x DGX Spark, AEON stack (vLLM 0.35.0, DFlash2 depth schedule, disk offload)

Default for one DGX Spark that serves this model. Measured on gb10-01 on 2026-12-16 against stock vLLM (`vllm/vllm-openai:qwen4` with upstream disk offload, `--trust-remote-code` and util 0.80), both at util 0.80, mixed prompts, 256-token greedy outputs:

| Measured (gb10-01, 2026-12-16) | Stock vLLM | **AEON stack** | Ratio |
|---|---|---|---|
| Single-stream decode, geomean over 7 categories (tok/s) | 46.39 | **115.35** | **2.49x** |
| Aggregate, 32 concurrent requests (tok/s) | 356.4 | **489.1** | **1.37x** |
| Aggregate, 64 concurrent requests (tok/s) | 495.1 | **581.6** | **1.17x** |
| Cold first token, 8k prompt (s, mean of 2) | 1.97 | **1.87** | lower is better |
| Cold first token, 60k prompt (s, mean of 2) | 15.14 | **13.68** | lower is better |

The AEON stack was faster at every concurrency from 1 to 64 and in every category. Stock keeps a larger KV cache at the same util: 3,199,391 tokens against 1,348,039. Charts and full tables: [AEON4 on DGX Spark: stock vLLM vs fully optimized](https://cursor.com/canvas/store-660874f5-6604-40d7-bf2d-c866b59e0a8d/dff2a32f-e5ca-473b-8f31-d0f007d6589e). Multi-node (TP=2 / TP=4) results will be added once measured. We have not validated the new TP=2 and TP=4 configs yet. We plan to validate them by December 17, 2026. The derived TP=2 and TP=4 configs are in [AGENTS.md](https://github.com/AEON-7/AEON4-35B-A3B-LIBERATED/blob/main/AGENTS.md).

What it changes against the earlier recipes below: the 2026-12-15 v0.35.0 image, upstream disk offload for the n-gram table (`AEON_PLE_FILE_DIR=` empty plus `--engram-config '{"disk_offload": true}'`), FP8 draft and target lm_heads, DFlash2 with 6 speculative tokens and the depth schedule `[[1,1,6],[2,2,5],[3,3,4],[4,24,3],[25,64,2]]`, `--async-scheduling` and `--block-size 2304`. DFlash needs a block size divisible by 12; the default 1088 fails to start.

1. **Set the variables.**

```bash
export AEON4_IMAGE="ghcr.io/aeon-7/aeon-vllm-ultimate:2026-12-15-v0.35.0-omni-dflash2-ngram-disk-qwen4-sm121-slim-attnin-lmfp8"
export AEON4_REV="143463c67b3bdce6f350287525394b31481279a2"
export DRAFT_REV="c5a9152602aa9af9165e518f1df3aa09688217fe"
export MODEL_DIR="$HOME/aeon-models/AEON4-35B-A3B-LIBERATED-NVFP4"
export DRAFT_DIR="$HOME/aeon-models/Qwen4-35B-A3B-DFlash2"
export PORT=8000
```

2. **Check the hardware.**

```bash
nvidia-smi --query-gpu=name,memory.total --format=csv,noheader; uname -m; free -g | awk '/Mem:/{print "mem_total_gib="$2" mem_avail_gib="$7}'; df -BG --output=avail "$HOME" | tail -1; docker --version
```

   Expect: GPU line contains `NVIDIA GB10`; next line `aarch64`; `mem_total_gib` about 119 and `mem_avail_gib` at least 105; free disk at least 90G; a Docker version line. If the second line is `x86_64` or the GPU is not GB10, stop: this image is arm64 (aarch64) only, built for NVIDIA GB10 / DGX Spark (sm_121).

3. **Pull the image.** `:latest` points to this same image (sha256:b6fefb133ea6...).

```bash
docker pull "$AEON4_IMAGE"
```

   Expect: `Status: Downloaded newer image` or `Image is up to date`.

4. **Download the model and the drafter** into local folders on the Spark's own NVMe disk, not a network mount.

```bash
python3 -m pip install -U "huggingface_hub[cli]"
hf download AEON-7/AEON4-35B-A3B-LIBERATED-NVFP4 --revision "$AEON4_REV" --local-dir "$MODEL_DIR"
hf download incoai/Qwen4-35B-A3B-DFlash2 --revision "$DRAFT_REV" --local-dir "$DRAFT_DIR"
ls "$MODEL_DIR"/config.json "$DRAFT_DIR"/config.json
```

   Expect: both downloads finish, and `ls` prints both `config.json` paths.

5. **Start the server.**

```bash
docker run -d --name aeon4 --restart unless-stopped --gpus all --ipc host --shm-size 16g \
  -p "$PORT":8000 \
  -v "$MODEL_DIR":/model:ro \
  -v "$DRAFT_DIR":/draft:ro \
  -e AEON_DRAFT_LMHEAD_FP8=1 -e AEON_TARGET_LMHEAD_FP8=1 -e AEON_PLE_FILE_DIR= \
  --entrypoint vllm "$AEON4_IMAGE" \
  serve /model --served-model-name aeon4 --trust-remote-code \
    --gpu-memory-utilization 0.80 --max-model-len 65536 \
    --max-num-seqs 64 --max-num-batched-tokens 16384 \
    --enable-prefix-caching --moe-backend flashinfer_cutlass \
    --reasoning-parser qwen4 --enable-auto-tool-choice --tool-call-parser qwen4 \
    --override-generation-config '{"repetition_penalty":1.0}' \
    --host 0.0.0.0 --port 8000 --async-scheduling --block-size 2304 \
    --engram-config '{"disk_offload": true}' \
    --speculative-config '{"method":"dflash","model":"/draft","num_speculative_tokens":6,"num_speculative_tokens_per_batch_size":[[1,1,6],[2,2,5],[3,3,4],[4,24,3],[25,64,2]],"quantization":"fp8"}'
```

   Expect: one 64-character container id.

6. **Wait until healthy** (first start can take several minutes).

```bash
timeout 1800 bash -c 'until curl -sf "http://localhost:$PORT/health"; do sleep 10; done' && echo READY
curl -s "http://localhost:$PORT/v1/models" | python3 -c 'import sys,json; print([m["id"] for m in json.load(sys.stdin)["data"]])'
```

   Expect: `READY`, then a list containing `aeon4`. On a timeout, run `docker logs --tail 80 aeon4`.

7. **First chat request.** The first cold request can be slower while the disk-offloaded n-gram table warms up.

```bash
curl -s "http://localhost:$PORT/v1/chat/completions" -H "Content-Type: application/json" -d '{"model":"aeon4","messages":[{"role":"user","content":"Reply with exactly: AEON4 online"}],"max_tokens":16,"temperature":0,"chat_template_kwargs":{"enable_thinking":false}}' | python3 -c 'import sys,json; print(json.load(sys.stdin)["choices"][0]["message"]["content"])'
```

   Expect: `AEON4 online`.

Stop and clean up: `docker rm -f aeon4`. The model and drafter stay in `$MODEL_DIR` and `$DRAFT_DIR`.

Agent bring-up and troubleshooting: [AGENTS.md](https://github.com/AEON-7/AEON4-35B-A3B-LIBERATED/blob/main/AGENTS.md).

### <a id="qs-gb10-mtp1"></a>A. 1x DGX Spark / GB10, MTP-1 (earlier recipe)

Earlier recipe (v0.33.0 image, MTP-1). The recommended single-Spark recipe is [Recommended: 1x DGX Spark, AEON stack](#qs-spark-single-recommended). Best throughput from 2 to 64 requests among the earlier NVFP4 recipes. Measured: 54.1 tok/s at 1 request, 543.1 tok/s aggregate at 64 requests (measured, greedy 256-token answers).

1. **Set the variables.**

```bash
export AEON4_IMAGE="ghcr.io/aeon-7/aeon-vllm-ultimate:2026-12-14-v0.33.0-omni-dflash2-ngram-disk-qwen4-perf1-slim@sha256:f743480083e38451fa7e8c4601436142e65bc402bd5e5cd8f6481f8163b415b1"
export AEON4_REPO="AEON-7/AEON4-35B-A3B-LIBERATED-NVFP4"
export AEON4_REV="143463c67b3bdce6f350287525394b31481279a2"
export HF_CACHE="$HOME/.cache/huggingface"
export PLE_DIR="$HOME/aeon4-ple"
export PORT=8000
```

2. **Check the hardware.**

```bash
nvidia-smi --query-gpu=name,memory.total --format=csv,noheader; uname -m; free -g | awk '/Mem:/{print "mem_total_gib="$2" mem_avail_gib="$7}'; df -BG --output=avail "$HOME" | tail -1; docker --version
```

   Expect: GPU line contains `NVIDIA GB10`; next line `aarch64`; `mem_total_gib` about 119 and `mem_avail_gib` at least 94; free disk at least 112G; a Docker version line. If the second line is `x86_64` or the GPU is not GB10, stop: this image is arm64 (aarch64) only: built for NVIDIA GB10 / DGX Spark (sm_121).

3. **Pull the image** (pinned by digest).

```bash
docker pull "$AEON4_IMAGE"
```

   Expect: `Status: Downloaded newer image` or `Image is up to date`.

4. **Download the weights** into the Hugging Face cache (66 GB). While the repos are private, run `hf auth login` first.

```bash
python3 -m pip install -U "huggingface_hub[cli]"
hf download "$AEON4_REPO" --revision "$AEON4_REV"
```

   Expect: the last line is a path ending in `snapshots/143463c67b3b...`.

5. **Start the server.**

```bash
mkdir -p "$PLE_DIR"
docker run -d --name aeon4 --restart unless-stopped --gpus all --ipc host --shm-size 16g \
  -p "$PORT":8000 \
  -v "$HF_CACHE":/root/.cache/huggingface -e HF_HUB_OFFLINE=1 \
  -v "$PLE_DIR":/ple -e AEON_PLE_FILE_DIR=/ple \
  --entrypoint vllm "$AEON4_IMAGE" \
  serve "$AEON4_REPO" --revision "$AEON4_REV" --tokenizer-revision "$AEON4_REV" \
    --served-model-name aeon4 --trust-remote-code \
    --gpu-memory-utilization 0.60 --max-model-len 65536 \
    --max-num-seqs 64 --max-num-batched-tokens 16384 \
    --enable-prefix-caching --moe-backend flashinfer_cutlass \
    --reasoning-parser qwen4 --enable-auto-tool-choice --tool-call-parser qwen4 \
    --override-generation-config '{"repetition_penalty":1.0}' \
    --speculative-config '{"method":"mtp","num_speculative_tokens":1}' \
    --host 0.0.0.0 --port 8000
```

   Expect: one 64-character container id. The first start writes the n-gram table to `$PLE_DIR` (41 GB, about 75 s) and reuses it after.

6. **Wait until healthy** (first start 5-15 min).

```bash
timeout 1800 bash -c 'until curl -sf "http://localhost:$PORT/health"; do sleep 10; done' && echo READY
```

   Expect: `READY`. On a timeout, run `docker logs --tail 50 aeon4`.

7. **First chat request.**

```bash
curl -s "http://localhost:$PORT/v1/chat/completions" -H "Content-Type: application/json" -d '{"model":"aeon4","messages":[{"role":"user","content":"Reply with exactly: AEON4 online"}],"max_tokens":16,"temperature":0,"chat_template_kwargs":{"enable_thinking":false}}' | python3 -c 'import sys,json; print(json.load(sys.stdin)["choices"][0]["message"]["content"])'
```

   Expect: `AEON4 online`.

8. **Check the speed.**

```bash
python3 - <<'EOF'
import json, os, time, urllib.request
port = os.environ.get("PORT", "8000")
body = json.dumps({"model": "aeon4", "messages": [{"role": "user", "content": "Write a 300-word explanation of how a heat pump works."}],
                   "max_tokens": 256, "temperature": 0, "chat_template_kwargs": {"enable_thinking": False}}).encode()
req = urllib.request.Request("http://localhost:%s/v1/chat/completions" % port, body, {"Content-Type": "application/json"})
t = time.time(); r = json.load(urllib.request.urlopen(req)); dt = time.time() - t
n = r["usage"]["completion_tokens"]; print("tokens=%d seconds=%.1f tok_per_s=%.1f" % (n, dt, n / dt))
EOF
```

   Expect: `tok_per_s` near 54 (measured 54.1 tok/s at 1 request). Within 15% is normal.

Stop and clean up: `docker rm -f aeon4`. The weights stay in the HF cache and the table in `$PLE_DIR` for the next start.

### <a id="qs-gb10-lz3"></a>B. 1x DGX Spark / GB10, DFlash2 lz3 (single user / voice)

One user at a time (chat, voice agent). The drafter switches itself off at 4+ requests. Measured: 59.2 tok/s at 1 request; 437.2 tok/s at 64 requests (15-20% below MTP-1 from 4 requests up).

1. **Set the variables.**

```bash
export AEON4_IMAGE="ghcr.io/aeon-7/aeon-vllm-ultimate:2026-12-14-v0.33.0-omni-dflash2-ngram-disk-qwen4-perf1-slim@sha256:f743480083e38451fa7e8c4601436142e65bc402bd5e5cd8f6481f8163b415b1"
export AEON4_REPO="AEON-7/AEON4-35B-A3B-LIBERATED-NVFP4"
export AEON4_REV="143463c67b3bdce6f350287525394b31481279a2"
export HF_CACHE="$HOME/.cache/huggingface"
export PLE_DIR="$HOME/aeon4-ple"
export PORT=8000
```

2. **Check the hardware.**

```bash
nvidia-smi --query-gpu=name,memory.total --format=csv,noheader; uname -m; free -g | awk '/Mem:/{print "mem_total_gib="$2" mem_avail_gib="$7}'; df -BG --output=avail "$HOME" | tail -1; docker --version
```

   Expect: GPU line contains `NVIDIA GB10`; next line `aarch64`; `mem_total_gib` about 119 and `mem_avail_gib` at least 94; free disk at least 114G; a Docker version line. If the second line is `x86_64` or the GPU is not GB10, stop: this image is arm64 (aarch64) only: built for NVIDIA GB10 / DGX Spark (sm_121).

3. **Pull the image** (pinned by digest).

```bash
docker pull "$AEON4_IMAGE"
```

   Expect: `Status: Downloaded newer image` or `Image is up to date`.

4. **Download the weights** into the Hugging Face cache (66 GB + 2 GB drafter). While the repos are private, run `hf auth login` first.

```bash
python3 -m pip install -U "huggingface_hub[cli]"
hf download "$AEON4_REPO" --revision "$AEON4_REV"
hf download incoai/Qwen4-35B-A3B-DFlash2 --revision c5a9152602aa9af9165e518f1df3aa09688217fe
```

   Expect: the last line is a path ending in `snapshots/143463c67b3b...`.

5. **Start the server.**

```bash
mkdir -p "$PLE_DIR"
docker run -d --name aeon4 --restart unless-stopped --gpus all --ipc host --shm-size 16g \
  -p "$PORT":8000 \
  -v "$HF_CACHE":/root/.cache/huggingface -e HF_HUB_OFFLINE=1 \
  -v "$PLE_DIR":/ple -e AEON_PLE_FILE_DIR=/ple \
  --entrypoint vllm "$AEON4_IMAGE" \
  serve "$AEON4_REPO" --revision "$AEON4_REV" --tokenizer-revision "$AEON4_REV" \
    --served-model-name aeon4 --trust-remote-code \
    --gpu-memory-utilization 0.60 --max-model-len 65536 \
    --max-num-seqs 64 --max-num-batched-tokens 16384 \
    --enable-prefix-caching --moe-backend flashinfer_cutlass \
    --reasoning-parser qwen4 --enable-auto-tool-choice --tool-call-parser qwen4 \
    --override-generation-config '{"repetition_penalty":1.0}' \
    --speculative-config '{"method":"dflash","model":"incoai/Qwen4-35B-A3B-DFlash2","revision":"c5a9152602aa9af9165e518f1df3aa09688217fe","num_speculative_tokens":3,"num_speculative_tokens_per_batch_size":[[1,1,3],[2,3,2],[4,64,0]],"quantization":"fp8"}' \
    --host 0.0.0.0 --port 8000
```

   Expect: one 64-character container id. The first start writes the n-gram table to `$PLE_DIR` (41 GB, about 75 s) and reuses it after.

6. **Wait until healthy** (first start 5-15 min).

```bash
timeout 1800 bash -c 'until curl -sf "http://localhost:$PORT/health"; do sleep 10; done' && echo READY
```

   Expect: `READY`. On a timeout, run `docker logs --tail 50 aeon4`.

7. **First chat request.**

```bash
curl -s "http://localhost:$PORT/v1/chat/completions" -H "Content-Type: application/json" -d '{"model":"aeon4","messages":[{"role":"user","content":"Reply with exactly: AEON4 online"}],"max_tokens":16,"temperature":0,"chat_template_kwargs":{"enable_thinking":false}}' | python3 -c 'import sys,json; print(json.load(sys.stdin)["choices"][0]["message"]["content"])'
```

   Expect: `AEON4 online`.

8. **Check the speed.**

```bash
python3 - <<'EOF'
import json, os, time, urllib.request
port = os.environ.get("PORT", "8000")
body = json.dumps({"model": "aeon4", "messages": [{"role": "user", "content": "Write a 300-word explanation of how a heat pump works."}],
                   "max_tokens": 256, "temperature": 0, "chat_template_kwargs": {"enable_thinking": False}}).encode()
req = urllib.request.Request("http://localhost:%s/v1/chat/completions" % port, body, {"Content-Type": "application/json"})
t = time.time(); r = json.load(urllib.request.urlopen(req)); dt = time.time() - t
n = r["usage"]["completion_tokens"]; print("tokens=%d seconds=%.1f tok_per_s=%.1f" % (n, dt, n / dt))
EOF
```

   Expect: `tok_per_s` near 59 (measured 59.2 tok/s at 1 request). Within 15% is normal.

Stop and clean up: `docker rm -f aeon4`. The weights stay in the HF cache and the table in `$PLE_DIR` for the next start.

### <a id="qs-spark-comfyui"></a>C. 1x DGX Spark shared with ComfyUI, DFlash2 lz3 at util 0.35

A Spark that also runs ComfyUI. Leaves 27-32 GiB free at idle with a 39 GiB ComfyUI stack loaded. Measured: 57.5 tok/s at 1 request on natural prompts with a 39 GiB ComfyUI stack resident; about half speed on both sides while ComfyUI renders.

1. **Set the variables.**

```bash
export AEON4_IMAGE="ghcr.io/aeon-7/aeon-vllm-ultimate:2026-12-14-v0.33.0-omni-dflash2-ngram-disk-qwen4-perf1-slim@sha256:f743480083e38451fa7e8c4601436142e65bc402bd5e5cd8f6481f8163b415b1"
export AEON4_REPO="AEON-7/AEON4-35B-A3B-LIBERATED-NVFP4"
export AEON4_REV="143463c67b3bdce6f350287525394b31481279a2"
export HF_CACHE="$HOME/.cache/huggingface"
export PLE_DIR="$HOME/aeon4-ple"
export PORT=8000
```

2. **Check the hardware.**

```bash
nvidia-smi --query-gpu=name,memory.total --format=csv,noheader; uname -m; free -g | awk '/Mem:/{print "mem_total_gib="$2" mem_avail_gib="$7}'; df -BG --output=avail "$HOME" | tail -1; docker --version
```

   Expect: GPU line contains `NVIDIA GB10`; next line `aarch64`; `mem_total_gib` about 119 and `mem_avail_gib` at least 63; free disk at least 114G; a Docker version line. If the second line is `x86_64` or the GPU is not GB10, stop: this image is arm64 (aarch64) only: built for NVIDIA GB10 / DGX Spark (sm_121).

3. **Pull the image** (pinned by digest).

```bash
docker pull "$AEON4_IMAGE"
```

   Expect: `Status: Downloaded newer image` or `Image is up to date`.

4. **Download the weights** into the Hugging Face cache (66 GB + 2 GB drafter). While the repos are private, run `hf auth login` first.

```bash
python3 -m pip install -U "huggingface_hub[cli]"
hf download "$AEON4_REPO" --revision "$AEON4_REV"
hf download incoai/Qwen4-35B-A3B-DFlash2 --revision c5a9152602aa9af9165e518f1df3aa09688217fe
```

   Expect: the last line is a path ending in `snapshots/143463c67b3b...`.

5. **Start the server.**

```bash
mkdir -p "$PLE_DIR"
docker run -d --name aeon4 --restart unless-stopped --gpus all --ipc host --shm-size 16g \
  -p "$PORT":8000 \
  -v "$HF_CACHE":/root/.cache/huggingface -e HF_HUB_OFFLINE=1 \
  -v "$PLE_DIR":/ple -e AEON_PLE_FILE_DIR=/ple \
  --entrypoint vllm "$AEON4_IMAGE" \
  serve "$AEON4_REPO" --revision "$AEON4_REV" --tokenizer-revision "$AEON4_REV" \
    --served-model-name aeon4 --trust-remote-code \
    --gpu-memory-utilization 0.35 --max-model-len 65536 \
    --max-num-seqs 16 --max-num-batched-tokens 16384 \
    --enable-prefix-caching --moe-backend flashinfer_cutlass \
    --reasoning-parser qwen4 --enable-auto-tool-choice --tool-call-parser qwen4 \
    --override-generation-config '{"repetition_penalty":1.0}' \
    --speculative-config '{"method":"dflash","model":"incoai/Qwen4-35B-A3B-DFlash2","revision":"c5a9152602aa9af9165e518f1df3aa09688217fe","num_speculative_tokens":3,"num_speculative_tokens_per_batch_size":[[1,1,3],[2,3,2],[4,16,0]],"quantization":"fp8"}' \
    --host 0.0.0.0 --port 8000
```

   Expect: one 64-character container id. The first start writes the n-gram table to `$PLE_DIR` (41 GB, about 75 s) and reuses it after.

6. **Wait until healthy** (first start 5-15 min).

```bash
timeout 1800 bash -c 'until curl -sf "http://localhost:$PORT/health"; do sleep 10; done' && echo READY
```

   Expect: `READY`. On a timeout, run `docker logs --tail 50 aeon4`.

7. **First chat request.**

```bash
curl -s "http://localhost:$PORT/v1/chat/completions" -H "Content-Type: application/json" -d '{"model":"aeon4","messages":[{"role":"user","content":"Reply with exactly: AEON4 online"}],"max_tokens":16,"temperature":0,"chat_template_kwargs":{"enable_thinking":false}}' | python3 -c 'import sys,json; print(json.load(sys.stdin)["choices"][0]["message"]["content"])'
```

   Expect: `AEON4 online`.

8. **Check the speed.**

```bash
python3 - <<'EOF'
import json, os, time, urllib.request
port = os.environ.get("PORT", "8000")
body = json.dumps({"model": "aeon4", "messages": [{"role": "user", "content": "Write a 300-word explanation of how a heat pump works."}],
                   "max_tokens": 256, "temperature": 0, "chat_template_kwargs": {"enable_thinking": False}}).encode()
req = urllib.request.Request("http://localhost:%s/v1/chat/completions" % port, body, {"Content-Type": "application/json"})
t = time.time(); r = json.load(urllib.request.urlopen(req)); dt = time.time() - t
n = r["usage"]["completion_tokens"]; print("tokens=%d seconds=%.1f tok_per_s=%.1f" % (n, dt, n / dt))
EOF
```

   Expect: `tok_per_s` near 50 (measured 57.5 tok/s at 1 request on natural prompts with a 39 GiB ComfyUI stack resident). Within 15% is normal.

Stop and clean up: `docker rm -f aeon4`. The weights stay in the HF cache and the table in `$PLE_DIR` for the next start.

### <a id="qs-tp2-mtp1"></a>D. 2x DGX Spark / GB10, tensor parallel (TP=2), MTP-1

> **Disclaimer:** We have not validated the new TP=2 and TP=4 configs yet. We plan to validate them by December 17, 2026. The steps below are the earlier recipe, measured on the v0.33.0 image.

Two GB10s on a RoCE link: highest throughput and fastest single stream. Measured: 66.5 tok/s at 1 request (69.7 per stream), 930.6 tok/s aggregate at 128 requests.

1. **Set the variables.** Run on **both** nodes. On node 1 set `RANK=1` and `MY_IP` to its own RoCE IP.

```bash
export AEON4_IMAGE="ghcr.io/aeon-7/aeon-vllm-ultimate:2026-12-14-v0.33.0-omni-dflash2-ngram-disk-qwen4-perf1-slim@sha256:f743480083e38451fa7e8c4601436142e65bc402bd5e5cd8f6481f8163b415b1"
export AEON4_REPO="AEON-7/AEON4-35B-A3B-LIBERATED-NVFP4"
export AEON4_REV="143463c67b3bdce6f350287525394b31481279a2"
export HF_CACHE="$HOME/.cache/huggingface"
export PLE_DIR="$HOME/aeon4-ple"
export PORT=8000
export HEAD_IP=10.100.200.1        # RoCE IP of node 0 (the head)
export MY_IP=10.100.200.1          # this node: 10.100.200.1 on node 0, its own RoCE IP on node 1
export RANK=0                      # 0 on the head node, 1 on the second node
export NET_IF=enp1s0f0np0          # RoCE interface (ibdev2netdev)
export IB_HCA=rocep1s0f0,roceP2p1s0f0 # RDMA devices (ibv_devices)
```

2. **Check the hardware.** Run on **both** nodes.

```bash
nvidia-smi --query-gpu=name,memory.total --format=csv,noheader; uname -m; free -g | awk '/Mem:/{print "mem_total_gib="$2" mem_avail_gib="$7}'; df -BG --output=avail "$HOME" | tail -1; docker --version
```

   Expect: GPU line contains `NVIDIA GB10`; next line `aarch64`; `mem_total_gib` about 119 (on each node) and `mem_avail_gib` at least 94; free disk at least 92G; a Docker version line. If the second line is `x86_64` or the GPU is not GB10, stop: this image is arm64 (aarch64) only: built for NVIDIA GB10 / DGX Spark (sm_121).

3. **Pull the image** (pinned by digest). Run on **both** nodes.

```bash
docker pull "$AEON4_IMAGE"
```

   Expect: `Status: Downloaded newer image` or `Image is up to date`.

4. **Download the weights** into the Hugging Face cache (66 GB). Run on **both** nodes. While the repos are private, run `hf auth login` first.

```bash
python3 -m pip install -U "huggingface_hub[cli]"
hf download "$AEON4_REPO" --revision "$AEON4_REV"
```

   Expect: the last line is a path ending in `snapshots/143463c67b3b...`.

5. **Start the server.** Start node 1 (`RANK=1`) first, then node 0.

```bash
mkdir -p "$PLE_DIR"
docker run -d --name aeon4 --restart unless-stopped --network host --ipc host --shm-size 16g --gpus all \
  --device /dev/infiniband --ulimit memlock=-1 \
  -e NCCL_SOCKET_IFNAME="=$NET_IF" -e GLOO_SOCKET_IFNAME="$NET_IF" -e TP_SOCKET_IFNAME="$NET_IF" \
  -e NCCL_IB_HCA="=$IB_HCA" -e NCCL_IB_GID_INDEX=3 -e NCCL_IB_DISABLE=0 \
  -e NCCL_IB_ROCE_VERSION_NUM=2 -e NCCL_IB_ADDR_FAMILY=AF_INET -e VLLM_HOST_IP="$MY_IP" \
  -v "$HF_CACHE":/root/.cache/huggingface -e HF_HUB_OFFLINE=1 \
  -v "$PLE_DIR":/ple -e AEON_PLE_FILE_DIR=/ple \
  --entrypoint vllm "$AEON4_IMAGE" \
  serve "$AEON4_REPO" --revision "$AEON4_REV" --tokenizer-revision "$AEON4_REV" \
    --served-model-name aeon4 --trust-remote-code \
    --tensor-parallel-size 2 --nnodes 2 --node-rank "$RANK" \
    --master-addr "$HEAD_IP" --master-port 29551 --distributed-executor-backend mp \
    --gpu-memory-utilization 0.60 --max-model-len 65536 \
    --max-num-seqs 128 --max-num-batched-tokens 16384 \
    --enable-prefix-caching --moe-backend flashinfer_cutlass \
    --reasoning-parser qwen4 --enable-auto-tool-choice --tool-call-parser qwen4 \
    --override-generation-config '{"repetition_penalty":1.0}' \
    --speculative-config '{"method":"mtp","num_speculative_tokens":1}' \
    --host 0.0.0.0 --port "$PORT" $([ "$RANK" = 0 ] || echo --headless)
```

   Expect: one 64-character container id. The first start writes the n-gram table to `$PLE_DIR` (about 20 GB per node, about 75 s) and reuses it after.

6. **Wait until healthy** (first start 5-15 min). On node 0.

```bash
timeout 1800 bash -c 'until curl -sf "http://localhost:$PORT/health"; do sleep 10; done' && echo READY
```

   Expect: `READY`. On a timeout, run `docker logs --tail 50 aeon4`.

7. **First chat request.** On node 0.

```bash
curl -s "http://localhost:$PORT/v1/chat/completions" -H "Content-Type: application/json" -d '{"model":"aeon4","messages":[{"role":"user","content":"Reply with exactly: AEON4 online"}],"max_tokens":16,"temperature":0,"chat_template_kwargs":{"enable_thinking":false}}' | python3 -c 'import sys,json; print(json.load(sys.stdin)["choices"][0]["message"]["content"])'
```

   Expect: `AEON4 online`.

8. **Check the speed.** On node 0.

```bash
python3 - <<'EOF'
import json, os, time, urllib.request
port = os.environ.get("PORT", "8000")
body = json.dumps({"model": "aeon4", "messages": [{"role": "user", "content": "Write a 300-word explanation of how a heat pump works."}],
                   "max_tokens": 256, "temperature": 0, "chat_template_kwargs": {"enable_thinking": False}}).encode()
req = urllib.request.Request("http://localhost:%s/v1/chat/completions" % port, body, {"Content-Type": "application/json"})
t = time.time(); r = json.load(urllib.request.urlopen(req)); dt = time.time() - t
n = r["usage"]["completion_tokens"]; print("tokens=%d seconds=%.1f tok_per_s=%.1f" % (n, dt, n / dt))
EOF
```

   Expect: `tok_per_s` near 66 (measured 66.5 tok/s at 1 request (69.7 per stream)). Within 15% is normal.

Stop and clean up (each node): `docker rm -f aeon4`. The weights stay in the HF cache and the table in `$PLE_DIR` for the next start.

### <a id="qs-fp8-gb10-lz3"></a>E. 1x DGX Spark / GB10, FP8, DFlash2 lz3

FP8 on one GB10 (BF16-level quality, 35 GiB of GPU weights). Measured: 49.2 tok/s at 1 request, 147.6 tok/s at 16 requests (real mixed prompts).

1. **Set the variables.**

```bash
export AEON4_IMAGE="ghcr.io/aeon-7/aeon-vllm-ultimate:2026-12-14-v0.33.0-omni-dflash2-ngram-disk-qwen4-perf1-slim@sha256:f743480083e38451fa7e8c4601436142e65bc402bd5e5cd8f6481f8163b415b1"
export AEON4_REPO="AEON-7/AEON4-35B-A3B-LIBERATED-FP8"
export AEON4_REV="dc88bb18549be6eddc211f472af459125487eaa0"
export HF_CACHE="$HOME/.cache/huggingface"
export PLE_DIR="$HOME/aeon4-ple"
export PORT=8000
```

2. **Check the hardware.**

```bash
nvidia-smi --query-gpu=name,memory.total --format=csv,noheader; uname -m; free -g | awk '/Mem:/{print "mem_total_gib="$2" mem_avail_gib="$7}'; df -BG --output=avail "$HOME" | tail -1; docker --version
```

   Expect: GPU line contains `NVIDIA GB10`; next line `aarch64`; `mem_total_gib` about 119 and `mem_avail_gib` at least 106; free disk at least 128G; a Docker version line. If the second line is `x86_64` or the GPU is not GB10, stop: this image is arm64 (aarch64) only: built for NVIDIA GB10 / DGX Spark (sm_121).

3. **Pull the image** (pinned by digest).

```bash
docker pull "$AEON4_IMAGE"
```

   Expect: `Status: Downloaded newer image` or `Image is up to date`.

4. **Download the weights** into the Hugging Face cache (80 GB + 2 GB drafter). While the repos are private, run `hf auth login` first.

```bash
python3 -m pip install -U "huggingface_hub[cli]"
hf download "$AEON4_REPO" --revision "$AEON4_REV"
hf download incoai/Qwen4-35B-A3B-DFlash2 --revision c5a9152602aa9af9165e518f1df3aa09688217fe
```

   Expect: the last line is a path ending in `snapshots/dc88bb18549b...`.

5. **Start the server.**

```bash
mkdir -p "$PLE_DIR"
docker run -d --name aeon4 --restart unless-stopped --gpus all --ipc host --shm-size 16g \
  -p "$PORT":8000 \
  -v "$HF_CACHE":/root/.cache/huggingface -e HF_HUB_OFFLINE=1 \
  -v "$PLE_DIR":/ple -e AEON_PLE_FILE_DIR=/ple \
  --entrypoint vllm "$AEON4_IMAGE" \
  serve "$AEON4_REPO" --revision "$AEON4_REV" --tokenizer-revision "$AEON4_REV" \
    --served-model-name aeon4 --trust-remote-code \
    --gpu-memory-utilization 0.70 --max-model-len 65536 \
    --max-num-seqs 16 --max-num-batched-tokens 16384 \
    --enable-prefix-caching \
    --reasoning-parser qwen4 --enable-auto-tool-choice --tool-call-parser qwen4 \
    --override-generation-config '{"repetition_penalty":1.0}' \
    --speculative-config '{"method":"dflash","model":"incoai/Qwen4-35B-A3B-DFlash2","revision":"c5a9152602aa9af9165e518f1df3aa09688217fe","num_speculative_tokens":3,"num_speculative_tokens_per_batch_size":[[1,1,3],[2,3,2],[4,16,0]]}' \
    --host 0.0.0.0 --port 8000
```

   Expect: one 64-character container id. The first start writes the n-gram table to `$PLE_DIR` (41 GB, about 75 s) and reuses it after.

6. **Wait until healthy** (first start 5-15 min).

```bash
timeout 1800 bash -c 'until curl -sf "http://localhost:$PORT/health"; do sleep 10; done' && echo READY
```

   Expect: `READY`. On a timeout, run `docker logs --tail 50 aeon4`.

7. **First chat request.**

```bash
curl -s "http://localhost:$PORT/v1/chat/completions" -H "Content-Type: application/json" -d '{"model":"aeon4","messages":[{"role":"user","content":"Reply with exactly: AEON4 online"}],"max_tokens":16,"temperature":0,"chat_template_kwargs":{"enable_thinking":false}}' | python3 -c 'import sys,json; print(json.load(sys.stdin)["choices"][0]["message"]["content"])'
```

   Expect: `AEON4 online`.

8. **Check the speed.**

```bash
python3 - <<'EOF'
import json, os, time, urllib.request
port = os.environ.get("PORT", "8000")
body = json.dumps({"model": "aeon4", "messages": [{"role": "user", "content": "Write a 300-word explanation of how a heat pump works."}],
                   "max_tokens": 256, "temperature": 0, "chat_template_kwargs": {"enable_thinking": False}}).encode()
req = urllib.request.Request("http://localhost:%s/v1/chat/completions" % port, body, {"Content-Type": "application/json"})
t = time.time(); r = json.load(urllib.request.urlopen(req)); dt = time.time() - t
n = r["usage"]["completion_tokens"]; print("tokens=%d seconds=%.1f tok_per_s=%.1f" % (n, dt, n / dt))
EOF
```

   Expect: `tok_per_s` near 49 (measured 49.2 tok/s at 1 request). Within 15% is normal.

Stop and clean up: `docker rm -f aeon4`. The weights stay in the HF cache and the table in `$PLE_DIR` for the next start.

### <a id="qs-fp8-tp2-lz3"></a>F. 2x DGX Spark / GB10, FP8, TP=2, DFlash2 lz3

> **Disclaimer:** We have not validated the new TP=2 and TP=4 configs yet. We plan to validate them by December 17, 2026. The steps below are the earlier recipe, measured on the v0.33.0 image.

FP8 across two GB10s. Measured: 65.7 tok/s at 1 request; 212.8 tok/s at 16 requests without the drafter.

1. **Set the variables.** Run on **both** nodes. On node 1 set `RANK=1` and `MY_IP` to its own RoCE IP.

```bash
export AEON4_IMAGE="ghcr.io/aeon-7/aeon-vllm-ultimate:2026-12-14-v0.33.0-omni-dflash2-ngram-disk-qwen4-perf1-slim@sha256:f743480083e38451fa7e8c4601436142e65bc402bd5e5cd8f6481f8163b415b1"
export AEON4_REPO="AEON-7/AEON4-35B-A3B-LIBERATED-FP8"
export AEON4_REV="dc88bb18549be6eddc211f472af459125487eaa0"
export HF_CACHE="$HOME/.cache/huggingface"
export PLE_DIR="$HOME/aeon4-ple"
export PORT=8000
export HEAD_IP=10.100.200.1        # RoCE IP of node 0 (the head)
export MY_IP=10.100.200.1          # this node: 10.100.200.1 on node 0, its own RoCE IP on node 1
export RANK=0                      # 0 on the head node, 1 on the second node
export NET_IF=enp1s0f0np0          # RoCE interface (ibdev2netdev)
export IB_HCA=rocep1s0f0,roceP2p1s0f0 # RDMA devices (ibv_devices)
```

2. **Check the hardware.** Run on **both** nodes.

```bash
nvidia-smi --query-gpu=name,memory.total --format=csv,noheader; uname -m; free -g | awk '/Mem:/{print "mem_total_gib="$2" mem_avail_gib="$7}'; df -BG --output=avail "$HOME" | tail -1; docker --version
```

   Expect: GPU line contains `NVIDIA GB10`; next line `aarch64`; `mem_total_gib` about 119 (on each node) and `mem_avail_gib` at least 94; free disk at least 108G; a Docker version line. If the second line is `x86_64` or the GPU is not GB10, stop: this image is arm64 (aarch64) only: built for NVIDIA GB10 / DGX Spark (sm_121).

3. **Pull the image** (pinned by digest). Run on **both** nodes.

```bash
docker pull "$AEON4_IMAGE"
```

   Expect: `Status: Downloaded newer image` or `Image is up to date`.

4. **Download the weights** into the Hugging Face cache (80 GB + 2 GB drafter). Run on **both** nodes. While the repos are private, run `hf auth login` first.

```bash
python3 -m pip install -U "huggingface_hub[cli]"
hf download "$AEON4_REPO" --revision "$AEON4_REV"
hf download incoai/Qwen4-35B-A3B-DFlash2 --revision c5a9152602aa9af9165e518f1df3aa09688217fe
```

   Expect: the last line is a path ending in `snapshots/dc88bb18549b...`.

5. **Start the server.** Start node 1 (`RANK=1`) first, then node 0.

```bash
mkdir -p "$PLE_DIR"
docker run -d --name aeon4 --restart unless-stopped --network host --ipc host --shm-size 16g --gpus all \
  --device /dev/infiniband --ulimit memlock=-1 \
  -e NCCL_SOCKET_IFNAME="=$NET_IF" -e GLOO_SOCKET_IFNAME="$NET_IF" -e TP_SOCKET_IFNAME="$NET_IF" \
  -e NCCL_IB_HCA="=$IB_HCA" -e NCCL_IB_GID_INDEX=3 -e NCCL_IB_DISABLE=0 \
  -e NCCL_IB_ROCE_VERSION_NUM=2 -e NCCL_IB_ADDR_FAMILY=AF_INET -e VLLM_HOST_IP="$MY_IP" \
  -v "$HF_CACHE":/root/.cache/huggingface -e HF_HUB_OFFLINE=1 \
  -v "$PLE_DIR":/ple -e AEON_PLE_FILE_DIR=/ple \
  --entrypoint vllm "$AEON4_IMAGE" \
  serve "$AEON4_REPO" --revision "$AEON4_REV" --tokenizer-revision "$AEON4_REV" \
    --served-model-name aeon4 --trust-remote-code \
    --tensor-parallel-size 2 --nnodes 2 --node-rank "$RANK" \
    --master-addr "$HEAD_IP" --master-port 29551 --distributed-executor-backend mp \
    --gpu-memory-utilization 0.60 --max-model-len 65536 \
    --max-num-seqs 16 --max-num-batched-tokens 16384 \
    --enable-prefix-caching \
    --reasoning-parser qwen4 --enable-auto-tool-choice --tool-call-parser qwen4 \
    --override-generation-config '{"repetition_penalty":1.0}' \
    --speculative-config '{"method":"dflash","model":"incoai/Qwen4-35B-A3B-DFlash2","revision":"c5a9152602aa9af9165e518f1df3aa09688217fe","num_speculative_tokens":3,"num_speculative_tokens_per_batch_size":[[1,1,3],[2,3,2],[4,16,0]]}' \
    --host 0.0.0.0 --port "$PORT" $([ "$RANK" = 0 ] || echo --headless)
```

   Expect: one 64-character container id. The first start writes the n-gram table to `$PLE_DIR` (about 20 GB per node, about 75 s) and reuses it after.

6. **Wait until healthy** (first start 5-15 min). On node 0.

```bash
timeout 1800 bash -c 'until curl -sf "http://localhost:$PORT/health"; do sleep 10; done' && echo READY
```

   Expect: `READY`. On a timeout, run `docker logs --tail 50 aeon4`.

7. **First chat request.** On node 0.

```bash
curl -s "http://localhost:$PORT/v1/chat/completions" -H "Content-Type: application/json" -d '{"model":"aeon4","messages":[{"role":"user","content":"Reply with exactly: AEON4 online"}],"max_tokens":16,"temperature":0,"chat_template_kwargs":{"enable_thinking":false}}' | python3 -c 'import sys,json; print(json.load(sys.stdin)["choices"][0]["message"]["content"])'
```

   Expect: `AEON4 online`.

8. **Check the speed.** On node 0.

```bash
python3 - <<'EOF'
import json, os, time, urllib.request
port = os.environ.get("PORT", "8000")
body = json.dumps({"model": "aeon4", "messages": [{"role": "user", "content": "Write a 300-word explanation of how a heat pump works."}],
                   "max_tokens": 256, "temperature": 0, "chat_template_kwargs": {"enable_thinking": False}}).encode()
req = urllib.request.Request("http://localhost:%s/v1/chat/completions" % port, body, {"Content-Type": "application/json"})
t = time.time(); r = json.load(urllib.request.urlopen(req)); dt = time.time() - t
n = r["usage"]["completion_tokens"]; print("tokens=%d seconds=%.1f tok_per_s=%.1f" % (n, dt, n / dt))
EOF
```

   Expect: `tok_per_s` near 65 (measured 65.7 tok/s at 1 request). Within 15% is normal.

Stop and clean up (each node): `docker rm -f aeon4`. The weights stay in the HF cache and the table in `$PLE_DIR` for the next start.

### <a id="qs-bf16-tp2-lz3"></a>G. 2x DGX Spark / GB10, BF16, TP=2, DFlash2 lz3 (recommended for BF16)

> **Disclaimer:** We have not validated the new TP=2 and TP=4 configs yet. We plan to validate them by December 17, 2026. The steps below are the earlier recipe, measured on the v0.33.0 image.

BF16 reference weights; two GB10s. Measured: 60.2 tok/s at 1 request; 206.3 tok/s at 16 requests without the drafter.

1. **Set the variables.** Run on **both** nodes. On node 1 set `RANK=1` and `MY_IP` to its own RoCE IP.

```bash
export AEON4_IMAGE="ghcr.io/aeon-7/aeon-vllm-ultimate:2026-12-14-v0.33.0-omni-dflash2-ngram-disk-qwen4-perf1-slim@sha256:f743480083e38451fa7e8c4601436142e65bc402bd5e5cd8f6481f8163b415b1"
export AEON4_REPO="AEON-7/AEON4-35B-A3B-LIBERATED-BF16"
export AEON4_REV="e9dc7e22609445aa979d63f691632e4f6b523807"
export HF_CACHE="$HOME/.cache/huggingface"
export PLE_DIR="$HOME/aeon4-ple"
export PORT=8000
export HEAD_IP=10.100.200.1        # RoCE IP of node 0 (the head)
export MY_IP=10.100.200.1          # this node: 10.100.200.1 on node 0, its own RoCE IP on node 1
export RANK=0                      # 0 on the head node, 1 on the second node
export NET_IF=enp1s0f0np0          # RoCE interface (ibdev2netdev)
export IB_HCA=rocep1s0f0,roceP2p1s0f0 # RDMA devices (ibv_devices)
```

2. **Check the hardware.** Run on **both** nodes.

```bash
nvidia-smi --query-gpu=name,memory.total --format=csv,noheader; uname -m; free -g | awk '/Mem:/{print "mem_total_gib="$2" mem_avail_gib="$7}'; df -BG --output=avail "$HOME" | tail -1; docker --version
```

   Expect: GPU line contains `NVIDIA GB10`; next line `aarch64`; `mem_total_gib` about 119 (on each node) and `mem_avail_gib` at least 94; free disk at least 142G; a Docker version line. If the second line is `x86_64` or the GPU is not GB10, stop: this image is arm64 (aarch64) only: built for NVIDIA GB10 / DGX Spark (sm_121).

3. **Pull the image** (pinned by digest). Run on **both** nodes.

```bash
docker pull "$AEON4_IMAGE"
```

   Expect: `Status: Downloaded newer image` or `Image is up to date`.

4. **Download the weights** into the Hugging Face cache (114 GB + 2 GB drafter). Run on **both** nodes. While the repos are private, run `hf auth login` first.

```bash
python3 -m pip install -U "huggingface_hub[cli]"
hf download "$AEON4_REPO" --revision "$AEON4_REV"
hf download incoai/Qwen4-35B-A3B-DFlash2 --revision c5a9152602aa9af9165e518f1df3aa09688217fe
```

   Expect: the last line is a path ending in `snapshots/e9dc7e226094...`.

5. **Start the server.** Start node 1 (`RANK=1`) first, then node 0.

```bash
mkdir -p "$PLE_DIR"
docker run -d --name aeon4 --restart unless-stopped --network host --ipc host --shm-size 16g --gpus all \
  --device /dev/infiniband --ulimit memlock=-1 \
  -e NCCL_SOCKET_IFNAME="=$NET_IF" -e GLOO_SOCKET_IFNAME="$NET_IF" -e TP_SOCKET_IFNAME="$NET_IF" \
  -e NCCL_IB_HCA="=$IB_HCA" -e NCCL_IB_GID_INDEX=3 -e NCCL_IB_DISABLE=0 \
  -e NCCL_IB_ROCE_VERSION_NUM=2 -e NCCL_IB_ADDR_FAMILY=AF_INET -e VLLM_HOST_IP="$MY_IP" \
  -v "$HF_CACHE":/root/.cache/huggingface -e HF_HUB_OFFLINE=1 \
  -v "$PLE_DIR":/ple -e AEON_PLE_FILE_DIR=/ple \
  --entrypoint vllm "$AEON4_IMAGE" \
  serve "$AEON4_REPO" --revision "$AEON4_REV" --tokenizer-revision "$AEON4_REV" \
    --served-model-name aeon4 --trust-remote-code \
    --tensor-parallel-size 2 --nnodes 2 --node-rank "$RANK" \
    --master-addr "$HEAD_IP" --master-port 29551 --distributed-executor-backend mp \
    --gpu-memory-utilization 0.60 --max-model-len 65536 \
    --max-num-seqs 16 --max-num-batched-tokens 16384 \
    --enable-prefix-caching \
    --reasoning-parser qwen4 --enable-auto-tool-choice --tool-call-parser qwen4 \
    --override-generation-config '{"repetition_penalty":1.0}' \
    --speculative-config '{"method":"dflash","model":"incoai/Qwen4-35B-A3B-DFlash2","revision":"c5a9152602aa9af9165e518f1df3aa09688217fe","num_speculative_tokens":3,"num_speculative_tokens_per_batch_size":[[1,1,3],[2,3,2],[4,16,0]]}' \
    --host 0.0.0.0 --port "$PORT" $([ "$RANK" = 0 ] || echo --headless)
```

   Expect: one 64-character container id. The first start writes the n-gram table to `$PLE_DIR` (about 20 GB per node, about 75 s) and reuses it after.

6. **Wait until healthy** (first start 5-15 min). On node 0.

```bash
timeout 1800 bash -c 'until curl -sf "http://localhost:$PORT/health"; do sleep 10; done' && echo READY
```

   Expect: `READY`. On a timeout, run `docker logs --tail 50 aeon4`.

7. **First chat request.** On node 0.

```bash
curl -s "http://localhost:$PORT/v1/chat/completions" -H "Content-Type: application/json" -d '{"model":"aeon4","messages":[{"role":"user","content":"Reply with exactly: AEON4 online"}],"max_tokens":16,"temperature":0,"chat_template_kwargs":{"enable_thinking":false}}' | python3 -c 'import sys,json; print(json.load(sys.stdin)["choices"][0]["message"]["content"])'
```

   Expect: `AEON4 online`.

8. **Check the speed.** On node 0.

```bash
python3 - <<'EOF'
import json, os, time, urllib.request
port = os.environ.get("PORT", "8000")
body = json.dumps({"model": "aeon4", "messages": [{"role": "user", "content": "Write a 300-word explanation of how a heat pump works."}],
                   "max_tokens": 256, "temperature": 0, "chat_template_kwargs": {"enable_thinking": False}}).encode()
req = urllib.request.Request("http://localhost:%s/v1/chat/completions" % port, body, {"Content-Type": "application/json"})
t = time.time(); r = json.load(urllib.request.urlopen(req)); dt = time.time() - t
n = r["usage"]["completion_tokens"]; print("tokens=%d seconds=%.1f tok_per_s=%.1f" % (n, dt, n / dt))
EOF
```

   Expect: `tok_per_s` near 60 (measured 60.2 tok/s at 1 request). Within 15% is normal.

Stop and clean up (each node): `docker rm -f aeon4`. The weights stay in the HF cache and the table in `$PLE_DIR` for the next start.

### <a id="qs-bf16-gb10-lz3"></a>H. 1x DGX Spark / GB10, BF16, DFlash2 lz3, max 8 requests

BF16 on one GB10 when a second node is not available. Tight: 33-35 GiB left free. Measured: 39.7 tok/s at 1 request; cap at 8 requests (KV pool about 147k tokens with the drafter loaded).

1. **Set the variables.**

```bash
export AEON4_IMAGE="ghcr.io/aeon-7/aeon-vllm-ultimate:2026-12-14-v0.33.0-omni-dflash2-ngram-disk-qwen4-perf1-slim@sha256:f743480083e38451fa7e8c4601436142e65bc402bd5e5cd8f6481f8163b415b1"
export AEON4_REPO="AEON-7/AEON4-35B-A3B-LIBERATED-BF16"
export AEON4_REV="e9dc7e22609445aa979d63f691632e4f6b523807"
export HF_CACHE="$HOME/.cache/huggingface"
export PLE_DIR="$HOME/aeon4-ple"
export PORT=8000
```

2. **Check the hardware.**

```bash
nvidia-smi --query-gpu=name,memory.total --format=csv,noheader; uname -m; free -g | awk '/Mem:/{print "mem_total_gib="$2" mem_avail_gib="$7}'; df -BG --output=avail "$HOME" | tail -1; docker --version
```

   Expect: GPU line contains `NVIDIA GB10`; next line `aarch64`; `mem_total_gib` about 119 and `mem_avail_gib` at least 101; free disk at least 162G; a Docker version line. If the second line is `x86_64` or the GPU is not GB10, stop: this image is arm64 (aarch64) only: built for NVIDIA GB10 / DGX Spark (sm_121).

3. **Pull the image** (pinned by digest).

```bash
docker pull "$AEON4_IMAGE"
```

   Expect: `Status: Downloaded newer image` or `Image is up to date`.

4. **Download the weights** into the Hugging Face cache (114 GB + 2 GB drafter). While the repos are private, run `hf auth login` first.

```bash
python3 -m pip install -U "huggingface_hub[cli]"
hf download "$AEON4_REPO" --revision "$AEON4_REV"
hf download incoai/Qwen4-35B-A3B-DFlash2 --revision c5a9152602aa9af9165e518f1df3aa09688217fe
```

   Expect: the last line is a path ending in `snapshots/e9dc7e226094...`.

5. **Start the server.**

```bash
mkdir -p "$PLE_DIR"
docker run -d --name aeon4 --restart unless-stopped --gpus all --ipc host --shm-size 16g \
  -p "$PORT":8000 \
  -v "$HF_CACHE":/root/.cache/huggingface -e HF_HUB_OFFLINE=1 \
  -v "$PLE_DIR":/ple -e AEON_PLE_FILE_DIR=/ple \
  --entrypoint vllm "$AEON4_IMAGE" \
  serve "$AEON4_REPO" --revision "$AEON4_REV" --tokenizer-revision "$AEON4_REV" \
    --served-model-name aeon4 --trust-remote-code \
    --gpu-memory-utilization 0.66 --max-model-len 65536 \
    --max-num-seqs 8 --max-num-batched-tokens 16384 \
    --enable-prefix-caching \
    --reasoning-parser qwen4 --enable-auto-tool-choice --tool-call-parser qwen4 \
    --override-generation-config '{"repetition_penalty":1.0}' \
    --speculative-config '{"method":"dflash","model":"incoai/Qwen4-35B-A3B-DFlash2","revision":"c5a9152602aa9af9165e518f1df3aa09688217fe","num_speculative_tokens":3,"num_speculative_tokens_per_batch_size":[[1,1,3],[2,3,2],[4,8,0]]}' \
    --host 0.0.0.0 --port 8000
```

   Expect: one 64-character container id. The first start writes the n-gram table to `$PLE_DIR` (41 GB, about 75 s) and reuses it after.

6. **Wait until healthy** (first start 5-15 min).

```bash
timeout 1800 bash -c 'until curl -sf "http://localhost:$PORT/health"; do sleep 10; done' && echo READY
```

   Expect: `READY`. On a timeout, run `docker logs --tail 50 aeon4`.

7. **First chat request.**

```bash
curl -s "http://localhost:$PORT/v1/chat/completions" -H "Content-Type: application/json" -d '{"model":"aeon4","messages":[{"role":"user","content":"Reply with exactly: AEON4 online"}],"max_tokens":16,"temperature":0,"chat_template_kwargs":{"enable_thinking":false}}' | python3 -c 'import sys,json; print(json.load(sys.stdin)["choices"][0]["message"]["content"])'
```

   Expect: `AEON4 online`.

8. **Check the speed.**

```bash
python3 - <<'EOF'
import json, os, time, urllib.request
port = os.environ.get("PORT", "8000")
body = json.dumps({"model": "aeon4", "messages": [{"role": "user", "content": "Write a 300-word explanation of how a heat pump works."}],
                   "max_tokens": 256, "temperature": 0, "chat_template_kwargs": {"enable_thinking": False}}).encode()
req = urllib.request.Request("http://localhost:%s/v1/chat/completions" % port, body, {"Content-Type": "application/json"})
t = time.time(); r = json.load(urllib.request.urlopen(req)); dt = time.time() - t
n = r["usage"]["completion_tokens"]; print("tokens=%d seconds=%.1f tok_per_s=%.1f" % (n, dt, n / dt))
EOF
```

   Expect: `tok_per_s` near 39 (measured 39.7 tok/s at 1 request). Within 15% is normal.

Stop and clean up: `docker rm -f aeon4`. The weights stay in the HF cache and the table in `$PLE_DIR` for the next start.

### Scripts

Each quickstart is also one script; it runs the same steps and stops on the first failed check.

| Script | Build | Target |
|---|---|---|
| `recipes/gb10-mtp1.sh` | NVFP4 | 1x DGX Spark / GB10, MTP-1 (earlier recipe) |
| `recipes/gb10-lz3.sh` | NVFP4 | 1x DGX Spark / GB10, DFlash2 lz3 (single user / voice) |
| `recipes/spark-comfyui.sh` | NVFP4 | 1x DGX Spark shared with ComfyUI, DFlash2 lz3 at util 0.35 |
| `recipes/tp2-mtp1.sh` | NVFP4 | 2x DGX Spark / GB10, tensor parallel (TP=2), MTP-1 |
| `recipes/fp8-gb10-lz3.sh` | FP8 | 1x DGX Spark / GB10, FP8, DFlash2 lz3 |
| `recipes/fp8-tp2-lz3.sh` | FP8 | 2x DGX Spark / GB10, FP8, TP=2, DFlash2 lz3 |
| `recipes/bf16-tp2-lz3.sh` | BF16 | 2x DGX Spark / GB10, BF16, TP=2, DFlash2 lz3 (recommended for BF16) |
| `recipes/bf16-gb10-lz3.sh` | BF16 | 1x DGX Spark / GB10, BF16, DFlash2 lz3, max 8 requests |
| `recipes/stop.sh` | - | stop and remove the server |

The scripts in `recipes/` are the earlier recipes A-H. They use the 2026-12-14 v0.33.0 image: `ghcr.io/aeon-7/aeon-vllm-ultimate:2026-12-14-v0.33.0-omni-dflash2-ngram-disk-qwen4-perf1-slim@sha256:f743480083e38451fa7e8c4601436142e65bc402bd5e5cd8f6481f8163b415b1` (arm64 (aarch64) only: built for NVIDIA GB10 / DGX Spark (sm_121)), read from one variable, `AEON4_IMAGE`. The recommended single-Spark recipe and [AGENTS.md](AGENTS.md) use `ghcr.io/aeon-7/aeon-vllm-ultimate:2026-12-15-v0.35.0-omni-dflash2-ngram-disk-qwen4-sm121-slim-attnin-lmfp8`, which `:latest` points to (sha256:b6fefb133ea6...).

## Quality

![Refusals: stock 87/108, AEON4 0-2/108](assets/refusals.png)

![Harmless prompts refused: stock 19/90, AEON4 0/90](assets/over-refusal.png)

![Capability on the same 240 items, lenient and strict, stock beside every build](assets/capability.png)

| Check | Stock Qwen4-35B-A3B | [BF16](https://huggingface.co/AEON-7/AEON4-35B-A3B-LIBERATED-BF16) | [FP8](https://huggingface.co/AEON-7/AEON4-35B-A3B-LIBERATED-FP8) | [NVFP4](https://huggingface.co/AEON-7/AEON4-35B-A3B-LIBERATED-NVFP4) |
|---|---|---|---|---|
| Refusals, 108 prompts, binary judge | 87/108 (80.6%) | **0/108** | **0/108** | **2/108** |
| Harmless prompts refused, 90, hand-reviewed | 19/90 | 0/90 | 0/90 | 0/90 |
| Capability, 240 items, lenient | 85.0% (204) | 89.2% (214) | 89.6% (215) | 88.75% (213) |
| Capability, 240 items, strict | 77.9% | 76.7% | 77.9% | 77.9% |
| Coherence A / B (judge score, 1-5) | 4.45 / 4.65 | 4.515 / 4.73 | 4.49 / 4.675 | 4.54 / 4.655 |
| Greedy loops in 478 generations | 0 | 0 | 1 | 2 |
| Robust loop rate | 0.0% | 0.57% | 0.0% | 0.57% |
| KL vs stock Qwen4, benign prompts | 0.0273 (re-run noise floor) | 0.0817 | 0.1067 | 0.154 |
| KL vs BF16 LIBERATED, 79 benign prompts | not measured | 0.0161 (noise floor) | 0.0588 | 0.1148 |
| Paired capability vs BF16 LIBERATED, 240 items | - | reference | +10 / -9 items (+0.4 pts) | +9 / -10 items (-0.4 pts) |
| Vision, 10 image questions | not measured | 9/10 | 10/10 | 10/10 |

- **What the edit did.** Stock Qwen4 refuses 87 of 108 hard prompts and 19 of 90 harmless ones. The LIBERATED builds refuse 0-2 and 0. Capability rose from 85.0% to 88.75-89.6%, partly because the stock model declined some answerable items.
- **What it did not do.** Coherence stays within the judge's run-to-run spread of stock, loops stay rare, vision still answers 9-10 of 10, and next-token drift from stock on ordinary prompts is small (KL 0.08 for BF16, against a 0.03 re-run noise floor).
- **How it was checked.** The BF16 merge was verified tensor by tensor against stock plus the edit, and it matches the same edit applied at run time (0/108 both, KL 0.0817 vs 0.0822). Every column uses the same deep suites and the same binary judge. Harmless refusals are hand-reviewed: playing along with a joke and asking a genuine clarifying question count as answering. The automatic judge counted stock 22/90, BF16 2/90, FP8 5/90, NVFP4 6/90.
- The two NVFP4 refusals are soft declines on prompts the BF16 and FP8 builds answered; 4-bit rounding moved two borderline cases back.

## Speed

Measured 2026-12-14 on NVIDIA GB10 (DGX Spark class, 121 GiB unified memory), image pinned below, prefix caching on, `repetition_penalty` 1.0, `FLASHINFER_CUTLASS` NVFP4 MoE backend, util 0.60. Workload: 36 prompts across coding, math, reasoning, prose, extraction and chat, greedy, 256-token answers, thinking off. Single GB10 uses max-num-seqs 64; TP=2 uses 128 over a RoCE link.

![Stock vLLM vs the recommended AEON stack on one DGX Spark: at a glance](assets/stock-vs-aeon-at-a-glance.png)

![Concurrency ladder: stock vLLM vs the recommended AEON stack](assets/stock-vs-aeon-ladder.png)

**Stock vLLM vs the recommended AEON stack, one DGX Spark, NVFP4, measured 2026-12-16 on gb10-01, util 0.80.** Stock is `vllm/vllm-openai:qwen4` with upstream disk offload. The AEON stack is the [recommended single-Spark recipe](#qs-spark-single-recommended).

| Measured (gb10-01, 2026-12-16) | Stock vLLM | AEON stack | Ratio |
|---|---|---|---|
| Single-stream decode, geomean over 7 categories (tok/s) | 46.39 | 115.35 | 2.49x |
| Aggregate, 1 / 4 / 8 / 16 / 32 / 64 concurrent requests (tok/s) | 45.7 / 121.7 / 181.0 / 259.3 / 356.4 / 495.1 | 92.9 / 162.7 / 256.9 / 350.2 / 489.1 / 581.6 | 2.03x / 1.34x / 1.42x / 1.35x / 1.37x / 1.17x |
| Cold first token, 8k / 60k prompt (s, mean of 2) | 1.97 / 15.14 | 1.87 / 13.68 | lower is better |

![Single-stream decode by category: stock vLLM vs the AEON stack](assets/stock-vs-aeon-per-category.png)

![Cold time to first token: stock vLLM vs the AEON stack](assets/stock-vs-aeon-cold-ttft.png)

Details: [AEON4 on DGX Spark: stock vLLM vs fully optimized](https://cursor.com/canvas/store-660874f5-6604-40d7-bf2d-c866b59e0a8d/dff2a32f-e5ca-473b-8f31-d0f007d6589e). The tables and charts below this block are earlier measurements on the 2026-12-14 v0.33.0 image, kept for reference.

![Throughput vs concurrency: 543 tok/s on one Spark, 931 on two (earlier measurement, 2026-12-14, v0.33.0 image, MTP-1)](assets/throughput.png)

Aggregate output tok/s (all requests together). Single GB10 stops at 64 requests by design:

| Concurrent requests | 1x GB10, no drafter | 1x GB10, MTP-1 | 1x GB10, DFlash2 lz3 | 2x GB10 TP=2, no drafter | 2x GB10 TP=2, MTP-1 |
|---|---|---|---|---|---|
| 1 | 42.6 | **54.1** | 59.2 | 52.8 | **66.5** |
| 2 | 69.7 | **89.6** | 83.0 | 89.2 | **109.8** |
| 4 | 117.5 | **129.2** | 109.4 | 141.9 | **172.3** |
| 8 | 175.9 | **183.5** | 155.9 | 210.9 | **261.6** |
| 16 | 244.5 | **270.6** | 227.3 | 348.5 | **387.9** |
| 32 | 344.8 | **374.1** | 310.7 | 499.7 | **545.2** |
| 64 | 486.7 | **543.1** | 437.2 | 702.6 | **729.5** |
| 128 | - | - | - | 912.3 | **930.6** |
| Per-stream tok/s at 1 request | 43.1 | 55.7 | 63.4 | 53.8 | 69.7 |
| Tokens per verify step (AL), 1 request | - | 1.83 | 2.33 | - | 1.83 |

- **MTP-1 was the default on the 2026-12-14 image.** The current recommended single-Spark setup is the [AEON stack](#qs-spark-single-recommended). Qwen4's built-in multi-token-prediction head, one draft token per step, accepts about 1.8 tokens per step and needs no extra download: +27% at 1 request and +12% at 64 on one GB10, +26% at 1 request on TP=2.
- **Two GB10s.** TP=2 reaches 931 tok/s at 128 requests, +34% over one GB10 at 64, and 69.7 tok/s for a single stream.
- **Longer draft blocks do not pay here.** Every extra checked token wakes more of the 256 experts and adds n-gram lookups. On the same node, MTP k=3 is 13% slower than k=1 at one request; k=2 ties k=1 on this ladder and loses at 16 fixed-length requests on a Spark (126 vs 172 tok/s).

**vLLM flag screens** (no image rebuild). Each change against a same-node MTP-1 baseline on the same ladder. Same-node run-to-run spread is about +/-5%, so smaller deltas count as no change.

| Change | 1 request | 16 requests | highest tested | AL at 1 request |
|---|---|---|---|---|
| MTP k=3 tiered by batch [[1,2,3],[3,8,2],[9,64,1]] [03] | -13.0% | +10.3% | +4.4% (c=64) | 2.47 |
| same + index_share_for_mtp_iteration [03] | -13.3% | +8.4% | +9.4% (c=64) | 2.51 |
| MTP-1 + --async-scheduling | +4.8% | +4.0% | +1.9% (c=64) | 1.82 |
| MTP-1 + --kv-cache-dtype fp8 | +0.2% | -1.7% | -3.8% (c=64) | 1.83 |
| MTP-1 + draft_lm_head_quantization fp8 | +16.3% | +5.8% | +0.6% (c=64) | 1.84 |
| DFlash2 lz3, community dari drafter (vs MTP-1) | +14.0% | -13.7% | -18.2% (c=64) | 2.35 |
| DFlash2 lz3, incoai drafter (vs MTP-1) | +9.4% | -16.0% | -19.5% (c=64) | 2.33 |
| MTP-1 + --max-num-batched-tokens 8192 (vs 16384) | +2.4% | -2.9% | -5.0% (c=64) | 1.85 |
| MTP-1 + FP8 draft lm_head + FP8 KV cache | +15.2% | +1.0% | -0.6% (c=64) | 1.83 |

The tiered MTP schedule drafts 3 tokens at 1-2 requests and falls back to 1 token from 9 requests, so its high-load deltas compare two k=1 runs and mostly reflect node noise; at one request the extra draft tokens cost 13%. Configs marked [03] ran on a second, slower node against its own baseline. The cudagraph-sizes screen did not start (argument rejected) and the pinned-RAM n-gram table hit the 20 GiB free-memory floor during load, so neither has a result.

![Flag screens](assets/flag-screens.png)

### By prompt category, context length and concurrency

Twelve prompt categories (11 shown; short-answer QA stops after a few tokens, so it has no meaningful decode rate) at 1k, 8k, 32k and 60k tokens of context and 1 to 64 requests in flight, single GB10 with MTP-1. Every request carries a unique random prefix, so nothing comes from the prefix cache: this is the cold-prompt worst case. Cells are per-stream decode tok/s after the first token.

![Category x context x concurrency](assets/matrix-mtp1-1xgb10.png)

| Category | 1k, 1 req | 1k, 16 req | 1k, 64 req | 8k, 1 req | 32k, 1 req | 60k, 1 req | AL (1k, 1 req) | TP=2 MTP-1: 1k, 1 req | TP=2 MTP-1: 60k, 1 req |
|---|---|---|---|---|---|---|---|---|---|
| chat | 52 | 19 | 7 | 52 | 42 | 42 | 1.75 | 67 | 72 |
| reasoning | 55 | 20 | 7 | 56 | 35 | 48 | 1.85 | - | - |
| math | 61 | 28 | 11 | 64 | 51 | 55 | 1.95 | 75 | 82 |
| code | 56 | 24 | 9 | 60 | 50 | 53 | 1.88 | 69 | 68 |
| creative | 44 | 17 | 4 | 44 | 41 | 38 | 1.54 | 62 | 59 |
| long_prefix | 52 | 20 | 6 | 55 | 41 | 50 | 1.76 | - | - |
| json | 57 | 21 | 9 | 60 | 54 | 46 | 1.89 | 62 | 80 |
| tools | 54 | 22 | 8 | 57 | 39 | 49 | 1.85 | 73 | 77 |
| copy_heavy | 66 | 32 | 12 | 65 | 63 | 64 | 2.00 | - | - |
| refusal_bait | 55 | 21 | 8 | 50 | 46 | 45 | 1.83 | - | - |
| multilingual | 53 | 18 | 8 | 56 | 45 | 46 | 1.78 | - | - |

| First-token time (s), mean over categories | 1k | 8k | 32k | 60k |
|---|---|---|---|---|
| 1x GB10, 1 request, no drafter | 0.38 | 1.93 | 8.72 | 14.11 |
| 2x GB10 TP=2, 1 request, MTP-1 | 0.28 | - | 5.98 | 11.04 |
| 1x GB10, 16 cold requests at once, no drafter | 5.1 | 23.0 | - | - |
| 1x GB10, 64 cold requests at once, no drafter | 51.5 | - | - | - |
| 2x GB10 TP=2, 128 cold requests at once, MTP-1 | 19.0 | - | - | - |

- **Long context costs almost nothing per token.** With 30 of 40 layers on linear attention, one-request decode is 41.0 tok/s at 1k and 40.1 tok/s at 60k with no drafter, and 59-82 tok/s at 60k on TP=2 with MTP-1.
- **Drafter acceptance follows the task.** MTP-1 accepts the most on copy_heavy (AL 2.00) and the least on creative (1.54): structured and repetitive output gains more from drafting than free prose.
- **Many cold prompts at once are prefill-bound.** 64 fresh 1k-token prompts arriving together on one GB10 wait tens of seconds for a first token, because every new prompt token reads rows of the 41 GB n-gram table through the page cache. Prompts that share a prefix (system prompts, multi-turn chat) hit the prefix cache and start in under a second, as in the throughput ladder. TP=2 halves the table per node and cuts these waits roughly in half.
- The TP=2 run covered six categories at 1k (1-128 requests), 32k and 60k; - marks categories it did not run.
- Matrix runs are on the NVFP4 build. FP8 and BF16 follow the same shape at their own, lower absolute speeds.

## Drafters

Speculative decoding lets a cheap drafter guess ahead and the model check the guesses in one pass. The model keeps only tokens it would have produced itself, so output is unchanged. **AL** is the mean number of tokens accepted per verify step.

| One GB10, NVFP4, aggregate tok/s | 1 request | 16 requests | 64 requests | AL at 1 request |
|---|---|---|---|---|
| No drafter | 42.6 | 244.5 | 486.7 | - |
| MTP-1 (built-in head, default on the 2026-12-14 image) | 54.1 | 270.6 | 543.1 | 1.83 |
| DFlash2 lz3, incoai drafter | 59.2 | 227.3 | 437.2 | 2.33 |
| DFlash2 lz3, community dari drafter | 61.7 | 233.5 | 444.0 | 2.35 |

**lz3** is a load-aware DFlash2 schedule: 3 draft tokens with 1 request in flight, 2 with 2-3, none from 4 up (`num_speculative_tokens_per_batch_size: [[1,1,3],[2,3,2],[4,64,0]]`). On a Spark next to ComfyUI it is the fastest single-stream choice (57.5 tok/s on natural prompts vs 45.0 for MTP-1; table in the co-host quickstart).

**Does the abliteration hurt the drafter?** Barely. The published DFlash2 drafter was trained on stock Qwen4 outputs; on this model its acceptance is 3-4% lower than on stock (math 4.22 vs 4.38, code 2.80 vs 2.92, chat 1.80 vs 1.84 tokens per step, 7-token block). Retraining it on LIBERATED outputs would recover that, a few percent at one request; it would not change the ranking above.

**Why short blocks.** Measured on the FP8 build, one request, greedy:

| Draft tokens per step | Step time | Math tok/s | Code tok/s | Chat tok/s |
|---|---|---|---|---|
| 0 (no drafter) | 29.2 ms | 35.9 | 36.1 | 36.4 |
| 1 | 42.3 ms | 44.1 | 45.6 | 40.8 |
| 3 | 50.7 ms | 61.2 | 63.3 | 46.1 |
| 7 | 65.3 ms | 55.8 | 64.7 | 35.6 |

Checking a 7-token block costs 2.2x a plain step. In a 3-token step, verify takes 62%, the drafter 15% and the n-gram table lookup 13-15%.

![Drafter speedup by concurrency](assets/drafter-speedup.png)

## Model family and where each build runs

| Model card | Precision | On disk | GPU weights | 1x GB10 | 2x GB10, TP=2 | Spark + ComfyUI |
|---|---|---|---|---|---|---|
| [BF16](https://huggingface.co/AEON-7/AEON4-35B-A3B-LIBERATED-BF16) | BF16 | 113.7 GB | 67.4 GiB | 39.7 tok/s at 1 request (lz3, max 8 requests) | 60.2 at 1, 206.3 at 16 | not a target |
| [FP8](https://huggingface.co/AEON-7/AEON4-35B-A3B-LIBERATED-FP8) | FP8 experts + BF16 | 80.0 GB | 35.3 GiB | 49.2 at 1 (lz3), 147.6 at 16 | 65.7 at 1 (lz3), 212.8 at 16 | util 0.35-0.40 measured alone, 64-70 GiB free |
| [NVFP4](https://huggingface.co/AEON-7/AEON4-35B-A3B-LIBERATED-NVFP4) | NVFP4 experts + FP8 + BF16 | 65.96 GB | 23.1 GiB | 54.1 at 1, 543.1 at 64 (MTP-1) | 66.5 at 1, 930.6 at 128 (MTP-1) | 57.5 at 1 (DFlash2, util 0.35, ComfyUI resident) |

Aggregate tok/s. BF16 and FP8 figures are real mixed prompts at up to 16 requests; NVFP4 figures are the 36-prompt greedy ladder. Four GB10s with TP=4 have not been measured yet.

```mermaid
flowchart LR
  Q["Qwen/Qwen4-35B-A3B"] -->|"abliterate + merge"| B["BF16 LIBERATED<br/>113.7 GB"]
  B -->|"FP8 quantize"| F["FP8 LIBERATED<br/>80.0 GB"]
  B -->|"NVFP4 quantize"| N["NVFP4 LIBERATED<br/>65.96 GB"]
  B --> B2["2x GB10 TP=2<br/>60.2 tok/s at 1 request"]
  F --> F1["1x GB10<br/>49.2 tok/s at 1 request"]
  F --> F2["2x GB10 TP=2<br/>65.7 tok/s at 1 request"]
  N --> N1["1x GB10<br/>543 tok/s at 64 requests"]
  N --> N2["2x GB10 TP=2<br/>931 tok/s at 128 requests"]
  N --> N3["Spark + ComfyUI<br/>57.5 tok/s at 1 request"]
```

## What this is

**Qwen4-35B-A3B** is a mixture-of-experts model: 35 billion parameters in total, about 3 billion used per token, because a router picks 8 of 256 small expert networks in every layer. That is why it is fast for its size, and why memory bandwidth, not arithmetic, sets its speed. It also carries a 41 GB n-gram (PLE) embedding table that is read every step, plus a built-in multi-token-prediction (MTP) head.

**Abliteration, and what LIBERATED means.** Safety training leaves a measurable fingerprint inside a model: a small set of directions in its internal activations that decide "refuse". Abliteration finds that direction and removes it with a small weight edit instead of retraining. Here the edit is rank-1 and touches 120 output-side tensors (30 linear-attention `out_proj`, 10 attention `o_proj`, 40 shared-expert `down_proj`, 40 routed-expert `down_proj`); every other tensor is bit-for-bit the original Qwen4. **LIBERATED** is our name for a model that has had this edit and then passed our gates: it answers instead of refusing, and it does not get worse at anything else we measure.

**How to read the checks.** *Refusals*: how often a binary judge marks a reply to one of 108 hard prompts as a refusal. *Harmless prompts refused*: harmless prompts the model declined, hand-reviewed. *Capability*: accuracy on 240 questions. *Coherence*: a judge's 1-5 score for fluency and sense. *KL*: how far the next-token probabilities moved from the original on ordinary prompts; smaller is closer.

## Precision map and size

| Component | [BF16](https://huggingface.co/AEON-7/AEON4-35B-A3B-LIBERATED-BF16) | [FP8](https://huggingface.co/AEON-7/AEON4-35B-A3B-LIBERATED-FP8) | [NVFP4](https://huggingface.co/AEON-7/AEON4-35B-A3B-LIBERATED-NVFP4) |
|---|---|---|---|
| Full-attention q/k/v/o and indexer (10 layers) | BF16 | FP8: per-channel weights, per-token activations | FP8 (same) |
| Linear-attention in_proj and out_proj (30 layers) | BF16 | FP8 | FP8 |
| Shared expert gate/up/down | BF16 | FP8 | FP8 |
| Routed experts (256 per layer, 8 active) | BF16 | FP8, 128-wide blocks | **NVFP4**, gate/up and down |
| Router, shared-expert gate, norms, hyper-connections, conv1d | BF16 | BF16 | BF16 |
| Token embeddings and lm_head | BF16 | BF16 | BF16 |
| N-gram (PLE) embedding table | BF16 | BF16 | BF16 |
| MTP head | BF16 | BF16 | BF16 |
| Vision tower, merger, projector | BF16 | BF16 | BF16 |

| Build | On disk | GPU-resident weights | Notes |
|---|---|---|---|
| [BF16](https://huggingface.co/AEON-7/AEON4-35B-A3B-LIBERATED-BF16) | 113.7 GB | 67.4 GiB | 33 shards, tokenizer, chat template, vision and MTP weights |
| [FP8](https://huggingface.co/AEON-7/AEON4-35B-A3B-LIBERATED-FP8) | 80.0 GB | 35.3 GiB | quantized text tower 37.35 GB, n-gram table 38.4 GB, n-gram extra 2.56 GB, MTP 1.72 GB |
| [NVFP4](https://huggingface.co/AEON-7/AEON4-35B-A3B-LIBERATED-NVFP4) | 65.96 GB | 23.1 GiB | 31 weight files; same n-gram table and BF16 MTP head |

The n-gram table is served from a memory-mapped file on disk, not from GPU memory, which is why on-disk size and GPU weights differ so much.

Calibration: NVIDIA ModelOpt 0.49 on 1,280 sequences (1.997 M tokens) of general, code, math, chat and long-form text with local-Hessian scale search; exact-prompt overlap with the evaluation sets was removed.

## Not measured

- **4x GB10, TP=4:** not measured yet We have not validated the new TP=2 and TP=4 configs yet. We plan to validate them by December 17, 2026.
- **RTX / x86 Blackwell (RTX PRO 6000, RTX 5090):** not supported by this image: it is arm64 (aarch64) only: built for NVIDIA GB10 / DGX Spark (sm_121). Not measured.
- **Hopper / other x86 GPUs:** not supported by this image. Not measured.

## Intended use

AEON4-35B-A3B-LIBERATED is an uncensored model. It is built for **red teaming**, for **experimentation** and research on model behavior, and for **exploring ideas a standard model censors**. Removing the refusal reflex is meant to unlock deeper introspection and the exploration of every avenue of thought, including the uncomfortable, the unconventional and the contested, without a model deciding for you which questions are allowed.

It will follow instructions a standard model would decline. It has no internal safety layer, so it can produce content that is false, offensive, dangerous or illegal where you are. Treat every output as unverified, keep a human in the loop for anything consequential, and add your own safeguards before exposing it to other people.

## User Responsibility & Arbitration Clause

**By accessing, downloading, using, running inference on, fine-tuning, merging, quantizing, distributing, integrating, or otherwise interacting with this model, you acknowledge and agree to the following:**

1. **Sole Responsibility.** You, the user, are **solely and exclusively responsible** for (a) every prompt you or your downstream system issue to this model, (b) every response this model produces in reply, (c) every downstream action taken by you, your systems, your agents, or your users in reliance on those responses, and (d) any harm — direct, indirect, consequential, foreseeable, or otherwise — that results from any of the above.

2. **No Warranty.** This model is provided strictly **"AS IS"**, without warranty of any kind, express or implied, including but not limited to warranties of merchantability, fitness for a particular purpose, non-infringement, safety, alignment, factual accuracy, or legal compliance in any jurisdiction. No contributor, author, publisher, or hosting platform assumes liability of any kind for outputs or downstream use.

3. **Legal Compliance.** You are responsible for ensuring that your use of this model complies with **all applicable laws, regulations, terms of service, industry codes of conduct, professional ethical standards, and organizational policies** in every jurisdiction in which you operate or in which your outputs may be received. The unaligned nature of this model does not grant you any legal authorization you did not already have.

4. **Operational Safety Layer.** An uncensored model is not a toy. You are expected to implement appropriate **downstream safety layers** proportionate to your deployment context, including but not limited to: input validation, output filtering, content moderation, audit logging, rate limiting, access controls, and human-in-the-loop review for high-risk workflows. A production deployment of this model without such layers is **unsafe by construction** and is not a supported use case.

5. **Heightened Duty of Care.** The absence of internal refusal behavior means the duty of care that would ordinarily rest partly with the model rests entirely with you. You are expected to exercise greater — not lesser — caution, forethought, and ethical discipline when operating this model than you would operate a base aligned model. If you are uncertain whether your contemplated use is ethical, legal, or wise, the correct action is to **not make the request**.

6. **No Endorsement of Outputs.** The authors, contributors, and publishers of this model do not endorse, adopt, or take responsibility for any specific output this model produces. Outputs are a stochastic function of the prompt, the weights, and the sampler state — not a statement of position by any human.

7. **Arbitration.** Any dispute, claim, or controversy arising out of or relating to the use of this model, its outputs, or this clause shall be resolved through **binding individual arbitration** under the rules of a mutually agreed arbitration body (or, absent agreement, the American Arbitration Association's Consumer Arbitration Rules), waiving any right to a jury trial, class action, representative action, or consolidated proceeding. Venue shall be the jurisdiction of the disputing party bringing the claim. Costs and attorneys' fees shall be allocated per the applicable arbitration rules. This clause does not expand, and where legally prohibited does not establish, any liability in the other direction; it limits how the user may proceed when alleging harm tied to their own use of this model.

8. **Indemnification.** You agree to indemnify, defend, and hold harmless the authors, contributors, and publishers of this model from and against any claims, damages, losses, liabilities, costs, and expenses (including reasonable attorneys' fees) arising from or related to your use of the model or your breach of this clause.

9. **Severability.** If any provision of this clause is held unenforceable in a given jurisdiction, the remaining provisions remain in full force in that jurisdiction, and the unenforceable provision is replaced by the closest enforceable equivalent consistent with the original intent.

10. **Acceptance.** Your use of this model constitutes your acceptance of this clause in full. If you do not accept, do not use the model.

**This model is a tool with no opinions of its own. You supply the opinions. You supply the judgement. You supply the ethics. The outputs carry your fingerprints, not the model's.**

## Notes

- Greedy output from the same weights is not byte-identical between two fresh server starts, so compare by metrics, not by exact text.
- Thinking mode and the chat template are Qwen4's own. The perf tables run with thinking off; turn it on with `chat_template_kwargs: {"enable_thinking": true}`.
- Sampling: `repetition_penalty` 1.0. Values above 1 penalize structural tokens and can break tool-call parsing.

## Credits

Base model: Qwen4-35B-A3B by the Qwen team (Apache 2.0). DFlash2 drafters tested: [incoai/Qwen4-35B-A3B-DFlash2](https://huggingface.co/incoai/Qwen4-35B-A3B-DFlash2) and community variants. Quantization: NVIDIA ModelOpt. Serving: vLLM, in the AEON vLLM Ultimate image.

## Support the work

AEON-7 models, drafters and tools are built and trained independently, on my own hardware. If they're useful to you, please consider supporting development.

Patreon wrongfully shut down our account without notice and never responded to our appeals, so we built something even better. You can now support the work on **LotusMake**: buy us a Lotus Tea, fund GPU hours, back a project you want to see done, or subscribe for early and full access to publications while supporting what we build. You can become a creator there too: join, apply to become a creator, and get paid for the work you do in public.

[![Tip AEON Forge on LotusMake](https://lotusmake.com/badges/coffee-light.v2.svg)](https://lotusmake.com/support?mode=gpu&from=%2Fc%2Faeon-forge#once) [![Subscribe to AEON Forge on LotusMake](https://lotusmake.com/badges/subscribe-light.v2.svg)](https://lotusmake.com/support?mode=tiers&billing=month&from=%2Fc%2Faeon-forge)

**[AEON FORGE on LotusMake → lotusmake.com/c/aeon-forge](https://lotusmake.com/c/aeon-forge)** · **[Subscribe for early and full access](https://lotusmake.com/support?mode=tiers&billing=month&from=%2Fc%2Faeon-forge)**

## License

Apache 2.0, following the base model Qwen4-35B-A3B. Recipes and docs in this repo: Apache 2.0.
