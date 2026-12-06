#!/usr/bin/env bash
# Populates the scaffolded devops-lms project with working content.
#
# Usage (from the project root, i.e. the folder that contains docker-compose.yml):
#   bash populate.sh            # fills only files that are still empty
#   FORCE=1 bash populate.sh    # overwrites everything (careful: loses your edits)

set -eu

if [ ! -d moodle ] || [ ! -d scripts ] || [ ! -d docs ]; then
  echo "Run this from the devops-lms project root (scaffold.sh must have been run first)." >&2
  exit 1
fi

write_file() {
  local path="$1"
  if [ -s "$path" ] && [ "${FORCE:-0}" != "1" ]; then
    echo "skip   $path (not empty; use FORCE=1 to overwrite)"
    cat >/dev/null
    return 0
  fi
  mkdir -p "$(dirname "$path")"
  cat > "$path"
  echo "write  $path"
}

rand() {
  LC_ALL=C tr -dc 'A-Za-z0-9' </dev/urandom | head -c "${1:-20}" || true
}

TAB="$(printf '\t')"

# ============================================================================
# .gitignore / .dockerignore
# ============================================================================
write_file .gitignore <<'__EOF__'
# Secrets and local state
.env

# Backups can be large and contain user data
backups/*
!backups/.gitkeep

# Editor / OS noise
.DS_Store
Thumbs.db
*.swp
*.log
__EOF__

write_file .dockerignore <<'__EOF__'
.git
.env
backups
docs
course-content
*.md
__EOF__

# ============================================================================
# .env.example and .env (real secrets are generated randomly)
# ============================================================================
write_file .env.example <<'__EOF__'
# Copy to .env and change the values:  cp .env.example .env

# --- Versions (pin these; avoid "latest") ---
MOODLE_BRANCH=MOODLE_503_STABLE
PHP_VERSION=8.4
POSTGRES_VERSION=17

# --- Networking ---
MOODLE_PORT=8080
MOODLE_URL=http://localhost:8080

# --- Database ---
DB_NAME=moodle
DB_USER=moodle
DB_PASSWORD=change-me

# --- First-run install (Moodle admin password must have upper, lower, digit and symbol) ---
AUTO_INSTALL=true
MOODLE_ADMIN_USER=admin
MOODLE_ADMIN_PASSWORD="Change-me-1!"
MOODLE_ADMIN_EMAIL=admin@example.com
MOODLE_SITE_FULLNAME="DevOps Learning Lab"
MOODLE_SITE_SHORTNAME="DevOps Lab"

# --- Operations ---
BACKUP_RETENTION=7
CRON_INTERVAL=60
__EOF__

write_file .env <<__EOF__
MOODLE_BRANCH=MOODLE_503_STABLE
PHP_VERSION=8.4
POSTGRES_VERSION=17

MOODLE_PORT=8080
MOODLE_URL=http://localhost:8080

DB_NAME=moodle
DB_USER=moodle
DB_PASSWORD=$(rand 24)

AUTO_INSTALL=true
MOODLE_ADMIN_USER=admin
MOODLE_ADMIN_PASSWORD="Lms-$(rand 12)-9!"
MOODLE_ADMIN_EMAIL=admin@example.com
MOODLE_SITE_FULLNAME="DevOps Learning Lab"
MOODLE_SITE_SHORTNAME="DevOps Lab"

BACKUP_RETENTION=7
CRON_INTERVAL=60
__EOF__

# ============================================================================
# docker-compose.yml
# ============================================================================
write_file docker-compose.yml <<'__EOF__'
# DevOps LMS: local Moodle stack (Moodle web + PostgreSQL + cron worker)
name: devops-lms

x-moodle-build: &moodle-build
  context: ./moodle
  args:
    PHP_VERSION: ${PHP_VERSION:-8.4}
    MOODLE_BRANCH: ${MOODLE_BRANCH:-MOODLE_503_STABLE}

x-moodle-env: &moodle-env
  MOODLE_URL: ${MOODLE_URL:-http://localhost:8080}
  DB_HOST: db
  DB_PORT: "5432"
  DB_NAME: ${DB_NAME:?set DB_NAME in .env}
  DB_USER: ${DB_USER:?set DB_USER in .env}
  DB_PASSWORD: ${DB_PASSWORD:?set DB_PASSWORD in .env}
  DB_PREFIX: mdl_

services:
  db:
    image: postgres:${POSTGRES_VERSION:-17}
    restart: unless-stopped
    environment:
      POSTGRES_DB: ${DB_NAME}
      POSTGRES_USER: ${DB_USER}
      POSTGRES_PASSWORD: ${DB_PASSWORD}
    volumes:
      - pgdata:/var/lib/postgresql/data
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U $${POSTGRES_USER} -d $${POSTGRES_DB}"]
      interval: 5s
      timeout: 3s
      retries: 20
    security_opt:
      - no-new-privileges:true

  moodle:
    build: *moodle-build
    image: devops-lms-moodle:${MOODLE_BRANCH:-MOODLE_503_STABLE}
    restart: unless-stopped
    depends_on:
      db:
        condition: service_healthy
    environment:
      <<: *moodle-env
      AUTO_INSTALL: ${AUTO_INSTALL:-true}
      MOODLE_ADMIN_USER: ${MOODLE_ADMIN_USER:-admin}
      MOODLE_ADMIN_PASSWORD: ${MOODLE_ADMIN_PASSWORD:?set MOODLE_ADMIN_PASSWORD in .env}
      MOODLE_ADMIN_EMAIL: ${MOODLE_ADMIN_EMAIL:-admin@example.com}
      MOODLE_SITE_FULLNAME: ${MOODLE_SITE_FULLNAME:-DevOps Learning Lab}
      MOODLE_SITE_SHORTNAME: ${MOODLE_SITE_SHORTNAME:-DevOps Lab}
    ports:
      # Bound to loopback only: reachable from this machine, not from your network.
      - "127.0.0.1:${MOODLE_PORT:-8080}:80"
    volumes:
      - moodledata:/var/www/moodledata
    healthcheck:
      test: ["CMD-SHELL", "curl -fsS -o /dev/null http://localhost/ || exit 1"]
      interval: 30s
      timeout: 10s
      retries: 5
      # First start installs Moodle before Apache listens, which can take several minutes.
      start_period: 600s
    security_opt:
      - no-new-privileges:true

  cron:
    build: *moodle-build
    image: devops-lms-moodle:${MOODLE_BRANCH:-MOODLE_503_STABLE}
    restart: unless-stopped
    user: www-data
    entrypoint: ["bash", "/usr/local/bin/cron.sh"]
    command: []
    depends_on:
      moodle:
        condition: service_healthy
    environment:
      <<: *moodle-env
      CRON_INTERVAL: ${CRON_INTERVAL:-60}
    volumes:
      - moodledata:/var/www/moodledata
      - ./scripts/cron.sh:/usr/local/bin/cron.sh:ro
    security_opt:
      - no-new-privileges:true

volumes:
  pgdata:
  moodledata:
__EOF__

# ============================================================================
# moodle/Dockerfile
# ============================================================================
write_file moodle/Dockerfile <<'__EOF__'
# syntax=docker/dockerfile:1

# Use a PHP release that includes the October 2026 "PHP2Shell" fixes
# (8.4.27+ or 8.3.36+). Rebuild with --pull (make build) to get the newest patch.
ARG PHP_VERSION=8.4
FROM php:${PHP_VERSION}-apache

ARG MOODLE_BRANCH=MOODLE_503_STABLE

LABEL org.opencontainers.image.title="devops-lms-moodle" \
      org.opencontainers.image.description="Local Moodle for learning DevOps" \
      moodle.branch="${MOODLE_BRANCH}"

# --- PHP extensions and system packages Moodle needs -------------------------
RUN set -eux; \
    apt-get update; \
    apt-get install -y --no-install-recommends \
        curl unzip ghostscript \
        libfreetype6-dev libjpeg-dev libpng-dev \
        libicu-dev libzip-dev libxml2-dev libpq-dev; \
    docker-php-ext-configure gd --with-freetype --with-jpeg; \
    docker-php-ext-install -j"$(nproc)" gd intl zip soap exif pgsql; \
    if ! php -m | grep -qi 'opcache'; then docker-php-ext-install opcache; fi; \
    a2enmod rewrite headers; \
    rm -rf /var/lib/apt/lists/*

# --- Moodle source (pinned branch, shallow clone, no .git in the image) ------
RUN set -eux; \
    apt-get update; \
    apt-get install -y --no-install-recommends git; \
    git clone --depth 1 --branch "${MOODLE_BRANCH}" https://github.com/moodle/moodle.git /var/www/html; \
    rm -rf /var/www/html/.git; \
    apt-get purge -y --auto-remove git; \
    rm -rf /var/lib/apt/lists/*

# --- Apache: serve /public when the Moodle version has one (5.1+) -----------
RUN set -eux; \
    docroot=/var/www/html; \
    if [ -d "${docroot}/public" ]; then docroot="${docroot}/public"; fi; \
    { \
      echo 'ServerName localhost'; \
      echo '<VirtualHost *:80>'; \
      echo "  DocumentRoot ${docroot}"; \
      echo "  <Directory ${docroot}>"; \
      echo '    Options -Indexes +FollowSymLinks'; \
      echo '    AllowOverride None'; \
      echo '    AcceptPathInfo On'; \
      echo '    Require all granted'; \
      if [ -f "${docroot}/r.php" ]; then echo '    FallbackResource /r.php'; fi; \
      echo '  </Directory>'; \
      echo '  ErrorLog ${APACHE_LOG_DIR}/error.log'; \
      echo '  CustomLog ${APACHE_LOG_DIR}/access.log combined'; \
      echo '</VirtualHost>'; \
    } > /etc/apache2/sites-available/000-default.conf

# --- Configuration -----------------------------------------------------------
COPY php.ini /usr/local/etc/php/conf.d/zz-moodle.ini
COPY config.php /var/www/html/config.php
COPY entrypoint.sh /usr/local/bin/entrypoint.sh

# Code is read-only for the web user; only moodledata is writable.
RUN set -eux; \
    chmod +x /usr/local/bin/entrypoint.sh; \
    chown -R root:root /var/www/html; \
    chmod -R a+rX,go-w /var/www/html; \
    mkdir -p /var/www/moodledata; \
    chown www-data:www-data /var/www/moodledata; \
    chmod 0770 /var/www/moodledata

WORKDIR /var/www/html

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
CMD ["apache2-foreground"]
__EOF__

# ============================================================================
# moodle/php.ini
# ============================================================================
write_file moodle/php.ini <<'__EOF__'
; Moodle-specific PHP settings (loaded after the image defaults)

memory_limit = 512M
max_execution_time = 300
max_input_vars = 5000
upload_max_filesize = 100M
post_max_size = 100M
date.timezone = UTC

; Hardening
expose_php = Off
display_errors = Off
log_errors = On
error_log = /proc/self/fd/2
zend.exception_ignore_args = On

; Interim mitigation recommended for the PHP2Shell issues. Moodle does not use it.
session.upload_progress.enabled = 0

; OPcache
opcache.enable = 1
opcache.memory_consumption = 256
opcache.max_accelerated_files = 20000
opcache.validate_timestamps = 1
opcache.revalidate_freq = 60
__EOF__

# ============================================================================
# moodle/config.php (all settings come from environment variables)
# ============================================================================
write_file moodle/config.php <<'__EOF__'
<?php  // Moodle configuration. Values come from environment variables (see docker-compose.yml).

unset($CFG);
global $CFG;
$CFG = new stdClass();

// --- Database -----------------------------------------------------------------
$CFG->dbtype    = 'pgsql';
$CFG->dblibrary = 'native';
$CFG->dbhost    = getenv('DB_HOST') ?: 'db';
$CFG->dbname    = getenv('DB_NAME') ?: 'moodle';
$CFG->dbuser    = getenv('DB_USER') ?: 'moodle';
$CFG->dbpass    = getenv('DB_PASSWORD') ?: '';
$CFG->prefix    = getenv('DB_PREFIX') ?: 'mdl_';
$CFG->dboptions = [
    'dbpersist' => 0,
    'dbport'    => getenv('DB_PORT') ?: '5432',
    'dbsocket'  => '',
];

// --- Site ---------------------------------------------------------------------
$CFG->wwwroot  = rtrim(getenv('MOODLE_URL') ?: 'http://localhost:8080', '/');
$CFG->dataroot = '/var/www/moodledata';
$CFG->admin    = 'admin';
$CFG->directorypermissions = 02770;

// --- Security: this is a local, direct-access setup (no reverse proxy) --------------
$CFG->reverseproxy = false;
$CFG->sslproxy     = false;

// --- Debugging (uncomment while troubleshooting) --------------------------------
// @error_reporting(E_ALL | E_STRICT);
// @ini_set('display_errors', '1');
// $CFG->debug = (E_ALL | E_STRICT);
// $CFG->debugdisplay = 1;

// Moodle 5.1+ keeps its code in /public; older versions keep it in the root.
$moodlesetup = is_file(__DIR__ . '/public/lib/setup.php')
    ? __DIR__ . '/public/lib/setup.php'
    : __DIR__ . '/lib/setup.php';

require_once($moodlesetup); // There is no php closing tag in this file, it is intentional.
__EOF__

# ============================================================================
# moodle/entrypoint.sh
# ============================================================================
write_file moodle/entrypoint.sh <<'__EOF__'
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
__EOF__
chmod +x moodle/entrypoint.sh

# ============================================================================
# scripts/cron.sh (runs inside the cron container)
# ============================================================================
write_file scripts/cron.sh <<'__EOF__'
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
  php "${CLI_DIR}/cron.php" || echo "[cron] run failed (exit $?)" >&2
  sleep "${INTERVAL}"
done
__EOF__
chmod +x scripts/cron.sh

# ============================================================================
# scripts/backup.sh
# ============================================================================
write_file scripts/backup.sh <<'__EOF__'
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
__EOF__
chmod +x scripts/backup.sh

# ============================================================================
# scripts/restore.sh
# ============================================================================
write_file scripts/restore.sh <<'__EOF__'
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
__EOF__
chmod +x scripts/restore.sh

# ============================================================================
# Makefile (recipe lines are written with 4 spaces here and converted to tabs)
# ============================================================================
sed "s/^    /${TAB}/" <<'__EOF__' | write_file Makefile
# DevOps LMS: everyday commands. Run `make help`.
COMPOSE ?= docker compose
.DEFAULT_GOAL := help
.PHONY: help build up down restart ps logs shell psql purge-caches php-version backup restore nuke

help: ## Show available commands
    @grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*## "} {printf "  %-14s %s\n", $$1, $$2}'

build: ## Build the Moodle image (pulls the newest base image)
    $(COMPOSE) build --pull

up: ## Start the stack in the background
    $(COMPOSE) up -d

down: ## Stop and remove containers (data volumes are kept)
    $(COMPOSE) down

restart: ## Restart the web and cron containers
    $(COMPOSE) restart moodle cron

ps: ## Show container status
    $(COMPOSE) ps

logs: ## Follow logs from all services
    $(COMPOSE) logs -f --tail=100

shell: ## Open a shell in the Moodle container
    $(COMPOSE) exec moodle bash

psql: ## Open a psql session in the database container
    $(COMPOSE) exec db sh -c 'psql -U "$$POSTGRES_USER" -d "$$POSTGRES_DB"'

purge-caches: ## Clear all Moodle caches
    $(COMPOSE) exec -u www-data moodle sh -c 'd=admin/cli; [ -d "$$d" ] || d=public/admin/cli; php "$$d/purge_caches.php"'

php-version: ## Show the PHP version baked into the image
    $(COMPOSE) run --rm --no-deps --entrypoint php moodle -v

backup: ## Back up the database and moodledata into ./backups
    ./scripts/backup.sh

restore: ## Restore a backup: make restore BACKUP=backups/<timestamp>
    @test -n "$(BACKUP)" || { echo "Usage: make restore BACKUP=backups/<timestamp>"; exit 1; }
    ./scripts/restore.sh "$(BACKUP)"

nuke: ## DANGER: delete containers AND all data volumes
    @printf "This deletes the database and moodledata. Type 'yes' to continue: "; read a; [ "$$a" = "yes" ]
    $(COMPOSE) down -v
__EOF__

# ============================================================================
# README.md
# ============================================================================
write_file README.md <<'__EOF__'
# DevOps LMS (local Moodle)

A personal, local, containerized Moodle site for learning the DevOps role. It runs on your own machine, is reachable only from `localhost`, and costs nothing.

## Stack

| Piece | Choice | Why |
|---|---|---|
| LMS | Moodle (pinned stable branch, see `.env`) | Full-featured, free, open source |
| Runtime | PHP + Apache in one container | One simple image, easy to reason about |
| Database | PostgreSQL | Supported by Moodle, reliable, easy to back up |
| Scheduler | Small `cron` container | Moodle needs its cron job to run |
| Orchestration | Docker Compose | Right size for one machine |

## Quick start

```bash
make build     # build the image (downloads Moodle, takes a few minutes)
make up        # start the stack; the first start installs Moodle
make logs      # watch progress
```

Then open <http://localhost:8080> and log in with `MOODLE_ADMIN_USER` / `MOODLE_ADMIN_PASSWORD` from `.env`.

The first start can take 5 to 10 minutes because Moodle installs its database before the web server starts listening.

## Everyday commands

Run `make help` for the full list. The important ones: `make up`, `make down`, `make logs`, `make backup`, `make restore BACKUP=backups/<timestamp>`.

## Project layout

```
moodle/            Dockerfile, php.ini, config.php, entrypoint.sh
scripts/           cron.sh, backup.sh, restore.sh
backups/           Local backups (git-ignored)
docs/              Architecture, runbook, upgrade notes
course-content/    Curriculum outlines (one folder per module)
docker-compose.yml The whole stack
.env               Local secrets and versions (git-ignored)
```

## Security notes

- The site is bound to `127.0.0.1` only. Do not expose it to the internet without a reverse proxy, HTTPS and regular patching.
- Keep PHP patched: rebuild regularly with `make build` and check `make php-version`.
- Never commit `.env`.

See `docs/` for details.
__EOF__

# ============================================================================
# docs/
# ============================================================================
write_file docs/architecture.md <<'__EOF__'
# Architecture

## Context

A single learner runs a Moodle LMS locally to study DevOps. Priorities: simple, reproducible, cheap, easy to back up and upgrade.

## Diagram

```
Browser ──> 127.0.0.1:8080
                 │
        ┌────────┴──────────────────────────────┐
        │ Docker Compose project: devops-lms    │
        │                                       │
        │  moodle (PHP + Apache) ──> db (PostgreSQL)
        │   │                          │        │
        │  cron (same image) ──────────┘        │
        │   │                                   │
        │  volume: moodledata   volume: pgdata  │
        └───────────────────────────────────────┘
```

## Components

| Component | Responsibility |
|---|---|
| `moodle` | Serves the site. On start, installs Moodle if the DB is empty, or runs the upgrade check. |
| `cron` | Same image, runs Moodle's scheduled tasks every minute. |
| `db` | PostgreSQL, data in the `pgdata` volume. Not published on any port. |
| `moodledata` volume | User uploads, course files, and Moodle's working data. |

## Decisions

1. **Single container for web + PHP.** One process family to manage. Splitting nginx and PHP-FPM adds moving parts without benefit for one user.
2. **Code baked into the image.** Moodle's source is cloned at build time from a pinned branch. Upgrades are rebuilds, which is repeatable and easy to roll back.
3. **Config from environment variables.** `config.php` contains no secrets; `.env` holds them and is git-ignored.
4. **Named volumes for state.** Containers are disposable; only `pgdata` and `moodledata` matter.
5. **Loopback-only port binding.** The site is not reachable from your network.
6. **Dedicated cron container.** Keeps scheduled work out of the web process and visible in `docker compose ps`.
7. **Backups are a script, not a service.** `make backup` dumps the DB and archives `moodledata`.

## Deliberately not included

Reverse proxy and HTTPS, Redis, Kubernetes, monitoring stack, CI for the platform. Add them later as learning exercises (modules 5 to 8) rather than as requirements.

## Future options

- Redis (or Valkey) for caching if pages feel slow.
- A reverse proxy with local HTTPS if you want to practice TLS.
- Prometheus and Grafana to practice observability against a real app.
__EOF__

write_file docs/runbook.md <<'__EOF__'
# Runbook

## Start, stop, inspect

| Task | Command |
|---|---|
| Build image | `make build` |
| Start | `make up` |
| Stop (keep data) | `make down` |
| Status | `make ps` |
| Logs | `make logs` |
| Shell in Moodle container | `make shell` |
| SQL shell | `make psql` |
| Clear Moodle caches | `make purge-caches` |

## First start

1. `make build && make up`
2. `make logs` and wait for the install to finish (several minutes).
3. Open http://localhost:8080 and sign in with the admin credentials from `.env`.

## Backup and restore

- Backup: `make backup` (creates `backups/<timestamp>/`).
- Restore: `make restore BACKUP=backups/<timestamp>`.
- Test a restore once after your first backup, before you rely on it.
- Copy `backups/` somewhere off this machine now and then.

## Troubleshooting

| Symptom | Check |
|---|---|
| Page does not load right after `make up` | The first install takes minutes. Watch `make logs`. |
| `moodle` shows unhealthy | `make logs`; look for DB errors or install failures. |
| Redirects to the wrong URL or login loops | `MOODLE_URL` in `.env` must exactly match the URL in your browser, including the port. |
| Port already in use | Change `MOODLE_PORT` and `MOODLE_URL` in `.env`, then `make up`. |
| Scheduled tasks not running | `docker compose logs cron`. Moodle's admin page *Server > Tasks* shows the last run. |
| `database is unreachable` | `docker compose ps`; make sure `db` is healthy and the password in `.env` has not changed after the first start. |
| Changed `DB_PASSWORD` after first start | PostgreSQL keeps the original password in its volume. Change it inside PostgreSQL, or run `make nuke` to start fresh. |
| Want a clean slate | `make nuke` (deletes all data). |

## Windows notes

Keep shell scripts with LF line endings. In VS Code, set the end-of-line indicator in the status bar to `LF` for `*.sh` files and the `Makefile`.
__EOF__

write_file docs/upgrade-notes.md <<'__EOF__'
# Upgrade notes

## Upgrading Moodle

1. `make backup`
2. Edit `MOODLE_BRANCH` in `.env` (for a newer Moodle version) or leave it to pick up the latest fixes on the same branch.
3. `make build` (pulls the newest PHP base image and re-clones Moodle at that branch).
4. `make up`. The entrypoint runs the upgrade check automatically.
5. Open *Site administration > Notifications* to confirm the upgrade finished.
6. `make purge-caches`.

If something breaks, `make down`, restore the previous branch in `.env`, rebuild, and run `make restore BACKUP=backups/<timestamp>`.

## Upgrading PHP

- Security fixes arrive as new patch releases of the PHP base image. `make build` pulls them.
- Check what you are running with `make php-version`.
- Moodle supports only certain PHP versions per release. Check the requirements of the Moodle branch before changing `PHP_VERSION`.

## Upgrading PostgreSQL

Never bump `POSTGRES_VERSION` to a new major version in place; PostgreSQL cannot read the previous major's data directory. Instead: `make backup`, change the version, `make nuke`, `make up` (installs empty), then restore with `make restore`.

## Version log

| Date | Moodle branch | PHP | PostgreSQL | Notes |
|---|---|---|---|---|
| | | | | Initial setup |
__EOF__

# ============================================================================
# course-content/
# ============================================================================
write_file course-content/README.md <<'__EOF__'
# Course content

Plan the curriculum here, in Git, then build it in Moodle.

## How this maps to Moodle

- One Moodle **course**: "DevOps Learning Lab".
- One **section per module** (folders `01-` to `09-`).
- Each module's `outline.md` lists the learning objectives, topics, lab, and the Moodle activities to create.

## Suggested workflow

1. Fill in a module's `outline.md`.
2. Create its section in Moodle: a Book or Page for reading, a Quiz for recall, an Assignment for lab evidence.
3. Turn on activity completion so the progress bar tracks you.
4. Mark the module done in the outline when everything is built.

## Module outline template

```
# Module NN: Title
## Learning objectives
## Topics
## Hands-on lab
## Moodle activities
## Done when
```
__EOF__

write_file course-content/01-linux-and-shell/outline.md <<'__EOF__'
# Module 01: Linux and Shell

## Learning objectives
- Navigate and manage a Linux system from the command line.
- Understand users, groups, and file permissions.
- Write reliable Bash scripts.

## Topics
- Filesystem layout, paths, links
- Users, groups, `chmod`, `chown`, `sudo`
- Processes, signals, `systemd`, `journalctl`
- Package managers
- Text tools: `grep`, `sed`, `awk`, `find`, pipes
- Bash scripting: variables, conditionals, loops, functions, exit codes
- SSH basics and key-based login

## Hands-on lab
Write a script that checks disk, memory, and a service's health, logs the result, and exits non-zero on failure. Run it in a container.

## Moodle activities
- Book: command reference
- Quiz: command and permission recall
- Assignment: link to the script repository

## Done when
- The script runs cleanly under `set -euo pipefail`.
- The quiz is passed.
__EOF__

write_file course-content/02-git-and-workflows/outline.md <<'__EOF__'
# Module 02: Git and Workflows

## Learning objectives
- Use Git confidently for daily work and collaboration.
- Choose and apply a branching strategy.
- Review and merge changes through pull requests.

## Topics
- Commits, history, `diff`, `stash`, `reset`, `revert`
- Branching, merge vs rebase, resolving conflicts
- Pull requests and code review
- Trunk-based development vs GitFlow
- Tags and releases, conventional commits
- Hooks and pre-commit checks

## Hands-on lab
Create a repo, simulate a merge conflict between two branches, resolve it, and open a pull request. Add a pre-commit hook that runs a linter.

## Moodle activities
- Page: workflow cheat sheet
- Quiz: scenarios (what command fixes this?)
- Assignment: link to the practice repository

## Done when
- A PR with a resolved conflict and a working hook exists.
__EOF__

write_file course-content/03-networking-basics/outline.md <<'__EOF__'
# Module 03: Networking Basics

## Learning objectives
- Explain how a request travels from browser to server.
- Read and design simple IP and subnet layouts.
- Diagnose common network problems.

## Topics
- TCP/IP model, ports, sockets
- IP addressing, CIDR, NAT
- DNS records and resolution
- HTTP, HTTPS, TLS certificates
- Reverse proxies and load balancers
- Firewalls and security groups
- Tools: `curl`, `dig`, `ss`, `ping`, `traceroute`, `tcpdump`

## Hands-on lab
Run two web containers behind an Nginx reverse proxy. Break DNS, a port, and a firewall rule on purpose and diagnose each with the right tool.

## Moodle activities
- H5P: drag-and-drop for OSI/TCP-IP layers
- Quiz: CIDR and port calculations
- Assignment: troubleshooting notes

## Done when
- You can explain each failure and show the command that proved it.
__EOF__

write_file course-content/04-containers/outline.md <<'__EOF__'
# Module 04: Containers

## Learning objectives
- Build small, secure, reproducible container images.
- Run multi-container apps with Docker Compose.
- Understand registries, volumes, and networks.

## Topics
- Images, layers, caching
- Dockerfile best practices: pinned versions, multi-stage builds, non-root users
- Volumes, bind mounts, networks
- Docker Compose, healthchecks, `depends_on`
- Registries and tagging
- Image scanning and basic hardening
- Resource limits

## Hands-on lab
Containerize a small web app with a database. Reduce the image size with a multi-stage build and push it to a registry. Study this project's own `Dockerfile` and `docker-compose.yml` as a reference.

## Moodle activities
- Book: Dockerfile checklist
- Quiz: image and volume concepts
- Assignment: link to the repo and registry image

## Done when
- The app starts with one command and survives `docker compose down` / `up` without losing data.
__EOF__

write_file course-content/05-ci-cd/outline.md <<'__EOF__'
# Module 05: CI/CD

## Learning objectives
- Design a pipeline that builds, tests, and delivers an application.
- Manage secrets and artifacts safely.
- Compare deployment strategies.

## Topics
- Continuous integration, delivery, deployment
- GitHub Actions or GitLab CI: workflows, jobs, runners
- Build, lint, test, scan stages
- Caching and artifacts
- Secrets management
- Rolling, blue-green, and canary deployments
- GitOps overview

## Hands-on lab
Create a pipeline that runs tests, builds a container image, and pushes it to a registry on every merge to the main branch.

## Moodle activities
- Page: pipeline design patterns
- Quiz: strategy trade-offs
- Assignment: link to a green pipeline run

## Done when
- A merge to main produces a tagged image automatically.
__EOF__

write_file course-content/06-kubernetes/outline.md <<'__EOF__'
# Module 06: Kubernetes

## Learning objectives
- Describe the Kubernetes architecture and core objects.
- Deploy, expose, and update an application.
- Configure health checks, resources, and configuration.

## Topics
- Control plane and nodes
- Pods, Deployments, Services, Ingress
- ConfigMaps and Secrets
- Volumes and persistent storage
- Probes, requests and limits
- Helm and Kustomize
- Local clusters with kind or k3d

## Hands-on lab
Create a local cluster, deploy the containerized app from Module 04, expose it with an Ingress, and perform a rolling update and a rollback.

## Moodle activities
- Book: object cheat sheet
- Quiz: object roles and `kubectl` commands
- Assignment: manifests repository link

## Done when
- A rolling update and a rollback both succeed without downtime.
__EOF__

write_file course-content/07-infrastructure-as-code/outline.md <<'__EOF__'
# Module 07: Infrastructure as Code

## Learning objectives
- Describe infrastructure declaratively and keep it in version control.
- Use Terraform and understand state.
- Know where configuration management and Crossplane fit.

## Topics
- Declarative vs imperative
- Terraform: providers, resources, variables, outputs, modules, state
- Plan and apply workflow, drift detection
- Configuration management with Ansible
- Crossplane and control-plane based provisioning
- Policy as code and code review for infrastructure

## Hands-on lab
Use Terraform to provision local resources (for example containers or a kind cluster). Change the code, review the plan, apply, and detect drift after a manual change.

## Moodle activities
- Page: state and drift explained
- Quiz: plan output reading
- Assignment: repository with a clean `terraform plan`

## Done when
- The environment can be destroyed and rebuilt from code alone.
__EOF__

write_file course-content/08-observability-and-sre/outline.md <<'__EOF__'
# Module 08: Observability and SRE

## Learning objectives
- Instrument and monitor an application using metrics, logs, and traces.
- Define SLIs, SLOs, and error budgets.
- Respond to and learn from incidents.

## Topics
- Metrics, logs, traces and how they differ
- Prometheus and Grafana
- Alerting: symptoms vs causes, avoiding noise
- SLI, SLO, error budgets
- Incident response and on-call basics
- Blameless postmortems
- Runbooks

## Hands-on lab
Add Prometheus and Grafana to a Compose app, build a dashboard, define an SLO, trigger an alert, and run a mock incident with a written postmortem.

## Moodle activities
- Case study: analyse a public postmortem
- Quiz: SLO and error budget math
- Assignment: your postmortem document

## Done when
- A dashboard, an alert rule, and a postmortem all exist for the same service.
__EOF__

write_file course-content/09-capstone/outline.md <<'__EOF__'
# Module 09: Capstone

## Goal
Combine everything: take a small application from source code to a monitored deployment, fully automated and documented.

## Required pieces
- Application repository with a clear branching workflow (Module 02)
- Containerized app (Module 04)
- CI/CD pipeline producing a tagged image (Module 05)
- Deployment to a local Kubernetes cluster (Module 06)
- Infrastructure defined as code (Module 07)
- Metrics, dashboard, alert, and SLO (Module 08)
- README, architecture diagram, runbook, and a short postmortem

## Moodle activities
- Assignment: final submission (repo links and a short write-up)
- Checklist: self-assessment against the rubric below

## Rubric (self-assessment)
| Area | Evidence |
|---|---|
| Automation | One command or merge deploys the system |
| Reproducibility | Everything rebuilds from the repository |
| Reliability | Health checks, rollback, and backups proven |
| Observability | You can answer "is it healthy?" from a dashboard |
| Documentation | Someone else could operate it from the runbook |
__EOF__

# ============================================================================
echo
echo "Done. Next steps:"
echo "  1. Review .env (admin password and DB password were generated for you)."
echo "  2. make build"
echo "  3. make up   (then: make logs)"
echo "  4. Open http://localhost:8080"