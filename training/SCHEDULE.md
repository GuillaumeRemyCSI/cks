# LFS460 Kubernetes Security Fundamentals: 4-day schedule

Days 1-3: 9:00-17:00. Day 4: 9:00-16:00. Numbers such as **4.2** refer to the exercises of the
LFS460 lab manual. Homework labs are the CKS labs of this repository (see [LABS.md](LABS.md)):
plan 1 to 2 hours per lab. **Core** labs go with the day's topics; **optional** labs are for
participants who want more practice, during the course or afterwards.

**Availability**: each evening's core labs are deployed at the end of the afternoon (allow 15 min)
with a **24-hour timer** (`CKS_EXAM_TIME_MINUTES=1440`), so they can be worked on that evening
and during the next day's free slots. They stay up until the participant is done, and at the
latest until the end of day 4: `classroom.sh down` saves each participant's last `check_result`
(with the hints) in `training/out/results/` before destroying. Participants who finish the
course exercises early get the next CKS lab during the day. Optional and after-course labs are
deployed on request: ask the trainer.

Lessons from the first run (2026-11-09 to 12): participants worked on **one** CKS lab per evening at
most, and the day 1 lab was not started. The labs that reinforce chapter 7 (106, 112) have to be
up on day 3: deployed on day 4, nobody had time for them.

## Day 1: Cloud security overview, preparing to install (VM `single`)

| Time | Content |
|---|---|
| 9:00-9:30 | Ch. 1 Introduction, SSH access to the lab VMs |
| 9:30-11:00 | Ch. 2 Cloud Security Overview |
| 11:00-11:15 | Break |
| 11:15-12:00 | Labs 2.1-2.4 (group discussion), 2.5 Use First Node |
| 12:00-13:00 | Lunch |
| 13:00-13:45 | Ch. 3 Preparing to Install |
| 13:45-14:30 | Labs 3.1-3.5 (3.2 Trivy hands-on, installed from the pinned release `.deb`; the others reading and discussion) |
| 14:30-14:45 | Break |
| 14:45-16:45 | Labs 3.6 Leverage Secure Runtimes (single-node install, two known fixes: gVisor from its apt repository, `SystemdCgroup = true`), 3.7 Kubescape |
| 16:45-17:00 | Questions |

