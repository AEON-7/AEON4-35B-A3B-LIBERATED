#!/bin/bash
# AEON4 quick start: two DGX Sparks, TP=2, BF16 (measured config, Dec 16-17).
# Run on each node, head node first. Set these before running:
#   AEON4_HEAD_IP=<RoCE IPv4 address of the head node>   (find it with: ip -4 -o addr show)
#   AEON4_NET_IF=<RoCE interface on this node>           (find it with: ibdev2netdev)
# The rank is chosen automatically: this node is the head if its RoCE address equals AEON4_HEAD_IP.
# Safe to run again: while the deploy runs in the background, running this script again reports the
# current stage and returns at once. Exit codes: 0 = ready and verified, 75 = still in progress,
# 3 = stopped on purpose (docker stop aeon4; start it with docker start aeon4),
# 1 = failed (the FAILED line gives the reason). Options: --wait (stay until done), --status (only report).
# Read this script and compose/bf16-tp2.yaml before running them:
#   https://github.com/AEON-7/AEON4-35B-A3B-LIBERATED/blob/main/compose/quickstart-bf16-tp2.sh
set -uo pipefail
KIND="multi"                 # single or multi
SETUP="bf16-tp2"
COMPOSE_FILE="bf16-tp2.yaml"
MODEL_SUBDIR="AEON4-35B-A3B-LIBERATED-BF16"
DISK_GB=142
MEM_GIB=82
IMAGE="ghcr.io/aeon-7/aeon-vllm-ultimate@sha256:b6fefb133ea668ced7fdd276c5950cb0da07722870d95e53a2941d1540a9b95e"
SRC="${AEON4_SRC:-https://raw.githubusercontent.com/AEON-7/AEON4-35B-A3B-LIBERATED/main}"
AEON4_PORT="${AEON4_PORT:-8000}"
AEON4_EXPOSE_LAN="${AEON4_EXPOSE_LAN:-0}"
AEON4_API_KEY="${AEON4_API_KEY:-}"
AEON4_DIR="$HOME/aeon4-deploy"
AEON4_MODELS="$HOME/aeon-models"
STATE="$AEON4_DIR/state"
LOG="$AEON4_DIR/deploy.log"
LOCK="$AEON4_DIR/deploy.lock"
RC_PROGRESS=75
RC_STOPPED=3
WORKER=0; WAIT=0; STATUS_ONLY=0
for a in "$@"; do
  case "$a" in
    --worker) WORKER=1 ;;
    --wait) WAIT=1 ;;
    --status) STATUS_ONLY=1 ;;
    *) echo "AEON4 FAILED: unknown option $a (use --wait or --status)"; exit 1 ;;
  esac
done

fail() { echo "AEON4 FAILED: $*"; exit 1; }
set_state() { printf '%s\n' "$*" > "$STATE.tmp" && mv "$STATE.tmp" "$STATE"; }
worker_running() { [ -e "$LOCK" ] || return 1; ! flock -n "$LOCK" true 2>/dev/null; }
bytes_done() {
  [ -f "$AEON4_DIR/model-paths.env" ] && . "$AEON4_DIR/model-paths.env"; du -sb "$AEON4_MODELS/${AEON4_MODEL_SUBDIR:-$MODEL_SUBDIR}" "$AEON4_MODELS/${AEON4_DRAFT_SUBDIR:-Qwen4-35B-A3B-DFlash2}" 2>/dev/null | awk '{s+=$1} END {printf "%.2f GB", s/1e9}'; }
cstate() { docker inspect -f '{{.State.Status}} {{.State.ExitCode}}' "$1" 2>/dev/null || echo missing; }
health() { docker inspect -f '{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}' aeon4 2>/dev/null || echo missing; }

# Test chat with a bounded retry: 6 tries, 5 s apart. Prints the reply text, or nothing if all tries fail.
test_chat() {
  local i out
  for i in 1 2 3 4 5 6; do
    out="$(curl -s -m 300 "${auth[@]}" "http://127.0.0.1:$AEON4_PORT/v1/chat/completions" -H "Content-Type: application/json" -d '{"model":"aeon4","messages":[{"role":"user","content":"Reply with exactly: AEON4 online"}],"max_tokens":16,"temperature":0,"chat_template_kwargs":{"enable_thinking":false}}' | python3 -c 'import sys,json; print(json.load(sys.stdin)["choices"][0]["message"]["content"] or "")' 2>/dev/null)"
    if [ -n "$out" ]; then printf '%s\n' "$out"; return 0; fi
    [ "$i" = 6 ] || sleep 5
  done
  return 1
}

