# AGENTS.md: run AEON4-35B-A3B-LIBERATED (BF16, FP8, NVFP4) with vLLM

You are an agent. Follow these steps in order. Run exactly one command per step. After each step, compare the output with **Expect**. If it does not match, go to **If something fails** and do what the matching row says. Do not skip steps. Do not invent flags.

Rules:

1. Use only the image in step 1. Do not use another image or tag.
2. Do not change `--max-model-len 65536`, `--enable-prefix-caching` or `repetition_penalty 1.0`.
3. NVFP4 always uses `--moe-backend flashinfer_cutlass`.
4. Keep at least 20 GiB of memory available (`free -g`, column `available`) while the server runs.
5. Never print or paste a Hugging Face token into a file or a log.

## Step 1. Detect the hardware

Run each command. Write down the output.

```bash
nvidia-smi --query-gpu=name,memory.total --format=csv,noheader
```

Expect: a line with `NVIDIA GB10`. If the command is not found, stop: no NVIDIA driver.

```bash
uname -m
```

Expect: `aarch64`. If it prints `x86_64`, stop: this image is arm64 (aarch64) only: built for NVIDIA GB10 / DGX Spark (sm_121). There is no supported config for x86 yet.

```bash
free -g
```

Expect: a `Mem:` row. Total is about 119 on a GB10.

```bash
df -BG --output=avail "$HOME" | tail -1
```

Expect: free disk. You need the number in the table below.

```bash
docker --version
```

Expect: `Docker version ...`. If not found, stop: install Docker and the NVIDIA container toolkit first.

## Step 2. Pick the config

Go down the table. Use the first row that matches.

| If | Use config | Build | Free disk needed |
|---|---|---|---|
| uname -m = x86_64 | STOP: this image is arm64 only. No supported config. | - | - |
| GPU name does not contain GB10 | STOP: unmeasured target. No supported config. | - | - |
| aarch64 AND GB10 AND two nodes linked by RoCE (ibdev2netdev shows Up on both) | `tp2-mtp1` | NVFP4 | 92G |
| aarch64 AND GB10 AND one node that also runs ComfyUI or another big GPU app | `spark-comfyui` | NVFP4 | 114G |
| aarch64 AND GB10 AND one node AND one user at a time (chat, voice) | `gb10-lz3` | NVFP4 | 114G |
| aarch64 AND GB10 AND one node (default) | `gb10-mtp1` | NVFP4 | 112G |
| You were told to run FP8 and one GB10 node(s) | `fp8-gb10-lz3` | FP8 | 128G |
| You were told to run FP8 and two GB10 node(s) | `fp8-tp2-lz3` | FP8 | 108G |
| You were told to run BF16 and two GB10 node(s) | `bf16-tp2-lz3` | BF16 | 142G |
| You were told to run BF16 and one GB10 node(s) | `bf16-gb10-lz3` | BF16 | 162G |

Unmeasured, not supported by this guide: 4x GB10, TP=4 (not measured yet); RTX / x86 Blackwell (RTX PRO 6000, RTX 5090) (not supported by this image: it is arm64 (aarch64) only: built for NVIDIA GB10 / DGX Spark (sm_121). Not measured.); Hopper / other x86 GPUs (not supported by this image. Not measured.).

If the needed free disk is larger than what step 1 showed, stop and tell the user how much space is missing.

## Step 3. Run the config

Find your config below. Run its steps 1 to 8 in order, one code block at a time.

### Config `gb10-mtp1`

1x DGX Spark / GB10, MTP-1 (recommended). Default for one GB10: best throughput from 2 to 64 requests.

1. Set the variables. Paste this block into the shell.

