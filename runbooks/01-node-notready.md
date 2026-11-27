# 01 - Node NotReady

Use for: a node shows `NotReady`, `SchedulingDisabled` for no known reason, or node pressure.

## Read-only checks

```bash
oc get nodes -o wide
oc describe node <node>
oc adm top nodes
oc get mcp
oc get csr | grep -i pending
oc adm node-logs <node> -u kubelet --tail=200
oc adm node-logs <node> -u crio --tail=100
oc get pods -A -o wide --field-selector spec.nodeName=<node>
```

## Look for

| In `oc describe node` / logs | Meaning |
|---|---|
| `MemoryPressure` / `DiskPressure` / `PIDPressure` = True | Node is out of that resource; kubelet evicts pods |
| `Ready=Unknown`, "Kubelet stopped posting node status" | Kubelet down, node hung, or network to the API lost |
| Pending CSRs from `system:node:<node>` or `node-bootstrapper` | Kubelet certificate rotation waiting (common after a long cluster shutdown) |
| MachineConfigPool degraded for this node | A MachineConfig failed to apply |
| kubelet log: `x509` errors | Certificate problem, see runbook 05 |
| crio log errors, container runtime not ready | Runtime problem |

## Likely causes

1. Disk full on `/var` (images, logs) -> DiskPressure
2. Kubelet client/serving certificate not approved
3. Failed MachineConfig rollout
4. Node lost network to the control plane
5. Hardware or hypervisor problem (VM paused, host down)

## Fix options (ASK FIRST)

| Fix | Command | Rollback |
|---|---|---|
| Approve node CSRs (known nodes only, requestor checked) | `oc adm certificate approve <csr-name>` | none needed |
| Stop new pods landing on the node | `oc adm cordon <node>` | `oc adm uncordon <node>` |
| Move workloads off (multi-node only, not SNO) | `oc adm drain <node> --ignore-daemonsets --delete-emptydir-data --timeout=300s` | `oc adm uncordon <node>` |
| Restart kubelet | `oc debug node/<node> -- chroot /host systemctl restart kubelet` | node returns when kubelet is up |
| Free image space | `oc debug node/<node> -- chroot /host crictl rmi --prune` | images re-pull on demand |

Production: check HA first. How many nodes of this role are still Ready?

## Verify

```bash
oc get node <node>
oc describe node <node> | grep -A8 Conditions
oc get mcp
```

## Escalate

Node does not come back after a kubelet restart, MachineConfig keeps failing, or hardware errors in the journal: must-gather (ASK FIRST) + Red Hat case; hardware to the infra team.
