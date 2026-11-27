# 05 - Certificates and CSRs

Use for: `x509: certificate has expired or is not yet valid`, TLS errors, nodes NotReady after a long shutdown, certificate expiry audits.

## Read-only checks

```bash
# Pending certificate signing requests (kubelet rotation)
oc get csr
oc get csr | grep -i pending

# API server certificate expiry (checked from your terminal)
API=$(oc whoami --show-server | sed -e 's#https://##')
echo | openssl s_client -connect "$API" -servername "${API%%:*}" 2>/dev/null | openssl x509 -noout -subject -enddate

# Default ingress certificate expiry
HOST=$(oc get route console -n openshift-console -o jsonpath='{.spec.host}')
echo | openssl s_client -connect "$HOST:443" -servername "$HOST" 2>/dev/null | openssl x509 -noout -subject -enddate

# Platform cert secrets with their expiry annotation (metadata only, no secret data printed)
oc get secrets -A -o jsonpath='{range .items[?(@.metadata.annotations.auth\.openshift\.io/certificate-not-after)]}{.metadata.annotations.auth\.openshift\.io/certificate-not-after}{"  "}{.metadata.namespace}{"/"}{.metadata.name}{"\n"}{end}' | sort | head -40

oc get clusteroperators kube-apiserver kube-controller-manager authentication ingress
```

The secrets query needs list rights on secrets. It prints only names and dates. Never switch it to `-o yaml`.

## Look for

- Pending CSRs: which **requestor** (`system:node:<node>`, `system:serviceaccount:openshift-machine-config-operator:node-bootstrapper`)
- Expiry dates in the past or within 30 days
- Custom (user-provided) API or ingress certificates: the platform does **not** rotate these. Check them first
- Platform-managed internal certificates rotate on their own while the cluster runs. Problems usually come from a cluster that was **shut down** across a rotation, or from a wrong clock (NTP) on nodes

## Fix options (ASK FIRST)

| Fix | Command | Note |
|---|---|---|
| Approve kubelet CSRs | `oc adm certificate approve <csr-name>` | Known nodes only; `oc describe csr <name>` first. New CSRs may appear after approval: repeat |
| Replace a custom ingress / API certificate | follow the Red Hat docs for your version | Plan it as a change; keep the old secret for rollback |
| Node clock wrong | fix NTP / chrony through a MachineConfig | Change window |

## Verify

```bash
oc get csr | grep -i pending
oc get nodes
oc get clusteroperators kube-apiserver authentication ingress
```

## Escalate

Expired internal control-plane certificates (API unreachable, `oc` fails with x509): this is a recovery procedure. Open a Red Hat case; do not improvise.