```bash
export AEON4_IMAGE="ghcr.io/aeon-7/aeon-vllm-ultimate:2026-12-14-v0.33.0-omni-dflash2-ngram-disk-qwen4-perf1-slim@sha256:f743480083e38451fa7e8c4601436142e65bc402bd5e5cd8f6481f8163b415b1"
export AEON4_REPO="AEON-7/AEON4-35B-A3B-LIBERATED-NVFP4"
export AEON4_REV="143463c67b3bdce6f350287525394b31481279a2"
export HF_CACHE="$HOME/.cache/huggingface"
export PLE_DIR="$HOME/aeon4-ple"
export PORT=8000
```

   Expect: no output.

   Check: run `echo $AEON4_REPO`. Expect `AEON-7/AEON4-35B-A3B-LIBERATED-NVFP4`.

2. Pull the image.

```bash
docker pull "$AEON4_IMAGE"
```

   Expect: `Status: Downloaded newer image` or `Image is up to date`. On `exec format error` or `no matching manifest`: wrong architecture, stop.

3. Install the download tool.

```bash
python3 -m pip install -U "huggingface_hub[cli]"
```

   Expect: `Successfully installed` or `Requirement already satisfied`.

4. Download the weights.

```bash
hf download "$AEON4_REPO" --revision "$AEON4_REV"
```

   Expect: last line is a path ending in `snapshots/143463c67b3bdce6f350287525394b31481279a2`. On 401, 403 or `Repository Not Found`: run `hf auth login`, ask the user for a read token, then repeat this step.

5. Start the server. First make the table folder:

```bash
mkdir -p "$PLE_DIR"
```

   Then run:

```bash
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

   Expect: one line of 64 hex characters (the container id).

6. Wait until the server is healthy. This can take 15 minutes on the first start.

```bash
timeout 1800 bash -c 'until curl -sf "http://localhost:$PORT/health"; do sleep 10; done' && echo READY
```

   Expect: `READY`. If it exits without `READY`, run `docker logs --tail 50 aeon4` and use **If something fails**.

7. Send a test message.

```bash
curl -s "http://localhost:$PORT/v1/chat/completions" -H "Content-Type: application/json" -d '{"model":"aeon4","messages":[{"role":"user","content":"Reply with exactly: AEON4 online"}],"max_tokens":16,"temperature":0,"chat_template_kwargs":{"enable_thinking":false}}' | python3 -c 'import sys,json; print(json.load(sys.stdin)["choices"][0]["message"]["content"])'
```

   Expect: `AEON4 online` (small wording differences are fine).

8. Measure the speed.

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

   Expect: `tok_per_s` about 54. Below 32 means something is wrong: check `free -g` and `docker logs --tail 50 aeon4`.

Done. Tell the user: the server is at `http://<this-host>:$PORT/v1`, model name `aeon4`, OpenAI-compatible.

### Config `gb10-lz3`

1x DGX Spark / GB10, DFlash2 lz3 (single user / voice). One user at a time (chat, voice agent). The drafter switches itself off at 4+ requests.

1. Set the variables. Paste this block into the shell.

```bash
export AEON4_IMAGE="ghcr.io/aeon-7/aeon-vllm-ultimate:2026-12-14-v0.33.0-omni-dflash2-ngram-disk-qwen4-perf1-slim@sha256:f743480083e38451fa7e8c4601436142e65bc402bd5e5cd8f6481f8163b415b1"
export AEON4_REPO="AEON-7/AEON4-35B-A3B-LIBERATED-NVFP4"
export AEON4_REV="143463c67b3bdce6f350287525394b31481279a2"
export HF_CACHE="$HOME/.cache/huggingface"
export PLE_DIR="$HOME/aeon4-ple"
export PORT=8000
```

   Expect: no output.

   Check: run `echo $AEON4_REPO`. Expect `AEON-7/AEON4-35B-A3B-LIBERATED-NVFP4`.

2. Pull the image.

```bash
docker pull "$AEON4_IMAGE"
```

   Expect: `Status: Downloaded newer image` or `Image is up to date`. On `exec format error` or `no matching manifest`: wrong architecture, stop.

3. Install the download tool.

```bash
python3 -m pip install -U "huggingface_hub[cli]"
```

   Expect: `Successfully installed` or `Requirement already satisfied`.