Known issues in chapter 3 (gVisor download 404, cgroup driver mismatch, pinned Trivy and Kubescape
installs) and their fixes: see [LFS460.md](LFS460.md#36-gvisor-containerd-setuptxt).

**Homework**
- Optional: [105][e105] OS and Docker daemon hardening (not covered by the slides, part of the CKS
  System Hardening domain). The first evening is short: offer it, do not insist.

## Day 2: Installing the cluster, securing the kube-apiserver (VMs `cp` / `worker`)

| Time | Content |
|---|---|
| 9:00-9:40 | Ch. 4 Installing the Cluster |
| 9:40-11:00 | Labs 4.1-4.3 Deploy and configure the two-node cluster |
| 11:00-11:15 | Break |
| 11:15-12:30 | Labs 4.4 kube-bench, 4.5 OPA Gatekeeper |
| 12:30-13:30 | Lunch |
| 13:30-15:00 | Ch. 5 Securing the kube-apiserver |
| 15:00-15:15 | Break |
| 15:15-17:00 | Labs 5.1 RBAC, 5.2 Service Accounts, 5.3 Security Context |

**Homework**
- Core: [103][e103] CIS/kube-bench, Ingress TLS, binary verification
- Core: [104][e104] RBAC, ServiceAccount tokens, anonymous-auth
- Optional: [113][e113] kubeadm upgrade 1.35 → 1.36 (aim for 2 hours, exam-like)
- Optional: [114][e114] kubeconfig contexts and client certificates (not covered by the slides)

## Day 3: kube-apiserver (end), networking, workloads (start)

| Time | Content |
|---|---|
| 9:00-10:45 | Labs 5.4 Pod Security Admission, 5.5 ImagePolicyWebhook, 5.6 API Server Auditing |
| 10:45-11:00 | Break |
| 11:00-11:45 | Lab 5.7 Encrypting Secrets |
| 11:45-12:30 | Ch. 6 Networking (6.1-6.3) |
| 12:30-13:30 | Lunch |
| 13:30-14:00 | Ch. 6 Networking (6.4-6.6) |
| 14:00-15:45 | Labs 6.1 Network Policy, 6.2-6.3 Ingress and TLS, 6.4 mTLS |
| 15:45-16:00 | Break |
| 16:00-17:00 | Ch. 7 Workload Considerations (7.1-7.5) |

**Homework** (deploy at 16:00, before chapter 7, so the labs are ready at the end of the day)
- Core: [106][e106] AppArmor and seccomp (reinforces 7.6 of the next morning)
- Core: [112][e112] Falco, audit logs, immutable root filesystem (reinforces 5.6 and 7.5)
- Optional: [101][e101] NetworkPolicy, default-deny, cloud metadata (chapter 6)
- Optional: [107][e107] Pod Security Admission, read-only root filesystem (5.4)
- Optional: [109][e109] Encrypting Secrets in etcd
- Optional: [108][e108] Kyverno, Gatekeeper, ImagePolicyWebhook
- Optional: [102][e102] CiliumNetworkPolicy L3/L4/L7, Hubble
- Optional: [110][e110] gVisor, Cilium WireGuard, Istio mTLS
- Optional: [115][e115] Cilium without kube-proxy, Mutual Authentication

## Day 4: Workloads, issue detection, exam preparation (ends at 16:00)

| Time | Content |
|---|---|
| 9:00-9:30 | Ch. 7 Workload Considerations (7.6-7.9) |
| 9:30-10:30 | Labs 7.1 Image Analysis With Trivy, 7.2 SBOM Scanning, 7.5 Falco |
| 10:30-10:45 | Break |
| 10:45-12:15 | Lab 7.6 AppArmor Profiles; demo of 7.3 BOM tool and 7.4 Tracee |
| 12:15-13:15 | Lunch |
| 13:15-13:50 | Ch. 8 Issue Detection |
| 13:50-14:50 | Labs 8.1 Enumerating and Escalating Privileges, 8.2 Incident Response |
| 14:50-15:00 | Break |
| 15:00-15:45 | Ch. 9 Domain Reviews (9.1, 9.2), exam tips |
| 15:45-16:00 | Ch. 10 Evaluation survey, closing |

**During the day**: participants ahead of the group continue 106/112, or get
[110][e110] (gVisor, mTLS) or [111][e111] (image analysis, supply chain).

**End of the course**: `classroom.sh down` for every lab, which saves the final scores first;
hand each participant their file from `training/out/results/<lab>/`. Labs kept for a participant
after the course: push their timer with `classroom.sh extend`.

**After the course** (on request)
- [111][e111] Image analysis, SBOM, supply chain
- Any optional lab not done during the week

## Homework summary

| Evening | Core | Optional |
|---|---|---|
| Day 1 | | 105 |
| Day 2 | 103, 104 | 113, 114 |
| Day 3 | 106, 112 | 101, 107, 108, 109, 102, 110, 115 |
| Day 4 (during the day) | | 110, 111 |
| After the course | | 111, leftovers |

Peak load is the evening of day 3 (lfs460-cluster, 103, 104, 106, 112 up for everyone): about
11 VMs per participant, 92 vCPUs for 4 participants plus the trainer's cluster. That fits the
default quotas of `formation-cks` (CPUS 100) only without optional labs: destroy 103/104 of the
participants who are done, or request CPUS 128 beforehand.

[e101]: https://github.com/GuillaumeRemyCSI/cks/blob/formation-lfs460/tasks/cks/labs/101/README.MD
[e102]: https://github.com/GuillaumeRemyCSI/cks/blob/formation-lfs460/tasks/cks/labs/102/README.MD
[e103]: https://github.com/GuillaumeRemyCSI/cks/blob/formation-lfs460/tasks/cks/labs/103/README.MD
[e104]: https://github.com/GuillaumeRemyCSI/cks/blob/formation-lfs460/tasks/cks/labs/104/README.MD
[e105]: https://github.com/GuillaumeRemyCSI/cks/blob/formation-lfs460/tasks/cks/labs/105/README.MD
[e106]: https://github.com/GuillaumeRemyCSI/cks/blob/formation-lfs460/tasks/cks/labs/106/README.MD
[e107]: https://github.com/GuillaumeRemyCSI/cks/blob/formation-lfs460/tasks/cks/labs/107/README.MD
[e108]: https://github.com/GuillaumeRemyCSI/cks/blob/formation-lfs460/tasks/cks/labs/108/README.MD
[e109]: https://github.com/GuillaumeRemyCSI/cks/blob/formation-lfs460/tasks/cks/labs/109/README.MD
[e110]: https://github.com/GuillaumeRemyCSI/cks/blob/formation-lfs460/tasks/cks/labs/110/README.MD
[e111]: https://github.com/GuillaumeRemyCSI/cks/blob/formation-lfs460/tasks/cks/labs/111/README.MD
[e112]: https://github.com/GuillaumeRemyCSI/cks/blob/formation-lfs460/tasks/cks/labs/112/README.MD
[e113]: https://github.com/GuillaumeRemyCSI/cks/blob/formation-lfs460/tasks/cks/labs/113/README.MD
[e114]: https://github.com/GuillaumeRemyCSI/cks/blob/formation-lfs460/tasks/cks/labs/114/README.MD
[e115]: https://github.com/GuillaumeRemyCSI/cks/blob/formation-lfs460/tasks/cks/labs/115/README.MD
