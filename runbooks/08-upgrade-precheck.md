# 08 - Minor upgrade pre-check

Use for: before moving to the next minor version (N -> N+1). This runbook **never starts** an upgrade.

## Read-only checks

```bash
oc get clusterversion
oc adm upgrade
oc get clusterversion version -o jsonpath='{range .status.conditions[*]}{.type}{"="}{.status}{"  "}{.message}{"\n"}{end}'
oc get clusteroperators
oc get mcp
oc get nodes

# Admin acknowledgements the next release asks for
oc get configmap admin-acks -n openshift-config -o yaml

# APIs in use that a later release removes
oc get apirequestcounts -o jsonpath='{range .items[?(@.status.removedInRelease!="")]}{.metadata.name}{" removed in "}{.status.removedInRelease}{"\n"}{end}'

# Operators and catalogs
oc get subscription -A
oc get csv -A | grep -v Succeeded
oc get catalogsource -n openshift-marketplace

# Workloads that can block node drains
oc get pdb -A
```

## Look for

| Check | Ready to upgrade when |
|---|---|
| ClusterVersion | `Upgradeable` not `False`; no `Failing` |
| `oc adm upgrade` | target version listed as a recommended update for your channel |
| ClusterOperators | all Available, none Degraded |
| MCPs | all Updated, none Degraded, not paused (unless planned) |
| Removed APIs | none still called by your workloads (or the owners have a plan) |
| Admin acks | the required ack is understood and given by the change owner |
| Operators | every installed operator supports the target version (check each operator's lifecycle page) |
| PDBs | no PDB with `ALLOWED DISRUPTIONS = 0` that would block drains |

Also, outside `oc`: etcd backup taken (runbook 06), release notes and update path read, change window approved.

## Fix options (ASK FIRST)

Pre-check only. Fixes go to the matching runbook. The upgrade itself is a human change.

## Verify

Re-run this runbook; every row in "Look for" is green.

## Escalate

`Upgradeable=False` with a reason you cannot clear, or a blocked update path: Red Hat case.
