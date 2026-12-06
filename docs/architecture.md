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