# Runs the attn_in=True log check and the test chat again, for example after docker stop/start.
# Sets state to ready or failed. Returns 0 when both checks pass.
reverify() {
  local reply
  if ! grep -q 'attn_in=True' <<< "$(docker logs aeon4 2>&1)"; then
    set_state "failed: log check: attn_in=True NOT FOUND. The DFlash2 hook fix is not active, so the server is not the pinned image. Fix: docker image inspect $IMAGE ; then cd $AEON4_DIR && docker compose pull && docker compose up -d --force-recreate serve. If it is still missing, tell the owner."
    return 1
  fi
  auth=()
  [ -s "$AEON4_DIR/serve.env" ] && auth=(-H "Authorization: Bearer $(sed -n 's/^VLLM_API_KEY=//p' "$AEON4_DIR/serve.env")")
  reply="$(test_chat)"
  if [ -z "$reply" ]; then
    set_state "failed: the test chat request failed or returned no text after 6 tries. See: docker logs --tail 80 aeon4"
    return 1
  fi
  {
    echo ready
    echo "log check: attn_in=True"
    echo "test chat reply: $reply"
    echo "Base URL: http://localhost:$AEON4_PORT/v1"
    echo "Model name: aeon4"
  echo "Multi-node uses host networking, so the port is open on all interfaces and requires the API key in $AEON4_DIR/api-key."
  } > "$STATE"
  return 0
}

# Prints the current stage. Returns 0 = ready and verified, 75 = in progress, 1 = failed.
report() {
  local s st hs
  s="$(cat "$STATE" 2>/dev/null || echo none)"
  # A recorded failure is final until the next run starts a new deploy, even if a leftover
  # process still holds the lock.
  case "$s" in
    failed*) echo "AEON4 FAILED: ${s#failed: }"; echo "Fix the cause, then run this script again. Log: $LOG"; return 1 ;;
  esac
  if worker_running; then
    case "$s" in
      downloading*) echo "AEON4 IN PROGRESS: downloading, $(bytes_done) downloaded so far. Run this script again in 2 to 5 minutes." ;;
      pulling*) echo "AEON4 IN PROGRESS: pulling the image. Run this script again in 1 to 2 minutes." ;;
      loading*) echo "AEON4 IN PROGRESS: loading the model (health: $(health)). Run this script again in 1 to 2 minutes." ;;
      verifying*) echo "AEON4 IN PROGRESS: verifying the server. Run this script again in 1 minute." ;;
      *) echo "AEON4 IN PROGRESS: starting. Run this script again in 1 minute." ;;
    esac
    echo "Log: $LOG"
    return $RC_PROGRESS
  fi
  case "$s" in
    ready*|reverify*)
      hs="$(health)"
      rs="$(docker inspect -f '{{.State.Status}}' aeon4 2>/dev/null || echo missing)"
      if [ "$hs" = healthy ]; then
        if [ "$s" = reverify ]; then
          if reverify; then echo "AEON4 READY"; sed -n '2,$p' "$STATE"; return 0; fi
          s="$(cat "$STATE" 2>/dev/null || echo none)"
          echo "AEON4 FAILED: ${s#failed: }"; echo "Fix the cause, then run this script again. Log: $LOG"; return 1
        fi
        echo "AEON4 READY"; sed -n '2,$p' "$STATE"; return 0
      fi
      if [ "$rs" = exited ]; then
        ex="$(docker inspect -f '{{.State.ExitCode}}' aeon4 2>/dev/null || echo unknown)"
        oom="$(docker inspect -f '{{.State.OOMKilled}}' aeon4 2>/dev/null || echo unknown)"
        if [ "$ex" = 0 ] && [ "$oom" != true ]; then
          echo "AEON4 STOPPED: container aeon4 is stopped (exit code 0, not a crash). Start it again with: docker start aeon4"
          echo "Then run this script again until it prints AEON4 READY. Nothing was started or changed."
          return $RC_STOPPED
        fi
        echo "AEON4 FAILED: the server was ready, but container aeon4 stopped with exit code $ex$( [ "$oom" = true ] && echo ' (OOM killed)'). See: docker logs --tail 80 aeon4"; return 1
      fi
      case "$hs:$rs" in
        starting:*|*:restarting)
          # docker start was used and the server is still loading: not a failure.
          [ "$s" = reverify ] || set_state reverify
          echo "AEON4 IN PROGRESS: starting. Container aeon4 is starting (health: $hs). Run this script again in 1 minute."
          return $RC_PROGRESS ;;
      esac
      echo "AEON4 FAILED: the server was ready, but container aeon4 is now '$hs' (container status: $rs). See: docker logs --tail 80 aeon4"; return 1 ;;
    worker-started*)
      st="$(cstate aeon4)"
      case "$st" in
        running*) echo "AEON4 WORKER STARTED"; sed -n '2,$p' "$STATE"; return 0 ;;
        restarting*) echo "AEON4 IN PROGRESS: starting. The worker container is restarting. Run this script again in 1 minute."; return $RC_PROGRESS ;;
      esac
      if [ "${st%% *}" = exited ] && [ "${st##* }" = 0 ] && [ "$(docker inspect -f '{{.State.OOMKilled}}' aeon4 2>/dev/null)" != true ]; then
        echo "AEON4 STOPPED: container aeon4 is stopped (exit code 0, not a crash). Start it again with: docker start aeon4"
        echo "Then run this script again until it prints AEON4 WORKER STARTED. Nothing was started or changed."
        return $RC_STOPPED
      fi
      echo "AEON4 FAILED: the worker container is '$st'. See: docker logs --tail 80 aeon4"; return 1 ;;
    none) echo "AEON4 NOT STARTED: no deploy has run in $AEON4_DIR."; return 1 ;;
    *) echo "AEON4 FAILED: the background deploy stopped during '$s' (shell closed, reboot or kill). Run this script again to resume."; return 1 ;;
  esac
}