4. Download the weights.

```bash
hf download "$AEON4_REPO" --revision "$AEON4_REV"
```

   Expect: last line is a path ending in `snapshots/143463c67b3bdce6f350287525394b31481279a2`. On 401, 403 or `Repository Not Found`: run `hf auth login`, ask the user for a read token, then repeat this step.

   Then download the drafter:

```bash
hf download incoai/Qwen4-35B-A3B-DFlash2 --revision c5a9152602aa9af9165e518f1df3aa09688217fe
```

   Expect: last line ends in `snapshots/c5a9152602aa9af9165e518f1df3aa09688217fe`.

5. Start the server. First make the table folder:

```bash
mkdir -p "$PLE_DIR"
```

   Then run:

```bash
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

   Expect: one line of 64 hex characters (the container id).

6. Wait until the server is healthy. This can take 15 minutes on the first start.

```bash
timeout 1800 bash -c 'until curl -sf "http://localhost:$PORT/health"; do sleep 10; done' && echo READY
```

   Expect: `READY`. If it exits without `READY`, run `docker logs --tail 50 aeon4` and use **If something fails**.

7. Send a test message.

```bash
curl -s "http://localhost:$PORT/v1/chat/completions" -H "Content-Type: application/json" -d '{"model":"aeon4","messages":[{"role":"user","content":"Reply with exactly: AEON4 online"}],"max_tokens":16,"temperature":0,"chat_template_kwargs":{"enable_thinking":false}}' | python3 -c 'import sys,json; print(json.load(sys.stdin)["choices"][0]["message"]["content"])'
```

   Expect: `AEON4 online` (small wording differences are fine).

8. Measure the speed.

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

   Expect: `tok_per_s` about 59. Below 35 means something is wrong: check `free -g` and `docker logs --tail 50 aeon4`.

Done. Tell the user: the server is at `http://<this-host>:$PORT/v1`, model name `aeon4`, OpenAI-compatible.

### Config `spark-comfyui`

1x DGX Spark shared with ComfyUI, DFlash2 lz3 at util 0.35. A Spark that also runs ComfyUI. Leaves 27-32 GiB free at idle with a 39 GiB ComfyUI stack loaded.

1. Set the variables. Paste this block into the shell.

```bash
export AEON4_IMAGE="ghcr.io/aeon-7/aeon-vllm-ultimate:2026-12-14-v0.33.0-omni-dflash2-ngram-disk-qwen4-perf1-slim@sha256:f743480083e38451fa7e8c4601436142e65bc402bd5e5cd8f6481f8163b415b1"
export AEON4_REPO="AEON-7/AEON4-35B-A3B-LIBERATED-NVFP4"
export AEON4_REV="143463c67b3bdce6f350287525394b31481279a2"
export HF_CACHE="$HOME/.cache/huggingface"
export PLE_DIR="$HOME/aeon4-ple"
export PORT=8000
```

   Expect: no output.

   Check: run `echo $AEON4_REPO`. Expect `AEON-7/AEON4-35B-A3B-LIBERATED-NVFP4`.

2. Pull the image.

```bash
docker pull "$AEON4_IMAGE"
```

   Expect: `Status: Downloaded newer image` or `Image is up to date`. On `exec format error` or `no matching manifest`: wrong architecture, stop.

3. Install the download tool.

```bash
python3 -m pip install -U "huggingface_hub[cli]"
```

   Expect: `Successfully installed` or `Requirement already satisfied`.

4. Download the weights.

```bash
hf download "$AEON4_REPO" --revision "$AEON4_REV"
```

   Expect: last line is a path ending in `snapshots/143463c67b3bdce6f350287525394b31481279a2`. On 401, 403 or `Repository Not Found`: run `hf auth login`, ask the user for a read token, then repeat this step.

   Then download the drafter:

