# Terraform layout (`infra/`)

This is the Terraform half of the POC — the modules and per-env root configs.
For the overall picture (Atlantis + Gitea + LocalStack) see the
[top-level README](../README.md) and [WALKTHROUGH](../WALKTHROUGH.md).

A small layout that stands up two environments (`dev`, `qa`) against
[LocalStack](https://docs.localstack.cloud/aws/getting-started/quickstart/),
sharing the same modules.

## Layout

```text
infra/
  modules/
    network/   VPC + public subnet + IGW + route table
    s3/        Bucket with optional versioning and public-access block
    ec2/       Security group + single EC2 instance
  envs/
    dev/       Uses 10.10.0.0/16, t3.micro instance
    qa/        Uses 10.20.0.0/16, t3.small instance
  Makefile     Convenience targets (dev-apply, qa-destroy, ...)
```

Each env owns its own state file (`envs/<env>/terraform.tfstate`) so the two
environments are fully isolated.

## Prerequisites

- Docker running
- `localstack` CLI
- `terraform` 1.9.x (pinned to 1.9.8 in `providers.tf`)
- `tflocal` (`pip install terraform-local`) — already in `requirements-dev.txt`
- `awscli-local` (`awslocal`) — handy for ad-hoc inspection

## Usage

```bash
# 1. Boot LocalStack
make ls-up

# 2. Stand up dev
make dev-apply

# 3. Stand up qa (independent state, different CIDR)
make qa-apply

# 4. Inspect outputs
make dev-show
make qa-show

# 5. Inspect via awslocal
awslocal s3 ls
awslocal ec2 describe-instances --query 'Reservations[].Instances[].[InstanceId,Tags]'

# 6. Tear down
make dev-destroy
make qa-destroy
make ls-down
```

## Why `tflocal`?

`tflocal` is a thin wrapper around `terraform` that auto-injects LocalStack
endpoint overrides, dummy credentials, and the usual `skip_*` flags. That keeps
`providers.tf` clean and means the same modules could be applied against real
AWS by swapping the binary back to `terraform`.

## Why separate dirs instead of workspaces?

For a POC, separate directories make state and config differences explicit and
avoid `terraform.workspace` sprinkled through the modules. Each env reads like
a standalone root module that happens to consume the same shared building
blocks.
