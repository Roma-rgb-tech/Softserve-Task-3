#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"
rm -rf build
python3 -m pip install \
  --requirement requirements.txt \
  --target build/python \
  --platform manylinux2014_x86_64 \
  --implementation cp \
  --python-version 3.13 \
  --only-binary=:all: \
  --no-compile \
  --no-warn-conflicts \
  --quiet
find build -exec touch -t 202001010000 {} +