```bash
hf download incoai/Qwen4-35B-A3B-DFlash2 --revision c5a9152602aa9af9165e518f1df3aa09688217fe
```

   Expect: last line ends in `snapshots/c5a9152602aa9af9165e518f1df3aa09688217fe`.

5. Start the server. First make the table folder:

```bash
mkdir -p "$PLE_DIR"
```

   Then run:

```bash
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

   Expect: one line of 64 hex characters (the container id).

6. Wait until the server is healthy. This can take 15 minutes on the first start.

```bash
timeout 1800 bash -c 'until curl -sf "http://localhost:$PORT/health"; do sleep 10; done' && echo READY
```

   Expect: `READY`. If it exits without `READY`, run `docker logs --tail 50 aeon4` and use **If something fails**.

7. Send a test message.

```bash
curl -s "http://localhost:$PORT/v1/chat/completions" -H "Content-Type: application/json" -d '{"model":"aeon4","messages":[{"role":"user","content":"Reply with exactly: AEON4 online"}],"max_tokens":16,"temperature":0,"chat_template_kwargs":{"enable_thinking":false}}' | python3 -c 'import sys,json; print(json.load(sys.stdin)["choices"][0]["message"]["content"])'
```

   Expect: `AEON4 online` (small wording differences are fine).

8. Measure the speed.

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

   Expect: `tok_per_s` about 50. Below 30 means something is wrong: check `free -g` and `docker logs --tail 50 aeon4`.

Done. Tell the user: the server is at `http://<this-host>:$PORT/v1`, model name `aeon4`, OpenAI-compatible.

### Config `tp2-mtp1`

2x DGX Spark / GB10, tensor parallel (TP=2), MTP-1. Two GB10s on a RoCE link: highest throughput and fastest single stream.

This config uses two nodes. Do steps 1-4 on both nodes. Do step 5 on node 1 first, then on node 0. Do steps 6-8 on node 0.

1. Set the variables. Paste this block into the shell. On node 1 change `RANK=0` to `RANK=1` and `MY_IP` to node 1's RoCE IP.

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

   Expect: no output.

   Check: run `echo $AEON4_REPO`. Expect `AEON-7/AEON4-35B-A3B-LIBERATED-NVFP4`.

2. Pull the image.

```bash
docker pull "$AEON4_IMAGE"
```

   Expect: `Status: Downloaded newer image` or `Image is up to date`. On `exec format error` or `no matching manifest`: wrong architecture, stop.

3. Install the download tool.

```bash
python3 -m pip install -U "huggingface_hub[cli]"
```

   Expect: `Successfully installed` or `Requirement already satisfied`.

4. Download the weights.

```bash
hf download "$AEON4_REPO" --revision "$AEON4_REV"
```

   Expect: last line is a path ending in `snapshots/143463c67b3bdce6f350287525394b31481279a2`. On 401, 403 or `Repository Not Found`: run `hf auth login`, ask the user for a read token, then repeat this step.

5. Start the server. First make the table folder:

```bash
mkdir -p "$PLE_DIR"
```

   Then run:

```bash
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

   Expect: one line of 64 hex characters (the container id).

6. Wait until the server is healthy. This can take 15 minutes on the first start.

```bash
timeout 1800 bash -c 'until curl -sf "http://localhost:$PORT/health"; do sleep 10; done' && echo READY
```

   Expect: `READY`. If it exits without `READY`, run `docker logs --tail 50 aeon4` and use **If something fails**.

7. Send a test message.

```bash
curl -s "http://localhost:$PORT/v1/chat/completions" -H "Content-Type: application/json" -d '{"model":"aeon4","messages":[{"role":"user","content":"Reply with exactly: AEON4 online"}],"max_tokens":16,"temperature":0,"chat_template_kwargs":{"enable_thinking":false}}' | python3 -c 'import sys,json; print(json.load(sys.stdin)["choices"][0]["message"]["content"])'
```

   Expect: `AEON4 online` (small wording differences are fine).

8. Measure the speed.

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

   Expect: `tok_per_s` about 66. Below 39 means something is wrong: check `free -g` and `docker logs --tail 50 aeon4`.

Done. Tell the user: the server is at `http://<this-host>:$PORT/v1`, model name `aeon4`, OpenAI-compatible.

