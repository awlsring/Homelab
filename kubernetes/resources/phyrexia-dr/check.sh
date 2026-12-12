#!/usr/bin/env bash
# Read-only. Require a recent backup for each opted-in volume and a successful etcd copy.
set -euo pipefail
k=(kubectl --context homelab)
lh=("${k[@]}" -n longhorn-system)
failed=0
"${lh[@]}" get backuptargets.longhorn.io default -o json |
  jq -e '.status.available and .spec.backupTargetURL=="s3://homelab-longhorn-backups@us-east-1/"' >/dev/null ||
  { echo 'NAS target unavailable or changed'; failed=1; }
"${k[@]}" -n kube-system get jobs -o json |
  jq -e 'any(.items[]; (.metadata.name|startswith("phyrexia-etcd-")) and
    .status.succeeded==1 and (.status.completionTime|fromdateiso8601) > now-50400)' >/dev/null ||
  { echo 'No successful etcd copy within 14 hours'; failed=1; }
"${lh[@]}" get volumes.longhorn.io -l recurring-job-group.longhorn.io/nas=enabled -o json |
  jq -er 'if (.items|length)==0 then error("No volumes selected") else . end |
    [.items[] | select((try (.status.lastBackupAt|fromdateiso8601) catch 0) < now-129600) |
    .status.kubernetesStatus.pvcName] as $late |
    "Volumes with backup in last 36h: \((.items|length)-($late|length))/\(.items|length)",
    ($late[] | "Missing or stale: \(.)"), ($late|length==0)' || failed=1
exit "$failed"
