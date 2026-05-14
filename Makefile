.PHONY: help \
        ls-up ls-down ls-status \
        atlantis-up atlantis-down atlantis-restart atlantis-logs atlantis-rebuild \
        bootstrap

ATLANTIS_DIR := atlantis

help:
	@echo "LocalStack:"
	@echo "  make ls-up            start LocalStack (detached)"
	@echo "  make ls-down          stop LocalStack"
	@echo "  make ls-status        LocalStack status"
	@echo ""
	@echo "Atlantis + Gitea stack:"
	@echo "  make bootstrap        one-shot: brings up Gitea+Atlantis, creates users/repo/webhook/.env"
	@echo "  make atlantis-up      bring up Gitea+Atlantis (after bootstrap)"
	@echo "  make atlantis-down    stop Gitea+Atlantis"
	@echo "  make atlantis-restart restart Atlantis container only"
	@echo "  make atlantis-logs    tail Atlantis logs"
	@echo "  make atlantis-rebuild rebuild custom Atlantis image"

# --- LocalStack ----------------------------------------------------------
ls-up:
	localstack start -d

ls-down:
	localstack stop

ls-status:
	localstack status services

# --- Atlantis stack ------------------------------------------------------
bootstrap:
	cd $(ATLANTIS_DIR) && ./bootstrap.sh

atlantis-up:
	cd $(ATLANTIS_DIR) && docker compose --env-file .env up -d

atlantis-down:
	cd $(ATLANTIS_DIR) && docker compose --env-file .env down

atlantis-restart:
	cd $(ATLANTIS_DIR) && docker compose --env-file .env restart atlantis

atlantis-logs:
	cd $(ATLANTIS_DIR) && docker compose --env-file .env logs -f atlantis

atlantis-rebuild:
	cd $(ATLANTIS_DIR) && docker compose --env-file .env build --no-cache atlantis && docker compose --env-file .env up -d atlantis
