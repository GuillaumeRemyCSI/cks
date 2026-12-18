# LFS460 exercises: known fixes

Course material `LFS460 V1.35.2-u1`, on the training VMs (Ubuntu 24.04, Kubernetes 1.35.2). Some
exercises no longer work as printed because tools and download URLs changed. This page lists
**only the fixes**: follow the course material, and come back here when an exercise number below
comes up. Trainer notes with more detail: [LFS460.md](LFS460.md).

## General

- `k8scp.sh`, `k8sWorker.sh` and `containerd-setup.txt` stop once at `apt-get install containerd.io`:
  answer `Y`.
- Use an interactive SSH session for anything that needs a terminal (`kubectl exec -it`).
- Never leave a backup of a manifest in `/etc/kubernetes/manifests/`: the kubelet runs **every**
  file of that folder as a static pod, and the old copy may win. Keep backups in `/etc/kubernetes/`:
  ```bash
  sudo cp /etc/kubernetes/manifests/kube-apiserver.yaml /etc/kubernetes/kube-apiserver.yaml.bak
  ```

## Chapter 3

**3.2 Trivy**: install the pinned release instead of `install.sh` from `main`:
```bash
V=0.69.3
curl -fsSLO https://github.com/aquasecurity/trivy/releases/download/v$V/trivy_${V}_Linux-64bit.deb
curl -fsSLO https://github.com/aquasecurity/trivy/releases/download/v$V/trivy_${V}_checksums.txt
sha256sum -c --ignore-missing trivy_${V}_checksums.txt
sudo apt install ./trivy_${V}_Linux-64bit.deb
```
Your vulnerability counts will differ from the course material: the database is newer.

**3.6 gVisor** (`containerd-setup.txt`): the gVisor downloads return 404 and leave empty files.
After the script, install gVisor from its apt repository and fix the cgroup driver:
```bash
sudo rm -f /usr/local/bin/runsc /usr/local/bin/containerd-shim-runsc-v1
curl -fsSL https://gvisor.dev/archive.key | sudo gpg --dearmor -o /usr/share/keyrings/gvisor-archive-keyring.gpg
echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/gvisor-archive-keyring.gpg] https://storage.googleapis.com/gvisor/releases release main" \
  | sudo tee /etc/apt/sources.list.d/gvisor.list
sudo apt-get update && sudo apt-get install -y runsc
printf '[plugins."io.containerd.grpc.v1.cri".containerd.runtimes.runc.options]\n SystemdCgroup = true\n' \
  | sudo tee -a /etc/containerd/config.toml
sudo systemctl restart containerd
```
The shim is then `/usr/bin/containerd-shim-runsc-v1`. Wait a minute for the pods to settle.

**3.7 Kubescape**: node checks show `Action Required` and "failed to init host scanner": expected
without the Kubescape operator.

## Chapter 4

**4.4 kube-bench**: run it with the admin kubeconfig, otherwise it falls back to the obsolete
1.18 benchmark:
```bash
sudo KUBECONFIG=/etc/kubernetes/admin.conf kube-bench
```

## Chapter 5

**5.1**:
- The text says "pods and secrets", the YAML only lists `pods`.
- Step 5: the link `kubernetes.io/doc` does not exist. The documentation is at
  <https://kubernetes.io/docs/>, and the RBAC page with the Role and RoleBinding YAML examples
  is <https://kubernetes.io/docs/reference/access-authn-authz/rbac/>.

**5.6 Auditing**: the `moderate-policy.yaml` printed in the course material is mis-indented. Copy
the file from the course tarball (`s_05/moderate-policy.yaml`). At step 9, uncomment
`--audit-policy-file` again so the new policy applies.

**5.7 Encrypting secrets**:
- `strings` is not installed: use `grep -a` on the `etcdctl get` output, or `sudo apt install binutils`.
- Paste **your own** key from step 5 into `encryptionconfig.yaml`.
- Step 10: read `second`, not `first`.
- Existing secrets stay in clear text until rewritten:
  ```bash
  kubectl get secrets -A -o json | kubectl replace -f -
  ```

