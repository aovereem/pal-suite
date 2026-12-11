#!/bin/sh
# Builds Pals-<version>.zip with only what the game loads (no tests/tools/dev).
# Usage: sh dev/make-zip.sh [version]   (run from the repo root)
set -e
v=${1:-$(date +%Y-%m-%d)}
git archive --format=zip -o "Pals-$v.zip" HEAD
echo "wrote Pals-$v.zip"
