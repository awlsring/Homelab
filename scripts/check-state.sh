#!/usr/bin/env bash
# Run through just tf-check-state to load the same credentials as OpenTofu.
set -euo pipefail
: "${TF_VAR_state_passphrase:?Run just tf-check-state}"
command -v aws >/dev/null || { echo "Install the AWS CLI for this check" >&2; exit 1; }
root="$PWD/terraform"
lab=$(mktemp -d)
key="checks/$(python3 -c 'import uuid; print(uuid.uuid4().hex)')/terraform.tfstate"
echo "Testing $key"
s3() { aws --region "$region" --endpoint-url "$endpoint" s3api "$@" --bucket "$bucket"; }
cleanup() {
  touch "$lab/a/release"
  if [[ -n ${writer:-} ]]; then wait "$writer" || true; fi
  if [[ -f $lab/started ]]; then
    s3 delete-object --key "$key" >/dev/null
  fi
  rm -r "$lab"
}
mkdir "$lab/a" "$lab/b"
trap cleanup EXIT
unset TF_DATA_DIR TF_WORKSPACE
for dir in "$lab/a" "$lab/b"; do
  cp "$root/encryption.tf" "$dir/"
  printf 'terraform {\n backend "s3" {}\n}\n' > "$dir/backend.tf"
  cat > "$dir/main.tf" <<'HCL'
resource "terraform_data" "check" {
  input = "tofu-lock-test-marker"
  provisioner "local-exec" {
    command = "touch ready; for i in $(seq 1 150); do test -e release && exit 0; sleep 0.2; done; exit 1"
  }
}
HCL
  tofu -chdir="$dir" init -input=false -backend-config="$root/backend.hcl" \
    -backend-config="key=$key" >/dev/null
done
read -r bucket region endpoint < <(python3 - "$lab/a/.terraform/terraform.tfstate" <<'PYTHON'
import json, sys
with open(sys.argv[1]) as f:
    config = json.load(f)["backend"]["config"]
print(config["bucket"], config["region"], config["endpoints"]["s3"])
PYTHON
)
[[ -n $bucket && $endpoint == https://* ]] || exit 1
touch "$lab/started"
tofu -chdir="$lab/a" apply -auto-approve -input=false >/dev/null &
writer=$!
for i in {1..100}; do
  [[ -f $lab/a/ready ]] && break
  kill -0 "$writer"
  sleep 0.2
done
[[ -f $lab/a/ready ]] || { echo "Timed out waiting for lock" >&2; exit 1; }
if tofu -chdir="$lab/b" plan -no-color -input=false -lock-timeout=0s >"$lab/log" 2>&1 ||
   ! grep -q 'Error acquiring the state lock' "$lab/log" ||
   ! grep -q '412' "$lab/log"; then
  cat "$lab/log" >&2
  exit 1
fi
touch "$lab/a/release"
wait "$writer"
unset writer
tofu -chdir="$lab/b" plan -input=false -detailed-exitcode >/dev/null
s3 get-object --key "$key" "$lab/blob" >/dev/null
grep -q '"encrypted_data"' "$lab/blob"
if grep -q 'tofu-lock-test-marker' "$lab/blob"; then exit 1; fi
echo "Verified lock contention, release, encrypted state and a no-change plan."
