#!/usr/bin/env bash
# CKS lab 116 (mock exam): work PC bootstrap.
set -euo pipefail

export KUBECONFIG=/root/.kube/config
CTX="cluster1-admin@cluster1"
ETCD_VERSION="3.6.0"

echo "*** CKS lab 116 (mock exam) worker bootstrap"
until kubectl get nodes --context "$CTX" --no-headers >/dev/null 2>&1; do sleep 5; done

missing_packages=()
command -v jq >/dev/null 2>&1 || missing_packages+=(jq)
command -v python3 >/dev/null 2>&1 || missing_packages+=(python3)
python3 -c "import yaml" >/dev/null 2>&1 || missing_packages+=(python3-yaml)
if ((${#missing_packages[@]})); then
  apt-get update -qq
  DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends "${missing_packages[@]}"
fi

# "ssh control-plane" for the participant (ubuntu) and for the checker.
CONTROL_PLANE_IP=$(kubectl get nodes --context "$CTX" -o jsonpath='{.items[0].status.addresses[?(@.type=="InternalIP")].address}')
grep -q ' control-plane$' /etc/hosts || printf '%s control-plane\n' "$CONTROL_PLANE_IP" >> /etc/hosts
for ssh_home in /root /home/ubuntu; do
  install -d -m 0700 "$ssh_home/.ssh"
  printf 'Host control-plane\n  User ubuntu\n  StrictHostKeyChecking no\n  UserKnownHostsFile /dev/null\n  LogLevel ERROR\n' >> "$ssh_home/.ssh/config"
  chmod 0600 "$ssh_home/.ssh/config"
done
chown -R ubuntu:ubuntu /home/ubuntu/.ssh
for attempt in {1..36}; do
  if ssh -o BatchMode=yes -o ConnectTimeout=5 control-plane 'sudo -n true' >/dev/null 2>&1; then break; fi
  sleep 5
  if [[ "$attempt" == 36 ]]; then echo "control-plane SSH is unavailable" >&2; exit 1; fi
done

# etcdctl on the control-plane (task 11).
workdir=$(mktemp -d)
trap 'rm -rf "$workdir"' EXIT
curl -fsSL "https://github.com/etcd-io/etcd/releases/download/v${ETCD_VERSION}/etcd-v${ETCD_VERSION}-linux-amd64.tar.gz" -o "$workdir/etcd.tgz"
tar -xzf "$workdir/etcd.tgz" -C "$workdir"
ssh -o BatchMode=yes control-plane 'sudo tee /usr/local/bin/etcdctl >/dev/null && sudo chmod 0755 /usr/local/bin/etcdctl' \
  <"$workdir/etcd-v${ETCD_VERSION}-linux-amd64/etcdctl"

install -d -o ubuntu -g ubuntu -m 0755 /var/work/116

# Task 13: Dockerfile to harden.
cat > /var/work/116/Dockerfile <<'EOF_DF'
FROM ubuntu:latest
RUN apt-get update && apt-get install -y curl
COPY app.sh /app/app.sh
USER root
CMD ["/app/app.sh"]
EOF_DF

# Task 14: insecure manifest to fix, then apply.
cat > /var/work/116/insecure-pod.yaml <<'EOF_POD'
apiVersion: v1
kind: Pod
metadata:
  name: insecure
  namespace: secure
spec:
  hostPID: true
  hostNetwork: true
  containers:
  - name: app
    image: busybox:1.36
    command: ["sleep", "infinity"]
    securityContext:
      privileged: true
      allowPrivilegeEscalation: true
EOF_POD
chown ubuntu:ubuntu /var/work/116/*

kubectl config use-context "$CTX" >/dev/null
echo "*** cluster is ready; run check_result after completing the tasks ***"
