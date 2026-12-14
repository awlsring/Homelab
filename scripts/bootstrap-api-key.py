"""Store a TrueNAS or UniFi API key in SOPS from an interactive terminal."""
import argparse
import getpass
import json
import os
from pathlib import Path
import shlex
import subprocess
import sys
import tempfile
import warnings

SECRETS = Path("secrets/secrets.yaml")
NAS = "awlsring@10.0.10.180"
REMOTE = """
import socket, sys
from truenas_api_client import Client, ClientException, ValidationErrors

owner = sys.argv[1]
label = "homelab-opentofu"
if socket.gethostname().split(".")[0] != "phyrexia":
    sys.exit("Unexpected NAS")

def stop(message):
    sys.exit("NAS_ERROR=" + message)

def owner_error(client, reason):
    # These are suggestions only. TrueNAS checks effective roles at creation.
    accounts = client.call("user.query", [["local", "=", True], ["locked", "=", False]],
                           {"select": ["username", "roles"]})
    candidates = sorted(u["username"] for u in accounts
                        if u["roles"] and u["username"] not in ("root", owner))
    if candidates:
        reason += " Local accounts reporting roles: " + ", ".join(candidates)
    stop(reason)

try:
    with Client() as client:
        if client.call("api_key.query", [["name", "=", label]]):
            stop("Key already exists. Check TrueNAS before retrying.")
        users = client.call("user.query", [["username", "=", owner]])
        if len(users) != 1:
            owner_error(client, "No unique match for the requested owner.")
        if users[0]["locked"]:
            owner_error(client, "The requested owner is locked.")
        try:
            result = client.call("api_key.create", {"name": label, "username": owner})
        except ValidationErrors as error:
            if "lacks privilege role membership" in str(error):
                owner_error(client, "TrueNAS reports no privilege roles for this owner.")
            stop("TrueNAS rejected the key settings. Check the owner and key name.")
        print("SOPS_KEY=" + result["key"])
except ClientException:
    stop("TrueNAS API request failed. Check the NAS API logs and key list.")
"""


def truenas_key(owner):
    command = shlex.join(["sudo", "-p", "Phyrexia sudo password:\n",
                          "/usr/bin/python3", "-c", REMOTE, owner])
    key = None
    with subprocess.Popen(["ssh", "-t", "-o", "StrictHostKeyChecking=yes", NAS, command],
                          stdout=subprocess.PIPE) as ssh:
        for line in ssh.stdout:
            if line.startswith(b"SOPS_KEY="):
                key = line.split(b"=", 1)[1].strip().decode()
            elif line.startswith(b"Phyrexia sudo password:"):
                print("Enter the phyrexia sudo password:", flush=True)
            elif line.startswith(b"NAS_ERROR="):
                print(line.split(b"=", 1)[1].decode().strip(), file=sys.stderr)
            elif line.startswith(b"Unexpected NAS"):
                print(line.decode().strip(), file=sys.stderr)
        if ssh.wait() or not key:
            sys.exit("No key saved. Check sudo access and TrueNAS My API Keys before retrying.")
    return key


def extract(path, selector):
    return json.loads(subprocess.check_output([
        "sops", "--decrypt", "--output-type", "json", "--extract", selector, str(path)
    ]))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("service", choices=["truenas", "unifi"])
    parser.add_argument("--owner", help="Existing TrueNAS API user (default awlsring)")
    args = parser.parse_args()
    if args.owner and args.service != "truenas":
        parser.error("--owner only applies to TrueNAS")
    if not sys.stdin.isatty():
        sys.exit("Run in an interactive terminal.")
    os.umask(0o077)
    os.environ.setdefault("SOPS_AGE_KEY_FILE", str(Path.home() / ".config/sops/age/keys.txt"))
    if b"--value-stdin" not in subprocess.check_output(["sops", "set", "--help"]):
        sys.exit("Run outside nix develop with system SOPS supporting set --value-stdin.")
    original = SECRETS.read_bytes()
    service = args.service
    expected = extract(SECRETS, '["terraform"]')
    config = expected.setdefault(service, {})
    if not isinstance(config, dict) or "apiKey" in config:
        sys.exit(f"Refusing to overwrite terraform.{service} in SOPS.")
    selector = f'["terraform"]["{service}"]["apiKey"]'
    # Only encrypted copies touch disk. Verify before replacing the original.
    with tempfile.TemporaryDirectory(dir=SECRETS.parent) as work:
        staged = Path(work) / SECRETS.name
        staged.write_bytes(original)
        if service == "truenas":
            owner = args.owner or "awlsring"
            print(f"Creating homelab-opentofu with {owner}'s TrueNAS permissions.", flush=True)
            key = truenas_key(owner)
        else:
            with warnings.catch_warnings():
                warnings.simplefilter("error", getpass.GetPassWarning)
                key = getpass.getpass("UniFi Network API key (hidden): ").strip()
        if not key or any(c.isspace() for c in key):
            sys.exit("Invalid key. Nothing saved.")
        try:
            subprocess.run(["sops", "set", "--value-stdin", str(staged), selector],
                           input=json.dumps(key).encode(), check=True, stderr=subprocess.DEVNULL)
            config["apiKey"] = key
            if extract(staged, '["terraform"]') != expected or SECRETS.read_bytes() != original:
                sys.exit("Verification failed or secrets changed during setup.")
            os.replace(staged, SECRETS)
        except (OSError, ValueError, subprocess.CalledProcessError, SystemExit):
            sys.exit("SOPS update failed. Check the original file and revoke any unsaved key before retrying.")
    print(f"Verified terraform.{service}.apiKey in SOPS.")
    if service == "truenas":
        print(f"Set TRUENAS_USERNAME={shlex.quote(owner)} for OpenTofu.")


if __name__ == "__main__":
    main()
