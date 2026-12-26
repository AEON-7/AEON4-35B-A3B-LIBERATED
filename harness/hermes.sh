(
# Connect Hermes Agent to AEON4. Backs up an existing config and does not overwrite it.
set -uo pipefail
AEON4_PORT="${AEON4_PORT:-8000}"
AEON4_BASE_URL="${AEON4_BASE_URL:-http://localhost:$AEON4_PORT/v1}"
AEON4_API_KEY="${AEON4_API_KEY:-sk-local}"
CFG="$HOME/.hermes/config.yaml"
mkdir -p "$HOME/.hermes"
if [ -e "$CFG" ]; then
  BAK="$CFG.bak-before-aeon4-$(date +%Y%m%d%H%M%S)"
  cp -p "$CFG" "$BAK"
  echo "Existing $CFG was backed up to $BAK and was NOT changed."
  echo "Add or change these keys under the top-level 'model:' key in $CFG:"
  printf 'model:\n  default: aeon4\n  provider: custom\n  base_url: %s\n  api_key: %s\n  context_length: 262144\n' "$AEON4_BASE_URL" "$AEON4_API_KEY"
  exit 0
fi
cat > "$CFG" <<YAML
model:
  default: aeon4
  provider: custom
  base_url: $AEON4_BASE_URL
  api_key: $AEON4_API_KEY
  context_length: 262144
YAML
echo "Wrote $CFG"
)
