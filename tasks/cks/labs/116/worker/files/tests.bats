#!/usr/bin/env bats
# CKS lab 116 (mock exam): 16 tasks, 1 point each.

export KUBECONFIG=/home/ubuntu/.kube/config
CTX="cluster1-admin@cluster1"

k() { kubectl --context "$CTX" "$@"; }
cp_ssh() { ssh -o BatchMode=yes -o ConnectTimeout=10 control-plane "$@"; }

record_result() {
  echo '1' >> /var/work/tests/result/all
  if [[ "$1" -eq 0 ]]; then echo '1' >> /var/work/tests/result/ok; fi
  return "$1"
}

# Flags of the kube-apiserver process actually running on the node (the mirror Pod can lag behind).
apiserver_cmd() {
  cp_ssh 'ps -C kube-apiserver -o args=' 2>/dev/null | tr ' ' '\n' | grep -- '^--' || true
}

pod_running() { [[ "$(k -n "$1" get pod "$2" -o jsonpath='{.status.phase}' 2>/dev/null)" == Running ]]; }

@test "0 Init" {
  echo '' > /var/work/tests/result/all
  echo '' > /var/work/tests/result/ok
  echo '' > /var/work/tests/result/requests
}

@test "1. NetworkPolicy default-deny blocks all ingress and egress in team-a" {
  np=$(k -n team-a get networkpolicy default-deny -o json 2>/dev/null || echo '{}')
  ok=$(jq -r '(.spec.podSelector // null) as $s
    | ($s != null and (($s.matchLabels // {}) | length) == 0 and (($s.matchExpressions // []) | length) == 0)
      and (((.spec.policyTypes // []) | sort) == ["Egress","Ingress"])
      and (((.spec.ingress // []) | length) == 0) and (((.spec.egress // []) | length) == 0)' <<<"$np") || true
  if [[ "$ok" == true ]]; then result=0; else
    echo "HINT: NetworkPolicy 'default-deny' in team-a must select all Pods (podSelector: {}), list policyTypes Ingress and Egress, and have no ingress/egress rules."
    result=1
  fi
  record_result "$result"
}

@test "2. Only app=frontend reaches the api Pods in team-b" {
  np=$(k -n team-b get networkpolicy api-allow-frontend -o json 2>/dev/null || echo '{}')
  sel=$(jq -r '.spec.podSelector.matchLabels.app // ""' <<<"$np") || true
  allowed=no; denied=no
  k -n team-b exec frontend -- wget -q -O- -T 3 http://api >/dev/null 2>&1 && allowed=yes
  k -n team-b exec other -- wget -q -O- -T 3 http://api >/dev/null 2>&1 || denied=yes
  if [[ "$sel" == api && "$allowed" == yes && "$denied" == yes ]]; then result=0; else
    echo "HINT: NetworkPolicy 'api-allow-frontend' (podSelector app=api, Ingress) must allow port 80 from Pods app=frontend only. policy_selector=$sel frontend_allowed=$allowed other_denied=$denied"
    result=1
  fi
  record_result "$result"
}

@test "3. kube-apiserver runs with profiling disabled" {
  if apiserver_cmd | grep -qx -- '--profiling=false' && k get --raw=/readyz >/dev/null 2>&1; then result=0; else
    echo "HINT: add --profiling=false to /etc/kubernetes/manifests/kube-apiserver.yaml on the control-plane and wait for the API server to come back."
    result=1
  fi
  record_result "$result"
}

@test "4. kubelet: anonymous auth disabled and read-only port closed" {
  cfg=$(cp_ssh 'sudo cat /var/lib/kubelet/config.yaml' 2>/dev/null) || true
  conf_ok=$(python3 -c '
import sys, yaml
c = yaml.safe_load(sys.stdin.read()) or {}
anon = ((c.get("authentication") or {}).get("anonymous") or {}).get("enabled")
print(str(anon is False and int(c.get("readOnlyPort", 0) or 0) == 0).lower())' <<<"$cfg" 2>/dev/null) || true
  anon_code=$(cp_ssh 'curl -sk -o /dev/null -w "%{http_code}" https://localhost:10250/pods' 2>/dev/null) || true
  ro_open=no
  cp_ssh 'curl -s -m 3 http://localhost:10255/pods >/dev/null' 2>/dev/null && ro_open=yes
  ready=$(k get nodes -o jsonpath='{.items[0].status.conditions[?(@.type=="Ready")].status}' 2>/dev/null) || true
  if [[ "$conf_ok" == true && "$anon_code" == 401 && "$ro_open" == no && "$ready" == True ]]; then result=0; else
    echo "HINT: in /var/lib/kubelet/config.yaml set authentication.anonymous.enabled: false and readOnlyPort: 0, then systemctl restart kubelet. config_ok=$conf_ok anonymous_http=$anon_code (401 expected) readonly_port_open=$ro_open node_ready=$ready"
    result=1
  fi
  record_result "$result"
}

@test "5. ServiceAccount deployer: manage Deployments in apps, nothing more" {
  as=(--as=system:serviceaccount:apps:deployer)
  can() { [[ "$(k auth can-i "$@" "${as[@]}" 2>/dev/null)" == yes ]]; }
  if k -n apps get sa deployer >/dev/null 2>&1 &&
     can get deployments -n apps && can list deployments -n apps && can create deployments -n apps &&
     can update deployments -n apps && ! can delete deployments -n apps && ! can get secrets -n apps &&
     ! can create deployments -n default && ! can create pods -n apps; then result=0; else
    echo "HINT: create ServiceAccount 'deployer' in apps, a Role allowing only get/list/create/update on deployments (apiGroup apps) in apps, and a RoleBinding. Check with kubectl auth can-i --as=system:serviceaccount:apps:deployer."
    result=1
  fi
  record_result "$result"
}

@test "6. ServiceAccount legacy no longer has cluster-admin" {
  crb=$(k get clusterrolebinding legacy-admin -o name 2>/dev/null || true)
  secrets=$(k auth can-i list secrets -A --as=system:serviceaccount:apps:legacy 2>/dev/null) || true
  if [[ -z "$crb" && "$secrets" == no ]] && k -n apps get sa legacy >/dev/null 2>&1; then result=0; else
    echo "HINT: remove the ClusterRoleBinding that gives cluster-admin to apps/legacy, keep the ServiceAccount. binding=${crb:-none} can_list_secrets=$secrets"
    result=1
  fi
  record_result "$result"
}

@test "7. restricted-sa does not automount its token, Pod web has none" {
  sa_auto=$(k -n apps get sa restricted-sa -o jsonpath='{.automountServiceAccountToken}' 2>/dev/null) || true
  pod=$(k -n apps get pod web -o json 2>/dev/null || echo '{}')
  ok=$(jq -r '.spec.serviceAccountName == "restricted-sa" and .status.phase == "Running"
    and ([.spec.volumes[]?.projected.sources[]? | select(.serviceAccountToken)] | length) == 0' <<<"$pod") || true
  if [[ "$sa_auto" == false && "$ok" == true ]]; then result=0; else
    echo "HINT: set automountServiceAccountToken: false on ServiceAccount restricted-sa, then recreate Pod web (same SA) so it has no token volume. sa_automount=${sa_auto:-unset} pod_ok=$ok"
    result=1
  fi
  record_result "$result"
}

@test "8. Pod apparmor-pod runs confined by the k8s-deny-write profile" {
  loaded=no
  cp_ssh 'sudo aa-status 2>/dev/null || sudo cat /sys/kernel/security/apparmor/profiles' 2>/dev/null | grep -q 'k8s-deny-write' && loaded=yes
  attr=$(k -n secure exec apparmor-pod -- cat /proc/1/attr/current 2>/dev/null) || true
  write=denied
  k -n secure exec apparmor-pod -- touch /tmp/cks-116 >/dev/null 2>&1 && write=allowed
  if [[ "$loaded" == yes && "$attr" == *k8s-deny-write* && "$write" == denied ]]; then result=0; else
    echo "HINT: load the profile on the control-plane (apparmor_parser -q /etc/apparmor.d/k8s-deny-write) and set securityContext.appArmorProfile {type: Localhost, localhostProfile: k8s-deny-write}. loaded=$loaded attr=${attr:-none} write=$write"
    result=1
  fi
  record_result "$result"
}

@test "9. Pod seccomp-pod runs with the RuntimeDefault seccomp profile" {
  pod=$(k -n secure get pod seccomp-pod -o json 2>/dev/null || echo '{}')
  ok=$(jq -r '(.spec.securityContext.seccompProfile.type == "RuntimeDefault"
    or ([.spec.containers[]?.securityContext.seccompProfile.type] | length > 0 and all(. == "RuntimeDefault")))' <<<"$pod") || true
  mode=$(k -n secure exec seccomp-pod -- grep Seccomp: /proc/1/status 2>/dev/null | awk '{print $2}') || true
  if [[ "$ok" == true && "$mode" == 2 ]]; then result=0; else
    echo "HINT: create Pod seccomp-pod in secure with securityContext.seccompProfile.type: RuntimeDefault. spec_ok=$ok seccomp_mode=${mode:-none} (2 expected)"
    result=1
  fi
  record_result "$result"
}

@test "10. psa-ns enforces restricted and Deployment hardened runs compliant" {
  enforce=$(k get ns psa-ns -o jsonpath='{.metadata.labels.pod-security\.kubernetes\.io/enforce}' 2>/dev/null) || true
  ready=$(k -n psa-ns get deploy hardened -o jsonpath='{.status.readyReplicas}' 2>/dev/null) || true
  pods=$(k -n psa-ns get pods -l app=hardened -o json 2>/dev/null || echo '{"items":[]}')
  compliant=$(jq -r '[.items[] | select(.metadata.deletionTimestamp == null) | . as $p | .spec.containers[] |
      ((.securityContext.privileged // false) == false
       and .securityContext.allowPrivilegeEscalation == false
       and ((.securityContext.runAsNonRoot // $p.spec.securityContext.runAsNonRoot) == true)
       and ((.securityContext.capabilities.drop // []) | index("ALL")) != null
       and (((.securityContext.seccompProfile.type // $p.spec.securityContext.seccompProfile.type) // "") | IN("RuntimeDefault","Localhost")))]
    | length > 0 and all' <<<"$pods") || true
  if [[ "$enforce" == restricted && "${ready:-0}" -ge 1 && "$compliant" == true ]]; then result=0; else
    echo "HINT: label psa-ns with pod-security.kubernetes.io/enforce=restricted and fix Deployment hardened (no privileged, allowPrivilegeEscalation: false, runAsNonRoot: true with runAsUser: 1000, capabilities drop ALL, seccompProfile RuntimeDefault). enforce=${enforce:-none} ready=${ready:-0} pods_compliant=$compliant"
    result=1
  fi
  record_result "$result"
}

@test "11. Secrets are encrypted at rest in etcd" {
  raw=$(cp_ssh "sudo ETCDCTL_API=3 etcdctl --cacert=/etc/kubernetes/pki/etcd/ca.crt --cert=/etc/kubernetes/pki/etcd/server.crt --key=/etc/kubernetes/pki/etcd/server.key get /registry/secrets/vault/db-pass --print-value-only | head -c 32" 2>/dev/null | tr -d '\0') || true
  value=$(k -n vault get secret db-pass -o jsonpath='{.data.password}' 2>/dev/null | base64 -d 2>/dev/null) || true
  if [[ "$raw" == k8s:enc:* && "$value" == cks-116-db-password ]]; then result=0; else
    echo "HINT: create an EncryptionConfiguration (aescbc or aesgcm for secrets), pass it with --encryption-provider-config (mount the directory), then rewrite the existing Secrets: kubectl get secrets -A -o json | kubectl replace -f -. etcd_prefix='${raw:0:20}'"
    result=1
  fi
  record_result "$result"
}

@test "12. Pod immutable has a read-only root filesystem and a writable /tmp" {
  pod=$(k -n secure get pod immutable -o json 2>/dev/null || echo '{}')
  ro=$(jq -r '[.spec.containers[]?.securityContext.readOnlyRootFilesystem == true] | length > 0 and all' <<<"$pod") || true
  tmp=$(jq -r '[.spec.volumes[]? | select(.emptyDir) | .name] as $e
    | [.spec.containers[0].volumeMounts[]? | select(.mountPath == "/tmp" and (.name | IN($e[])))] | length > 0' <<<"$pod") || true
  root_w=denied; tmp_w=denied
  k -n secure exec immutable -- touch /cks-116 >/dev/null 2>&1 && root_w=allowed
  k -n secure exec immutable -- touch /tmp/cks-116 >/dev/null 2>&1 && tmp_w=allowed
  if [[ "$ro" == true && "$tmp" == true && "$root_w" == denied && "$tmp_w" == allowed ]]; then result=0; else
    echo "HINT: Pod immutable (busybox:1.36, sleep) in secure with readOnlyRootFilesystem: true and an emptyDir mounted on /tmp. readonly=$ro tmp_emptydir=$tmp root_write=$root_w tmp_write=$tmp_w"
    result=1
  fi
  record_result "$result"
}

@test "13. Dockerfile uses a pinned base image and a non-root user" {
  f=/var/work/116/Dockerfile
  from=$(grep -iE '^\s*FROM\s' "$f" 2>/dev/null | tail -1 | awk '{print $2}') || true
  user=$(grep -iE '^\s*USER\s' "$f" 2>/dev/null | tail -1 | awk '{print $2}') || true
  if [[ "$from" == ubuntu:24.04 && -n "$user" && "$user" != root && "$user" != 0 && "$user" != 0:* && "$user" != root:* ]] &&
     grep -qiE '^\s*CMD\s' "$f"; then result=0; else
    echo "HINT: in $f use FROM ubuntu:24.04 and make the last USER instruction a non-root user (for example USER nobody). from=${from:-none} user=${user:-none}"
    result=1
  fi
  record_result "$result"
}

@test "14. Pod insecure is fixed in the manifest and running" {
  file_ok=$(python3 -c '
import sys, yaml
p = yaml.safe_load(open("/var/work/116/insecure-pod.yaml"))
s = p["spec"]; c = s["containers"][0].get("securityContext") or {}
print(str(not s.get("hostPID") and not s.get("hostNetwork") and not c.get("privileged")
          and c.get("allowPrivilegeEscalation") is False).lower())' 2>/dev/null) || true
  pod=$(k -n secure get pod insecure -o json 2>/dev/null || echo '{}')
  live_ok=$(jq -r '.status.phase == "Running" and (.spec.hostPID // false) == false and (.spec.hostNetwork // false) == false
    and (.spec.containers[0].securityContext.privileged // false) == false
    and .spec.containers[0].securityContext.allowPrivilegeEscalation == false' <<<"$pod") || true
  if [[ "$file_ok" == true && "$live_ok" == true ]]; then result=0; else
    echo "HINT: in /var/work/116/insecure-pod.yaml remove hostPID, hostNetwork and privileged, set allowPrivilegeEscalation: false, then recreate the Pod. file_ok=${file_ok:-false} pod_ok=$live_ok"
    result=1
  fi
  record_result "$result"
}

@test "15. Audit logging follows the requested policy" {
  cmd=$(apiserver_cmd) || true
  flags_ok=no
  grep -qx -- '--audit-policy-file=/etc/kubernetes/audit/policy.yaml' <<<"$cmd" &&
    grep -qx -- '--audit-log-path=/var/log/kubernetes/audit/audit.log' <<<"$cmd" &&
    grep -qx -- '--audit-log-maxage=5' <<<"$cmd" &&
    grep -qx -- '--audit-log-maxbackup=2' <<<"$cmd" && flags_ok=yes
  policy=$(cp_ssh 'sudo cat /etc/kubernetes/audit/policy.yaml' 2>/dev/null) || true
  policy_ok=$(python3 -c '
import sys, yaml
p = yaml.safe_load(sys.stdin.read()) or {}
def level(resource, ns):
    for r in p.get("rules") or []:
        res = r.get("resources")
        if res and not any(g.get("group", "") == "" and resource in (g.get("resources") or []) for g in res):
            continue
        if r.get("namespaces") and ns not in r["namespaces"]:
            continue
        if r.get("verbs") or r.get("users") or r.get("userGroups") or r.get("nonResourceURLs"):
            continue
        return r.get("level")
    return "None"
print(str(level("secrets", "vault") == "Metadata" and level("secrets", "apps") == "Metadata"
          and level("configmaps", "apps") == "RequestResponse" and level("configmaps", "default") == "None"
          and level("pods", "default") == "None").lower())' <<<"$policy" 2>/dev/null) || true
  probe="audit-probe-$RANDOM"
  k -n apps create configmap "$probe" --from-literal=a=b >/dev/null 2>&1 || true
  sleep 5
  logged=$(cp_ssh "sudo grep -F '\"name\":\"$probe\"' /var/log/kubernetes/audit/audit.log 2>/dev/null | grep -c '\"level\":\"RequestResponse\"'" 2>/dev/null) || true
  k -n apps delete configmap "$probe" >/dev/null 2>&1 || true
  if [[ "$flags_ok" == yes && "$policy_ok" == true && "${logged:-0}" -ge 1 ]]; then result=0; else
    echo "HINT: policy /etc/kubernetes/audit/policy.yaml: secrets -> Metadata, configmaps in apps -> RequestResponse, everything else -> None (rule order matters). kube-apiserver flags: --audit-policy-file, --audit-log-path=/var/log/kubernetes/audit/audit.log, --audit-log-maxage=5, --audit-log-maxbackup=2, plus hostPath mounts. flags_ok=$flags_ok policy_ok=${policy_ok:-false} configmap_logged=${logged:-0}"
    result=1
  fi
  record_result "$result"
}

@test "16. The Deployment reading /etc/shadow is found and stopped" {
  answer=$(tr -d '[:space:]' < /var/work/116/suspicious.txt 2>/dev/null) || true
  bad=$(k -n runtime get deploy reports -o jsonpath='{.spec.replicas}' 2>/dev/null) || true
  others=$(k -n runtime get deploy billing catalog -o jsonpath='{.items[*].status.readyReplicas}' 2>/dev/null) || true
  if [[ "$answer" == reports && "$bad" == 0 && "$others" == "1 1" ]]; then result=0; else
    echo "HINT: find which Deployment in namespace runtime reads /etc/shadow, write its name in /var/work/116/suspicious.txt and scale it to 0; leave the others running. answer=${answer:-none} replicas=${bad:-none} others_ready='${others}'"
    result=1
  fi
  record_result "$result"
}