### Config `fp8-gb10-lz3`

1x DGX Spark / GB10, FP8, DFlash2 lz3. FP8 on one GB10 (BF16-level quality, 35 GiB of GPU weights).

1. Set the variables. Paste this block into the shell.

```bash
export AEON4_IMAGE="ghcr.io/aeon-7/aeon-vllm-ultimate:2026-12-14-v0.33.0-omni-dflash2-ngram-disk-qwen4-perf1-slim@sha256:f743480083e38451fa7e8c4601436142e65bc402bd5e5cd8f6481f8163b415b1"
export AEON4_REPO="AEON-7/AEON4-35B-A3B-LIBERATED-FP8"
export AEON4_REV="dc88bb18549be6eddc211f472af459125487eaa0"
export HF_CACHE="$HOME/.cache/huggingface"
export PLE_DIR="$HOME/aeon4-ple"
export PORT=8000
```

   Expect: no output.

   Check: run `echo $AEON4_REPO`. Expect `AEON-7/AEON4-35B-A3B-LIBERATED-FP8`.

2. Pull the image.

```bash
docker pull "$AEON4_IMAGE"
```

   Expect: `Status: Downloaded newer image` or `Image is up to date`. On `exec format error` or `no matching manifest`: wrong architecture, stop.

3. Install the download tool.

```bash
python3 -m pip install -U "huggingface_hub[cli]"
```

   Expect: `Successfully installed` or `Requirement already satisfied`.

4. Download the weights.

```bash
hf download "$AEON4_REPO" --revision "$AEON4_REV"
```

   Expect: last line is a path ending in `snapshots/dc88bb18549be6eddc211f472af459125487eaa0`. On 401, 403 or `Repository Not Found`: run `hf auth login`, ask the user for a read token, then repeat this step.

   Then download the drafter:

```bash
hf download incoai/Qwen4-35B-A3B-DFlash2 --revision c5a9152602aa9af9165e518f1df3aa09688217fe
```

   Expect: last line ends in `snapshots/c5a9152602aa9af9165e518f1df3aa09688217fe`.

5. Start the server. First make the table folder:

```bash
mkdir -p "$PLE_DIR"
```

   Then run:

```bash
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

   Expect: one line of 64 hex characters (the container id).

6. Wait until the server is healthy. This can take 15 minutes on the first start.

```bash
timeout 1800 bash -c 'until curl -sf "http://localhost:$PORT/health"; do sleep 10; done' && echo READY
```

   Expect: `READY`. If it exits without `READY`, run `docker logs --tail 50 aeon4` and use **If something fails**.

7. Send a test message.

```bash
curl -s "http://localhost:$PORT/v1/chat/completions" -H "Content-Type: application/json" -d '{"model":"aeon4","messages":[{"role":"user","content":"Reply with exactly: AEON4 online"}],"max_tokens":16,"temperature":0,"chat_template_kwargs":{"enable_thinking":false}}' | python3 -c 'import sys,json; print(json.load(sys.stdin)["choices"][0]["message"]["content"])'
```

   Expect: `AEON4 online` (small wording differences are fine).

8. Measure the speed.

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

   Expect: `tok_per_s` about 49. Below 29 means something is wrong: check `free -g` and `docker logs --tail 50 aeon4`.

Done. Tell the user: the server is at `http://<this-host>:$PORT/v1`, model name `aeon4`, OpenAI-compatible.

### Config `fp8-tp2-lz3`

2x DGX Spark / GB10, FP8, TP=2, DFlash2 lz3. FP8 across two GB10s.

This config uses two nodes. Do steps 1-4 on both nodes. Do step 5 on node 1 first, then on node 0. Do steps 6-8 on node 0.

