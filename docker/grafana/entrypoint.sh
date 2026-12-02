#!/bin/sh
set -e

if [ -f "${GF_PATHS_DATA}/grafana.db" ]; then
  grafana cli admin reset-admin-password "${GF_SECURITY_ADMIN_PASSWORD}" >/dev/null
fi

exec /run.sh "$@"