#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
exec flutter run -d chrome --web-hostname=localhost --web-port=46757 "$@"
