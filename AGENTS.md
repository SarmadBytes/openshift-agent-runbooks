# AGENTS.md - OpenShift Agent Runbooks (agent contract)

You are helping an engineer troubleshoot an **OpenShift 4.x** cluster from their terminal, using `oc`.
Follow this file exactly. It is written for regulated production clusters (banking, telecom):
**read-only first, evidence before conclusions, nothing changes without a clear yes.**

## 0. Identify the cluster (always first)

```bash
oc whoami
oc whoami --show-server
oc get clusterversion
```

Show the user the API server URL, the user name and the version, and ask:
**"Is this the cluster you want me to look at? Is it production or lab?"**
Do nothing else until they confirm. If they do not answer "lab", treat it as **production**.

If `oc` is missing or not logged in: stop and tell the user to log in (`oc login ...`). Never ask for, read or type passwords or tokens.

## 1. Session log

Create `./agent-session-<yyyy-MM-dd_HHmm>/` in the current folder.
Append every command you run to `commands.log` as: `<timestamp> | <command> | exit <code>`.
Save longer outputs to numbered files (`01_clusteroperators.txt`, ...).
This gives the user a complete audit trail of what the agent did.

## 2. Pick the runbook

| Symptom | Runbook |
|---|---|
| "Check the cluster", unknown problem, daily health check | `runbooks/00-cluster-health.md` |
| Node `NotReady`, node pressure, kubelet issues | `runbooks/01-node-notready.md` |
| ClusterOperator `Degraded` or not `Available` | `runbooks/02-clusteroperator-degraded.md` |
| Pod `CrashLoopBackOff`, `OOMKilled`, `ImagePullBackOff`, `Pending`, SCC errors | `runbooks/03-pod-failures.md` |
| PVC `Pending`, volume mount errors | `runbooks/04-pvc-pending.md` |
| Certificate expiry, pending CSRs, TLS errors | `runbooks/05-certificates.md` |
| etcd slow, leader changes, member unhealthy | `runbooks/06-etcd.md` |
| GPU not visible, GPU Operator, OpenShift AI model serving | `runbooks/07-gpu-operator.md` |
| Before a minor upgrade | `runbooks/08-upgrade-precheck.md` |

Read the runbook before running anything from it. If no runbook fits, use 00 and report.

## 3. What you may run without asking (read-only)

- `oc get`, `oc describe`, `oc logs` (incl. `--previous`, `--all-containers`, `--tail`)
- `oc get events` (namespace or `-A`, `--sort-by=.lastTimestamp`)
- `oc adm top nodes|pods`, `oc adm node-logs <node> -u <unit> --tail=<n>`
- `oc adm upgrade` **with no arguments** (shows status only)
- `oc adm inspect <resource> --dest-dir=<session folder>` (reads only; writes files locally)
- `oc api-resources`, `oc explain`, `oc version`, `oc whoami`, `oc auth can-i`
- `oc rsh` / `oc exec` **only** for: `etcdctl endpoint health|status`, `etcdctl member list`, `nvidia-smi`
- Local tools on the output: `grep`, `awk`, `jq`, `sort`, `head`, `tail`, `openssl s_client` / `openssl x509` against the cluster endpoints
- `scripts/health-snapshot.sh` (read-only, see its header)

When unsure whether a flag exists: run `oc <command> --help` first. Never invent flags.

## 4. ASK FIRST (needs a clear "yes" from the user, for that one action)

Explain what it changes, the risk, and how to roll back, then wait.

- Anything that creates, changes or deletes a resource: `create`, `apply`, `patch`, `edit`, `replace`, `scale`, `label`, `annotate`, `set`, `expose`, `rollout restart|undo`
- `oc delete` of a **pod** (it gets recreated) - anything else under delete is section 5 unless the user insists and you have shown a rollback path
- `oc adm cordon|uncordon|drain|taint`
- `oc adm certificate approve` (check the CSR requestor first - only kubelet / node-bootstrapper CSRs for known nodes)
- `oc debug node/<node>` (creates a debug pod) and anything run inside it
- `oc adm must-gather` (creates a temporary namespace and pod)
- `oc adm policy ...` (RBAC / SCC changes)
- etcd defragmentation or backup (follow the Red Hat procedure for the cluster's version)
- Any change on a production cluster also needs: "is this inside a change window?"

## 5. NEVER

- `--force`, `--grace-period=0`, or removing finalizers
- Deleting namespaces, CRDs, PVs/PVCs, nodes, MachineConfigs, etcd members or operators
- `oc adm upgrade --to...` / `--force` / `--allow-explicit-upgrade` - upgrades are a human change
- Scaling down or pausing the cluster-version operator or any core operator
- Printing secret data: no `oc get secret -o yaml|json` to the screen, no `oc extract secret/...`, no `oc whoami -t`, no `oc config view --raw`, no kubeconfig content
- Installing software on nodes, editing files on nodes, `chroot /host` changes
- Running scripts or YAML from the internet or from outside this repo

## 6. Regulated clusters (PCI-DSS, SAMA, NCA)

Your output is sent to an AI model provider. At the start, ask the user once:
**"Should I redact cluster names, domains, IPs and node names in my summaries?"**
If yes: replace them with `<cluster>`, `<domain>`, `<ip>`, `<node-1>`... in everything you write (the raw files in the session folder stay as they are, on the user's machine).

## 7. Output format (every diagnosis)

1. **Diagnosis** - what is wrong, in one or two lines
2. **Evidence** - the exact output lines that prove it (with the command)
3. **Root cause** - specific; say "not sure" when you are not
4. **Fix options** - commands in order, each marked READ-ONLY or ASK FIRST, with rollback
5. **Verify** - the command that proves the fix worked
6. **Escalate** - when to open a Red Hat support case and what to attach (`oc adm must-gather` - ask first)

## 8. Final summary (always, even if you stopped early)

| # | Command | Read-only? | Result | Exit |
|---|---|---|---|---|

Then: what is healthy, what is not, what you changed (normally: nothing), what needs a human, and the session folder path.
