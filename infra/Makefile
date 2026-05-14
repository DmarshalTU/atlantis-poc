.PHONY: help ls-up ls-down ls-status \
        dev-init dev-plan dev-apply dev-destroy dev-show \
        qa-init qa-plan qa-apply qa-destroy qa-show \
        fmt validate

# tflocal is a thin wrapper around terraform that auto-configures LocalStack
# endpoints and dummy credentials. Falls back to terraform if missing.
TF ?= tflocal

help:
	@echo "LocalStack:"
	@echo "  make ls-up         start LocalStack (detached)"
	@echo "  make ls-down       stop LocalStack"
	@echo "  make ls-status     show LocalStack status"
	@echo ""
	@echo "Per-env (replace dev with qa for the QA env):"
	@echo "  make dev-init      terraform init"
	@echo "  make dev-plan      terraform plan"
	@echo "  make dev-apply     terraform apply -auto-approve"
	@echo "  make dev-destroy   terraform destroy -auto-approve"
	@echo "  make dev-show      terraform output"
	@echo ""
	@echo "Code quality:"
	@echo "  make fmt           terraform fmt across the tree"
	@echo "  make validate      terraform validate for both envs"

ls-up:
	localstack start -d

ls-down:
	localstack stop

ls-status:
	localstack status services

dev-init:
	cd envs/dev && $(TF) init

dev-plan: dev-init
	cd envs/dev && $(TF) plan

dev-apply: dev-init
	cd envs/dev && $(TF) apply -auto-approve

dev-destroy:
	cd envs/dev && $(TF) destroy -auto-approve

dev-show:
	cd envs/dev && $(TF) output

qa-init:
	cd envs/qa && $(TF) init

qa-plan: qa-init
	cd envs/qa && $(TF) plan

qa-apply: qa-init
	cd envs/qa && $(TF) apply -auto-approve

qa-destroy:
	cd envs/qa && $(TF) destroy -auto-approve

qa-show:
	cd envs/qa && $(TF) output

fmt:
	terraform fmt -recursive .

validate:
	cd envs/dev && terraform init -backend=false -input=false >/dev/null && terraform validate
	cd envs/qa  && terraform init -backend=false -input=false >/dev/null && terraform validate