if [ "$STATUS_ONLY" = 1 ]; then report; exit $?; fi

if [ "$WORKER" = 0 ]; then
  if worker_running; then
    if [ "$WAIT" = 1 ]; then while worker_running; do sleep 10; done; report; exit $?; fi
    report; exit $?
  fi
  s="$(cat "$STATE" 2>/dev/null || echo none)"
  case "$s" in
    ready*|reverify*|worker-started*)
      if [ "$(cat "$AEON4_DIR/setup" 2>/dev/null)" = "$SETUP" ]; then
        report; rc=$?
        # 0 = ready, 75 = container still starting. Only a failure (1) falls through to a new deploy.
        if [ $rc = 0 ] || [ $rc = $RC_PROGRESS ] || [ $rc = $RC_STOPPED ]; then exit $rc; fi
      fi ;;
  esac
fi

# ---------------- preflight ----------------
AEON4_HEAD_IP="${AEON4_HEAD_IP:-}"
AEON4_NET_IF="${AEON4_NET_IF:-}"

echo "== AEON4 preflight: two DGX Sparks, TP=2, BF16 (measured config, Dec 16-17)"
arch="$(uname -m)"
[ "$arch" = aarch64 ] || fail "this image runs only on DGX Spark / GB10 (aarch64). This machine is $arch."
gpu="$(nvidia-smi --query-gpu=name --format=csv,noheader 2>/dev/null | head -1)"
case "$gpu" in *GB10*) ;; *) fail "GPU is '${gpu:-none detected}'. This image needs an NVIDIA GB10 (DGX Spark)." ;; esac
command -v docker >/dev/null 2>&1 || fail "docker is not installed."
cv="$(docker compose version --short 2>/dev/null)"
case "$cv" in 2.*|3.*|4.*|5.*) ;; *) fail "Docker Compose v2 or newer is required (found '${cv:-none}')." ;; esac
grep -q '"nvidia"' <<< "$(docker info --format '{{json .Runtimes}}' 2>/dev/null)" || fail "Docker cannot use the NVIDIA runtime. The NVIDIA Container Toolkit is needed. Ask the owner before installing anything."
for t in curl python3 ss flock setsid; do command -v "$t" >/dev/null 2>&1 || fail "$t is not installed."; done
[ -n "$AEON4_HEAD_IP" ] || fail "set AEON4_HEAD_IP to the head node's RoCE IPv4 address. Find it with: ip -4 -o addr show"
[ -n "$AEON4_NET_IF" ] || fail "set AEON4_NET_IF to this node's RoCE interface. Find it with: ibdev2netdev"
[ -d /dev/infiniband ] || fail "/dev/infiniband is missing. RDMA is needed for multi-node."
ip -o link show "$AEON4_NET_IF" >/dev/null 2>&1 || fail "interface $AEON4_NET_IF does not exist on this node. Run: ibdev2netdev"
AEON4_MY_IP="$(ip -4 -o addr show dev "$AEON4_NET_IF" | awk '{print $4}' | cut -d/ -f1 | head -1)"
[ -n "$AEON4_MY_IP" ] || fail "interface $AEON4_NET_IF has no IPv4 address."
if [ "$AEON4_MY_IP" = "$AEON4_HEAD_IP" ]; then RANK=0; else RANK=1; fi
map="$(ibdev2netdev 2>/dev/null)"
case "$AEON4_NET_IF" in
  enP2p*) twin="enp${AEON4_NET_IF#enP2p}" ;;
  enp*) twin="enP2p${AEON4_NET_IF#enp}" ;;
  *) twin="" ;;
