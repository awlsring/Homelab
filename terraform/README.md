# Native HCL with OpenTofu

Run commands from the repository root in `nix develop`. Put independent
roots in `terraform/stacks/<name>/`. Each root declares its own state key
and links to the shared [encryption settings](encryption.tf). [backend.hcl](backend.hcl) holds the shared S3
settings for all three stacks. Machine installation and updates stay in
[provision.sh](../scripts/provision.sh) and [deploy.sh](../scripts/deploy.sh).

## Backblaze database backups

The `backblaze` stack manages the existing private bucket
`awlsring-homelab-cnpg-db-backups`. Its import block identifies the original
bucket. The configuration enables SSE-B2 encryption and guards against
destruction. Database backup schedules and credentials remain with the
applications. OpenTofu state lives on TrueNAS under
`backblaze/terraform.tfstate`.

Run `just tf-init backblaze` and `just tf-plan backblaze`. The wrapper reads
`terraform.backblaze.accessKeyId` and `terraform.backblaze.secretAccessKey`
from SOPS and passes them to the provider through its environment.
If the plan proposes creating or replacing the bucket, check the state
key and import ID before applying.

## Local checks

```sh
just tf-fmt
just tf-validate
```

Validation installs locked providers in a temporary directory with the
backend disabled. It needs no NAS, controller, or secrets. When adding a
provider, run `tofu -chdir=terraform/stacks/unifi init -backend=false`
in the relevant stack and commit its updated `.terraform.lock.hcl`.

## One-time setup

From an interactive terminal in the repository root, run
`python3 scripts/bootstrap-state.py` once outside the Nix shell. The pinned
SOPS lacks `set --value-stdin`, so use the system SOPS for this step.
The script starts the Nix shell for OpenTofu if needed. It needs the
SSH host key for 10.0.10.180 and sudo access on phyrexia. It creates the
non-login account `s3-tfstate`, its private bucket
`awlsring-homelab-tfstate` under `WD-6D-8T/s3`, and a key without bucket
management privileges. It saves the key directly to SOPS and initializes
the UniFi backend. If interrupted, check the NAS and SOPS before retrying.
Keep this bucket outside stack ownership.

The backend uses the public CA in `certs/phyrexia-s3-ca.pem`, obtained
over verified SSH. To override it, set `AWS_CA_BUNDLE` to an absolute path.
Configure snapshots and test recovery before migrating existing state.

## Management API keys

Run these commands from the repository root outside the Nix shell. Each
command verifies the encrypted update and refuses to overwrite an existing key.

```sh
python3 scripts/bootstrap-api-key.py truenas
python3 scripts/bootstrap-api-key.py unifi
```

The first command uses the existing SSH login and an interactive sudo
prompt on phyrexia. It creates a non-expiring key named `homelab-opentofu`
for `awlsring`, with that user's permissions. To use a less privileged
existing user, append `--owner USERNAME`. Set `TRUENAS_USERNAME` to the
same owner. If interrupted, check My API Keys on the NAS and revoke any
unsaved key before retrying.

SSH and sudo privileges alone do not establish TrueNAS API permissions.
If TrueNAS rejects the owner, choose an existing account with appropriate
roles using `--owner`. The SSH login stays `awlsring`. The helper never
switches owners automatically or changes account privileges.

For the second command, open UniFi Network settings on the home console.
Select Integrations (under Control Plane on some versions), then Create
New API Key. Paste the key into the hidden terminal prompt. Keep the
controller URL separate from the key.

These helpers populate the following fields in `secrets/secrets.yaml`.
The S3 fields come from the one-time setup above.

| Field under terraform | Value |
| --- | --- |
| `backend.s3.accessKeyId` | Dedicated NAS S3 access key ID |
| `backend.s3.secretAccessKey` | Corresponding secret |
| `unifi.apiKey` | Local UniFi Network API key |
| `truenas.apiKey` | TrueNAS API key for managing snapshot tasks |

The generated `terraform.backend.statePassphrase` protects state and saved
plans with AES-GCM. Back up the encrypted secrets file and its age recovery
key separately. Losing the passphrase makes existing state unreadable.
Changing it requires an explicit encryption migration.

## Controller connections

