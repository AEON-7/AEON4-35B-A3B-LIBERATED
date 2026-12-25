#!/bin/bash
# AEON4 one-shot download: model and DFlash2 drafter at pinned revisions, into /models (host: $HOME/aeon-models).
# Safe to run again: hf download resumes and skips files that are already complete.
# The quick start chooses the folder names (AEON4_MODEL_SUBDIR, AEON4_DRAFT_SUBDIR). It never picks a folder
# that holds someone else's files. AEON4_MODEL_WRITE / AEON4_DRAFT_WRITE = 0 means: reuse that folder as it is,
# do not write anything into it. Downloaded files are given to the user AEON4_UID:AEON4_GID.
set -euo pipefail
MODEL_REPO="${MODEL_REPO:?MODEL_REPO is not set}"
MODEL_REV="${MODEL_REV:?MODEL_REV is not set}"
MODEL_SUBDIR="${AEON4_MODEL_SUBDIR:-${MODEL_SUBDIR:?MODEL_SUBDIR is not set}}"
DRAFT_SUBDIR="${AEON4_DRAFT_SUBDIR:-Qwen4-35B-A3B-DFlash2}"
DRAFT_REV="${DRAFT_REV:?DRAFT_REV is not set}"
MODEL_WRITE="${AEON4_MODEL_WRITE:-1}"
DRAFT_WRITE="${AEON4_DRAFT_WRITE:-1}"
MARK=.aeon4-quickstart-revision

# Bound the download buffer memory. Without this, hf_xet sizes its buffers from the machine memory
# (1/4 of it as the buffer limit), which reached 7.8 GB and 9.6 GB RSS on a DGX Spark.
export HF_XET_RECONSTRUCTION_DOWNLOAD_BUFFER_SIZE="${HF_XET_RECONSTRUCTION_DOWNLOAD_BUFFER_SIZE:-256mb}"
export HF_XET_RECONSTRUCTION_DOWNLOAD_BUFFER_PERFILE_SIZE="${HF_XET_RECONSTRUCTION_DOWNLOAD_BUFFER_PERFILE_SIZE:-64mb}"
export HF_XET_RECONSTRUCTION_DOWNLOAD_BUFFER_LIMIT="${HF_XET_RECONSTRUCTION_DOWNLOAD_BUFFER_LIMIT:-1gb}"

need_hf=0
[ "$MODEL_WRITE" = 1 ] && need_hf=1
[ "$DRAFT_WRITE" = 1 ] && need_hf=1
if [ "$need_hf" = 1 ] && ! command -v hf >/dev/null 2>&1; then
  echo "hf not found; installing huggingface_hub"
  python3 -m pip install -q -U "huggingface_hub[cli]" || python3 -m pip install -q -U --break-system-packages "huggingface_hub[cli]"
fi

get() {  # repo rev subdir write
  local repo="$1" rev="$2" dir="${MODELS_ROOT:-/models}/$3" write="$4"
  if [ "$write" != 1 ]; then
    echo "reusing $dir as it is (not written by this quick start)"
    return 0
  fi
  mkdir -p "$dir"
  printf '%s\n' "$rev" > "$dir/$MARK"
  hf download "$repo" --revision "$rev" --local-dir "$dir"
}
echo "model folder: ${MODELS_ROOT:-/models}/$MODEL_SUBDIR"
echo "drafter folder: ${MODELS_ROOT:-/models}/$DRAFT_SUBDIR"
get "$MODEL_REPO" "$MODEL_REV" "$MODEL_SUBDIR" "$MODEL_WRITE"
get incoai/Qwen4-35B-A3B-DFlash2 "$DRAFT_REV" "$DRAFT_SUBDIR" "$DRAFT_WRITE"

python3 - "${MODELS_ROOT:-/models}/$MODEL_SUBDIR" "${MODELS_ROOT:-/models}/$DRAFT_SUBDIR" <<'PY'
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

give() {  # subdir write
  local dir="${MODELS_ROOT:-/models}/$1"
  [ "$2" = 1 ] || return 0
  [ -n "${AEON4_UID:-}" ] && [ "$AEON4_UID" != 0 ] || return 0
  [ "$(id -u)" = 0 ] || return 0
  chown -R "$AEON4_UID:${AEON4_GID:-$AEON4_UID}" "$dir" && echo "owner of $dir: $AEON4_UID:${AEON4_GID:-$AEON4_UID}"
}
give "$MODEL_SUBDIR" "$MODEL_WRITE"
give "$DRAFT_SUBDIR" "$DRAFT_WRITE"
