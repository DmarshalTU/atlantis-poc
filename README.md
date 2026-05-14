# Terraform Self-Service POC — Atlantis + Gitea + LocalStack

A small, runnable proof-of-concept that demonstrates a **platform-team /
developer split** for infrastructure changes:

- Developers add or modify resources by editing a **YAML manifest** and opening
  a Pull Request. They never touch HCL, never run Terraform, never hold cloud
  credentials.
- A bot (**Atlantis**) auto-runs `terraform plan` on every PR and posts the
  diff as a comment. On merge to `dev`, it applies automatically. To ship the
  same change to `qa`, a second PR is required — Atlantis refuses to apply it
  without a platform-team approval.
- The platform team owns the **Terraform modules**, the **root wiring**, and
  the **Atlantis config**. Those paths are locked behind `CODEOWNERS`.

Everything runs locally: **LocalStack** stands in for AWS, **Gitea** stands in
for the Git host, **Atlantis** is the actual upstream binary. The whole stack
runs on one laptop and tears down cleanly.

## Architecture

```mermaid
flowchart LR
    DEV(["Dev"]):::person
    PLAT(["Platform"]):::person

    subgraph laptop ["Local host"]
      direction TB
      subgraph dockerNet ["Docker network"]
        GITEA["Gitea<br/>:3000<br/><br/>repo: platform/infra"]
        ATL["Atlantis<br/>:4141<br/><br/>custom image:<br/>+ tflocal<br/>+ awslocal"]
      end
      LS["LocalStack<br/>:4566<br/><br/>S3 / EC2 / VPC / ..."]
      TFSTATE[("terraform.tfstate<br/>local file per env")]
    end

    DEV -->|"git push"| GITEA
    PLAT -->|"approve PRs"| GITEA
    GITEA -->|"webhook on PR"| ATL
    ATL -->|"clone via PAT"| GITEA
    ATL -->|"PR comment with plan"| GITEA
    ATL -->|"tflocal plan/apply"| LS
    ATL -->|"reads/writes"| TFSTATE

    classDef person fill:#fde68a,stroke:#92400e,color:#000
```

## Who owns what

| Path | Owner | Notes |
|---|---|---|
| `infra/modules/**` | Platform | The contract with consumers. Reusable building blocks. |
| `infra/envs/<env>/{main,providers,variables,outputs}.tf` | Platform | Root wiring per env. |
| `infra/envs/<env>/services/*.yaml` | **Devs** | Where developers declare what they want (buckets, servers, …). |
| `atlantis.yaml`, `atlantis/`, `CODEOWNERS` | Platform | Policy and pipeline. |

The split is enforced by `CODEOWNERS` so devs can't merge changes to the
platform-owned paths without a platform reviewer.

## Project layout

```text
.
├── atlantis.yaml                # Atlantis project/workflow config (dev auto-apply, qa gated)
├── CODEOWNERS                   # Platform-owned paths
├── Makefile                     # Top-level convenience targets
├── WALKTHROUGH.md               # Full demo walkthrough
│
├── atlantis/                    # The Atlantis + Gitea stack
│   ├── Dockerfile               # Custom Atlantis image with tflocal + awslocal
│   ├── docker-compose.yml       # Gitea + Atlantis services
│   └── bootstrap.sh             # Idempotent: users, repo, PAT, webhook
│
└── infra/
    ├── modules/                 # Platform-owned reusable modules
    │   ├── network/             # VPC + public subnet + IGW
    │   ├── s3/                  # Bucket with optional versioning
    │   └── ec2/                 # EC2 instance + security group
    └── envs/
        ├── dev/                 # Dev environment (10.10.0.0/16, t3.micro)
        │   ├── main.tf          #   Platform-owned root module
        │   └── services/        #   ← Dev-owned YAML manifests
        └── qa/                  # QA environment (10.20.0.0/16, t3.small)
            ├── main.tf
            └── services/
```

## Quick start

Prereqs: **Docker**, **LocalStack CLI**, **Terraform 1.9.x**, **make**.

```bash
# 1. Boot LocalStack
make ls-up

# 2. Bring up Gitea + Atlantis, create users / repo / webhook
make bootstrap

# 3. Add the hostnames Atlantis uses internally so your browser
#    and git CLI can hit the same URLs (one-time, requires sudo).
echo '127.0.0.1 gitea atlantis' | sudo tee -a /etc/hosts

# 4. Initialize this directory as a git repo and push to the Gitea
#    instance you just bootstrapped (see WALKTHROUGH.md step 2).
```

Then follow [`WALKTHROUGH.md`](./WALKTHROUGH.md) for the end-to-end demo:
add a bucket via YAML → PR → Atlantis plan → merge → auto-apply to dev →
second PR to promote to qa → platform approval → apply.

## How the YAML becomes Terraform

The root `main.tf` in each env discovers every YAML file under `services/`,
merges them into a single map, and creates one module instance per key using
`for_each`. That means **inserting a new entry never causes Terraform to
churn the others** — each resource is keyed by its logical name, not by its
position in an array.

```hcl
locals {
  service_files = fileset("${path.module}/services", "*.yaml")
  service_data = merge([
    for f in local.service_files : yamldecode(file("${path.module}/services/${f}"))
  ]...)

  buckets = try(local.service_data.buckets, {})
  servers = try(local.service_data.servers, {})
}

module "buckets" {
  source   = "../../modules/s3"
  for_each = local.buckets

  bucket_name       = "${local.name_prefix}-${each.key}"
  enable_versioning = try(each.value.versioning, false)
  tags              = local.common_tags
}
```

## Why each piece

- **LocalStack** — emulates AWS locally so the whole loop runs offline, free, and fast.
- **Gitea** — a self-hosted Git host. Speaks the standard Git-host primitives (webhooks, PRs, branch protection, PATs).
- **Atlantis** — runs `terraform plan` on PR open and `terraform apply` on a merged/approved PR, posting results as PR comments. It also serializes runs per workspace so concurrent PRs can't trample each other's state.
- **`tflocal`** — a thin wrapper around `terraform` that auto-injects LocalStack endpoint overrides. Same workflow as vanilla `terraform`.
- **YAML manifests + `for_each`** — gives devs an interface that's both simple to edit and structurally safe (no array-index footguns, no HCL).

## License

MIT — see [`LICENSE`](./LICENSE).