esac
AEON4_IB_HCA="$(awk -v a="$AEON4_NET_IF" '$5==a {print $1}' <<< "$map" | paste -sd, -)"
twin_hca="$(awk -v b="$twin" 'b!="" && $5==b {print $1}' <<< "$map" | paste -sd, -)"
[ -n "$twin_hca" ] && AEON4_IB_HCA="${AEON4_IB_HCA:+$AEON4_IB_HCA,}$twin_hca"
[ -n "$AEON4_IB_HCA" ] || fail "could not find the RDMA devices for $AEON4_NET_IF. Run: ibdev2netdev"
echo "RDMA devices: $AEON4_IB_HCA"
export AEON4_IB_HCA
IS_HEAD=0; [ "$RANK" = 0 ] && IS_HEAD=1
echo "this node: ip $AEON4_MY_IP, rank $RANK, head $AEON4_HEAD_IP, interface $AEON4_NET_IF"
export AEON4_HEAD_IP AEON4_NET_IF AEON4_MY_IP RANK
if [ "$KIND" = single ]; then
  if [ "$AEON4_EXPOSE_LAN" = 1 ]; then
    [ -n "$AEON4_API_KEY" ] || fail "AEON4_EXPOSE_LAN=1 needs AEON4_API_KEY=<a long random key>."
    BIND=0.0.0.0
  else
    BIND=127.0.0.1
  fi
fi
names="$(docker ps -a --format '{{.Names}}' 2>/dev/null)"
if grep -qx aeon4 <<< "$names"; then
  proj="$(docker inspect -f '{{index .Config.Labels "com.docker.compose.project"}}' aeon4 2>/dev/null)"
  wd="$(docker inspect -f '{{index .Config.Labels "com.docker.compose.project.working_dir"}}' aeon4 2>/dev/null)"
  if [ "$proj" != aeon4 ] || [ "$wd" != "$AEON4_DIR" ]; then
    fail "a container named aeon4 already exists and was not created by this quick start. Ask the owner before stopping or removing it."
  fi
fi
running="$(docker ps --format '{{.Names}}' 2>/dev/null | grep -x aeon4 || true)"
if [ "${IS_HEAD:-1}" = 1 ]; then
  listeners="$(ss -ltnH 2>/dev/null | awk '{print $4}')"
  if grep -Eq "[:.]${AEON4_PORT}\$" <<< "$listeners" && [ -z "$running" ]; then
    fail "port $AEON4_PORT is used by another program. Nothing was stopped. Ask the owner, or rerun with AEON4_PORT=8001."
  fi
fi
complete() {
  python3 - "$1" <<'PY'
import json, os, sys
d = sys.argv[1]
idx = os.path.join(d, "model.safetensors.index.json")
if os.path.exists(idx):
    need = sorted(set(json.load(open(idx))["weight_map"].values()))
else:
    need = ["model.safetensors"] if os.path.exists(os.path.join(d, "model.safetensors")) else []
ok = bool(need) and all(os.path.exists(os.path.join(d, f)) for f in need) and os.path.exists(os.path.join(d, "config.json"))
sys.exit(0 if ok else 1)
PY
}
fstype="$(df --output=fstype "$HOME" | tail -1 | tr -d ' ')"
case "$fstype" in nfs|nfs4) fail "$HOME is on NFS ($fstype). The model must be on the local disk." ;; esac
if [ -z "$running" ]; then
  mem="$(free -g | awk '/Mem:/{print $7}')"
  [ "${mem:-0}" -ge "$MEM_GIB" ] || fail "need ${MEM_GIB} GiB available memory; have ${mem:-0} GiB. Ask the owner before stopping other programs."
