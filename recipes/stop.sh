#!/usr/bin/env bash
# Stop and remove the aeon4 server.
set -euo pipefail
docker rm -f aeon4 2>/dev/null && echo "stopped aeon4" || echo "no aeon4 container"
echo "the downloaded model and drafter stay on disk."
