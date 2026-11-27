# 07 - GPU Operator and OpenShift AI model serving

Order matters: Node Feature Discovery -> GPU Operator -> device plugin -> OpenShift AI -> model server.

## Read-only checks

```bash
# 1. NFD labels the node with the NVIDIA PCI vendor (10de)?
oc get nodefeaturediscovery -A
oc get node <node> --show-labels | tr ',' '\n' | grep -i -E 'pci-10de|nvidia.com'

# 2. GPU Operator ClusterPolicy and pods
oc get clusterpolicies.nvidia.com
oc describe clusterpolicies.nvidia.com <name>
oc get pods -n nvidia-gpu-operator -o wide
oc logs -n nvidia-gpu-operator <nvidia-driver-daemonset-pod> --tail=200
oc exec -n nvidia-gpu-operator <nvidia-driver-daemonset-pod> -- nvidia-smi

# 3. GPU capacity on the node
oc describe node <node> | grep -i 'nvidia.com/gpu'

# 4. OpenShift AI and serving
oc get datasciencecluster
oc get dscinitialization
oc get inferenceservice -n <ns>
oc describe inferenceservice <name> -n <ns>
oc get servingruntime -n <ns>
oc logs <predictor-pod> -n <ns> --all-containers --tail=200
```

The GPU Operator namespace is usually `nvidia-gpu-operator`. Check where it was installed.

## Look for

| Signal | Meaning |
|---|---|
| No `pci-10de` label | NFD missing or not running; the GPU Operator will not deploy |
| ClusterPolicy not `ready` | Read `describe` for the failing component |
| Driver pod `CrashLoopBackOff`, build errors | Kernel / driver mismatch after an RHCOS update; check the NVIDIA + OpenShift support matrix |
| Driver load fails with signature errors | Secure Boot with unsigned modules |
| `nvidia-smi` shows no GPU in a VM | Passthrough / IOMMU problem on the host |
| `Allocatable nvidia.com/gpu: 0` | Device plugin not running, or time-slicing misconfigured |
| Pod `Pending: Insufficient nvidia.com/gpu` | All GPUs (or slices) in use |
| InferenceService not Ready | Runtime does not match the model format, image pull, storage connection / PVC / S3 access |
| Model server OOM at start | Model too large for GPU memory: smaller or quantized model, lower max context length |

## Fix options (ASK FIRST)

| Fix | Note |
|---|---|
| Install / fix the NFD instance | Through the NFD operator, per the docs |
| Restart the driver daemonset pod | `oc delete pod <driver-pod> -n nvidia-gpu-operator` (recreated) |
| Time-slicing config | ConfigMap referenced by the ClusterPolicy `devicePlugin.config` |
| Model server memory settings | Change the ServingRuntime / InferenceService args (GitOps source if managed) |

## Verify

```bash
oc describe node <node> | grep -i 'nvidia.com/gpu'
oc get inferenceservice -n <ns>
```

GPU allocatable > 0; InferenceService `READY=True`.

## Escalate

Driver build fails on a supported GPU with supported versions: NVIDIA + Red Hat case with the GPU Operator must-gather (see the NVIDIA docs).
