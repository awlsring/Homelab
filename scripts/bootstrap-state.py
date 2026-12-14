"""One-time interactive bootstrap for phyrexia. Run from the repository root."""
import json
import os
from pathlib import Path
import shlex
import shutil
import subprocess
import sys

# Execute over a verified SSH session. Only sudo reads the operator's password.
REMOTE = """
from truenas_api_client import Client
import json, socket

user = "s3-tfstate"
bucket = "awlsring-homelab-tfstate"
dataset = "WD-6D-8T/s3/" + bucket
label = "homelab-tfstate"
if socket.gethostname().split('.')[0] != "phyrexia":
    raise SystemExit("Unexpected NAS")

with Client() as c:
    def find(service, field, name):
        return c.call(service + ".query", [[field, "=", name]])

    if find("s3.accesskey", "name", label):
        raise SystemExit("Key already exists. Check SOPS before issuing another key.")
    users = find("user", "username", user)
    buckets = find("sharing.s3", "name", bucket)
    if buckets and (not users or buckets[0]["owner"] != user or
                    buckets[0]["dataset"] != dataset or buckets[0]["grants"]):
        raise SystemExit("Conflicting bucket. No changes made.")
    if users:
        u = users[0]
        if (u["shell"] != "/usr/sbin/nologin" or not u["password_disabled"]
                or u["roles"] or u["smb"] or u["full_name"] != "OpenTofu State"):
            raise SystemExit("Conflicting account. No changes made.")
    else:
        c.call("user.create", dict(username=user, full_name="OpenTofu State",
               smb=False, password_disabled=True, group_create=True, shell="/usr/sbin/nologin"))
    if not buckets:
        c.call("sharing.s3.create", dict(name=bucket, owner=user, dataset=dataset))
    key = c.call("s3.accesskey.create", dict(name=label, username=user, manage_buckets=False))
    print("SOPS_PAYLOAD=" + json.dumps(dict(accessKeyId=key["access_key"],
                                         secretAccessKey=key["secret"])))
"""


def main():
    if not sys.stdin.isatty():
        sys.exit("Run from an interactive terminal for the NAS sudo prompt.")
    os.umask(0o077)
    os.environ.setdefault("SOPS_AGE_KEY_FILE", str(Path.home() / ".config/sops/age/keys.txt"))
    path = Path("secrets/secrets.yaml")
    if b"--value-stdin" not in subprocess.check_output(["sops", "set", "--help"]):
        sys.exit("Use your current system SOPS outside nix develop. This version lacks --value-stdin.")
    backend = '["terraform"]["backend"]'
    data = json.loads(subprocess.check_output([
        "sops", "--decrypt", "--output-type", "json", "--extract", backend, str(path)
    ]))
    if "s3" in data or not data.get("statePassphrase"):
        sys.exit("Check the existing SOPS backend configuration before proceeding.")
    subprocess.run(["curl", "-qsS", "--max-time", "5", "--cacert",
                    "terraform/certs/phyrexia-s3-ca.pem", "-o", os.devnull,
                    "https://10.0.10.180:9000/"], check=True)
    # SSH forwards terminal input to sudo. Keep the returned key off the terminal.
    command = shlex.join(["sudo", "-p", "Phyrexia sudo password:\n", "/usr/bin/python3", "-c", REMOTE])
    with subprocess.Popen(["ssh", "-t", "-o", "StrictHostKeyChecking=yes",
                           "awlsring@10.0.10.180", command], stdout=subprocess.PIPE) as ssh:
        payload = None
        for line in ssh.stdout:
            if line.startswith(b"SOPS_PAYLOAD="):
                payload = line.split(b"=", 1)[1].strip()
            elif payload is None and b"password" in line.lower():
                print("Enter the phyrexia sudo password:", flush=True)
            elif line.startswith((b"Conflicting", b"Key already", b"Unexpected NAS")):
                print(line.decode().strip())
        if ssh.wait() or not payload:
            sys.exit("Bootstrap failed. Check sudo access and TrueNAS jobs before retrying.")
    subprocess.run(["sops", "set", "--value-stdin", str(path), backend + '["s3"]'],
                   input=payload, check=True)
    print("Credentials stored in SOPS. Initializing the UniFi backend.")
    prefix = [] if shutil.which("just") and shutil.which("tofu") else [
        "nix", "--extra-experimental-features", "nix-command flakes", "develop",
        "--no-write-lock-file", "--command"
    ]
    subprocess.run(prefix + ["just", "tf-init", "unifi"], check=True)


if __name__ == "__main__":
    main()
