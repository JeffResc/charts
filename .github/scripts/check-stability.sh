#!/usr/bin/env bash
# Fail unless every pod in a namespace stays Ready, with no new restarts, for 60 seconds.
set -euo pipefail

namespace=$1

# One line per pod. Completed pods, such as helm test hooks, are left out.
snapshot() {
  kubectl get pods -n "$namespace" --field-selector=status.phase!=Succeeded -o json |
    jq -r '.items[]
      | "\(.metadata.name) ready=\(any(.status.conditions[]?; .type == "Ready" and .status == "True")) restarts=\([.status.containerStatuses[]?.restartCount] | add // 0)"' |
    sort
}

first=$(snapshot)
echo "$first"
if [[ -z $first || $first == *ready=false* ]]; then
  echo "::error::Not all pods in $namespace are Ready"
  exit 1
fi

for _ in $(seq 12); do
  sleep 5
  current=$(snapshot)
  if [[ $current != "$first" ]]; then
    echo "$current"
    echo "::error::Pods in $namespace changed during the 60 second check"
    exit 1
  fi
done
