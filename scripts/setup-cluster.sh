#!/usr/bin/env bash
# One-time setup of the local kind cluster: cluster + NGINX Ingress + cert-manager + CA issuer.
# Run from the repo root (Git Bash on Windows works):  ./scripts/setup-cluster.sh
set -euo pipefail

INGRESS_NGINX_VERSION="controller-v1.15.1"
CERT_MANAGER_VERSION="v1.22.0"

echo ">> Creating kind cluster 'wisecow' (skipped if it exists)"
if ! kind get clusters | grep -qx wisecow; then
  kind create cluster --config kind/kind-config.yaml
fi
kubectl config use-context kind-wisecow

echo ">> Installing NGINX Ingress controller (${INGRESS_NGINX_VERSION})"
kubectl apply -f "https://raw.githubusercontent.com/kubernetes/ingress-nginx/${INGRESS_NGINX_VERSION}/deploy/static/provider/kind/deploy.yaml"
kubectl wait -n ingress-nginx --for=condition=ready pod \
  --selector=app.kubernetes.io/component=controller --timeout=180s

echo ">> Installing cert-manager (${CERT_MANAGER_VERSION})"
kubectl apply -f "https://github.com/cert-manager/cert-manager/releases/download/${CERT_MANAGER_VERSION}/cert-manager.yaml"
kubectl wait -n cert-manager --for=condition=Available deployment --all --timeout=180s

echo ">> Creating self-signed CA ClusterIssuer"
# the cert-manager webhook can take a few seconds to accept requests after becoming Available
for i in {1..10}; do
  kubectl apply -f k8s/cluster-issuer.yaml && break
  echo "   webhook not ready yet, retrying ($i)..."; sleep 6
done
kubectl wait -n cert-manager --for=condition=Ready certificate/wisecow-ca --timeout=60s

echo ">> Deploying wisecow"
kubectl apply -k k8s/

echo
echo "Done. Add this line to your hosts file (C:\\Windows\\System32\\drivers\\etc\\hosts):"
echo "    127.0.0.1 wisecow.local"
echo "Then open https://wisecow.local"
