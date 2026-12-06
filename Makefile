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
