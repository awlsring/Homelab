#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
# One-time install. Keep both secrets out of argv, stdout and temporary files.
sops decrypt opencloud.sops.json |
  jq -ce --slurpfile app app.json 'select(.admin_password and .jwt_secret) as $keys | $app[0] | .custom_compose_config.services.opencloud.environment += {IDM_ADMIN_PASSWORD:$keys.admin_password, OC_JWT_SECRET:$keys.jwt_secret}' |
  ssh -o BatchMode=yes phyrexia-codex 'sudo -n midclt call -j app.create -' |
  jq -e '{id, state, version}'
