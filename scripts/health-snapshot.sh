#!/usr/bin/env bash
# =============================================================================
# health-snapshot.sh - read-only OpenShift health snapshot
#
# Purpose : Collect the "runbook 00" checks into one folder + a short summary,
#           so a human or an AI agent can read the evidence in one place.
# Usage   : ./scripts/health-snapshot.sh [output-dir]
#           default output-dir: ./snapshot-<yyyy-mm-dd_HHMM>
# Needs   : oc (logged in), bash 4+, awk. Read rights on the listed resources.
# Safety  : READ-ONLY. Uses only oc get / oc adm top / oc whoami.
#           Never reads secret data. Changes nothing in the cluster.
# =============================================================================
set -uo pipefail

OUT="${1:-./snapshot-$(date +%Y-%m-%d_%H%M)}"
mkdir -p "$OUT"
LOG="$OUT/commands.log"

if ! command -v oc >/dev/null 2>&1; then
  echo "ERROR: oc not found in PATH" >&2
  exit 2
fi
if ! oc whoami >/dev/null 2>&1; then
  echo "ERROR: not logged in to a cluster (run oc login first)" >&2
  exit 2
fi

# run <file> <command...>  - runs a read-only command, saves output, logs exit code
run() {
  local file="$1"; shift
  local rc
  "$@" >"$OUT/$file" 2>&1
  rc=$?
  printf '%s | %s | exit %s\n' "$(date '+%F %T')" "$*" "$rc" >>"$LOG"
  return 0
}

run 00_server.txt            oc whoami --show-server
run 01_clusterversion.txt    oc get clusterversion
run 02_clusteroperators.txt  oc get clusteroperators
run 03_nodes.txt             oc get nodes -o wide
run 04_top_nodes.txt         oc adm top nodes
run 05_mcp.txt               oc get mcp
run 06_pods_not_running.txt  oc get pods -A --field-selector=status.phase!=Running,status.phase!=Succeeded
run 07_pvc.txt               oc get pvc -A
run 08_csr.txt               oc get csr
run 09_csv.txt               oc get csv -A
run 10_events.txt            oc get events -A --sort-by=.lastTimestamp

# ---- summary (parses the saved files only) ----
count_lines() { awk 'NR>1 && NF>0' "$1" 2>/dev/null | wc -l | tr -d ' '; }

co_bad=$(awk 'NR>1 && NF>=5 && ($3!="True" || $4!="False" || $5!="False") {print $1}' "$OUT/02_clusteroperators.txt" 2>/dev/null)
nodes_bad=$(awk 'NR>1 && NF>=2 && $2!="Ready" {print $1" ("$2")"}' "$OUT/03_nodes.txt" 2>/dev/null)
mcp_bad=$(awk 'NR>1 && NF>=5 && ($3!="True" || $5!="False") {print $1}' "$OUT/05_mcp.txt" 2>/dev/null)
pvc_bad=$(awk 'NR>1 && NF>=3 && $3!="Bound" {print $1"/"$2" ("$3")"}' "$OUT/07_pvc.txt" 2>/dev/null)
csr_pending=$(grep -c -i 'pending' "$OUT/08_csr.txt" 2>/dev/null || true)
csv_bad=$(awk 'NR>1 && NF>0 && $NF!="Succeeded" {print $1"/"$2" ("$NF")"}' "$OUT/09_csv.txt" 2>/dev/null)
pods_bad=$(count_lines "$OUT/06_pods_not_running.txt")

line() { printf '%-28s %s\n' "$1" "$2"; }
show() { if [ -z "$2" ]; then line "$1" "OK"; else line "$1" "CHECK:"; printf '%s\n' "$2" | sed 's/^/    - /'; fi; }

{
  echo "OpenShift health snapshot - $(date '+%F %T')"
  echo "Server: $(cat "$OUT/00_server.txt")"
  echo "Version: $(awk 'NR==2 {print $2}' "$OUT/01_clusterversion.txt")"
  echo
  show "ClusterOperators" "$co_bad"
  show "Nodes" "$nodes_bad"
  show "MachineConfigPools" "$mcp_bad"
  show "PVCs not Bound" "$pvc_bad"
  show "Operators (CSV)" "$csv_bad"
  line "Pods not Running" "$pods_bad"
  line "Pending CSRs" "$csr_pending"
  echo
  echo "Files: $OUT  (commands.log = every command + exit code)"
} | tee "$OUT/summary.txt"
