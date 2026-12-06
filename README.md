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
# devops1