fi
echo "preflight OK"

# ---------------- fetch the Compose file and download script ----------------
mkdir -p "$AEON4_DIR" "$AEON4_MODELS" || fail "cannot create $AEON4_DIR"
fetch() {
  curl -fsSL "$SRC/compose/$1" -o "$AEON4_DIR/$2.new" || fail "could not download $SRC/compose/$1"
  [ -s "$AEON4_DIR/$2.new" ] || fail "$SRC/compose/$1 is empty"
  if [ -f "$AEON4_DIR/$2" ] && ! cmp -s "$AEON4_DIR/$2" "$AEON4_DIR/$2.new"; then
    cp -p "$AEON4_DIR/$2" "$AEON4_DIR/$2.bak-$(date +%Y%m%d%H%M%S)"
    echo "note: $AEON4_DIR/$2 differed; the old file was backed up"
  fi
  mv "$AEON4_DIR/$2.new" "$AEON4_DIR/$2"
}
fetch "$COMPOSE_FILE" compose.yaml
fetch download.sh download.sh
grep -q '^services:' "$AEON4_DIR/compose.yaml" || fail "the downloaded compose.yaml is not a Compose file"

# ---------------- model folders ----------------
# Never modify a model folder this quick start did not create.
# Marker file .aeon4-quickstart-revision holds the pinned revision of a folder this quick start created.
# A folder with Hugging Face download metadata for the pinned revision and root-owned files is a download
# of the previous quick start version (it ran as root); it is adopted.
# A complete folder whose metadata is the pinned revision is reused as it is, without writing into it.
# Any other existing non-empty folder is left untouched, and <name>-<revision prefix> is used instead.
MARK=.aeon4-quickstart-revision
folder_state() {  # dir rev -> ours | reuse | adopt | absent | foreign
  python3 - "$1" "$2" "$MARK" <<'PY'
import json, os, sys
d, rev, mark = sys.argv[1:4]
if not os.path.isdir(d):
    print("absent"); sys.exit(0)
entries = os.listdir(d)
if not entries:
    print("absent"); sys.exit(0)
mp = os.path.join(d, mark)
if os.path.isfile(mp):
    print("ours" if open(mp).read().strip() == rev else "foreign"); sys.exit(0)
revs = set()
meta = os.path.join(d, ".cache", "huggingface", "download")
for root, _, files in os.walk(meta):
    for f in files:
        if f.endswith(".metadata"):
            try:
                revs.add(open(os.path.join(root, f)).readline().strip())
            except OSError:
                pass
idx = os.path.join(d, "model.safetensors.index.json")
try:
    need = sorted(set(json.load(open(idx))["weight_map"].values())) if os.path.exists(idx) else (["model.safetensors"] if os.path.exists(os.path.join(d, "model.safetensors")) else [])
except Exception:
    need = []
complete = bool(need) and all(os.path.exists(os.path.join(d, f)) for f in need) and os.path.exists(os.path.join(d, "config.json"))
if revs == {rev}:
    if complete:
        print("reuse"); sys.exit(0)
    root_owned = os.stat(d).st_uid == 0
    for root, dirs, files in os.walk(d):
        if root_owned: break
        for n in dirs + files:
            if os.lstat(os.path.join(root, n)).st_uid == 0:
                root_owned = True; break
    print("adopt" if root_owned else "foreign"); sys.exit(0)
print("foreign")
PY
}
# Sets CH_SUB and CH_WRITE for one model. Returns 1 if no safe folder exists.
choose_folder() {  # name rev
  local name="$1" rev="$2" c st
  CH_SUB=""; CH_WRITE=1
  for c in "$name" "$name-${rev:0:12}" "$name-${rev:0:12}-quickstart"; do
    st="$(folder_state "$AEON4_MODELS/$c" "$rev")"
    case "$st" in
      absent|ours|adopt) CH_SUB="$c"; CH_WRITE=1; return 0 ;;
      reuse) CH_SUB="$c"; CH_WRITE=0; return 0 ;;
    esac
  done
  return 1
}
PATHS="$AEON4_DIR/model-paths.env"
load_paths() {  # reuse the recorded choice if its folders are still usable
  local k v
  [ -f "$PATHS" ] || return 1
  AEON4_MODEL_SUBDIR="$(sed -n 's/^AEON4_MODEL_SUBDIR=//p' "$PATHS")"
  AEON4_DRAFT_SUBDIR="$(sed -n 's/^AEON4_DRAFT_SUBDIR=//p' "$PATHS")"
  AEON4_MODEL_WRITE="$(sed -n 's/^AEON4_MODEL_WRITE=//p' "$PATHS")"
  AEON4_DRAFT_WRITE="$(sed -n 's/^AEON4_DRAFT_WRITE=//p' "$PATHS")"
  [ -n "$AEON4_MODEL_SUBDIR" ] && [ -n "$AEON4_DRAFT_SUBDIR" ] || return 1
  for k in "$AEON4_MODEL_SUBDIR:$MODEL_REV" "$AEON4_DRAFT_SUBDIR:$DRAFT_REV"; do
    v="$(folder_state "$AEON4_MODELS/${k%%:*}" "${k##*:}")"
    case "$v" in absent|ours|adopt|reuse) ;; *) return 1 ;; esac
  done
  # A reused folder must stay read-only for us only while it is still complete and matching.
  [ "$AEON4_MODEL_WRITE" = 0 ] && [ "$(folder_state "$AEON4_MODELS/$AEON4_MODEL_SUBDIR" "$MODEL_REV")" != reuse ] && return 1
  [ "$AEON4_DRAFT_WRITE" = 0 ] && [ "$(folder_state "$AEON4_MODELS/$AEON4_DRAFT_SUBDIR" "$DRAFT_REV")" != reuse ] && return 1
  return 0
}
MODEL_REV="$(sed -n 's/^ *MODEL_REV: *"\(.*\)"/\1/p' "$AEON4_DIR/compose.yaml" | head -1)"
DRAFT_REV="$(sed -n 's/^ *DRAFT_REV: *"\(.*\)"/\1/p' "$AEON4_DIR/compose.yaml" | head -1)"
[ -n "$MODEL_REV" ] && [ -n "$DRAFT_REV" ] || fail "could not read the pinned revisions from $AEON4_DIR/compose.yaml"
if ! load_paths; then
  choose_folder "$MODEL_SUBDIR" "$MODEL_REV" || fail "$AEON4_MODELS/$MODEL_SUBDIR and its revision folders hold other files. Nothing was changed. Ask the owner."
  AEON4_MODEL_SUBDIR="$CH_SUB"; AEON4_MODEL_WRITE="$CH_WRITE"
  choose_folder "Qwen4-35B-A3B-DFlash2" "$DRAFT_REV" || fail "$AEON4_MODELS/Qwen4-35B-A3B-DFlash2 and its revision folders hold other files. Nothing was changed. Ask the owner."
  AEON4_DRAFT_SUBDIR="$CH_SUB"; AEON4_DRAFT_WRITE="$CH_WRITE"
  {
    echo "AEON4_MODEL_SUBDIR=$AEON4_MODEL_SUBDIR"
    echo "AEON4_DRAFT_SUBDIR=$AEON4_DRAFT_SUBDIR"
    echo "AEON4_MODEL_WRITE=$AEON4_MODEL_WRITE"
    echo "AEON4_DRAFT_WRITE=$AEON4_DRAFT_WRITE"
  } > "$PATHS"
