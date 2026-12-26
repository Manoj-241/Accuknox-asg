# Wisecow on Kubernetes

Wisecow ([nyrahul/wisecow](https://github.com/nyrahul/wisecow)) is a small bash web server that answers
every HTTP request with a random `fortune` quote told by a `cowsay` cow. This repository containerises it,
deploys it to Kubernetes behind HTTPS, and builds and deploys every commit to `main` with GitHub Actions.

```
git push ──► GitHub Actions
               build   (GitHub-hosted)  docker build ─► ghcr.io/manoj-241/accuknox-asg:sha-<commit>
               deploy  (self-hosted)    kubectl apply ─► kind cluster
                                                            │
browser ──https──► NGINX Ingress (TLS cert from cert-manager) ─► Service :80 ─► 2 pods :4499
```

## Repository layout

| Path | Purpose |
|---|---|
| `wisecow.sh` | The application, unchanged from upstream |
| `Dockerfile` | Container image for the app |
| `k8s/` | Kubernetes manifests: namespace, deployment, service, ingress, TLS issuer |
| `kind/kind-config.yaml` | Local cluster definition |
| `scripts/setup-cluster.sh` | One-time bootstrap of the cluster and the app |
| `.github/workflows/ci-cd.yaml` | CI/CD pipeline |

## Container image

- Based on `debian:trixie-slim` with `fortune-mod`, `cowsay` and `netcat-openbsd`, the app's dependencies.
- Runs as an unprivileged user (uid 10001) and needs no writable path except `/tmp`, so it works with a
  read-only root filesystem.
- `tini` runs as PID 1 and forwards `SIGTERM`. Without it, bash as PID 1 ignores the signal and every pod
  shutdown waits the full 30-second grace period.

```bash
docker build -t wisecow .
docker run --rm -p 4499:4499 wisecow      # then open http://localhost:4499
```

## Kubernetes deployment

| Manifest | What it does |
|---|---|
| `namespace.yaml` | `wisecow` namespace, enforcing the *restricted* Pod Security Standard |
| `deployment.yaml` | 2 replicas (the script serves one connection at a time), zero-downtime rolling updates, readiness/liveness probes, resource limits, read-only root filesystem, no capabilities, seccomp `RuntimeDefault`, no service-account token |
| `service.yaml` | ClusterIP Service, port 80 → container port 4499. This is how the app is exposed |
| `ingress.yaml` | Routes `https://wisecow.local` to the Service. HTTP is redirected to HTTPS |
| `cluster-issuer.yaml` | cert-manager self-signed root CA and a `ClusterIssuer` that signs certificates with it |

### Run it locally

Prerequisites: Docker, [kind](https://kind.sigs.k8s.io/), kubectl.

```bash
./scripts/setup-cluster.sh
```

The script creates the kind cluster, installs the NGINX Ingress controller and cert-manager, creates the CA
issuer, deploys the app and waits until it is ready. It can be re-run safely.

Then point the hostname at your machine by adding `127.0.0.1 wisecow.local` to the hosts file
(`C:\Windows\System32\drivers\etc\hosts` on Windows, `/etc/hosts` on Linux and macOS) and open
**https://wisecow.local**.

## TLS

cert-manager watches the Ingress (annotation `cert-manager.io/cluster-issuer`), issues a certificate for
`wisecow.local` into the `wisecow-tls` secret and renews it before it expires. The NGINX Ingress controller
terminates TLS with it and redirects plain HTTP to HTTPS.

```bash
kubectl -n wisecow get certificate                      # READY should be True
curl --cacert wisecow-ca.crt https://wisecow.local      # verified against the local CA
```

On Windows, curl also checks revocation, which a private CA cannot answer: add `--ssl-no-revoke`.

The certificate is signed by a local CA, so browsers warn until you trust it. To trust it, export the CA and
import it into your system's trusted root store:

```bash
kubectl -n cert-manager get secret wisecow-ca-secret -o jsonpath='{.data.ca\.crt}' | base64 -d > wisecow-ca.crt
```

For a public hostname, replace the CA issuer with a Let's Encrypt ACME `ClusterIssuer` and change
`wisecow.local` in `ingress.yaml`. Nothing else changes.

## CI/CD

[`.github/workflows/ci-cd.yaml`](.github/workflows/ci-cd.yaml) has two jobs:

| | `build` (GitHub-hosted runner) | `deploy` (self-hosted runner) |
|---|---|---|
| Pull request | Builds the image to validate the change; nothing is pushed | Skipped |
| Push to `main` | Builds and pushes `sha-<short commit>` and `latest` to GHCR | Applies the manifests with the new `sha-…` image and waits for the rollout |

- Registry login uses the built-in `GITHUB_TOKEN`, so no secrets need to be configured.
- Deployments use the immutable commit tag, so every running version maps to a commit, and
  `kubectl -n wisecow rollout undo deployment/wisecow` returns to the previous one.
- Each job gets only the permissions it needs: only `build` can write packages.

### Why a self-hosted runner

GitHub-hosted runners cannot reach a cluster on a local machine. A runner installed on that machine
connects out to GitHub, picks up the `deploy` job and runs `kubectl` against the local cluster. No inbound
ports are opened. For a cloud cluster, the `deploy` job would run on `ubuntu-latest` with the kubeconfig
stored as a repository secret.

### One-time setup

1. Register a runner: repository → *Settings* → *Actions* → *Runners* → *New self-hosted runner*. During
   `config`, add the label `kind` (the `deploy` job targets `[self-hosted, kind]`). Run it as the user who
   owns the kubeconfig, not as a service, so it can reach the `kind-wisecow` context.
2. Because the repository is public, restrict workflows from forks: *Settings* → *Actions* → *General* →
   *Require approval for all external contributors*. The `deploy` job itself only runs for `main`.
3. The GHCR package inherits the repository's public visibility, so the cluster pulls images without
   credentials. If it is private, make it public under the package's settings.

## Notes

- The upstream ingress-nginx project has been retired. Its final release (`controller-v1.15.1`) is pinned and
  works. For a long-lived cluster, a Gateway API implementation such as Envoy Gateway is the successor.
- apt package versions are not pinned (hadolint DL3008): Debian removes old versions from its mirrors, so
  pins would break the build. The `trixie-slim` base tag fixes the OS release.
