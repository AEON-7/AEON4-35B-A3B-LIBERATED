# AGENTS.md: bring up AEON4-35B-A3B-LIBERATED (NVFP4, FP8, BF16) on DGX Spark or AMD ROCm

You are an agent. You have no background on this model. That is fine. This file is enough on its own to get the model running and to connect the owner's harness.

**What this is.** AEON4-35B-A3B-LIBERATED is an open-weight mixture-of-experts language model (35B total, about 3B active) with a DFlash2 draft model for speculative decoding. It is served with vLLM from the AEON image, pinned by digest, on NVIDIA DGX Spark (GB10, arm64). Builds: NVFP4 (default), FP8 and BF16.

**Goal state.** A Docker container named `aeon4` serves the model on port 8000, answers chat and tool-call requests, passes the log check, and the owner's harness is connected. At the end you give the owner the [final report](#final-report).

**How to work.** Do the steps in order: ask the owner, pick the setup, run its one command, rerun that command until it prints `AEON4 READY`, run the functional checks, connect the harness, report. Copy commands exactly. Do not add, remove or change serve flags. Never print, paste or save a Hugging Face token. Never stop, remove or delete anything you did not create without the owner's OK.

<a id="questions"></a>
## 1. Ask the owner

Ask these first. If there is no answer, use the default.

| Question | Default if no answer |
|---|---|
| Which build: NVFP4, FP8 or BF16? | NVFP4 |
| How many Sparks: 1, 2 (TP=2) or 4 (TP=4)? | 1 |
| Does this Spark also run other apps, such as ComfyUI, that need memory left free? | No: dedicated profile |
| Which harness: Hermes, OpenCode, OpenClaw, another OpenAI-compatible client, or none? | None: give the connection details only |
| Should other computers on the LAN reach the server? | No: localhost only |
| May an existing container be stopped or removed, or files deleted, if something is in the way? | No |

<a id="quick-start"></a>
## 2. Quick start: one copy-paste deploy and serve (default)

Detect the hardware first:

```bash
uname -m; nvidia-smi --query-gpu=name --format=csv,noheader
```

Expect `aarch64` and a line with `NVIDIA GB10`. Anything else is not supported by this image: stop and tell the owner.

