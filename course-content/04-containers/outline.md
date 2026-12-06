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
