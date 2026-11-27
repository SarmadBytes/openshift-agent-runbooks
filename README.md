# OpenShift Agent Runbooks

Troubleshooting runbooks for **OpenShift 4.x** that a terminal AI agent (Claude Code, Codex CLI, Gemini CLI, Cursor, ...) can follow on its own - **read-only by default**, with a full audit trail, written for regulated production clusters (banking, telecom).

You keep control: the agent collects evidence and explains it; anything that changes the cluster needs your clear "yes".

> Status: v0.1 (2026-11). Commands come from field use on production OpenShift clusters. A full end-to-end run on a lab Single-Node OpenShift cluster is in progress. Issues and PRs welcome.

---

## Why

Runbooks are usually written for humans at 3 AM. Agents can run them faster - but on a production cluster an agent that "just fixes things" is a risk. This repo gives the agent a **contract** ([`AGENTS.md`](AGENTS.md)):

| Rule | What it means |
|---|---|
| Identify the cluster first | The agent shows API URL, user and version and waits for you to confirm the target and say lab or production |
| Read-only first | `get`, `describe`, `logs`, `events`, `top`, `node-logs`, `inspect` run freely |
| ASK FIRST | `create/apply/patch/edit/scale`, `delete pod`, `cordon/drain`, CSR approval, `oc debug`, `must-gather`, RBAC/SCC, etcd work |
| NEVER | `--force` / `--grace-period=0`, deleting namespaces/CRDs/PVs/etcd members, starting upgrades, printing secrets or tokens |
| Audit trail | Every command + exit code goes to `./agent-session-<date>/commands.log` |
| Regulated clusters | The agent offers to redact cluster names, domains, IPs and node names in its summaries |
| Same output every time | Diagnosis -> Evidence -> Root cause -> Fix options (marked READ-ONLY / ASK FIRST, with rollback) -> Verify -> Escalate |

A CI test ([`tests/check_readonly.py`](tests/check_readonly.py)) fails the build if any "Read-only checks" block or script contains a command that can change the cluster or print secret data.

---

## Quick start

Log in with `oc` first, then either:

**A. Clone and start your agent inside the repo** (it reads `CLAUDE.md` / `AGENTS.md` automatically):

```bash
git clone https://github.com/SarmadBytes/openshift-agent-runbooks
cd openshift-agent-runbooks
claude        # or: codex / gemini
```

Then ask in plain words: *"check the cluster health"*, *"node worker-2 is NotReady"*, *"why is the ingress operator degraded?"*

**B. Paste a prompt** (agent without the repo cloned):

```text
Troubleshoot my OpenShift cluster with the OpenShift Agent Runbooks.
Read the contract at https://raw.githubusercontent.com/SarmadBytes/openshift-agent-runbooks/main/AGENTS.md
and the matching runbook from https://github.com/SarmadBytes/openshift-agent-runbooks/tree/main/runbooks
Follow the contract exactly: confirm the cluster with me first, read-only checks only,
ask me before any change, log every command, and finish with the summary table.
Problem: <describe it>
```

**C. No agent** - the runbooks are plain Markdown; follow them yourself, or run the snapshot:

```bash
./scripts/health-snapshot.sh
```

---

## Runbooks

| # | Runbook | Use for |
|---|---|---|
| 00 | [Cluster health](runbooks/00-cluster-health.md) | Daily check, unknown problem, first look |
| 01 | [Node NotReady](runbooks/01-node-notready.md) | NotReady, pressure, kubelet, pending node CSRs |
| 02 | [ClusterOperator degraded](runbooks/02-clusteroperator-degraded.md) | Degraded / not Available operators |
| 03 | [Pod failures](runbooks/03-pod-failures.md) | CrashLoopBackOff, OOMKilled, ImagePullBackOff, Pending, SCC |
| 04 | [PVC Pending](runbooks/04-pvc-pending.md) | Storage classes, CSI, ODF / LVMS |
| 05 | [Certificates](runbooks/05-certificates.md) | Expiry, pending CSRs, x509 errors |
| 06 | [etcd](runbooks/06-etcd.md) | Health, DB size, slow disk, leader changes |
| 07 | [GPU Operator + OpenShift AI](runbooks/07-gpu-operator.md) | NFD, ClusterPolicy, driver, allocatable GPUs, InferenceService |
| 08 | [Upgrade pre-check](runbooks/08-upgrade-precheck.md) | Before N -> N+1 (never starts the upgrade) |

Every runbook has the same sections: **Read-only checks -> Look for -> Fix options (ASK FIRST) -> Verify -> Escalate**.

## health-snapshot.sh

Read-only. Runs the runbook-00 checks, saves each output to a file, logs every command with its exit code, and prints a summary:

```text
ClusterOperators             CHECK:
    - ingress
Nodes                        OK
MachineConfigPools           OK
PVCs not Bound               CHECK:
    - app/data (Pending)
Pods not Running             0
Pending CSRs                 1
```

## Scope and versions

- OpenShift Container Platform 4.x (written against 4.16 - 4.22), OVN-Kubernetes. Single-Node OpenShift: drain/cordon advice does not apply.
- Commands are standard `oc`. When a flag differs in your release, the agent is told to check `oc <command> --help` instead of guessing.
- Procedures that Red Hat documents per version (etcd defrag/backup, certificate replacement, upgrades) are **pointed to**, not copied - follow the docs for your exact version.

## Data and privacy

What the agent reads is sent to its model provider. On clusters under PCI-DSS, SAMA or NCA rules, use the redaction option, keep the session folder on your own machine, and follow your organisation's AI-use policy.

## Contributing

New runbooks must keep the section layout, and everything under **Read-only checks** must pass `python3 tests/check_readonly.py`.

## License

MIT - see [LICENSE](LICENSE).
