#!/usr/bin/env bash
# Creates backups/<timestamp>/{db.dump,moodledata.tar.gz}. The stack must be running.
set -euo pipefail
cd "$(dirname "$0")/.."

RETENTION_DAYS="${BACKUP_RETENTION:-}"
if [ -z "${RETENTION_DAYS}" ] && [ -f .env ]; then
  RETENTION_DAYS="$(grep -E '^BACKUP_RETENTION=' .env | cut -d= -f2- || true)"
fi
RETENTION_DAYS="${RETENTION_DAYS:-7}"

STAMP="$(date +%Y%m%d-%H%M%S)"
OUT="backups/${STAMP}"
mkdir -p "${OUT}"

echo "==> Dumping PostgreSQL..."
docker compose exec -T db sh -c 'pg_dump -U "$POSTGRES_USER" -d "$POSTGRES_DB" -Fc' > "${OUT}/db.dump"

echo "==> Archiving moodledata (skipping caches and sessions)..."
docker compose exec -T moodle tar -C /var/www -czf - \
  --exclude=moodledata/cache \
  --exclude=moodledata/localcache \
  --exclude=moodledata/sessions \
  --exclude=moodledata/temp \
  moodledata > "${OUT}/moodledata.tar.gz"

echo "==> Pruning backups older than ${RETENTION_DAYS} days..."
find backups -mindepth 1 -maxdepth 1 -type d -name '20*' -mtime +"${RETENTION_DAYS}" -exec rm -rf {} +

echo "Backup complete: ${OUT}"
ls -lh "${OUT}"
