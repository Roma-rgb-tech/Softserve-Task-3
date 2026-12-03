#!/bin/sh
set -eu

ollama serve &
server=$!

trap 'kill -TERM "$server" 2>/dev/null; wait "$server"' TERM INT

until curl -fs http://127.0.0.1:11434 > /dev/null; do
  sleep 1
done

if [ -n "${OLLAMA_NUM_THREAD:-}" ]; then
  printf 'FROM %s\nPARAMETER num_thread %s\n' "$OLLAMA_MODEL" "$OLLAMA_NUM_THREAD" > /tmp/Modelfile
  ollama create "$OLLAMA_MODEL" -f /tmp/Modelfile
  rm -f /tmp/Modelfile
fi

curl -fsS --max-time 600 http://127.0.0.1:11434/api/generate \
  -d "{\"model\":\"${OLLAMA_MODEL}\",\"keep_alive\":-1}" > /dev/null || true

wait "$server"