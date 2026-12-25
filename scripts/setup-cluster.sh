#!/usr/bin/env bash
# One-time bootstrap of the local environment:
#   kind cluster -> NGINX Ingress controller -> cert-manager -> CA ClusterIssuer -> wisecow
# Safe to re-run. Requires: docker (running), kind, kubectl.
set -euo pipefail

INGRESS_NGINX_VERSION="controller-v1.15.1"
CERT_MANAGER_VERSION="v1.22.0"
CLUSTER_NAME="wisecow"

cd "$(dirname "$0")/.."

echo ">> kind cluster '${CLUSTER_NAME}'"
if ! grep -qx "${CLUSTER_NAME}" <<< "$(kind get clusters)"; then
  kind create cluster --config kind/kind-config.yaml
fi
kubectl config use-context "kind-${CLUSTER_NAME}"

echo ">> NGINX Ingress controller ${INGRESS_NGINX_VERSION}"
kubectl apply -f "https://raw.githubusercontent.com/kubernetes/ingress-nginx/${INGRESS_NGINX_VERSION}/deploy/static/provider/kind/deploy.yaml"
kubectl -n ingress-nginx wait pod --for=condition=Ready \
  --selector=app.kubernetes.io/component=controller --timeout=300s

echo ">> cert-manager ${CERT_MANAGER_VERSION}"
kubectl apply -f "https://github.com/cert-manager/cert-manager/releases/download/${CERT_MANAGER_VERSION}/cert-manager.yaml"
kubectl -n cert-manager wait deployment --all --for=condition=Available --timeout=300s

echo ">> CA ClusterIssuer"
# The cert-manager webhook can reject requests for a few seconds after its pod reports Available.
for attempt in {1..10}; do
  if kubectl apply -f k8s/cluster-issuer.yaml; then break; fi
  if (( attempt == 10 )); then echo "cert-manager webhook never became ready" >&2; exit 1; fi
  echo "   webhook not ready, retrying in 6s (${attempt}/10)"
  sleep 6
done
kubectl -n cert-manager wait certificate/wisecow-ca --for=condition=Ready --timeout=120s

echo ">> wisecow"
kubectl apply -k k8s/
kubectl -n wisecow rollout status deployment/wisecow --timeout=300s
kubectl -n wisecow wait certificate/wisecow-tls --for=condition=Ready --timeout=120s

cat <<'EOF'

Done. Map the hostname to your machine by adding this line to the hosts file
(Windows: C:\Windows\System32\drivers\etc\hosts, Linux/macOS: /etc/hosts):

    127.0.0.1 wisecow.local

Then open https://wisecow.local
EOF
