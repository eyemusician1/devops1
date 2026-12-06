#!/usr/bin/env bash
# Container entrypoint: waits for the database, installs or upgrades Moodle, then starts Apache.
set -euo pipefail

MOODLE_ROOT="/var/www/html"
CLI_DIR="${MOODLE_ROOT}/admin/cli"
[ -d "${CLI_DIR}" ] || CLI_DIR="${MOODLE_ROOT}/public/admin/cli"

log() { echo "[entrypoint] $*"; }

# Exit code: 0 = Moodle tables exist, 1 = database is empty, 2 = cannot connect.
db_state() {
  php <<'PHP'
<?php
$pw  = addcslashes((string) getenv('DB_PASSWORD'), "'\\");
$dsn = sprintf(
    "host=%s port=%s dbname=%s user=%s password='%s'",
    getenv('DB_HOST'), getenv('DB_PORT') ?: '5432', getenv('DB_NAME'), getenv('DB_USER'), $pw
);
$c = @pg_connect($dsn);
if (!$c) { exit(2); }
$table = 'public.' . (getenv('DB_PREFIX') ?: 'mdl_') . 'config';
$res = pg_query_params($c, 'SELECT to_regclass($1)', [$table]);
$row = pg_fetch_row($res);
exit(!empty($row[0]) ? 0 : 1);
PHP
}

state=2
for i in $(seq 1 30); do
  state=0
  db_state || state=$?
  [ "${state}" -ne 2 ] && break
  log "waiting for the database (${i}/30)..."
  sleep 2
done
if [ "${state}" -eq 2 ]; then
  log "ERROR: database is unreachable"
  exit 1
fi

if [ "${AUTO_INSTALL:-true}" = "true" ]; then
  if [ "${state}" -eq 1 ]; then
    log "empty database: installing Moodle (this takes a few minutes)..."
    runuser -u www-data -- php "${CLI_DIR}/install_database.php" \
      --lang=en \
      --adminuser="${MOODLE_ADMIN_USER:?}" \
      --adminpass="${MOODLE_ADMIN_PASSWORD:?}" \
      --adminemail="${MOODLE_ADMIN_EMAIL:?}" \
      --fullname="${MOODLE_SITE_FULLNAME:-DevOps Learning Lab}" \
      --shortname="${MOODLE_SITE_SHORTNAME:-DevOps Lab}" \
      --agree-license
    log "install finished"
  else
    log "existing install found: running the upgrade check..."
    runuser -u www-data -- php "${CLI_DIR}/upgrade.php" --non-interactive \
      || log "WARNING: the upgrade step reported a problem; check the output above"
  fi
else
  log "AUTO_INSTALL is not 'true': skipping install/upgrade (use the web installer)"
fi

exec docker-php-entrypoint "$@"
