#!/usr/bin/env bash
# Runs Moodle's scheduled tasks on a fixed interval (default: every 60 seconds).
set -u

MOODLE_ROOT="/var/www/html"
CLI_DIR="${MOODLE_ROOT}/admin/cli"
[ -d "${CLI_DIR}" ] || CLI_DIR="${MOODLE_ROOT}/public/admin/cli"

INTERVAL="${CRON_INTERVAL:-60}"
cd "${MOODLE_ROOT}"

echo "[cron] starting; running every ${INTERVAL}s"
while true; do
  php "${CLI_DIR}/cron.php" --keep-alive=0 || echo "[cron] run failed (exit $?)" >&2
  sleep "${INTERVAL}"
done
