# 04 - PVC Pending / volume errors

## Read-only checks

```bash
oc get pvc -n <ns>
oc describe pvc <pvc> -n <ns>
oc get storageclass
oc get storageclass <sc> -o yaml
oc get pv | grep -v Bound
oc get events -n <ns> --sort-by=.lastTimestamp | tail -30
oc get csidrivers
oc get pods -A | grep -i -E 'csi|storage|lvms|odf'
```

## Look for

| Message | Meaning |
|---|---|
| `waiting for first consumer to be created before binding` | Normal for `volumeBindingMode: WaitForFirstConsumer`; binds when a pod uses it |
| `no persistent volumes available` and no provisioner | Static PVs only, none match size / access mode / class |
| storage class not found, or no `(default)` class | PVC has no class, or names one that does not exist |
| `failed to provision volume` | CSI driver or backend problem (ODF / Ceph health, LVMS volume group full, array) |
| `Multi-Attach error` on the pod | RWO volume still attached to another node |
| AccessMode `ReadWriteMany` on a block-only class | The class cannot do RWX |

## Fix options (ASK FIRST)

| Fix | Note |
|---|---|
| Fix the PVC spec (class, size, access mode) | A PVC spec is mostly immutable: create a new PVC; never delete one holding data without a backup |
| Set a default storage class | `oc annotate storageclass <sc> storageclass.kubernetes.io/is-default-class=true` (only one default) |
| Restart a failing CSI pod | `oc delete pod <csi-pod> -n <ns>` |

ODF / Ceph: check `oc get cephcluster -n openshift-storage` health first. Ceph `HEALTH_ERR` is a storage incident, not a PVC fix.

## Verify

```bash
oc get pvc <pvc> -n <ns>
```

`STATUS=Bound`, and the pod using it starts.

## Escalate

Backend storage unhealthy: storage team / Red Hat case with must-gather (ODF has its own must-gather image; see the docs for your version).
