(
# Connect opencode to AEON4. Backs up an existing config, then adds only the AEON4 provider and default model.
set -uo pipefail
AEON4_PORT="${AEON4_PORT:-8000}"
AEON4_BASE_URL="${AEON4_BASE_URL:-http://localhost:$AEON4_PORT/v1}"
AEON4_API_KEY="${AEON4_API_KEY:-sk-local}"
CFG="$HOME/.config/opencode/opencode.json"
command -v python3 >/dev/null 2>&1 || { echo "AEON4 STOP: python3 is not installed."; exit 1; }
python3 - "opencode" "$CFG" "$AEON4_BASE_URL" "$AEON4_API_KEY" <<'AEON4_MERGE_EOF'
import json, os, sys, shutil, time
kind, cfg, base, key = sys.argv[1:5]
if kind == "opencode":
    add = {"provider": {"aeon4": {"npm": "@ai-sdk/openai-compatible", "name": "AEON4",
            "options": {"baseURL": base, "apiKey": key},
            "models": {"aeon4": {"name": "aeon4", "tool_call": True}}}},
           "model": "aeon4/aeon4"}
    schema = {"$schema": "https://opencode.ai/config.json"}
else:
    add = {"models": {"providers": {"aeon4": {"baseUrl": base, "apiKey": key, "api": "openai-completions",
            "models": [{"id": "aeon4", "name": "aeon4", "contextWindow": 262144, "maxTokens": 16384}]}}},
           "agents": {"defaults": {"model": {"primary": "aeon4/aeon4"}}}}
    schema = {}
def merge(dst, src):
    for k, v in src.items():
        if isinstance(v, dict) and isinstance(dst.get(k), dict):
            merge(dst[k], v)
        else:
            dst[k] = v
    return dst
if os.path.exists(cfg):
    bak = cfg + ".bak-before-aeon4-" + time.strftime("%Y%m%d%H%M%S")
    shutil.copy2(cfg, bak)
    print("Existing", cfg, "was backed up to", bak)
    try:
        cur = json.load(open(cfg))
    except Exception as e:
        print("AEON4 STOP:", cfg, "is not plain JSON (", e, "). It was not changed. Add the AEON4 provider by hand.")
        sys.exit(1)
    if not isinstance(cur, dict):
        print("AEON4 STOP:", cfg, "is not a JSON object. It was not changed.")
        sys.exit(1)
else:
    cur = dict(schema)
os.makedirs(os.path.dirname(cfg), exist_ok=True)
merge(cur, add)
tmp = cfg + ".aeon4-tmp"
with open(tmp, "w") as f:
    json.dump(cur, f, indent=2)
    f.write("\n")
os.replace(tmp, cfg)
print("Wrote", cfg)
AEON4_MERGE_EOF
)