The wrapper starts a temporary loopback listener for each plan, import or
apply. UniFi uses HTTP only on loopback. The relay verifies the gateway
against `certs/unifi.pem` as `unifi.local` and forwards over TLS to
`10.0.10.1`. For TrueNAS the provider verifies `certs/truenas.pem` as
`localhost` through a TCP relay to `10.0.10.180`. The key owner defaults
to `admin`. If the management certificates rotate, verify the replacements
independently before updating the public PEM files.

## Verify the live backend

Run `just tf-check-state` with the AWS CLI and Python 3 available. It uses
two temporary OpenTofu roots and one unique state key under `checks/`.
It verifies that a competing plan gets HTTP 412, that the plan succeeds
after release with no changes, and that the stored state is encrypted.
It deletes the test state on exit. The test never targets a stack key.

## Protect state with ZFS snapshots

The TrueNAS stack manages hourly snapshots at minute 15 with seven days
of retention. Check `just tf-plan truenas` before updates. Snapshots on
the NAS do not cover pool loss. Offsite copies and a restore test remain
separate recovery work.

## UniFi networks

The six original LANs are imported by name with destruction protection. WAN
settings remain outside this stack. Use `just tf-init unifi` and
`just tf-plan unifi` to review changes. `just tf-apply unifi` prompts
before applying.

Management advertises Pi-hole at `10.10.10.10` over DHCP and
`fd56:936e:1ee9:1010::10` through IPv6 router advertisements.
The Local DNS VLAN has a static private prefix with automatic address
advertisement disabled. An empty IPv6 DNS list on Management caused
UniFi to advertise the gateway itself.

The Pi-hole provisioner requires SSH access to blueb, its verified host
key under `10.10.10.199`, passwordless sudo for NetworkManager and ip,
and local `dig`. It adds the address and source-specific return route to
the active interface and its saved profile. OpenTofu reruns it only when
the script or address inputs change. It does not detect manual drift or
remove old addresses. Check for those when renumbering.

After renewing a Mac lease, verify `ipconfig getpacket en0` and
`ipconfig getra en0`. Query both Pi-hole addresses directly for
`code.us-drig-1.drigs.org` and compare with system resolution.

### TCGStack (VLAN 50)

[workers.tf](stacks/unifi/workers.tf) owns VLAN 50 (`10.0.50.0/24`) and its
dedicated Residential Workers firewall zone. All six worker access ports on
`78:45:58:81:68:96` drop tagged frames. Use OpenSSH over Tailscale for management.

| Worker | Port | DHCP reservation | Tailscale | Kubernetes over WireGuard |
| --- | --- | --- | --- | --- |
| Metrix | 14 | `10.0.50.201` | `100.88.88.7` | `10.254.0.15` |
| Misteria | 12 | `10.0.50.156` | `100.95.144.59` | `10.254.0.14` |
| Eldraine | 17 | `10.0.50.103` | `100.90.91.23` | `10.254.0.10` |
| Volcor | 5 (PoE) | `10.0.50.8` | `100.111.173.76` | `10.254.0.11` |
| Solana | 19 (PoE) | `10.0.50.153` | `100.111.210.24` | `10.254.0.12` |
| Aria | 23 (PoE) | `10.0.50.158` | `100.93.241.92` | `10.254.0.13` |

Workers can initiate Internet connections. The gateway accepts only
DHCP from workers. Both directions are blocked between workers and the
Internal, VPN, Hotspot and DMZ zones. DHCP advertises `1.1.1.1` and
`9.9.9.9`. IPv6 routing and mDNS reflection are off for VLAN 50. The mDNS
allowlist explicitly preserves the original six LANs. Review it when adding
networks. The gateway cannot isolate peers on the same Ethernet segment.

Before moving another worker, verify the MAC and dedicated switch port,
cordon it and wait for jobs to finish. Stage the reservation before setting
the access port, then renew DHCP locally or with a scheduled link reset.
Verify the lease, blocked home services, Tailscale, WireGuard and the cloud
worker qualification checks before restoring scheduling. If management
fails, use the console to check the lease and link. To revert a port move,
explicitly restore its previous native network, tagging and DHCP settings,
then renew the lease. Removing a port from state does not reset the switch.
