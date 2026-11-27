# 03 - Pod failures (CrashLoopBackOff, OOMKilled, ImagePullBackOff, Pending, SCC)

## Read-only checks

```bash
oc get pods -n <ns> -o wide
oc describe pod <pod> -n <ns>
oc logs <pod> -n <ns> --all-containers --tail=200
oc logs <pod> -n <ns> --previous --tail=200
oc get events -n <ns> --sort-by=.lastTimestamp | tail -30
oc adm top pods -n <ns>
oc get pod <pod> -n <ns> -o jsonpath='{.metadata.annotations.openshift\.io/scc}{"\n"}'
oc get namespace <ns> -o jsonpath='{.metadata.annotations}{"\n"}'
oc get resourcequota,limitrange -n <ns>
```

## Look for

| State / message | Meaning | Check |
|---|---|---|
| `CrashLoopBackOff`, exit code 1 | App error | `--previous` logs |
| Exit code 137, reason `OOMKilled` | Memory limit too low or memory leak | `oc adm top pods`, container `limits` |
| Exit code 139 | Segfault | App / image problem |
| `ImagePullBackOff`, `ErrImagePull` | Wrong image name/tag, registry unreachable, missing pull secret | Events; pull secret on the service account |
| `Pending`, `Insufficient cpu/memory` | No node has room | `oc adm top nodes`, requests |
| `Pending`, node selector / untolerated taint | Scheduling rules | Pod `nodeSelector`, tolerations |
| `Pending`, `unbound PersistentVolumeClaims` | Storage | runbook 04 |
| `unable to validate against any security context constraint`, permission denied on files | SCC / UID mismatch | SCC annotation, namespace `uid-range` annotation |
| `exceeded quota` | ResourceQuota | `oc get resourcequota -n <ns>` |

## Fix options (ASK FIRST)

| Fix | Command | Rollback |
|---|---|---|
| Restart the pod | `oc delete pod <pod> -n <ns>` | recreated by its controller |
| Raise memory limit | `oc set resources deployment/<name> -n <ns> --limits=memory=<value>` | set the old value again |
| Add pull secret to service account | `oc secrets link <sa> <pull-secret> --for=pull -n <ns>` | `oc secrets unlink <sa> <pull-secret> -n <ns>` |
| SCC | Prefer fixing the image or pod spec (non-root, no fixed UID). `oc adm policy add-scc-to-user ...` only after a security review; `anyuid` / `privileged` are a last resort | `oc adm policy remove-scc-from-user ...` |

GitOps-managed apps (Argo CD): change the Git source, not the live object, or Argo reverts it.

## Verify

```bash
oc get pod -n <ns> -w
```

Pod `Running`, `READY` full, restart count stops rising.

## Escalate

Platform pods (in `openshift-*` namespaces) failing: runbook 02. App pods: the app owner.
