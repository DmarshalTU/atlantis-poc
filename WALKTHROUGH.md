# Atlantis + Gitea + LocalStack — Demo Walkthrough

This is the end-to-end demo of the self-service workflow we built:

> A dev edits a small YAML file, opens a PR, Atlantis posts a plan, the PR
> auto-applies to dev on merge. To ship to qa they open a second PR; that
> one requires platform-team approval before Atlantis applies it.

## 0. One-time host setup

```bash
# /etc/hosts mapping (one time, requires sudo)
echo '127.0.0.1 gitea atlantis' | sudo tee -a /etc/hosts
```

Without this, your **browser** and your **git CLI** can't reach the
containers via the same hostnames the containers use to talk to each other.
After this, `http://gitea:3000` and `http://atlantis:4141` work in your
browser and from the host shell.

## 1. Bring the stack up

```bash
# Start LocalStack if it isn't already running
make ls-up

# Bring up Gitea + Atlantis, create users, repo, PAT, webhook
make bootstrap
```

`make bootstrap` is idempotent — re-run any time. When it finishes you have:

| Thing | Where | Credentials |
|---|---|---|
| Gitea | http://gitea:3000 | `platform` / `platform12345` (admin) |
|       |                   | `dev` / `devuser12345` (developer) |
|       |                   | `atlantis-bot` (bot user, has PAT) |
| Atlantis | http://atlantis:4141 | no auth (POC) |
| Repo | http://gitea:3000/platform/infra | empty, waiting for first push |
| Webhook | repo → `http://atlantis:4141/events` | secret in `atlantis/.env` |

Sanity check:

```bash
curl -s http://atlantis:4141/healthz   # -> {"status":"ok"}
curl -s http://gitea:3000/api/v1/version
```

## 2. Push the repo to Gitea

> **IMPORTANT**: run `git init` at the **workspace root** (`localStack/`),
> **not** inside `infra/`. Atlantis expects to find `atlantis.yaml` at the
> root of the repo — if you init inside a subdirectory it won't trigger.

```bash
# From the workspace root - NOT from infra/
cd <path-to-this-repo>

git init -b main
git add .
git status   # sanity check: should NOT include any .terraform/ or *.tfstate
git commit -m "initial: terraform + atlantis stack"

# Push as the 'dev' user. You'll be prompted for the password (devuser12345).
git remote add gitea http://dev@gitea:3000/platform/infra.git
git push -u gitea main
```

Open `http://gitea:3000/platform/infra` in a browser. You should see the
**workspace root** — `infra/`, `atlantis/`, `atlantis.yaml`, `CODEOWNERS`,
`WALKTHROUGH.md`, `ARCHITECTURE.md`, etc.

If you accidentally pushed only `infra/`, the fix is:
```bash
# 1. remove the wrong .git
rm -rf infra/.git

# 2. wipe the Gitea repo (deletes the bad push)
curl -s -u platform:platform12345 -X DELETE \
  http://localhost:3000/api/v1/repos/platform/infra

# 3. re-create the empty repo + webhook
cd atlantis && ./bootstrap.sh && cd ..

# 4. now init at the workspace root and push (as in step 2 above)
```

## 3. The dev experience: "I want a new bucket"

Pretend you're a dev. You want to add a `media` bucket to the **dev**
environment. The only file you should ever touch is
`infra/envs/dev/services/example.yaml`.

```bash
# As the dev user
git checkout -b feat/add-media-bucket
```

Edit `infra/envs/dev/services/example.yaml`. Add one entry under `buckets:`:

```yaml
buckets:
  app:
    versioning: false
  logs:
    versioning: true
  media:                # <-- new
    versioning: true
```

That's it. No HCL, no module wiring. Commit + push + open a PR:

```bash
git add infra/envs/dev/services/example.yaml
git commit -m "dev: add media bucket"
git push -u gitea feat/add-media-bucket
```

In the Gitea UI (logged in as `dev`), open a PR from `feat/add-media-bucket`
to `main`.

## 4. What Atlantis does next

Within a few seconds, Atlantis posts a comment on your PR. It looks roughly
like this:

```text
Ran Plan for project: dev dir: infra/envs/dev workspace: default

  Terraform will perform the following actions:

  # module.buckets["media"].aws_s3_bucket.this will be created
  + resource "aws_s3_bucket" "this" {
      + bucket = "localstack-poc-dev-media"
      + tags   = { Environment = "dev", Project = "localstack-poc" }
      ...
    }
  # module.buckets["media"].aws_s3_bucket_versioning.this[0] will be created
  + resource "aws_s3_bucket_versioning" "this" { ... }

  Plan: 2 to add, 0 to change, 0 to destroy.

  * To apply this plan, comment:
      atlantis apply -p dev
```

