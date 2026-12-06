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
