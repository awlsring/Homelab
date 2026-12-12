#!/usr/bin/env bash
set -euo pipefail
k=(kubectl --context homelab -n longhorn-system)
"${k[@]}" get volumes.longhorn.io -o json |
  jq -r '.items[] | .status.kubernetesStatus as $s |
    select($s.pvcName != null and $s.pvcName != "") |
    select(($s.namespace | IN("gatus","homebox","lubelogger","baikal","booklore","forgejo","audiobookshelf","navidrome","yarrg"))
      or ($s.namespace == "paperless" and ($s.pvcName | startswith("paperless-data-")))
      or ($s.namespace == "monitoring" and ($s.pvcName | endswith("-grafana")))) |
    select(.status.state != "detached") | .metadata.name' |
  while read -r vol; do
    "${k[@]}" label volumes.longhorn.io "$vol" recurring-job-group.longhorn.io/nas=enabled
  done