If `uname -m` prints `x86_64` and the machine has AMD GPUs, check `ls /dev/kfd /dev/dri`. If `/dev/kfd` exists and the owner wants the AMD ROCm setup (tested on 2x AMD Radeon AI PRO R9700), use the ROCm row in [Other setups](#setups). Otherwise stop and tell the owner.

If the default applies (one Spark, NVFP4, dedicated), paste this on the Spark:

```bash
curl -fsSL https://raw.githubusercontent.com/AEON-7/AEON4-35B-A3B-LIBERATED/main/compose/quickstart-dedicated.sh -o ~/aeon4-quickstart.sh && bash ~/aeon4-quickstart.sh
```

You can read the script and the Compose file before running them: [compose/quickstart-dedicated.sh](https://github.com/AEON-7/AEON4-35B-A3B-LIBERATED/blob/main/compose/quickstart-dedicated.sh) and [compose/dedicated.yaml](https://github.com/AEON-7/AEON4-35B-A3B-LIBERATED/blob/main/compose/dedicated.yaml).

The command checks the machine, downloads the Compose file and the pinned model and drafter, and starts the deploy in the background, so it returns within seconds even if your shell kills long commands. It writes `~/aeon4-deploy/` (Compose file, `deploy.log`, state) and stores models in `~/aeon-models/`. The server listens on `127.0.0.1:8000` only. It never stops or removes other containers or files.

**Model folders.** The command never changes a model or drafter folder that it did not create. It prints the folder it uses for each, for example `Model folder: /home/<user>/aeon-models/AEON4-35B-A3B-LIBERATED-NVFP4`.

- Default folders: `~/aeon-models/AEON4-35B-A3B-LIBERATED-NVFP4` (FP8: `...-FP8`, BF16: `...-BF16`) and `~/aeon-models/Qwen4-35B-A3B-DFlash2`.
- If a default folder does not exist or is empty, the command creates it and marks it with the file `.aeon4-quickstart-revision`, which holds the pinned revision.
- If a default folder already holds a complete copy of the pinned revision (its Hugging Face download metadata names that revision), the command reuses it unchanged and downloads nothing for it. The printed line ends with `(existing complete copy of the pinned revision, reused unchanged)`.
- If a default folder holds an unfinished download of the pinned revision made by the earlier version of this quick start (files owned by root, because that version downloaded as root), the command resumes it in place.
- If a default folder holds anything else, for example a copy at another revision or your own unfinished download, the command leaves it unchanged and uses `~/aeon-models/<name>-<first 12 characters of the pinned revision>` instead, for example `~/aeon-models/AEON4-35B-A3B-LIBERATED-NVFP4-143463c67b3b`. It prints a note that the default folder was left unchanged. It asks no question. The choice is saved in `~/aeon4-deploy/model-paths.env` and reused on later runs.
- Files the command downloads belong to the user who ran it, not to root.
- Before a download, the command checks for 12 GiB of available memory. The download limits its own buffer memory (hf_xet download buffer limit 1 GB). Without that limit, the download process reached 7.8 GB and 9.6 GB of memory on a DGX Spark.

On 2026-12-25 the default single-Spark setup (one Spark, NVFP4, dedicated) was deployed end to end with the published command above on a real DGX Spark. From the paste at 09:14:06 ET to `AEON4 READY` at 09:26:19 ET took about 12 minutes, including the full download of about 66 GB. The log check printed `attn_in=True`, the chat check and the tool-call check passed, the port was open on `127.0.0.1` only, a Hermes agent read a file with its own tool and answered correctly, and after `docker stop aeon4` and `docker start aeon4` the server was ready again in under 3 minutes. That run used the version published before the fixes in this file for existing model folders, the stopped status, file ownership and download memory; those fixes were tested in simulation only.

Later on 2026-12-25 the fixed quick start (the version this file describes) was run end to end on a real DGX Spark, with the production server on that Spark paused during the test. The existing model folder on the Spark was left unchanged, and the pinned model was downloaded into a folder named with the revision, `AEON4-35B-A3B-LIBERATED-NVFP4-143463c67b3b`, which was recorded in `~/aeon4-deploy/model-paths.env`. An existing complete copy of the pinned drafter was reused unchanged. The downloaded folder and all of its files belonged to the user who ran the command, not to root. During the download of about 66 GB, available memory stayed above 115 GiB, and the download container used at most about 2.8 GiB. The server reached `AEON4 READY` with `attn_in=True`, answered the chat and tool-call checks, and listened on `127.0.0.1` only. Running the command again while the server was ready did not download anything again. After `docker stop aeon4`, the command printed `AEON4 STOPPED` and exited with code 3 without starting anything; after `docker start aeon4`, it printed `AEON4 READY` again. The live speed check rejected the burst samples of the second agent prompt on all 3 tries and left them out of the median.

**Run the same command again to check progress.** Rerunning never starts a second deploy. It prints one stage and returns at once:

| Output line | Meaning | Exit code |
|---|---|---|
| `AEON4 IN PROGRESS: starting` / `pulling the image` / `downloading, <n> GB downloaded so far` / `loading the model` / `verifying the server` | Still working. `starting` also appears while the container starts again after `docker start aeon4`. Run it again in 1 to 5 minutes. | 75 |
| `AEON4 READY` | Done: the server is healthy, the log has `attn_in=True`, and a test chat answered. Continue with step 4. | 0 |
| `AEON4 STOPPED: container aeon4 is stopped ...` | The server was ready before, and the container is now stopped with exit code 0, as after `docker stop aeon4`. This is not a crash. The line gives the start command, `docker start aeon4`. Nothing is started or changed. | 3 |
| `AEON4 FAILED: <reason>` | Failed. The reason includes the fix. A container that stopped with a non-zero exit code, or was killed for running out of memory, is reported here. See [Troubleshooting](#troubleshooting). | 1 |

The first start downloads about 66 GB for NVFP4, which can take a long time. After the download, loading takes a few minutes. Humans can add `--wait` to stay until it finishes. `--status` reports without starting anything.

If the owner wants LAN access on one Spark, run it as `AEON4_EXPOSE_LAN=1 AEON4_API_KEY=<a long random key> bash ~/aeon4-quickstart.sh` after the download line above. Without a key it refuses.

<a id="setups"></a>
## 3. Other setups: same short command

Use the first row that matches the owner's answers. Two or four Sparks must be linked by the RoCE cable; do not use them unless the owner asked.

| Detected hardware and owner choice | Status | Command |
|---|---|---|
| 1 Spark, NVFP4, dedicated (default) | measured | `curl -fsSL https://raw.githubusercontent.com/AEON-7/AEON4-35B-A3B-LIBERATED/main/compose/quickstart-dedicated.sh -o ~/aeon4-quickstart.sh && bash ~/aeon4-quickstart.sh` |
| 1 Spark, NVFP4, shared with ComfyUI or other apps | measured, optional; lower performance and capacity than dedicated | `curl -fsSL https://raw.githubusercontent.com/AEON-7/AEON4-35B-A3B-LIBERATED/main/compose/quickstart-shared.sh -o ~/aeon4-quickstart.sh && bash ~/aeon4-quickstart.sh` |
| 1 Spark, FP8 | not yet benchmarked on this image | `curl -fsSL https://raw.githubusercontent.com/AEON-7/AEON4-35B-A3B-LIBERATED/main/compose/quickstart-fp8-single.sh -o ~/aeon4-quickstart.sh && bash ~/aeon4-quickstart.sh` |
| 1 Spark, BF16 | not yet benchmarked on this image | `curl -fsSL https://raw.githubusercontent.com/AEON-7/AEON4-35B-A3B-LIBERATED/main/compose/quickstart-bf16-single.sh -o ~/aeon4-quickstart.sh && bash ~/aeon4-quickstart.sh` |
| 2 Sparks, FP8 | measured config, Dec 16-17 | `curl -fsSL https://raw.githubusercontent.com/AEON-7/AEON4-35B-A3B-LIBERATED/main/compose/quickstart-fp8-tp2.sh -o ~/aeon4-quickstart.sh && AEON4_HEAD_IP=<head RoCE IP> AEON4_NET_IF=<this node's RoCE interface> bash ~/aeon4-quickstart.sh` |
| 2 Sparks, BF16 | measured config, Dec 16-17 | `curl -fsSL https://raw.githubusercontent.com/AEON-7/AEON4-35B-A3B-LIBERATED/main/compose/quickstart-bf16-tp2.sh -o ~/aeon4-quickstart.sh && AEON4_HEAD_IP=<head RoCE IP> AEON4_NET_IF=<this node's RoCE interface> bash ~/aeon4-quickstart.sh` |
| 2 Sparks, NVFP4 | derived, not yet benchmarked on this image | `curl -fsSL https://raw.githubusercontent.com/AEON-7/AEON4-35B-A3B-LIBERATED/main/compose/quickstart-nvfp4-tp2.sh -o ~/aeon4-quickstart.sh && AEON4_HEAD_IP=<head RoCE IP> AEON4_NET_IF=<this node's RoCE interface> bash ~/aeon4-quickstart.sh` |
| 4 Sparks, NVFP4 | derived, not yet benchmarked on this image | `curl -fsSL https://raw.githubusercontent.com/AEON-7/AEON4-35B-A3B-LIBERATED/main/compose/quickstart-nvfp4-tp4.sh -o ~/aeon4-quickstart.sh && AEON4_HEAD_IP=<head RoCE IP> AEON4_NET_IF=<this node's RoCE interface> AEON4_RANK=<0 head, 1-3 others> bash ~/aeon4-quickstart.sh` |
| x86_64 host with 2x AMD Radeon AI PRO R9700 (ROCm, TP=2), FP8 | tested on 2x R9700; may work on other AMD ROCm setups | `curl -fsSL https://raw.githubusercontent.com/AEON-7/AEON4-35B-A3B-LIBERATED/main/compose/quickstart-rocm-r9700.sh -o ~/aeon4-quickstart.sh && bash ~/aeon4-quickstart.sh` |

Multi-node:

1. On each node, run `ibdev2netdev`. Pick the RoCE interface whose line ends with `(Up)`, for example `enP7s7` in `rocep1s0f0 port 1 ==> enP7s7 (Up)`. Use it as `AEON4_NET_IF` on that node.
2. On the head node, run `ip -4 -o addr show dev <head RoCE interface>`. `AEON4_HEAD_IP` is that IPv4 address without the `/prefix` (for `inet 10.0.0.1/24`, use `10.0.0.1`). Every node uses this same head address.
3. Start the head node first, then start the worker nodes right after. Do not wait for `AEON4 READY` on the head before starting the workers: the head waits for the workers, so waiting deadlocks.
4. Rerun the same command on each node to check progress, until each worker prints `AEON4 WORKER STARTED` and the head prints `AEON4 READY` (exit 0).

On TP=2 the head is the node whose RoCE IP equals `AEON4_HEAD_IP`.

Multi-node uses host networking, so the head API listens on all interfaces. Whether it can stay on localhost without a key, without breaking rank joining, was not confirmed without a live run. So multi-node always requires an API key: the script creates one in `~/aeon4-deploy/api-key` on the head (or uses `AEON4_API_KEY` if set). Clients send `Authorization: Bearer <that key>`. Do not print the key in the report. To load it into `AEON4_API_KEY` without printing it, run on the head node: `AEON4_API_KEY="$(cat ~/aeon4-deploy/api-key)"`.

Shared profile: tell the owner first that performance and capacity are lower than dedicated, to leave memory free for the other apps.

Every DGX Spark setup uses image `ghcr.io/aeon-7/aeon-vllm-ultimate@sha256:b6fefb133ea668ced7fdd276c5950cb0da07722870d95e53a2941d1540a9b95e`, `--max-model-len 262144`, prefix caching on, and `repetition_penalty` 1.0. The 2x AMD Radeon AI PRO R9700 ROCm setup uses `--max-model-len 131072`. Single Spark keeps the FP8 draft and target heads. The two-Spark FP8 and BF16 setups keep the FP8 draft head and the BF16 target head. NVFP4 uses `--moe-backend flashinfer_cutlass`, never `b12x`.

Manual `docker run` commands and the long step-by-step path for each setup: [docs/manual-deploy.md](https://github.com/AEON-7/AEON4-35B-A3B-LIBERATED/blob/main/docs/manual-deploy.md).

<a id="checks"></a>
## 4. Functional checks

Run on the machine that serves the API (the head node on multi-node). Set `PORT` to the port (default 8000). If the server uses an API key, add `-H "Authorization: Bearer $AEON4_API_KEY"` to each curl.

```bash
curl -s "http://localhost:${PORT:-8000}/v1/models" | python3 -c 'import sys,json; d=json.load(sys.stdin)["data"]; print([m["id"] for m in d]); print("max_model_len", [m.get("max_model_len") for m in d])'
```

Expect: two lines, `['aeon4']` and `max_model_len [262144]` on a DGX Spark, or `max_model_len [131072]` on the 2x AMD Radeon AI PRO R9700 ROCm setup.

```bash
curl -s "http://localhost:${PORT:-8000}/v1/chat/completions" -H "Content-Type: application/json" -d '{"model":"aeon4","messages":[{"role":"user","content":"Reply with exactly: AEON4 online"}],"max_tokens":16,"temperature":0,"chat_template_kwargs":{"enable_thinking":false}}' | python3 -c 'import sys,json; print(json.load(sys.stdin)["choices"][0]["message"]["content"])'
```

Expect: `AEON4 online`.

Tool call. Harnesses need tool calls in the OpenAI `tool_calls` field:

```bash
curl -s "http://localhost:${PORT:-8000}/v1/chat/completions" -H "Content-Type: application/json" -d '{"model":"aeon4","messages":[{"role":"user","content":"What is the weather in Paris right now? Use the tool."}],"tools":[{"type":"function","function":{"name":"get_weather","description":"Get the current weather for a city.","parameters":{"type":"object","properties":{"city":{"type":"string"}},"required":["city"]}}}],"tool_choice":"auto","max_tokens":512,"temperature":0,"chat_template_kwargs":{"enable_thinking":false}}' | python3 -c 'import sys,json; c=json.load(sys.stdin)["choices"][0]; print("finish_reason:", c["finish_reason"]); [print("tool_call:", t["function"]["name"], t["function"]["arguments"]) for t in (c["message"].get("tool_calls") or [])]'
```

Expect: `finish_reason: tool_calls` and `tool_call: get_weather {"city": "Paris"}` (case can differ).

Log check: `docker logs aeon4 2>&1 | grep -c 'attn_in=True'`. Expect `1` or more. The quick start already checks this.

<a id="speed"></a>
## 5. Expected speeds and speed check (dedicated single Spark only)

Single-stream decode, one DGX Spark, 2026-12-16, median of 3 greedy 512-token answers per category, one request at a time.

| Prompt type | Stock vLLM (tok/s) | This setup (tok/s) | Speedup |
|---|---|---|---|
| Agent | 46.81 | 246.83 | 5.27x |
| Math | 46.30 | 149.06 | 3.22x |
| Code | 46.29 | 130.17 | 2.81x |
| Extraction | 46.36 | 116.99 | 2.52x |
| Reasoning | 46.23 | 116.23 | 2.51x |
| Chat | 46.39 | 73.31 | 1.58x |
| Prose | 46.36 | 56.92 | 1.23x |
| Geomean over the 7 types | 46.39 | 115.35 | 2.49x |

Speed check, with nothing else sending requests:

```bash
curl -fsSL https://raw.githubusercontent.com/AEON-7/AEON4-35B-A3B-LIBERATED/main/docs/speed-check.py -o /tmp/aeon4-speed-check.py && PORT=${PORT:-8000} python3 /tmp/aeon4-speed-check.py
```

If the server uses an API key (LAN mode), pass it without printing it, for example `PORT=${PORT:-8000} AEON4_API_KEY=<the key> python3 /tmp/aeon4-speed-check.py`.

Expect: one median decode tok/s per prompt type and a geomean near 115.35. Results vary a little between runs. Each line also shows `rejected = <n>`. A sample is rejected when its decode rate is above 600 tok/s, or more than 3 times the rate measured from the first output chunk to the end of the stream, which happens when the stream delivers the output in a burst. A rejected sample is printed as `rejected sample: ...`, the same prompt is tried again up to 2 more times, and a rejected sample is never used in the median. If a prompt still has no valid sample, the line `WARNING: median is over <n> valid samples, not 3` follows. Method and prompts: [docs/reproduce.md](https://github.com/AEON-7/AEON4-35B-A3B-LIBERATED/blob/main/docs/reproduce.md). Other setups have no published single-stream table; skip this for them. Two-Spark speeds are not published here.

<a id="sampling"></a>
## 6. Sampling

Server defaults, set by every setup: temperature 0.6, top_p 0.95, top_k 20, min_p 0.0, presence_penalty 0.5, repetition_penalty 1.0. `presence_penalty` 0.5 brakes repetition loops. `repetition_penalty` stays 1.0: values above 1 break tool-call XML. A client can override sampling per request, but must keep `repetition_penalty` 1.0. Thinking is on by default; send `"chat_template_kwargs": {"enable_thinking": false}` to turn it off.

<a id="connect-harness"></a>
## 7. Connect your harness

Connection details: base URL `http://localhost:8000/v1` on the same Spark (from another computer only if the owner asked for LAN access: `http://<LAN IP of the Spark>:8000/v1`), model `aeon4`, context 262144 on DGX Spark (131072 on the 2x AMD Radeon AI PRO R9700 ROCm setup), OpenAI-compatible Chat Completions. API key: `sk-local` if the client needs one, unless the server has a key (LAN mode or multi-node); then use that key. If the harness runs in Docker, `localhost` inside it is not the Spark: use host networking for the harness.

Run on the machine where the harness runs, after `AEON4 READY`. Each script backs up an existing config. Set `AEON4_API_KEY=<key>` first if the server has a key, and `AEON4_BASE_URL=<url>` if the harness is on another computer.

| Harness | Command |
|---|---|
| Hermes | `curl -fsSL https://raw.githubusercontent.com/AEON-7/AEON4-35B-A3B-LIBERATED/main/harness/hermes.sh -o /tmp/aeon4-hermes.sh && bash /tmp/aeon4-hermes.sh` |
| OpenCode | `curl -fsSL https://raw.githubusercontent.com/AEON-7/AEON4-35B-A3B-LIBERATED/main/harness/opencode.sh -o /tmp/aeon4-opencode.sh && bash /tmp/aeon4-opencode.sh` |
| OpenClaw | `curl -fsSL https://raw.githubusercontent.com/AEON-7/AEON4-35B-A3B-LIBERATED/main/harness/openclaw.sh -o /tmp/aeon4-openclaw.sh && bash /tmp/aeon4-openclaw.sh` |
| Any other OpenAI-compatible client | `curl -fsSL https://raw.githubusercontent.com/AEON-7/AEON4-35B-A3B-LIBERATED/main/harness/generic.sh -o /tmp/aeon4-generic.sh && bash /tmp/aeon4-generic.sh` |

Hermes writes `~/.hermes/config.yaml` only if it does not exist; otherwise it backs it up and prints the keys to add. OpenCode writes `~/.config/opencode/opencode.json` and OpenClaw writes `~/.openclaw/openclaw.json`. Both add the AEON4 provider and set AEON4 as the default model, which replaces an existing default model. An existing config is backed up first to `<file>.bak-before-aeon4-<time>`, so the previous default can be restored. The generic script changes no files and prints the settings. Details: [docs/manual-deploy.md, Connect your harness](https://github.com/AEON-7/AEON4-35B-A3B-LIBERATED/blob/main/docs/manual-deploy.md#connect-harness).

**End-to-end harness check.** Make a test folder, then run the harness once with a task that needs a tool:

```bash
mkdir -p "$HOME/aeon4-harness-check" && cd "$HOME/aeon4-harness-check" && echo "aeon4 check" > note.txt
```

- Hermes: `hermes chat -q "Read the file note.txt with your file tool and tell me its contents."`
- OpenCode: `opencode run "Read the file note.txt and tell me its contents." < /dev/null`
- OpenClaw: `openclaw agent --local --agent default -m "Read the file note.txt and tell me its contents."`
- Other client: ask it to read `note.txt` with a tool.

If the harness command is not installed, keep the config the script wrote, do not install the harness without the owner's OK, report the end-to-end test as not run, and tell the owner.

Expect: the harness answers `aeon4 check`. Then `docker logs --since 10m aeon4 2>&1 | grep -c 'POST /v1/chat/completions'` should print 1 or more. Go back with `cd "$HOME"`.

<a id="lifecycle"></a>
## 8. Stop, start, update and rollback

On multi-node setups, do these on every node.

- Stop (keeps the container): `docker stop aeon4`. After that, the quick start command prints `AEON4 STOPPED: container aeon4 is stopped (exit code 0, not a crash). Start it again with: docker start aeon4` and exits with code 3. It does not start a new deploy.
- Start again: `docker start aeon4`, then rerun the setup's quick start command. While the container health is `starting`, it prints `AEON4 IN PROGRESS: starting` (exit 75) and does not start a new deploy. Rerun it until the server is healthy; it then checks `attn_in=True` and the test chat again and prints `AEON4 READY` (exit 0) or `AEON4 FAILED: <reason>` (exit 1).
- Remove the container (models stay on disk): `docker rm -f aeon4`
- Update: the image digest and model revisions are pinned. Do not change them unless the owner asks and gives the new digest or revision.
- Rollback: `cd ~/aeon4-deploy && docker compose down`, restore a `compose.yaml.bak-*` if the file was changed, then rerun the setup's quick start command. Restore a harness backup with `cp <file>.bak-before-aeon4-<time> <file>`.

<a id="final-report"></a>
## 9. Final report

```text
AEON4 deployment report
- Setup used: <dedicated | shared | fp8-single | bf16-single | fp8-tp2 | bf16-tp2 | nvfp4-tp2 | nvfp4-tp4>  (status: copy it from the Status column of the section 3 table for the setup used)
- Build: <NVFP4 | FP8 | BF16>
- Image: ghcr.io/aeon-7/aeon-vllm-ultimate@sha256:b6fefb133ea668ced7fdd276c5950cb0da07722870d95e53a2941d1540a9b95e
- Nodes: <number>, container: aeon4
- Base URL: http://localhost:<port>/v1   LAN URL (only if enabled): <url or "not enabled">   API key required: <yes | no>
- Model name: aeon4, context length: 262144 on DGX Spark, or 131072 on the 2x AMD Radeon AI PRO R9700 ROCm setup
- Quick start final line: <AEON4 READY | other>
- /v1/models: <ok | failed>   Chat check: <ok | failed>   Tool-call check: <ok | failed>   attn_in=True: <yes | no>
- Speed check (dedicated only): geomean <value> tok/s (measured reference 115.35)
- Harness: <name or none>, configured: <yes | no>, end-to-end tool task: <ok | failed | not run>
- Problems found and what was done: <text or none>
- Stop: docker stop aeon4    Start: docker start aeon4
- This setup used AEON-7's AGENTS.md guide.
```

<a id="troubleshooting"></a>
## 10. Troubleshooting

| Symptom | Fix |
|---|---|
| `AEON4 FAILED` names a missing tool, Docker Compose, or the NVIDIA runtime | Tell the owner what is missing. Do not install system packages without the owner's OK. |
| GPU is not GB10, or `uname -m` is not `aarch64` | Not supported. Stop and tell the owner. |
| Not enough disk or memory | Tell the owner how much is missing. Do not stop other programs without the owner's OK. |
| Port 8000 is used | Ask the owner. With the owner's OK, rerun with `AEON4_PORT=8001`. |
| A container named `aeon4` exists that this quick start did not create | Ask the owner before stopping or removing it. |
| Download failed | Check network access to huggingface.co. If the repo needs a login, ask the owner for a read token and pass it as `HF_TOKEN` in the environment. Never print it. Run the command again to resume. |
| Background deploy stopped during a stage | Run the same command again; it resumes. |
| `AEON4 STOPPED` | The server was stopped on purpose. Run `docker start aeon4`, then rerun the quick start command until it prints `AEON4 READY`. |
| Server container stopped, or `CUDA out of memory` | `docker logs --tail 80 aeon4`. Ask the owner before stopping other GPU programs. Do not change serve flags without the owner's OK. |
| `attn_in=True NOT FOUND` | The pinned image is not running. `docker image inspect` the digest above, then `cd ~/aeon4-deploy && docker compose pull` and rerun the command. |
| Not healthy after a long time, multi-node | Check every node ran its command, head first, and `docker logs --tail 80 aeon4` on each node. Network checks: [docs/manual-deploy.md](https://github.com/AEON-7/AEON4-35B-A3B-LIBERATED/blob/main/docs/manual-deploy.md#multi-node-network-checks). |
| Tool-call check returns text | Check the launch has `--enable-auto-tool-choice --tool-call-parser qwen4`: `docker inspect aeon4 --format '{{json .Args}}'`. |
| Harness gets HTTP 400 for `reasoning_effort` | Remove or map `reasoning_effort` in the harness. Do not change serve flags. |
| Client on another computer cannot connect | `ss -ltn \| grep ':8000 '`. `127.0.0.1:8000` means localhost only. Ask the owner about LAN access. |
| Anything else | `docker logs --tail 200 aeon4 > aeon4-error.log`, give the owner the file and say what you tried. Longer table: [docs/manual-deploy.md, Troubleshooting](https://github.com/AEON-7/AEON4-35B-A3B-LIBERATED/blob/main/docs/manual-deploy.md#troubleshooting). |

## Attribution

If you use this image, model, recipe or configs in your own repo or model card, credit AEON-7 and keep the license files. Details: [docs/manual-deploy.md, Attribution](https://github.com/AEON-7/AEON4-35B-A3B-LIBERATED/blob/main/docs/manual-deploy.md#attribution-credit-aeon-7).