## Chapter 6

**6.1-6.3**: `hostname -i` returns `127.0.1.1`. Use `hostname -I` (or `ip -4 addr show ens4`) to
get the node IP. NodePorts (30000-32767) are reachable from the training room.

## Chapter 7

**7.1, 7.2 Trivy**: `--format spdx` writes text, not JSON. Use `--format spdx-json` for a JSON SBOM.

**7.4 Tracee**: the pods stay `0/1`. Remove the readiness probe:
```bash
kubectl -n tracee patch ds tracee --type=json \
  -p '[{"op":"remove","path":"/spec/template/spec/containers/0/readinessProbe"}]'
```
Uninstall Tracee before 7.5: the nodes are too small for both.

**7.5 Falco**: `driver.kind=ebpf` was removed. Use `--set driver.kind=modern_ebpf` (or leave the
option out, it is the default). Trigger the rule with `kubectl exec -it` from an interactive SSH
session. Fields in the alert are now separated by `|`.

**7.6 AppArmor**:
- The image `fluentd/fluent` does not exist: use `fluent/fluentd`.
- Steps 10-14 profile `/usr/bin/docker`, which is not installed (the runtime is containerd).
  Profile `ctr`, the containerd CLI, instead. Step 10:
  ```bash
  one$ sudo aa-genprof /usr/bin/ctr
  two$ sudo mkdir -p /my/webpage
  two$ sudo ctr image pull docker.io/library/nginx:latest
  two$ sudo ctr run -d --mount type=bind,src=/my/webpage,dst=/usr/share/nginx/html,options=rbind:ro \
         docker.io/library/nginx:latest profile-nginx
  ```
  Step 11: `sudo ctr task kill -s SIGKILL profile-nginx`, then `sudo ctr container rm profile-nginx`.
  Steps 12-17: the profile is `/etc/apparmor.d/usr.bin.ctr`, not `usr.bin.docker`.
  Do not use `crictl run`: its sandbox needs a `cgroup_parent` with the systemd cgroup driver, and
  the container is killed a few seconds after it starts.
- Put the kubectl profile in complain mode when you are done (`sudo aa-complain /usr/bin/kubectl`):
  in enforce mode it blocks kubectl from reading `/etc/kubernetes/pki/ca.crt` in exercise 8.1.

## Chapter 8

**8.1 Privilege escalation**:
- `kubectl run --serviceaccount` was removed: use
  `--overrides='{"spec":{"serviceAccountName":"webapp-sa"}}'`.
- Steps 3-5: `--token` has no effect with the admin kubeconfig. kubectl sends both the token and
  the client certificate of `kubernetes-admin`, and the API server tries the x509 client
  certificate before the tokens: the request is authenticated as `kubernetes-admin`, with no error.
  Steps 3-4 succeed for the wrong reason and step 5 never shows `Forbidden`
  (`kubectl auth whoami --token="$TOKEN"` shows it). Use the token alone:
  ```bash
  kubectl --kubeconfig=/dev/null --server=https://<cp-ip>:6443 \
    --certificate-authority=/etc/kubernetes/pki/ca.crt --token="$TOKEN" get secrets -n kube-system
  ```
- If this command fails with `unable to read certificate-authority /etc/kubernetes/pki/ca.crt ...
  permission denied`, the AppArmor profile of exercise 7.6 still confines kubectl in enforce mode
  (`aa-genprof` enforces it at Finish). Run `sudo aa-complain /usr/bin/kubectl`.

**8.2 Incident response**:
- Step 1: pin the pod on `worker`, otherwise it can land on `cp` (its taint was removed in chapter 4)
  and step 5 would cordon and drain the control plane. Add to `compromised-app.yaml`, under `spec:`
  at the same level as `containers:`:
  ```yaml
    nodeSelector:
      kubernetes.io/hostname: worker
  ```
- Use `http://testmyids.com/`: the `https` URL fails.
- `kubectl logs --previous` fails if the container never restarted: use `kubectl logs`.
- Run `crictl` / `ctr` on the node that hosts the pod (usually `worker`).