fi
AEON4_UID="$(id -u)"; AEON4_GID="$(id -g)"
export AEON4_MODEL_SUBDIR AEON4_DRAFT_SUBDIR AEON4_MODEL_WRITE AEON4_DRAFT_WRITE AEON4_UID AEON4_GID
{
  echo "AEON4_MODEL_SUBDIR=$AEON4_MODEL_SUBDIR"
  echo "AEON4_DRAFT_SUBDIR=$AEON4_DRAFT_SUBDIR"
  echo "AEON4_MODEL_WRITE=$AEON4_MODEL_WRITE"
  echo "AEON4_DRAFT_WRITE=$AEON4_DRAFT_WRITE"
  echo "AEON4_UID=$AEON4_UID"
  echo "AEON4_GID=$AEON4_GID"
} > "$AEON4_DIR/.env"
echo "Model folder: $AEON4_MODELS/$AEON4_MODEL_SUBDIR$([ "$AEON4_MODEL_WRITE" = 0 ] && echo ' (existing complete copy of the pinned revision, reused unchanged)')"
echo "Drafter folder: $AEON4_MODELS/$AEON4_DRAFT_SUBDIR$([ "$AEON4_DRAFT_WRITE" = 0 ] && echo ' (existing complete copy of the pinned revision, reused unchanged)')"
if [ "$AEON4_MODEL_SUBDIR" != "$MODEL_SUBDIR" ]; then
  echo "note: $AEON4_MODELS/$MODEL_SUBDIR already exists and was not created by this quick start. It is left unchanged."
