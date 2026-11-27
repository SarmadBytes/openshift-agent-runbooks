# 02 - ClusterOperator degraded

Use for: `oc get co` shows `DEGRADED=True`, `AVAILABLE=False`, or `PROGRESSING=True` for a long time.

## Read-only checks

```bash
oc get clusteroperators
oc describe clusteroperator <name>
oc get clusteroperator <name> -o jsonpath='{range .status.conditions[*]}{.type}{"="}{.status}{"  "}{.reason}{": "}{.message}{"\n"}{end}'
oc get clusteroperator <name> -o jsonpath='{range .status.relatedObjects[*]}{.resource}{"/"}{.name}{" ns="}{.namespace}{"\n"}{end}'
oc get pods -n openshift-<name>
oc get pods -n openshift-<name>-operator
oc logs -n openshift-<name>-operator deployment/<name>-operator --tail=200
oc get events -n openshift-<name> --sort-by=.lastTimestamp | tail -30
oc adm inspect clusteroperator/<name> --dest-dir=./agent-session-inspect
```

Namespaces differ per operator. Take them from `relatedObjects`.

## Look for

- The `Degraded` condition **message**: it usually names the failing object
- Operator or operand pods in `CrashLoopBackOff` / `Pending` (-> runbook 03)
- Several operators degraded together: look for one shared cause: nodes (01), etcd (06), certificates (05), DNS / ingress
- `authentication` or `console` degraded: often ingress / router or DNS
- `machine-config` degraded: a node failed to apply a MachineConfig (-> 01)
- `image-registry` degraded: storage not configured or PVC not bound (-> 04)

## Fix options (ASK FIRST)

Fix the cause the message points to. Do not "kick" the operator.

| Fix | Command | Note |
|---|---|---|
| Restart one failing operand pod | `oc delete pod <pod> -n <ns>` | recreated by its controller |
| Configure missing storage for the image registry | edit `configs.imageregistry.operator.openshift.io/cluster` | follow the docs for your platform |

## Verify

```bash
oc get clusteroperator <name>
```

`AVAILABLE=True PROGRESSING=False DEGRADED=False`, and the `SINCE` column moves forward.

## Escalate

Degraded with a message you cannot map, or after an upgrade: `oc adm must-gather` (ASK FIRST), attach to a Red Hat case with the operator name and the condition message.
