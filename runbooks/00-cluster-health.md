# 00 - Cluster health check

Use for: daily health check, "something is wrong but I don't know what", first look at an unknown cluster.

## Read-only checks

```bash
oc get clusterversion
oc get clusteroperators
oc get nodes -o wide
oc adm top nodes
oc get mcp
oc get pods -A --field-selector=status.phase!=Running,status.phase!=Succeeded
oc get pvc -A | grep -v Bound
oc get csr | grep -i pending
oc get csv -A | grep -v Succeeded
oc get events -A --sort-by=.lastTimestamp | tail -50
```

Faster: `scripts/health-snapshot.sh` runs all of these and writes a summary.

## Look for

| Signal | Healthy | Next runbook |
|---|---|---|
| ClusterVersion | `Available=True`, `Progressing=False`, no `Failing` | 08 if an upgrade is stuck |
| ClusterOperators | all `AVAILABLE=True`, `PROGRESSING=False`, `DEGRADED=False` | 02 |
| Nodes | all `Ready` | 01 |
| MachineConfigPools | `UPDATED=True`, `DEGRADED=False`, ready = machine count | 01 |
| Pods not Running | only completed jobs | 03 |
| PVCs not Bound | none (or `WaitForFirstConsumer` with no pod yet) | 04 |
| Pending CSRs | none | 05 |
| CSVs not Succeeded | none | 02 (operator install) |

## Fix options (ASK FIRST)

None here. This runbook only finds the problem. Move to the matching runbook.

## Verify

Run the same checks again after any fix; every row in "Look for" healthy.

## Escalate

Several core operators degraded at the same time, or the API slow or failing: collect `oc adm must-gather` (ASK FIRST) and open a Red Hat support case.
