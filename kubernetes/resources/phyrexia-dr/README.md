# Phyrexia recovery

Use the homelab context. The S3 endpoint is https://10.0.10.180:9000 in us-east-1.
The dedicated CA in ca.pem permits direct connections with no cluster DNS,
ingress, or machine-wide trust changes. Replace the TLS chain and update all three
client secrets and their SOPS copy before December 2029. The issuing key was
ephemeral. The three service accounts have separate private buckets, no shell,
and no bucket management rights.

| Bucket | Quota | Contents |
| --- | ---: | --- |
| homelab-longhorn-backups | 500 GiB | 14 daily and 8 weekly backups per selected volume |
| homelab-k3s-etcd | 10 GiB | Latest 28 verified scheduled snapshot copies |
| homelab-forgejo | 50 GiB | Forgejo attachments under attachments/ |

All three datasets have seven days of daily ZFS snapshots at 03:35 NAS time.
Monitor quota including snapshots. Protect physical NAS access. Treat backups
as sensitive, especially etcd which contains cluster Secrets. The backups are
local to the house. Keep independent B2 protection and a secure off-host copy
of this directory, the SOPS identity, and the original K3s server token.
Store the identity separately from encrypted files.

## Checks

Run ./check.sh here. It reports coverage for labeled volumes only.
The etcd CronJob picks one etcd node and copies its newest local snapshot
at 08:30 and 20:30 UTC. It compares the SHA-256 of a streamed download
before pruning. A copy is not a tested control-plane restore.
Check the latest K3s snapshot age as well as job success.

Longhorn takes crash-consistent backups of attached volumes at 10:15 UTC
daily and 16:15 UTC on Sundays. A job can skip unchanged volumes. Investigate
stale alerts by checking job logs, volume attachment and the last backup.
Rerun select.sh when replacing claims. It labels current eligible volumes
and skips detached volumes. Review its namespace filters before extending.
It excludes Loki, caches outside the selected applications, Prometheus,
and the separate Tempo MinIO. Verify database backups separately.

## Re-establish client configuration

Use only on a replacement cluster with Longhorn installed. Review the
existing target before applying. Run these commands from this directory.
Keep plaintext credentials out of logs and files. The encrypted credentials.sops.json
contains the two backup Secrets. Forgejo uses forgejo.sops.json. Do not apply this directory wholesale.

```sh
set -o pipefail
export SOPS_AGE_KEY_FILE="$HOME/.config/sops/age/keys.txt"
sops decrypt credentials.sops.json | kubectl --context homelab create -f -
kubectl --context homelab -n longhorn-system patch backuptargets.longhorn.io default --type=merge --patch-file target.patch.json
kubectl --context homelab -n longhorn-system get backuptargets.longhorn.io
kubectl --context homelab apply -f jobs.yaml -f etcd.yaml
```

For a lost cluster, decrypt only the kube-system item in memory on a trusted
recovery machine. Use its decoded AWS_ACCESS_KEY_ID and AWS_SECRET_ACCESS_KEY
with the endpoint and ca.pem. Download the chosen snapshots/etcd-snapshot-*
object into a private directory. Compare SHA-256 with the object's sha256
metadata. Follow the [K3s restore procedure](https://docs.k3s.io/cli/etcd-snapshot)
with the original [server token](https://docs.k3s.io/datastore/backup-restore).
The repository's encrypted secrets/secrets.yaml contains the configured
k3s/token. Confirm it matches the server before a reset. Never reset a
running cluster to test a backup.

For Longhorn, select a completed backup in the default target. Restore to
a new volume and PVC. Mount only that clone read-only as the application
UID and verify the files before planning a cutover. Do not attach a second
writer to a live volume. This path was exercised using LubeLogger with
UID 1654 and separate data and keys directories. After recovery, review
and rerun ./select.sh and confirm the replacement volumes are covered.

To suspend copies without deleting backups, suspend the etcd CronJob and
remove the recurring-job-group.longhorn.io/nas label from selected Longhorn
volumes. Keep the target and credentials available for recovery.

## Restore drill and application storage

The Ravnica snapshot ending in 1797019204 was downloaded with the SOPS
credentials, checked against its SHA-256 metadata, and restored with
etcdutl 3.5.16. A single-member etcd container on a disabled network
elected itself leader and passed endpoint health. K3s and workloads
were not started in the drill.

Gatus uses two 5 GiB Longhorn claims. After a database rebuild, label
both replacement volumes with ./select.sh. Treat snapshots as separate
crash-consistent copies. Do not combine replicas from different times.

Prometheus uses the prom-tsdb-v2 claim template with 50 GiB and 14 days
of retention. The original 500 GiB PVC remains detached for rollback.
A rollback loses new samples unless they are exported first. Stop the
Prometheus resource by setting replicas to zero, wait for the pod to exit,
remove the new claim template name and restore the 500 GiB request.
Check the StatefulSet refers to the old claim before scaling back to one.
Keep both claims until the recovery window is closed.

Restore the Forgejo Secret before deploying Forgejo on a new cluster.

```sh
sops decrypt forgejo.sops.json | kubectl --context homelab create -f -
```

The original attachment tree remains at /var/lib/gitea/data/attachments.
Before rollback, stop writes, copy newer or changed objects back to that
tree and verify checksums. Explicitly restore local attachment storage in
app.ini and remove the MinIO settings and environment overrides. The
startup script persists settings, so a Deployment rollback alone can
leave the old S3 settings in effect. Keep the bucket through verification.
New S3 objects are outside the PVC backup. The NAS snapshots are local
protection only. Forgejo PostgreSQL continues to use Backblaze B2.

## Loki retirement

The Loki workload, canary, gateway, caches and bundled MinIO are retired.
The three PVCs remain bound in namespace loki. Preserve the namespace.
Recover the prior chart from Git if needed. Change the StatefulSet PVC
retention policy to Retain for scaling and deletion before reapplying it.
The independent minio namespace was left alone.