Things to notice in the plan:
- Only `module.buckets["media"]` is being created. `app` and `logs` are
  untouched, because they're keyed by name — exactly the fix for the
  array-index footgun.
- Atlantis shows you the diff **before** you merge. This is the entire
  point of the PR-comment workflow.

## 5. Apply to dev

Per `atlantis.yaml`, `dev` only requires the PR to be *mergeable* — no human
approval needed. Two ways to apply:

**Option A — merge first, then apply via comment** (most common):

1. Merge the PR in the Gitea UI.
2. Atlantis sees the merge event and you can then comment on the PR:
   ```
   atlantis apply -p dev
   ```
3. Atlantis runs `tflocal apply` and replies with the result.

**Option B — apply via comment, then merge**:

1. Comment `atlantis apply -p dev` on the open PR.
2. Atlantis runs apply, replies with success.
3. Merge.

Verify it landed in LocalStack:

```bash
awslocal s3 ls | grep dev
# localstack-poc-dev-app
# localstack-poc-dev-logs
# localstack-poc-dev-media   <-- new
```

## 6. Promote to qa

To ship the same thing to qa, the dev opens a second PR that copies the
entry into `infra/envs/qa/services/example.yaml`. They can also change
QA-specific values (e.g. larger instance type, stricter versioning).

```bash
git checkout main && git pull
git checkout -b feat/promote-media-to-qa
# edit infra/envs/qa/services/example.yaml the same way
git add infra/envs/qa/services/example.yaml
git commit -m "qa: promote media bucket"
git push -u gitea feat/promote-media-to-qa
```

Open the PR in Gitea.

Atlantis posts a plan for the **qa** project. This time the comment ends
with:

```text
This PR is not yet ready to apply:
  * approved: PR is missing required approval(s)
```

Per `atlantis.yaml`, the qa workflow has `apply_requirements: [approved, mergeable]`.

## 7. Platform-team approval

Log in to Gitea as `platform` (admin). Review the qa PR. Click **Approve**.

Atlantis re-checks the PR and now allows apply. Comment on the PR:

```
atlantis apply -p qa
```

Verify:

```bash
awslocal s3 ls | grep qa
# localstack-poc-qa-app
# localstack-poc-qa-logs
# localstack-poc-qa-media   <-- new
```

## 8. What just happened — the recap

| Stage | Who | What they did | Touched |
|---|---|---|---|
| 1 | dev | Add 3 lines to a YAML file | `envs/dev/services/example.yaml` |
| 2 | dev | Open PR | Gitea UI |
| 3 | Atlantis (bot) | Auto `terraform plan`, post diff as PR comment | (none) |
| 4 | dev | Merge + `atlantis apply -p dev` | (none) |
| 5 | dev | Promotion PR with same/different values | `envs/qa/services/example.yaml` |
| 6 | platform | Approve PR | Gitea UI |
| 7 | platform | `atlantis apply -p qa` | (none) |

Things the dev **never** had to do:
- Write HCL
- Run `terraform` locally
- Have AWS / LocalStack credentials
- Touch `infra/modules/**` (blocked by `CODEOWNERS`)
- Worry about state files or locks

Things the platform team kept control over:
- The modules
- The wiring (root `main.tf` per env)
- The qa apply gate
- Atlantis itself

## 9. Operational cheatsheet

```bash
# Logs
make atlantis-logs

# Restart Atlantis only (after editing atlantis.yaml)
make atlantis-restart

# Rebuild image (after editing atlantis/Dockerfile)
make atlantis-rebuild

# Tear it all down
cd atlantis && docker compose down -v
```

## 10. Things to try next

- **Concurrent PRs**: open two PRs that both touch `envs/dev/`. Watch
  Atlantis lock the workspace on the first one and queue the second.
- **Modify a bucket**: change `versioning: false` to `true` on an existing
  bucket. The plan should show **one change**, not destroy/create.
- **Break the contract**: have the `dev` user open a PR editing
  `infra/modules/s3/main.tf`. Branch protection + `CODEOWNERS` should
  block it from being merged without a platform reviewer.
- **Try a destructive change**: remove an entry from a YAML file. The plan
  shows a destroy — auto-applied in dev, gated in qa.