1. Set the variables. Paste this block into the shell. On node 1 change `RANK=0` to `RANK=1` and `MY_IP` to node 1's RoCE IP.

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

   Expect: no output.

   Check: run `echo $AEON4_REPO`. Expect `AEON-7/AEON4-35B-A3B-LIBERATED-FP8`.

2. Pull the image.

```bash
docker pull "$AEON4_IMAGE"
```

   Expect: `Status: Downloaded newer image` or `Image is up to date`. On `exec format error` or `no matching manifest`: wrong architecture, stop.

3. Install the download tool.

```bash
python3 -m pip install -U "huggingface_hub[cli]"
```

   Expect: `Successfully installed` or `Requirement already satisfied`.

4. Download the weights.

```bash
hf download "$AEON4_REPO" --revision "$AEON4_REV"
```

   Expect: last line is a path ending in `snapshots/dc88bb18549be6eddc211f472af459125487eaa0`. On 401, 403 or `Repository Not Found`: run `hf auth login`, ask the user for a read token, then repeat this step.

   Then download the drafter:

```bash
hf download incoai/Qwen4-35B-A3B-DFlash2 --revision c5a9152602aa9af9165e518f1df3aa09688217fe
```

   Expect: last line ends in `snapshots/c5a9152602aa9af9165e518f1df3aa09688217fe`.

5. Start the server. First make the table folder:

```bash
mkdir -p "$PLE_DIR"
```

   Then run:

```bash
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

   Expect: one line of 64 hex characters (the container id).

6. Wait until the server is healthy. This can take 15 minutes on the first start.

```bash
timeout 1800 bash -c 'until curl -sf "http://localhost:$PORT/health"; do sleep 10; done' && echo READY
```

   Expect: `READY`. If it exits without `READY`, run `docker logs --tail 50 aeon4` and use **If something fails**.

7. Send a test message.

```bash
curl -s "http://localhost:$PORT/v1/chat/completions" -H "Content-Type: application/json" -d '{"model":"aeon4","messages":[{"role":"user","content":"Reply with exactly: AEON4 online"}],"max_tokens":16,"temperature":0,"chat_template_kwargs":{"enable_thinking":false}}' | python3 -c 'import sys,json; print(json.load(sys.stdin)["choices"][0]["message"]["content"])'
```

   Expect: `AEON4 online` (small wording differences are fine).

8. Measure the speed.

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

   Expect: `tok_per_s` about 65. Below 39 means something is wrong: check `free -g` and `docker logs --tail 50 aeon4`.

Done. Tell the user: the server is at `http://<this-host>:$PORT/v1`, model name `aeon4`, OpenAI-compatible.

### Config `bf16-tp2-lz3`

2x DGX Spark / GB10, BF16, TP=2, DFlash2 lz3 (recommended for BF16). BF16 reference weights; two GB10s.

This config uses two nodes. Do steps 1-4 on both nodes. Do step 5 on node 1 first, then on node 0. Do steps 6-8 on node 0.

1. Set the variables. Paste this block into the shell. On node 1 change `RANK=0` to `RANK=1` and `MY_IP` to node 1's RoCE IP.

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

   Expect: no output.

   Check: run `echo $AEON4_REPO`. Expect `AEON-7/AEON4-35B-A3B-LIBERATED-BF16`.

2. Pull the image.

```bash
docker pull "$AEON4_IMAGE"
```

   Expect: `Status: Downloaded newer image` or `Image is up to date`. On `exec format error` or `no matching manifest`: wrong architecture, stop.

3. Install the download tool.

```bash
python3 -m pip install -U "huggingface_hub[cli]"
```

   Expect: `Successfully installed` or `Requirement already satisfied`.

4. Download the weights.

```bash
hf download "$AEON4_REPO" --revision "$AEON4_REV"
```

   Expect: last line is a path ending in `snapshots/e9dc7e22609445aa979d63f691632e4f6b523807`. On 401, 403 or `Repository Not Found`: run `hf auth login`, ask the user for a read token, then repeat this step.

   Then download the drafter:

