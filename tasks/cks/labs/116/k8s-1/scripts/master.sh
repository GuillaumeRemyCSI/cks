#!/usr/bin/env bash
# CKS lab 116 (mock exam): control-plane bootstrap.
# Single-node cluster: the workloads of the exam run on the control-plane.
set -euo pipefail

export KUBECONFIG=/root/.kube/config

echo "*** CKS lab 116 (mock exam) control-plane bootstrap"
until kubectl get nodes --no-headers >/dev/null 2>&1; do sleep 5; done
kubectl taint nodes "$(hostname)" node-role.kubernetes.io/control-plane:NoSchedule- || true

# Task 4: an insecure kubelet (anonymous auth, read-only port 10255).
python3 - <<'EOF_PY'
import yaml
p = "/var/lib/kubelet/config.yaml"
c = yaml.safe_load(open(p))
c.setdefault("authentication", {}).setdefault("anonymous", {})["enabled"] = True
c["readOnlyPort"] = 10255
yaml.safe_dump(c, open(p, "w"), default_flow_style=False)
EOF_PY
systemctl restart kubelet
until kubectl get nodes --no-headers 2>/dev/null | grep -q ' Ready'; do sleep 5; done

# Task 8: an AppArmor profile, present on disk but not loaded.
cat > /etc/apparmor.d/k8s-deny-write <<'EOF_AA'
#include <tunables/global>

profile k8s-deny-write flags=(attach_disconnected) {
  #include <abstractions/base>

  file,

  # Deny all file writes.
  deny /** w,
}
EOF_AA

until kubectl get sa default -n default >/dev/null 2>&1; do sleep 5; done

kubectl apply -f - <<'EOF_K8S'
apiVersion: v1
kind: Namespace
metadata:
  name: team-a
---
apiVersion: v1
kind: Namespace
metadata:
  name: team-b
---
apiVersion: v1
kind: Namespace
metadata:
  name: apps
---
apiVersion: v1
kind: Namespace
metadata:
  name: secure
---
apiVersion: v1
kind: Namespace
metadata:
  name: psa-ns
---
apiVersion: v1
kind: Namespace
metadata:
  name: vault
---
apiVersion: v1
kind: Namespace
metadata:
  name: runtime
---
# Task 1
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web
  namespace: team-a
spec:
  replicas: 1
  selector:
    matchLabels: {app: web}
  template:
    metadata:
      labels: {app: web}
    spec:
      containers:
      - name: web
        image: nginx:1.27
---
# Task 2
apiVersion: apps/v1
kind: Deployment
metadata:
  name: api
  namespace: team-b
spec:
  replicas: 1
  selector:
    matchLabels: {app: api}
  template:
    metadata:
      labels: {app: api}
    spec:
      containers:
      - name: api
        image: nginx:1.27
        ports:
        - containerPort: 80
---
apiVersion: v1
kind: Service
metadata:
  name: api
  namespace: team-b
spec:
  selector: {app: api}
  ports:
  - port: 80
    targetPort: 80
---
apiVersion: v1
kind: Pod
metadata:
  name: frontend
  namespace: team-b
  labels: {app: frontend}
spec:
  containers:
  - name: frontend
    image: busybox:1.36
    command: ["sleep", "infinity"]
---
apiVersion: v1
kind: Pod
metadata:
  name: other
  namespace: team-b
  labels: {app: other}
spec:
  containers:
  - name: other
    image: busybox:1.36
    command: ["sleep", "infinity"]
---
# Task 6
apiVersion: v1
kind: ServiceAccount
metadata:
  name: legacy
  namespace: apps
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: legacy-admin
subjects:
- kind: ServiceAccount
  name: legacy
  namespace: apps
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: ClusterRole
  name: cluster-admin
---
# Task 7
apiVersion: v1
kind: ServiceAccount
metadata:
  name: restricted-sa
  namespace: apps
---
apiVersion: v1
kind: Pod
metadata:
  name: web
  namespace: apps
spec:
  serviceAccountName: restricted-sa
  containers:
  - name: web
    image: nginx:1.27
---
# Task 10
apiVersion: apps/v1
kind: Deployment
metadata:
  name: hardened
  namespace: psa-ns
spec:
  replicas: 1
  selector:
    matchLabels: {app: hardened}
  template:
    metadata:
      labels: {app: hardened}
    spec:
      containers:
      - name: app
        image: busybox:1.36
        command: ["sleep", "infinity"]
        securityContext:
          privileged: true
---
# Task 11
apiVersion: v1
kind: Secret
metadata:
  name: db-pass
  namespace: vault
stringData:
  password: cks-116-db-password
---
# Task 16: one of these workloads reads /etc/shadow in a loop.
apiVersion: apps/v1
kind: Deployment
metadata:
  name: billing
  namespace: runtime
spec:
  replicas: 1
  selector:
    matchLabels: {app: billing}
  template:
    metadata:
      labels: {app: billing}
    spec:
      containers:
      - name: app
        image: busybox:1.36
        command: ["sh", "-c", "while true; do date > /tmp/heartbeat; sleep 5; done"]
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: reports
  namespace: runtime
spec:
  replicas: 1
  selector:
    matchLabels: {app: reports}
  template:
    metadata:
      labels: {app: reports}
    spec:
      containers:
      - name: app
        image: busybox:1.36
        command: ["sh", "-c", "while true; do cat /etc/shadow > /dev/null; sleep 5; done"]
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: catalog
  namespace: runtime
spec:
  replicas: 1
  selector:
    matchLabels: {app: catalog}
  template:
    metadata:
      labels: {app: catalog}
    spec:
      containers:
      - name: app
        image: busybox:1.36
        command: ["sh", "-c", "while true; do ls /usr/bin > /dev/null; sleep 5; done"]
EOF_K8S

echo "*** CKS lab 116 bootstrap is ready ***"
