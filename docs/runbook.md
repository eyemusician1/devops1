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
