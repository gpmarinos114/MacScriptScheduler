#!/bin/bash
# Build and launch MacScheduler as a proper .app bundle
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

bash build_app.sh "$@"
