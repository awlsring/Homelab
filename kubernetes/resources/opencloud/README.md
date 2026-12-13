# OpenCloud pilot on Phyrexia

[Architecture and acceptance plan](../../../docs/kubernetes/opencloud-proposal.md) · [CDK8s source](../../src/charts/applications/opencloud.ts)

## Live state on 13 December 2026

TrueNAS Custom App `opencloud` runs OpenCloud 9.3.0 and HAProxy on Phyrexia. The NAS catalog package 1.2.69 only accepted wildcard bindings. The custom definition pins the same OpenCloud image and publishes only 10.0.10.180:30259. HAProxy permits the three K3s node IPv4 addresses. Traffic between ingress and the backend is HTTP on the private network. Any workload egressing through those node addresses can reach that port. Recheck the allowlist when changing nodes.

The `homelab` context has one namespace, selectorless Service, EndpointSlice and nginx Ingress. cert-manager owns the TLS Secret. ExternalDNS published the private A record on Pi-hole. No cloud tunnel or public DNS address was requested.

- Pi-hole returned 10.0.10.231. Phyrexia resolved the hostname and validated the certificate. The Mac reached HTTPS with an explicit address override. Its default resolver also uses other DNS servers and failed to resolve the name. Use Pi-hole or scoped DNS for the private suffix on clients.
- The web root, health endpoint and OIDC discovery returned 200. Anonymous DAV returned 401. A temporary app password allowed a DAV listing, 64 KiB test upload, matching download and deletion over the normal hostname from Phyrexia. A direct LAN request to port 30259 from the Mac was reset.
- The pilot has no imported household files. Create ordinary accounts before syncing. The initial username is `admin`. The encrypted bootstrap password is in `opencloud.sops.json`. Retrieve only the password field on the authorized Mac into the clipboard and clear it after use. Keep the JWT secret private.

```sh
cd kubernetes/resources/opencloud
export SOPS_AGE_KEY_FILE="$HOME/.config/sops/age/keys.txt"
sops decrypt --extract '["admin_password"]' opencloud.sops.json | tr -d '\n' | pbcopy
```

## Rebuild and recovery

1. Verify the NAS SSH alias `phyrexia-codex`, existing ZFS mounts and identity 568:568. The app expects sibling config and data datasets as defined in `app.json`. Do not point it at a household SMB share. Restore both before starting an existing installation.
2. For a fresh app registration only, run `./install.sh` with the age key configured. It sends the merged config over SSH to TrueNAS middleware. The rendered app contains sensitive environment values. Avoid logging the full app definition. Never rerun the installer to perform an upgrade.
3. From the repository root, compile and test in `kubernetes`, synthesize into a temporary output directory, compare the OpenCloud manifest and review `kubectl --context homelab diff -f kubernetes/manifests/opencloud.k8s.yaml`. Apply only that file when deploying. Verify the certificate and check `https://drive.us-drig-1.drigs.org/healthz` from the app network and a client.
4. The pre-install TrueNAS config export with secret seed passed SQLite integrity checks. A stopped-app recursive ZFS snapshot named `pilot-20261213` covers the parent, config and data. The app restarted and passed HTTPS health. Encrypted copies are under `~/.codex/backups/opencloud/` on the operator Mac. The decrypted replication stream passed zstream inspection. This is a one-time off-host copy. Schedule encrypted off-site backups and rehearse an isolated restore before importing files.

## Personal tailnet only — remote setup pending

Innistrad is on the personal tailnet and advertised no subnet routes at inspection. The operator Mac was active on a different organization tailnet. No route, ACL, DNS or account switch was made. The site OAuth client has device and route permissions but lacks DNS and policy administration.

Use only the personal `awlsring.github` tailnet (`taila96ff.ts.net`) for remote access. Leave the Pitchstack tailnet unchanged. Switching profiles on a device at home does not disable direct LAN access. Test isolation away from the LAN using a fresh connection on each profile.

After reviewing the personal tailnet policy, configure forwarding on the selected router, preserve any existing advertisements and add only the two /32 routes in the proposal. Restrict Pi-hole to DNS and ingress to HTTPS for the intended users. Review other hosts on that shared IP first. Configure the private DNS suffix and verify over cellular both with and without Tailscale. Disable the new routes and DNS rule if testing fails.
