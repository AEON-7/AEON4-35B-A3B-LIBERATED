(
# Check AEON4 from any OpenAI-compatible client settings. Changes no files.
AEON4_PORT="${AEON4_PORT:-8000}"
AEON4_BASE_URL="${AEON4_BASE_URL:-http://localhost:$AEON4_PORT/v1}"
AEON4_API_KEY="${AEON4_API_KEY:-sk-local}"
echo "Base URL: $AEON4_BASE_URL"
echo "Model name: aeon4"
echo "API key: $AEON4_API_KEY (the server accepts any key unless it was started with AEON4_API_KEY set)"
echo "Context length: 262144"
curl -s -H "Authorization: Bearer $AEON4_API_KEY" "$AEON4_BASE_URL/models" | python3 -c 'import sys,json; print([m["id"] for m in json.load(sys.stdin)["data"]])'
)
