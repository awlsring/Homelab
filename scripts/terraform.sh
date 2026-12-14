#!/usr/bin/env bash
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."
root="$PWD/terraform"
action=${1:?missing action}

# Keep validation independent of both live state and local backend metadata.
if [[ $action == validate ]]; then
  scratch=$(mktemp -d)
  trap 'rm -r "$scratch"' EXIT
  for dir in "$root"/stacks/*; do
    [[ -d $dir ]] || continue
    export TF_DATA_DIR="$scratch/${dir##*/}"
    tofu -chdir="$dir" init -backend=false -input=false -lockfile=readonly
    tofu -chdir="$dir" validate
  done
  exit
fi

if [[ $action != check-state ]]; then
  stack=${2:?missing stack}
  dir="$root/stacks/$stack"
  if [[ ! $stack =~ ^[a-z][a-z0-9_-]*$ || ! -f $dir/backend.tf ]]; then
    echo "Unknown Terraform stack: $stack" >&2
    exit 2
  fi
  case "$action" in
    init|plan|apply|import) ;;
    *) echo "Unknown action: $action" >&2; exit 2 ;;
  esac
  shift 2
fi

export SOPS_AGE_KEY_FILE=${SOPS_AGE_KEY_FILE:-"$HOME/.config/sops/age/keys.txt"}
secret() {
  local value
  if ! value=$(sops --decrypt --extract "[\"terraform\"]$1" secrets/secrets.yaml) ||
     [[ -z $value || $value == null ]]; then
    echo "Cannot load terraform$1 from SOPS. See terraform/README.md." >&2
    return 1
  fi
  printf '%s' "$value"
}

TF_VAR_state_passphrase=$(secret '["backend"]["statePassphrase"]')
AWS_ACCESS_KEY_ID=$(secret '["backend"]["s3"]["accessKeyId"]')
AWS_SECRET_ACCESS_KEY=$(secret '["backend"]["s3"]["secretAccessKey"]')
export AWS_CA_BUNDLE=${AWS_CA_BUNDLE:-"$root/certs/phyrexia-s3-ca.pem"}
unset AWS_SESSION_TOKEN AWS_PROFILE
export TF_VAR_state_passphrase AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY

if [[ $action == check-state ]]; then
  exec bash scripts/check-state.sh
fi

if [[ $action == init ]]; then
  exec tofu -chdir="$dir" init -input=false -backend-config="$root/backend.hcl"
fi

if [[ $stack == backblaze ]]; then
  B2_APPLICATION_KEY_ID=$(secret '["backblaze"]["accessKeyId"]')
  B2_APPLICATION_KEY=$(secret '["backblaze"]["secretAccessKey"]')
  export B2_APPLICATION_KEY_ID B2_APPLICATION_KEY
  exec tofu -chdir="$dir" "$action" -lock-timeout=30s "$@"
elif [[ $stack == unifi ]]; then
  UNIFI_API_KEY=$(secret '["unifi"]["apiKey"]')
  export UNIFI_API_KEY
elif [[ $stack == truenas ]]; then
  export TRUENAS_USERNAME=${TRUENAS_USERNAME:-admin}
  TRUENAS_API_KEY=$(secret '["truenas"]["apiKey"]')
  export TRUENAS_API_KEY
fi
exec python3 scripts/controller.py "$stack" tofu -chdir="$dir" "$action" -lock-timeout=30s "$@"
