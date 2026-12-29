#!/usr/bin/env bash
set -euo pipefail
docker version
docker compose version
kind version
kubectl version --client
kind get clusters | grep -Fx exam
kubectl --context kind-exam wait --for=condition=Ready node/exam-control-plane --timeout=120s
kubectl --context kind-exam -n exam rollout status deployment/db --timeout=120s
kubectl --context kind-exam -n exam rollout status deployment/gateway --timeout=120s
kubectl --context kind-exam -n exam get pods,svc,pvc,configmap,secret
[[ "$(kubectl --context kind-exam -n exam get pvc db-data -o jsonpath='{.status.phase}')" == Bound ]]
images=$(docker exec exam-control-plane crictl images)
for item in 'postgres.*16-alpine' 'nginx.*1\.27-alpine' 'ticket-service.*2\.0\.0'; do
  grep -E "$item" <<< "$images" || { echo "Missing image: $item"; exit 1; }
done
[[ "$(kubectl config current-context)" == kind-exam ]]
if kubectl --context kind-exam -n exam get deployment api >/dev/null 2>&1 ||
   kubectl --context kind-exam -n exam get service api >/dev/null 2>&1; then
  echo "The initial exam environment must not contain the API Deployment or Service."
  exit 1
fi
echo "READY FOR EXAM — initial infrastructure verified."