```bash
hf download incoai/Qwen4-35B-A3B-DFlash2 --revision c5a9152602aa9af9165e518f1df3aa09688217fe
```

   Expect: last line ends in `snapshots/c5a9152602aa9af9165e518f1df3aa09688217fe`.

5. Start the server. First make the table folder:

```bash
mkdir -p "$PLE_DIR"
```

   Then run:

```bash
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

   Expect: one line of 64 hex characters (the container id).

6. Wait until the server is healthy. This can take 15 minutes on the first start.

```bash
timeout 1800 bash -c 'until curl -sf "http://localhost:$PORT/health"; do sleep 10; done' && echo READY
```

   Expect: `READY`. If it exits without `READY`, run `docker logs --tail 50 aeon4` and use **If something fails**.

7. Send a test message.

```bash
curl -s "http://localhost:$PORT/v1/chat/completions" -H "Content-Type: application/json" -d '{"model":"aeon4","messages":[{"role":"user","content":"Reply with exactly: AEON4 online"}],"max_tokens":16,"temperature":0,"chat_template_kwargs":{"enable_thinking":false}}' | python3 -c 'import sys,json; print(json.load(sys.stdin)["choices"][0]["message"]["content"])'
```

   Expect: `AEON4 online` (small wording differences are fine).

8. Measure the speed.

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

   Expect: `tok_per_s` about 60. Below 36 means something is wrong: check `free -g` and `docker logs --tail 50 aeon4`.

Done. Tell the user: the server is at `http://<this-host>:$PORT/v1`, model name `aeon4`, OpenAI-compatible.

### Config `bf16-gb10-lz3`

1x DGX Spark / GB10, BF16, DFlash2 lz3, max 8 requests. BF16 on one GB10 when a second node is not available. Tight: 33-35 GiB left free.

1. Set the variables. Paste this block into the shell.

```bash
export AEON4_IMAGE="ghcr.io/aeon-7/aeon-vllm-ultimate:2026-12-14-v0.33.0-omni-dflash2-ngram-disk-qwen4-perf1-slim@sha256:f743480083e38451fa7e8c4601436142e65bc402bd5e5cd8f6481f8163b415b1"
export AEON4_REPO="AEON-7/AEON4-35B-A3B-LIBERATED-BF16"
export AEON4_REV="e9dc7e22609445aa979d63f691632e4f6b523807"
export HF_CACHE="$HOME/.cache/huggingface"
export PLE_DIR="$HOME/aeon4-ple"
export PORT=8000
```

   Expect: no output.

   Check: run `echo $AEON4_REPO`. Expect `AEON-7/AEON4-35B-A3B-LIBERATED-BF16`.

2. Pull the image.

```bash
docker pull "$AEON4_IMAGE"
```

   Expect: `Status: Downloaded newer image` or `Image is up to date`. On `exec format error` or `no matching manifest`: wrong architecture, stop.

3. Install the download tool.

```bash
python3 -m pip install -U "huggingface_hub[cli]"
```

   Expect: `Successfully installed` or `Requirement already satisfied`.

4. Download the weights.

```bash
hf download "$AEON4_REPO" --revision "$AEON4_REV"
```

   Expect: last line is a path ending in `snapshots/e9dc7e22609445aa979d63f691632e4f6b523807`. On 401, 403 or `Repository Not Found`: run `hf auth login`, ask the user for a read token, then repeat this step.

   Then download the drafter:

```bash
hf download incoai/Qwen4-35B-A3B-DFlash2 --revision c5a9152602aa9af9165e518f1df3aa09688217fe
```

   Expect: last line ends in `snapshots/c5a9152602aa9af9165e518f1df3aa09688217fe`.

5. Start the server. First make the table folder:

```bash
mkdir -p "$PLE_DIR"
```

   Then run:

