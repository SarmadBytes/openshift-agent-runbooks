# 06 - etcd health

Use for: API slow, `etcd` operator degraded, leader changes, `etcdHighFsyncDurations` / `etcdDatabaseQuotaLowSpace` alerts.

## Read-only checks

```bash
oc get clusteroperator etcd
oc get pods -n openshift-etcd -l app=etcd -o wide
oc get etcd cluster -o jsonpath='{range .status.conditions[*]}{.type}{"="}{.status}{"  "}{.message}{"\n"}{end}'

# Pick one etcd pod name from the list above, then:
oc rsh -n openshift-etcd <etcd-pod> etcdctl endpoint health --cluster
oc rsh -n openshift-etcd <etcd-pod> etcdctl endpoint status --cluster -w table
oc rsh -n openshift-etcd <etcd-pod> etcdctl member list -w table

oc logs -n openshift-etcd <etcd-pod> -c etcd --tail=200 | grep -i -E 'took too long|leader|slow|apply request'
```

## Look for

| Signal | Meaning |
|---|---|
| A member `unhealthy` in `endpoint health` | That control-plane node or its etcd is down |
| `DB SIZE` close to the quota (default 8 GB) | Needs defragmentation / object clean-up |
| Big gap between `DB SIZE` and `DB SIZE IN USE` (if shown) | Fragmentation; defrag helps |
| Logs: `apply request took too long`, `slow fdatasync` | Disk too slow for etcd (needs low-latency SSD/NVMe) |
| Frequent `leader changed` | Disk latency or network between control-plane nodes |
| `RAFT INDEX` far behind on one member | That member is lagging |

## Fix options (ASK FIRST)

| Fix | Note |
|---|---|
| etcd backup | `cluster-backup.sh` on a control-plane node, per the Red Hat backup docs. Take one **before** any etcd work |
| Defragment | Follow the Red Hat "defragmenting etcd data" procedure for your version: one member at a time, **leader last** |
| Disk latency | Infra fix (faster storage, no noisy neighbours); not fixable from `oc` |

Never remove or replace an etcd member without the Red Hat procedure and a backup.

## Verify

```bash
oc rsh -n openshift-etcd <etcd-pod> etcdctl endpoint health --cluster
oc get clusteroperator etcd
```

## Escalate

Member down and not coming back, quorum at risk (2 of 3 down), or a restore needed: Red Hat case immediately, with must-gather (ASK FIRST).
