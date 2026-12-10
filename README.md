# devsecops-github-actions-lab3

LAB 3 – Complete DevSecOps Automation Using GitHub Actions (DevSecOps + AI Security Automation, Day 3).

A small Flask API with a GitHub Actions pipeline that tests, scans and signs every change before the
simulated production deployment: **no insecure or unverified build reaches the deployment stage.**

```
push / pull request
  ├── Python Unit Tests (3.11, 3.12)        pytest
  ├── Gitleaks Secret Scan                  full Git history
  ├── Semgrep SAST                          p/python ruleset, --error
  ├── Dependency Vulnerability Scan         pip-audit
  ├── Checkov IaC Scan                      infra/*.tf + Dockerfile
  ├── Secrets Handling                      DEMO_API_TOKEN present? (never printed)
  └── Docker Build and Trivy Scan           (after the tests)
        build → Trivy SARIF → Code scanning → Trivy gate (HIGH/CRITICAL, fixable)
        → CycloneDX SBOM → artifact → Sigstore attestation
              └── Production Deployment     needs every security job + `production` approval (main only)
```

## Repository layout

| Path | Purpose |
|---|---|
| `app.py`, `tests/test_app.py`, `pytest.ini` | Flask API (`/`, `/health`) and its tests |
| `requirements.txt` | Pinned dependencies (pip-audit clean) |
| `Dockerfile` | `python:3.12-slim`, OS security updates, non-root `appuser`, health check |
| `infra/main.tf` | S3 log bucket for the Checkov exercise (static scan only, never deployed) |
| `.github/workflows/first-workflow.yml` | Section 7 – first workflow |
| `.github/workflows/events-demo.yml` | Section 8 – push / pull_request / workflow_dispatch / schedule |
| `.github/workflows/secure-pipeline.yml` | Sections 9-13, 18-19 – the complete DevSecOps pipeline |
| `.github/workflows/advanced-exercises.yml` | Section 22 – exercises 1-12 |
| `.github/workflows/reusable-tests.yml` | Section 22 exercise 8 – reusable workflow (`workflow_call`) |
| `.github/dependabot.yml` | Section 14 – weekly pip and GitHub Actions updates |
| `evidence/` | Local runs (00-22), GitHub run results (23-27) and screenshots |
| `LAB 3 - DevSecOps Automation - Report.docx` | Lab report |

Section 22 exercises in `advanced-exercises.yml`: 1 `workflow_dispatch` choice input · 2 weekly `schedule` scan ·
3 `needs` · 4 `if: always()` report upload · 5 pip cache · 6 JUnit test reports as artifacts · 7 Python matrix ·
8 call to `reusable-tests.yml` · 9 `environment:` from the input · 10 `permissions: {}` + job-level blocks ·
11 `concurrency` · 12 `create-issue` job with `issues: write` (change to `issues: read` to see the 403).

## Verified locally before the first push (Dec 9, 2026)

Each pipeline job was reproduced in Docker with the same commands:

| Check | Result |
|---|---|
| pytest on Python 3.11 and 3.12 | 2 passed on both |
| Semgrep `p/python --error` | 0 findings |
| pip-audit `-r requirements.txt` | No known vulnerabilities |
| Checkov `infra` (terraform) | 17 passed, 0 failed, 3 skipped with reasons |
| Checkov `Dockerfile` | 65 passed, 0 failed |
| Gitleaks (history + directory) | no leaks found |
| Docker build + run | `/health` → `{"status":"healthy"}`, runs as `appuser` |
| Trivy gate (HIGH/CRITICAL, fixable) | 0 findings |
| Trivy CycloneDX SBOM | CycloneDX 1.7, 101 components |
| actionlint on all workflows | no errors |

Section 17 failing-gate exercises, also run locally:

| Exercise | Broken version | Fixed version |
|---|---|---|
| A – SAST | Semgrep `subprocess-shell-true` at `insecure_demo.py:7`, exit 1 | `["ls", user_input], shell=False, check=True` → 0 findings |
| B – SCA | `Flask==2.2.2` → pip-audit PYSEC-2023-62 (fix 2.2.5/2.3.2) and PYSEC-2026-2151 | `Flask==3.1.3` → clean |
| C – Docker | without `USER appuser`: Checkov CKV_DOCKER_3 failed | restored → 0 failed |
| D – Secrets | fake `ghp_…` token in a scratch folder **outside this repo**: Gitleaks `github-pat` | file removed → no leaks |

## Where this differs from the handout, and why

Every change fixes a real finding or breakage instead of disabling a scanner:

| Handout | Here | Reason (reproduced) |
|---|---|---|
| `aquasecurity/trivy-action@0.28.0` | `@ed142fd…  # v0.36.0` | the `0.28.0` tag no longer exists in the action's repo (404); GHSA-9p44-j4g5-cfx5 is patched only in ≥ 0.34.1 |
| `gitleaks/gitleaks-action@v2` and other `@v4`/`@v5` tags | current releases, pinned to full commit SHAs | Node 20 was removed from GitHub-hosted runners (Sept 2026); gitleaks-action v2 no longer runs. Section 21 asks for verified SHA pins anyway |
| `trivy image …` in `run:` steps | the same scans through the pinned trivy-action | every scan uses the one pinned, verified Trivy install |
| `Flask==3.1.1`, `pytest==8.3.4` | `Flask==3.1.3`, `pytest==9.0.3` | pip-audit: PYSEC-2026-2151 (Flask), PYSEC-2026-1845 (pytest) |
| `app.run(host="0.0.0.0")` | host from `APP_HOST` (container sets `0.0.0.0`, default `127.0.0.1`) | Semgrep `avoid_app_run_with_bad_host` blocks the handout's line |
| Dockerfile without OS updates | `apt-get upgrade` layer + `HEALTHCHECK` | Trivy gate: 9 fixable HIGH CVEs in the base image (glibc, OpenSSL, zstd) |
| `infra/main.tf` (4 resources) | + KMS key with rotation, lifecycle rule; 3 documented `checkov:skip` | Checkov: 5 failed checks; the skipped ones (logging the log bucket into itself, cross-region replication, event notifications) don't apply to a single training log bucket |
| `echo "Event: …"` as a plain YAML scalar | `run: \|` block | `: ` inside a plain scalar is invalid YAML (actionlint) |
| tests import `app` with no path setup; empty `app/` package | `pytest.ini` with `pythonpath = .`; no `app/` package | `from app import app` fails otherwise; section 25 itself drops `app/` |
| `container-security` permissions | adds `id-token`, `attestations`, `artifact-metadata: write` | section 19 – needed for the Sigstore attestation |

## GitHub-side steps (run in this order)

1. **Push `main`** and wait for *Complete DevSecOps Pipeline* to go green (Actions tab).
   `Production Deployment` creates the `production` environment on first use.
2. **Secret** (section 13): Settings → Secrets and variables → Actions → New repository secret
   `DEMO_API_TOKEN` = any dummy value. Re-run: *Secrets Handling* prints "Secret is configured".
3. **Environment** (section 16): Settings → Environments → `production` → Required reviewers → yourself.
4. **Dependabot** (section 14): Settings → Code security → enable Dependency graph, Dependabot alerts,
   Dependabot security updates.
5. **Code scanning** (section 18): Security → Code scanning shows the Trivy SARIF results.
6. **Attestation** (section 19): download the `secure-build-<sha>` artifact, unzip, then
   `gh attestation verify image.tar --repo m1n1m0n0/devsecops-github-actions-lab3`.
7. **Exercise A on a PR** (section 17): push the first commit of `feature/insecure-code`, open a PR
   → *Semgrep SAST* fails; then push the branch's fix commit → it passes. Close the PR without merging.
8. **End-to-end** (section 24): push `feature/new-health-api` (adds `/version` + test), open a PR to `main`,
   wait for the checks, merge, approve the `production` deployment.
9. **Branch protection, last** (section 15): Settings → Rules → Rulesets (or Branches) for `main`: require a PR,
   required status checks (the job names above, now that they have run), conversation resolution,
   block force pushes and deletion. With "require 1 approval", a single-person repo cannot approve its own PR:
   set required approvals to 0 or allow the admin bypass.
10. **Exercise 12**: Actions → *Advanced Exercises* → Run workflow with *create_issue* ticked; then set
    `issues: read`, run again and read the `Resource not accessible by integration` (403) error.

The OIDC-to-AWS job (section 20) is described only: it needs an IAM OIDC provider and role, which this lab
doesn't create.

## Section 13 questions

- **Where is the secret stored?** Encrypted in the repository's Actions secrets, not in Git.
- **Can it be read from public source code?** No; the workflow only references `secrets.DEMO_API_TOKEN`,
  and the value is injected into the runner at run time (fork PRs don't receive it).
- **Why avoid `echo $DEMO_TOKEN`?** Log masking is best-effort: transformed values (base64, substrings)
  are not masked and logs of a public repo are public.
- **What if a secret is committed?** It stays in Git history even after a later commit deletes it:
  revoke and rotate it at once, then clean the history.