fi
if [ "$AEON4_DRAFT_SUBDIR" != "Qwen4-35B-A3B-DFlash2" ]; then
  echo "note: $AEON4_MODELS/Qwen4-35B-A3B-DFlash2 already exists and was not created by this quick start. It is left unchanged."
fi
if ! { complete "$AEON4_MODELS/$AEON4_MODEL_SUBDIR" && complete "$AEON4_MODELS/$AEON4_DRAFT_SUBDIR"; }; then
  disk="$(df -BG --output=avail "$HOME" | tail -1 | tr -dc 0-9)"
  [ "${disk:-0}" -ge "$DISK_GB" ] || fail "need ${DISK_GB}G free disk under $HOME for the download; have ${disk:-0}G."
  memkb="$(awk '/MemAvailable/{print $2}' /proc/meminfo)"
  [ "${memkb:-0}" -ge 12582912 ] || fail "need 12 GiB available memory for the download; have $(( ${memkb:-0} / 1048576 )) GiB. Ask the owner before stopping other programs."
fi

# ---------------- API key and bind ----------------
if [ "$KIND" = single ]; then
  if [ "$AEON4_EXPOSE_LAN" = 1 ]; then
    ( umask 077; printf 'VLLM_API_KEY=%s\n' "$AEON4_API_KEY" > "$AEON4_DIR/serve.env" )
  else
    : > "$AEON4_DIR/serve.env"
  fi
  export AEON4_BIND="$BIND"
else
  # Multi-node uses host networking, so the head API listens on all interfaces. Keeping it on
  # localhost without a key was not confirmed without a live run, so an API key is required.
  if [ -z "$AEON4_API_KEY" ]; then
    if [ -s "$AEON4_DIR/api-key" ]; then
      AEON4_API_KEY="$(cat "$AEON4_DIR/api-key")"
    else
      AEON4_API_KEY="$(python3 -c 'import secrets; print(secrets.token_hex(24))')"
    fi
  fi
  ( umask 077; printf '%s\n' "$AEON4_API_KEY" > "$AEON4_DIR/api-key" )
  if [ "${RANK:-0}" = 0 ]; then
    ( umask 077; printf 'VLLM_API_KEY=%s\n' "$AEON4_API_KEY" > "$AEON4_DIR/serve.env" )
  else
    : > "$AEON4_DIR/serve.env"
  fi
fi
export AEON4_PORT
echo "$SETUP" > "$AEON4_DIR/setup"

# ---------------- start the background deploy ----------------
if [ "$WORKER" = 0 ]; then
  SELF="$(readlink -f "$0" 2>/dev/null || true)"
  [ -f "$SELF" ] || fail "run this script from a saved file: curl ... -o aeon4-quickstart.sh && bash aeon4-quickstart.sh"
  # Run a private copy: fetching this script again must not change the file the background worker is reading.
  { cp "$SELF" "$AEON4_DIR/worker.sh.new" && mv "$AEON4_DIR/worker.sh.new" "$AEON4_DIR/worker.sh"; } || fail "cannot write $AEON4_DIR/worker.sh"
  set_state starting
  : >> "$LOG"
  AEON4_API_KEY="$AEON4_API_KEY" setsid nohup bash "$AEON4_DIR/worker.sh" --worker >> "$LOG" 2>&1 < /dev/null &
  sleep 2
  echo "Deploy started in the background. Log: $LOG"
  if [ "$WAIT" = 1 ]; then while worker_running; do sleep 10; done; report; exit $?; fi
  report; rc=$?
  [ $rc = 1 ] && exit 1
  exit $rc
fi

