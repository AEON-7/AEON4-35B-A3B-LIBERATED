#!/bin/bash
# AEON4 one-shot download: model and DFlash2 drafter at pinned revisions, into /models (host: $HOME/aeon-models).
# Safe to run again: hf download resumes and skips files that are already complete.
set -euo pipefail
MODEL_REPO="${MODEL_REPO:?MODEL_REPO is not set}"
MODEL_REV="${MODEL_REV:?MODEL_REV is not set}"
MODEL_SUBDIR="${MODEL_SUBDIR:?MODEL_SUBDIR is not set}"
DRAFT_REV="${DRAFT_REV:?DRAFT_REV is not set}"
if ! command -v hf >/dev/null 2>&1; then
  echo "hf not found; installing huggingface_hub"
  python3 -m pip install -q -U "huggingface_hub[cli]" || python3 -m pip install -q -U --break-system-packages "huggingface_hub[cli]"
fi
mkdir -p "/models/$MODEL_SUBDIR" /models/Qwen4-35B-A3B-DFlash2
hf download "$MODEL_REPO" --revision "$MODEL_REV" --local-dir "/models/$MODEL_SUBDIR"
hf download incoai/Qwen4-35B-A3B-DFlash2 --revision "$DRAFT_REV" --local-dir /models/Qwen4-35B-A3B-DFlash2
python3 - "/models/$MODEL_SUBDIR" /models/Qwen4-35B-A3B-DFlash2 <<'PY'
import json, os, sys
ok = True
for d in sys.argv[1:]:
    idx = os.path.join(d, "model.safetensors.index.json")
    if os.path.exists(idx):
        need = sorted(set(json.load(open(idx))["weight_map"].values()))
    else:
        need = ["model.safetensors"] if os.path.exists(os.path.join(d, "model.safetensors")) else []
    missing = [f for f in need if not os.path.exists(os.path.join(d, f))]
    partial = [f for f in os.listdir(d) if f.endswith((".incomplete", ".lock"))]
    print(d, "weight files:", len(need), "missing:", len(missing), "partial:", len(partial))
    if not need or missing or partial or not os.path.exists(os.path.join(d, "config.json")):
        ok = False
print("DOWNLOADS_OK" if ok else "DOWNLOADS_INCOMPLETE")
sys.exit(0 if ok else 1)
PY
