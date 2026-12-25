# Cow wisdom web server — containerised & deployed on Kubernetes

Wisecow is a tiny bash web server (`wisecow.sh`) that answers every HTTP request with a random
`fortune` quote spoken by an ASCII `cowsay` cow. This repository packages it as a container image,
deploys it to Kubernetes behind HTTPS, and ships every commit automatically with GitHub Actions.

Original app: https://github.com/nyrahul/wisecow

## What's in this repo

| Path | Purpose |
|---|---|
| `wisecow.sh` | The original application (unchanged) |
| `Dockerfile` | Debian-slim image with `fortune-mod`, `cowsay`, `netcat-openbsd`; runs as non-root on port 4499 |
| `k8s/namespace.yaml` | `wisecow` namespace |
| `k8s/deployment.yaml` | 2 replicas, rolling updates, probes, resource limits, hardened security context |
| `k8s/service.yaml` | ClusterIP Service exposing the app on port 80 → 4499 |
| `k8s/ingress.yaml` | NGINX Ingress for `wisecow.local` with TLS (certificate issued by cert-manager) |
| `k8s/cluster-issuer.yaml` | cert-manager self-signed CA + CA ClusterIssuer |
| `k8s/kustomization.yaml` | `kubectl apply -k k8s/` deploys the app resources |
| `kind/kind-config.yaml` | Local kind cluster with ports 80/443 mapped to the host |
| `scripts/setup-cluster.sh` | One-time cluster bootstrap (kind + ingress-nginx + cert-manager + app) |
| `.github/workflows/ci-cd.yaml` | CI (build & push to GHCR) + CD (deploy to the cluster) |

## Architecture

```
 git push (main)
      │
      ▼
 ┌──────────────── GitHub Actions ────────────────┐
 │ build  (ubuntu-latest)                          │
 │   docker build → push ghcr.io/manoj-241/        │
 │                  accuknox-asg:{sha-xxxxxxx,latest}
 │        │ needs: build                           │
 │        ▼                                        │
 │ deploy (self-hosted runner, same PC as cluster) │
 │   kubectl apply … image=…:sha-xxxxxxx           │
 │   kubectl rollout status                        │
 └─────────────────────────────────────────────────┘
      │
      ▼
 ┌──────────── kind cluster "wisecow" ────────────┐
 │  https://wisecow.local :443                     │
 │     │                                           │
 │  NGINX Ingress  (TLS cert ← cert-manager CA)    │
 │     │                                           │
 │  Service wisecow :80  →  Pods (x2) :4499        │
 └─────────────────────────────────────────────────┘
```

## 1. Run with Docker only

```bash
docker build -t wisecow .
docker run --rm -p 4499:4499 wisecow
# open http://localhost:4499
```

## 2. Deploy to a local Kubernetes cluster (kind)

Prerequisites: Docker Desktop (running), `kubectl`, [`kind`](https://kind.sigs.k8s.io/).

```bash
./scripts/setup-cluster.sh
```

The script:
1. creates a kind cluster named `wisecow` with host ports 80/443 mapped,
2. installs the NGINX Ingress controller (`controller-v1.15.1`) and cert-manager (`v1.22.0`),
3. creates a self-signed root CA and a `wisecow-ca-issuer` ClusterIssuer,
4. deploys the app with `kubectl apply -k k8s/`.

Then add this line to your hosts file (`C:\Windows\System32\drivers\etc\hosts` on Windows, `/etc/hosts` elsewhere):

```
127.0.0.1 wisecow.local
```

Open **https://wisecow.local**. Plain `http://` is redirected to HTTPS.

### Verify TLS

```bash
kubectl -n wisecow get certificate          # READY=True
curl -k https://wisecow.local                # -k because the CA is self-signed
```

To make the browser trust it, export the CA and import it into your trusted roots:

```bash
kubectl -n cert-manager get secret wisecow-ca-secret -o jsonpath='{.data.ca\.crt}' | base64 -d > wisecow-ca.crt
```

> **Production / public domain:** replace `wisecow-ca-issuer` with a Let's Encrypt ACME ClusterIssuer
> and change `wisecow.local` to your real hostname. Nothing else changes.

## 3. CI/CD (GitHub Actions)

Workflow: [`.github/workflows/ci-cd.yaml`](.github/workflows/ci-cd.yaml)

| Trigger | `build` job (GitHub-hosted) | `deploy` job (self-hosted) |
|---|---|---|
| Pull request to `main` | Builds the image (no push) to validate the Dockerfile | skipped |
| Push to `main` | Builds and pushes `ghcr.io/manoj-241/accuknox-asg:sha-<short-sha>` and `:latest` | Applies the manifests with the new `sha-…` tag and waits for the rollout |

- The registry login uses the built-in `GITHUB_TOKEN`, so **no secrets need to be configured**.
- Each deploy uses the immutable `sha-…` tag, so every rollout can be traced to a commit and rolled back
  with `kubectl -n wisecow rollout undo deployment/wisecow`.

### Why a self-hosted runner?

GitHub-hosted runners can't reach a cluster running on a local machine. A self-hosted runner on that
machine pulls the `deploy` job from GitHub (outbound HTTPS only, no inbound ports) and runs `kubectl`
against the local kubeconfig. For a cloud cluster (EKS/GKE/AKS), switch `runs-on` to `ubuntu-latest`
and provide the kubeconfig as a repository secret instead.

### One-time setup

1. **Make the image public** (so the cluster can pull it without credentials): after the first
   successful build, open GitHub → your profile → *Packages* → `accuknox-asg` → *Package settings* →
   *Change visibility* → **Public**.
2. **Register a self-hosted runner**: repo → *Settings* → *Actions* → *Runners* → *New self-hosted runner*,
   follow the commands for your OS, then start it with `./run.cmd` (Windows) or `./run.sh`.
   Run it as **your own user** (not as a service) so it can use your `~/.kube/config`.
3. **Protect the runner** (the repo is public): *Settings* → *Actions* → *General* →
   *Fork pull request workflows from outside collaborators* → **Require approval for all outside collaborators**.
   The `deploy` job runs only on pushes to `main`, never for pull requests.

## Notes

- The upstream `ingress-nginx` project has been retired and archived. The final release still works and is
  pinned here; for a long-lived cluster, moving to a Gateway API implementation (for example Envoy Gateway)
  is the recommended path.
- `wisecow.sh` serves one request at a time; running 2 replicas behind the Service keeps it responsive
  and gives zero-downtime rolling updates (`maxUnavailable: 0`).
