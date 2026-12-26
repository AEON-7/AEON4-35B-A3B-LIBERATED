# Reproduce the single-Spark speeds

The single-stream speeds below were measured on one DGX Spark on 2026-12-16 with the Step 4 command (FP8 draft and target heads). The published Spark speed table was measured at `--max-model-len 65536`. The DGX Spark default was later bumped to `262144` (256k) for agentic workloads, where 67.12 GiB of KV cache holds about 1.35M tokens, about 5.1x a full 256k context. The 2x AMD Radeon AI PRO R9700 ROCm default is `131072` (128k), the context used in the r9 benchmarks. Single-stream decode is the median of 3 greedy 512-token answers per category, one request at a time.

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

Request settings used for the measurement: `temperature` 0, `presence_penalty` 0, `repetition_penalty` 1.0, thinking off, one request at a time. The server in Step 4 defaults to temperature 0.6 and `presence_penalty` 0.5, which are the recommended settings for normal use. To reproduce the table, send the measurement settings in each request, as the check below does. Results vary a little between runs and between Sparks.

1. Check that the DFlash2 hook fix is on. Run:

```bash
docker logs aeon4 2>&1 | grep 'attn_in=True'
```

Expect: a line `AEON_DFLASH2_CAPTURE layers(+1)=(20, 24, 28, 32, 36) hc_mean=False attn_in=True`. The hook fix makes the DFlash2 drafter read the input of the attention block in layers 20, 24, 28, 32 and 36, instead of the older hyper-connection mean of the next layer. This image turns it on by default. If the line is missing, the server is not running this image: check `echo "$AEON4_IMAGE"`.

2. Run the speed check on the Spark, with nothing else sending requests. It uses the same 3 prompts per category, the same request settings and the same decode timing as the measurement (decode tok/s = (tokens - 1) / time from the first to the last output token):

```bash
```bash
curl -fsSL https://raw.githubusercontent.com/AEON-7/AEON4-35B-A3B-LIBERATED/main/docs/speed-check.py -o /tmp/aeon4-speed-check.py && PORT="${PORT:-8000}" python3 /tmp/aeon4-speed-check.py
```
```

Expect: one line per prompt type with its median decode tok/s, then the geomean. Compare with the table above. The agent samples can vary a lot, because some agent answers are short. The speed check rejects a sample above 600 tok/s, or more than 3 times the rate from the first output chunk to the end of the stream, prints it as `rejected sample`, retries that prompt up to 2 more times, and leaves rejected samples out of the median.

On 2026-12-25 the quick start was run end to end on a real DGX Spark with the fixes for existing model folders, the stopped status, file ownership and download memory. The existing model folder was left unchanged, the pinned model was downloaded into a revision-named folder owned by the user, a deliberate `docker stop aeon4` was reported as `AEON4 STOPPED` with exit code 3, and this speed check rejected the burst samples of the second agent prompt and left them out of the median. The published speeds in the table above are unchanged.
