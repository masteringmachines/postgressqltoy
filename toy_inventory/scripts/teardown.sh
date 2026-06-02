#!/usr/bin/env bash
# Drops the database — destructive!
set -euo pipefail
DB="${1:-toy_inventory}"
read -rp "Drop database '${DB}'? [y/N] " confirm
[[ "$confirm" == "y" ]] && dropdb "${DB}" && echo "Dropped." || echo "Aborted."