```bash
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

   Expect: one line of 64 hex characters (the container id).

6. Wait until the server is healthy. This can take 15 minutes on the first start.

```bash
timeout 1800 bash -c 'until curl -sf "http://localhost:$PORT/health"; do sleep 10; done' && echo READY
```

   Expect: `READY`. If it exits without `READY`, run `docker logs --tail 50 aeon4` and use **If something fails**.

7. Send a test message.

```bash
curl -s "http://localhost:$PORT/v1/chat/completions" -H "Content-Type: application/json" -d '{"model":"aeon4","messages":[{"role":"user","content":"Reply with exactly: AEON4 online"}],"max_tokens":16,"temperature":0,"chat_template_kwargs":{"enable_thinking":false}}' | python3 -c 'import sys,json; print(json.load(sys.stdin)["choices"][0]["message"]["content"])'
```

   Expect: `AEON4 online` (small wording differences are fine).

8. Measure the speed.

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

   Expect: `tok_per_s` about 39. Below 23 means something is wrong: check `free -g` and `docker logs --tail 50 aeon4`.

Done. Tell the user: the server is at `http://<this-host>:$PORT/v1`, model name `aeon4`, OpenAI-compatible.

## If something fails

| You see | Do this |
|---|---|
| docker: Error response ... port is already allocated | Port 8000 is taken. Run: export PORT=8001 . Then run: docker rm -f aeon4 . Then repeat the serve step. |
| docker: Error response ... Conflict. The container name "/aeon4" is already in use | Run: docker rm -f aeon4 . Then repeat the serve step. |
| exec format error, or uname -m printed x86_64 | Wrong architecture. This image runs only on arm64 GB10 / DGX Spark. Stop. No supported config. |
| Health step prints nothing for 30 minutes (timeout exits non-zero) | Run: docker logs --tail 50 aeon4 . If the container exited, read the last error line and use the matching row here. The first start writes a 41 GB table and loads weights; 5-15 minutes is normal. |
| Logs show CUDA out of memory, or the container exits during load | Lower memory use: change --gpu-memory-utilization by -0.05 (for example 0.60 to 0.55) and --max-num-seqs to half. Run: docker rm -f aeon4 . Repeat the serve step. Keep free memory (free -g, column available) at 20 GiB or more. |
| free -g shows available below 20 GiB while serving | Run: docker rm -f aeon4 . Lower --gpu-memory-utilization by 0.05. Repeat the serve step. |
| No space left on device, or df shows under 10G free | Free disk outside the model and HF cache, then repeat the step. Needs: model size + 41 GB for the PLE table (20 GB per node with TP=2) + 5 GB. |
| hf download: 401 / 403 / Repository Not Found | Run: hf auth login . Paste a Hugging Face read token. Repeat the download step. |
| Logs show LocalEntryNotFoundError or 'offline mode' | The weights are not in the HF cache at this revision. Repeat the download step with the same AEON4_REV. |
| TP=2 hangs at NCCL init or health never turns READY | Check both nodes run the same AEON4_IMAGE and AEON4_REV, that node 1 can ping HEAD_IP, and that NET_IF and IB_HCA match ibdev2netdev on each node. Start node 1 first, then node 0. |

## Stop and clean up

Stop the server (on each node for two-node configs):

```bash
docker rm -f aeon4
```

Expect: `aeon4`.

Check nothing is left running:

```bash
docker ps --filter name=aeon4 --format '{{.Names}}'
```

Expect: no output.

Optional, frees disk (the next start re-creates it): delete the n-gram table folder.

```bash
rm -rf "$PLE_DIR"
```

Optional, frees the most disk: delete the downloaded weights of one build (replace NVFP4 with your build).

```bash
rm -rf "$HF_CACHE/hub/models--AEON-7--AEON4-35B-A3B-LIBERATED-NVFP4"
```

## Scripts

Every config also exists as one script in `recipes/`: run `bash recipes/<config>.sh`. Each script does steps 1-8 and stops on the first failed check. Stop with `bash recipes/stop.sh`.
