#!/usr/bin/env bash
# Restores a backup created by backup.sh. Usage: scripts/restore.sh backups/<timestamp>
set -euo pipefail
cd "$(dirname "$0")/.."

DIR="${1:-}"
if [ -z "${DIR}" ] || [ ! -f "${DIR}/db.dump" ] || [ ! -f "${DIR}/moodledata.tar.gz" ]; then
  echo "Usage: $0 backups/<timestamp>   (folder must contain db.dump and moodledata.tar.gz)" >&2
  exit 1
fi

echo "This will REPLACE the current database and moodledata with: ${DIR}"
printf "Type 'yes' to continue: "
read -r answer
[ "${answer}" = "yes" ] || { echo "Aborted."; exit 1; }

echo "==> Stopping web and cron..."
docker compose stop moodle cron

echo "==> Starting database..."
docker compose up -d --wait db

echo "==> Restoring database..."
docker compose exec -T db sh -c \
  'pg_restore -U "$POSTGRES_USER" -d "$POSTGRES_DB" --clean --if-exists --no-owner --no-privileges' \
  < "${DIR}/db.dump"

echo "==> Restoring moodledata..."
docker compose run --rm --no-deps -T --user root --entrypoint sh moodle -c '
  find /var/www/moodledata -mindepth 1 -delete &&
  tar -xzf - -C /var/www &&
  chown -R www-data:www-data /var/www/moodledata
' < "${DIR}/moodledata.tar.gz"

echo "==> Starting everything..."
docker compose up -d

echo "Restore complete. Consider running: make purge-caches"
