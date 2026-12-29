#!/usr/bin/env bash
# SmartCampus — prepare the initial lab, NOT the exam answers.
set -Eeuo pipefail
cd "$(dirname "$0")"
ROOT="$PWD"
ARCHIVE="${1:-$ROOT/ticket-service-v2.tar.gz}"
LAB_PASSWORD="${LAB_PASSWORD:-campus-lab-2026}"
trap 'echo "Setup interrupted. Review the error above; fix it and run bash setup.sh again. Do not delete other clusters." >&2' ERR
case "$(uname -m)" in
  x86_64) ARCH=amd64;;
  *) echo "This supplied image requires an amd64 Codespace. Ask your instructor."; exit 1;;
esac
for t in docker curl gzip sudo; do command -v "$t" >/dev/null || { echo "Missing tool: $t"; exit 1; }; done
docker info >/dev/null
docker compose version
[[ -f "$ARCHIVE" ]] || { echo "Missing $ARCHIVE: obtain the teacher-provided v2 archive and upload it to this folder."; exit 1; }
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
if ! command -v kind >/dev/null; then
  curl -fL --retry 3 -o "$tmp/kind" https://kind.sigs.k8s.io/dl/v0.33.0/kind-linux-amd64
  sudo install -m 0755 "$tmp/kind" /usr/local/bin/kind
fi
if ! command -v kubectl >/dev/null; then
  curl -fL --retry 3 -o "$tmp/kubectl" https://dl.k8s.io/release/v1.37.0/bin/linux/amd64/kubectl
  curl -fL --retry 3 -o "$tmp/kubectl.sha256" https://dl.k8s.io/release/v1.37.0/bin/linux/amd64/kubectl.sha256
  (cd "$tmp"; printf '%s  kubectl\n' "$(cat kubectl.sha256)" | sha256sum --check)
  sudo install -m 0755 "$tmp/kubectl" /usr/local/bin/kubectl
fi
kind version
kubectl version --client
if kind get clusters | grep -Fxq exam; then
  kind export kubeconfig --name exam
  kubectl --context kind-exam get nodes >/dev/null
  if kubectl --context kind-exam get deployment api -n exam >/dev/null 2>&1; then
    echo "API Deployment already exists. Do not run setup during the exam. Ask your instructor." >&2
    exit 1
  fi
else
  kind create cluster --name exam --wait 180s
fi
docker pull --platform linux/amd64 python:3.12-slim
docker pull --platform linux/amd64 postgres:16-alpine
docker pull --platform linux/amd64 nginx:1.27-alpine
docker load --input "$ARCHIVE"
docker image inspect ticket-service:2.0.0 >/dev/null
docker image save --platform linux/amd64 -o "$tmp/initial-images.tar" postgres:16-alpine nginx:1.27-alpine ticket-service:2.0.0
kind load image-archive "$tmp/initial-images.tar" --name exam
kubectl --context kind-exam create namespace exam --dry-run=client -o yaml | kubectl --context kind-exam apply -f -
if ! kubectl --context kind-exam -n exam get secret api-secret >/dev/null 2>&1; then
  kubectl --context kind-exam -n exam create secret generic api-secret --from-literal=DB_PASSWORD="$LAB_PASSWORD"
fi
kubectl --context kind-exam apply -f infrastructure/base.yaml
kubectl --context kind-exam -n exam rollout status deployment/db --timeout=180s
kubectl --context kind-exam -n exam rollout status deployment/gateway --timeout=180s
kubectl config use-context kind-exam
bash "$ROOT/check_environment.sh"
echo "Initial setup complete. Do NOT run setup again during the exam."