# ---------------- background worker ----------------
exec 9> "$LOCK"
flock -n 9 || exit 0
# Children must not inherit the lock fd: a process started by docker that outlives this worker
# would otherwise keep the lock held, and every later run would report IN PROGRESS.
docker() { command docker "$@" 9>&-; }
curl() { command curl "$@" 9>&-; }
sleep() { command sleep "$@" 9>&-; }
python3() { command python3 "$@" 9>&-; }
wfail() { set_state "failed: $*"; echo "AEON4 FAILED: $*"; exit 1; }
cd "$AEON4_DIR" || wfail "cannot enter $AEON4_DIR"
PROFILE_ARGS=()
if [ "$RANK" = 0 ]; then PROFILE_ARGS=(--profile head); else PROFILE_ARGS=(--profile worker); fi
echo "== $(date '+%F %T') pull, download and start ($SETUP)"
set_state pulling
docker compose "${PROFILE_ARGS[@]}" pull -q || wfail "docker compose pull failed. Check network access to ghcr.io."
digests="$(docker image inspect "$IMAGE" --format '{{join .RepoDigests ","}}' 2>/dev/null)"
grep -q "${IMAGE#*@}" <<< "$digests" || wfail "the pulled image does not have the pinned digest."
set_state downloading
docker compose up -d --no-deps download || wfail "could not start the download container. See: docker logs aeon4-download"
deadline=$(( $(date +%s) + 10800 ))
while :; do
  st="$(cstate aeon4-download)"
  case "$st" in
    "exited 0") break ;;
    exited*) docker logs --tail 30 aeon4-download; wfail "the download failed ($st). Run this script again to resume the download." ;;
  esac
  [ "$(date +%s)" -lt "$deadline" ] || wfail "the download did not finish in 3 hours. Run this script again to resume."
  sleep 10
done
set_state loading
docker compose "${PROFILE_ARGS[@]}" up -d || wfail "docker compose up failed. See: cd $AEON4_DIR && docker compose logs"
if [ "${IS_HEAD:-1}" != 1 ]; then
  sleep 5
  rs="$(docker inspect -f '{{.State.Status}}' aeon4 2>/dev/null || echo missing)"
  case "$rs" in running) ;; *) docker logs --tail 40 aeon4 2>/dev/null; wfail "the worker container is not running ($rs)." ;; esac
  { echo worker-started; echo "Worker rank $RANK is running. Check the head node: run the same command there; it prints AEON4 READY when the cluster is up."; } > "$STATE"
  echo "AEON4 WORKER STARTED"
  exit 0
fi
while :; do
  hs="$(health)"
  [ "$hs" = healthy ] && break
  rs="$(docker inspect -f '{{.State.Status}}' aeon4 2>/dev/null || echo missing)"
  case "$rs" in exited|dead) docker logs --tail 40 aeon4; wfail "the server container stopped ($rs). See Troubleshooting in AGENTS.md." ;; esac
  [ "$(date +%s)" -lt "$deadline" ] || { docker logs --tail 40 aeon4; wfail "not healthy after 3 hours. On multi-node setups, check that every node was started."; }
  sleep 10
done
set_state verifying
if grep -q 'attn_in=True' <<< "$(docker logs aeon4 2>&1)"; then
  echo "log check: attn_in=True"
else
  wfail "log check: attn_in=True NOT FOUND. The DFlash2 hook fix is not active, so the server is not the pinned image. Fix: docker image inspect $IMAGE ; then cd $AEON4_DIR && docker compose pull && docker compose up -d --force-recreate serve. If it is still missing, tell the owner."
fi
auth=()
[ -s "$AEON4_DIR/serve.env" ] && auth=(-H "Authorization: Bearer $(sed -n 's/^VLLM_API_KEY=//p' "$AEON4_DIR/serve.env")")
reply="$(test_chat)"
[ -n "$reply" ] || wfail "the test chat request failed or returned no text after 6 tries. See: docker logs --tail 80 aeon4"
echo "test chat reply: $reply"
{
  echo ready
  echo "log check: attn_in=True"
  echo "test chat reply: $reply"
  echo "Base URL: http://localhost:$AEON4_PORT/v1"
  echo "Model name: aeon4"
  echo "Multi-node uses host networking, so the port is open on all interfaces and requires the API key in $AEON4_DIR/api-key."
} > "$STATE"
echo "AEON4 READY"
