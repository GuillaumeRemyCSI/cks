# Lab 116 - CKS mock exam (16 tasks, 2 hours)

## Description

A mock exam in the format of the CKS: 16 independent tasks that cover the six domains of the
curriculum, on one cluster. Each task is worth 1 point. Read all the tasks first, do the quick
ones, and do not get stuck: move on and come back.

| Domain | Tasks |
|---|---|
| Cluster Setup | 1, 2, 3, 4 |
| Cluster Hardening | 5, 6, 7 |
| System Hardening | 8, 9 |
| Minimize Microservice Vulnerabilities | 10, 11, 12 |
| Supply Chain Security | 13, 14 |
| Monitoring, Logging and Runtime Security | 15, 16 |

## Environment

- You work from the work PC (user `ubuntu`). `kubectl` already points to the cluster (context
  `cluster1-admin@cluster1`).
- The cluster has a single node, the control-plane. Reach it with `ssh control-plane` and use
  `sudo` there.
- Files for the tasks are in `/var/work/116/`.
- Allowed documentation, as on the exam: <https://kubernetes.io/docs/>, <https://kubernetes.io/blog/>,
  and the docs of the tools used here (AppArmor, etcd).
- After editing a static Pod manifest, wait until the component has really restarted with the new
  flags (`ssh control-plane sudo crictl ps`, `ps -C kube-apiserver -o args=`): the old one can keep
  answering for a minute.
- As on the exam, there is no `check_result` during the mock exam: the trainer collects the scores at the end.

## Tasks

| # | Task |
|---|---|
| **1** | In namespace `team-a`, create a NetworkPolicy `default-deny` that denies **all ingress and all egress** traffic for every Pod of the namespace. |
| **2** | In namespace `team-b`, create a NetworkPolicy `api-allow-frontend` for the Pods `app=api`: only the Pods `app=frontend` of the same namespace may reach them, on TCP port 80. The Pod `other` must no longer reach the Service `api`. |
| **3** | The kube-apiserver exposes the profiling endpoints. Disable profiling in its static Pod manifest. |
| **4** | The kubelet of the node accepts anonymous requests and serves its read-only port 10255. Fix both in the kubelet configuration and restart it. The node must be `Ready`. |
| **5** | In namespace `apps`, create a ServiceAccount `deployer`, a Role `deployer-role` and a RoleBinding `deployer-binding` so that `deployer` can only `get`, `list`, `create` and `update` Deployments in `apps`. Nothing else: no delete, no other resource, no other namespace. |
| **6** | The ServiceAccount `apps/legacy` has cluster-admin rights. Find out how, and remove those rights without deleting the ServiceAccount. |
| **7** | The ServiceAccount `apps/restricted-sa` must not automount its API token. Configure it, then make sure the existing Pod `apps/web` (same ServiceAccount, keep its spec otherwise) runs **without** a token. |
| **8** | An AppArmor profile `k8s-deny-write` is in `/etc/apparmor.d/k8s-deny-write` on the node, but it is not loaded. Load it, then create a Pod `apparmor-pod` in namespace `secure` (image `busybox:1.36`, command `sleep infinity`) confined by this profile. |
| **9** | Create a Pod `seccomp-pod` in namespace `secure` (image `busybox:1.36`, command `sleep infinity`) that runs with the container runtime's default seccomp profile. |
| **10** | Make namespace `psa-ns` **enforce** the `restricted` Pod Security Standard. Then fix the Deployment `psa-ns/hardened` so its Pod runs under that standard (it currently runs privileged). The image `busybox:1.36` runs as root by default: run it as user `1000`. |
| **11** | Secrets are stored in plain text in etcd. Configure encryption at rest for Secrets with the `aescbc` provider, then make sure the **existing** Secret `vault/db-pass` is encrypted in etcd. `etcdctl` is installed on the node. |
| **12** | Create a Pod `immutable` in namespace `secure` (image `busybox:1.36`, command `sleep infinity`) whose root filesystem is read-only. The application needs to write to `/tmp`: mount an `emptyDir` there. |
| **13** | Fix `/var/work/116/Dockerfile`: the base image must be pinned to `ubuntu:24.04`, and the container must not run as root (use the user `nobody`). Do not build the image. |
| **14** | Fix `/var/work/116/insecure-pod.yaml`: remove `hostPID`, `hostNetwork` and `privileged`, and forbid privilege escalation. Then create the Pod from the fixed file. |
| **15** | Enable audit logging on the kube-apiserver. Policy file `/etc/kubernetes/audit/policy.yaml`: log `secrets` at the `Metadata` level in all namespaces, `configmaps` of namespace `apps` at the `RequestResponse` level, and nothing else. Logs in `/var/log/kubernetes/audit/audit.log`, kept 5 days, at most 2 rotated files. |
| **16** | One of the Deployments of namespace `runtime` reads `/etc/shadow` in a loop. Find it, write its name (just the name) in `/var/work/116/suspicious.txt` and scale it to 0 replicas. Do not touch the other Deployments. |

## Checking the Result

```bash
check_result
```

## Solution

The solutions are not published: the trainer goes through them at the final review.

## Deleting the Cluster and Resources

`training/classroom.sh down 116`.
