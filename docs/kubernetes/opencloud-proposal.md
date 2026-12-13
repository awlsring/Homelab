# OpenCloud on Phyrexia with private access through K3s and Tailscale

**Pilot deployed · 13 December 2026**

[Installation and verification record](../../kubernetes/resources/opencloud/README.md) · [Ingress manifest](../../kubernetes/manifests/opencloud.k8s.yaml)

The NAS and ingress are live. Remote routing, client DNS acceptance and scheduled off-site recovery remain open. The steps below describe the target configuration.

Run OpenCloud directly on Phyrexia as a TrueNAS App with local ZFS storage. Use Kubernetes for the HTTPS endpoint and Tailscale for remote access. Configure every client once with **https://drive.us-drig-1.drigs.org**. Pilot with disposable files before copying household data.

## What using it would feel like

Open `https://drive.us-drig-1.drigs.org` to browse everything you have permission to see. Create a personal space per person and a shared Household space. Sync working folders to each Mac, leave large archives in the browser, and use the mobile client on the go. Deleting a synced file propagates the deletion. Deselect the folder in the client to stop syncing it.

The [macOS client](https://docs.opencloud.eu/docs/user/desktop-client/macos/sync-settings-mac/) downloads selected content locally. Budget disk space accordingly. Treat [Finder placeholders and on-demand downloads](https://github.com/opencloud-eu/Roadmap/issues/52) as a future capability. Test the actual client workflow before committing to a migration.

Keep LAN access and limit remote access to the personal Tailscale network (`awlsring.github`). Do not advertise routes, configure DNS or share the service on the Pitchstack tailnet. Sharing links only work for recipients with network access. Defer public exposure, Collabora and external identity integration. Leave Immich, Paperless, media libraries and existing SMB shares intact.

## Request path

```text
Home devices ─── LAN ─────────────────┐
Remote devices ─ Tailscale router ────┤
                                      ├─ DNS   Pi-hole 10.10.10.10
                                      │        drive.us-drig-1.drigs.org → 10.0.10.231
                                      └─ HTTPS nginx 10.0.10.231:443
                                                 │
                                          OpenCloud on Phyrexia
                                          10.0.10.180:30259 (filtered)
                                                 │
                                          Local ZFS config + data
```

The application and files stay on the NAS. Kubernetes holds the routing configuration and TLS certificate. An ingress outage still interrupts normal client access even when OpenCloud is running. Losing the subnet router affects remote access only. Losing Phyrexia stops all file service. Avoid a second login URL or a direct NAS fallback that bypasses ingress controls.

**Observed on 13 December.** The homelab nginx load balancer uses 10.0.10.231. [ExternalDNS](../../kubernetes/src/charts/platforms/external-dns.ts) watches ingresses for Pi-hole under `us-drig-1.drigs.org`. Pi-hole resolved the existing Immich hostname to that address and returned no address for the proposed drive name. The Ready `prod` issuer uses DNS-01. The checked Mac had MagicDNS enabled with no homelab split DNS rule or visible routes to these two addresses. Confirm the tailnet admin settings before adding routes.

## 1. Run OpenCloud on TrueNAS

- Phyrexia runs TrueNAS 27.0.0. The [Community App](https://apps.truenas.com/catalog/opencloud_community/) offered only wildcard binds. Use the [Custom App](../../kubernetes/resources/opencloud/app.json) with the same 9.3.0 image digest and a TCP filter accepting the three K3s node addresses. Keep the bootstrap password and JWT secret in the SOPS-encrypted recovery file.
- Mount the sibling ZFS datasets `WD-6D-8T/opencloud/config` and `WD-6D-8T/opencloud/data` at the application config and data paths. Both belong to 568:568. The pilot data quota is 100 GiB.
- Use [exclusive PosixFS](https://docs.opencloud.eu/docs/admin/configuration/storage/storage-posix/). Verify extended attributes, rename operations and persistence after restart. Keep the entire user storage subtree on one filesystem. No NFS export, Longhorn volume, separate database or cache is required for this design. Keep these paths out of SMB shares and retain existing shares separately.
- Set **Application URL** to `https://drive.us-drig-1.drigs.org`. Verify that the container can resolve and reach that URL through nginx with a trusted certificate. Keep certificate verification enabled. Use separate admin and ordinary household accounts. Leave unnecessary extensions and public sharing disabled.
- Bind the WebUI to the private NAS address. The only published port is **30259** on the IPv4 address 10.0.10.180. Check the installed mapping and backend protocol from the ingress network before enabling traffic. Restrict that port to verified ingress sources using enforceable host or network controls. Test denial from a regular LAN device. Keep NAS administration and metrics outside the proxy.

## 2. Publish one private HTTPS origin through Kubernetes

Add an ingress-only CDK8s chart at `kubernetes/src/charts/applications/opencloud.ts` and register it in the [application module](../../kubernetes/src/modules/application.ts). Place these three resources in the same namespace. Follow the [Kubernetes external backend pattern](https://kubernetes.io/docs/concepts/services-networking/service/#services-without-selectors).

| Resource | Desired behavior |
| --- | --- |
| Service | A selectorless ClusterIP Service named `opencloud` with named TCP port `web`. Set its port and target port to the verified TrueNAS host port. |
| EndpointSlice | Use `discovery.k8s.io/v1`, address type IPv4, label `kubernetes.io/service-name: opencloud`, a distinct managed-by label, ready endpoint `10.0.10.180` and matching named port `web`. Update this static mapping if the NAS address or port changes. |
| [Ingress](../../kubernetes/src/charts/applications/opencloud.ts) | Use class `nginx`, issuer `prod`, host `drive.us-drig-1.drigs.org` and prefix `/` to the Service. Match the upstream protocol to TrueNAS. Verify the upstream certificate if using HTTPS. Preserve the original host and forwarded HTTPS scheme. |

Let ExternalDNS publish the private A record to Pi-hole. Verify resolution from the LAN and the app container, check certificate issuance and confirm no public address, tunnel or WAN port forward exposes the app. Test WebDAV, redirects and resumable uploads before tuning request size, buffering and timeouts. Monitor the HTTPS endpoint and a timed authenticated file read since the static EndpointSlice cannot detect backend failure.

## 3. Reach the same hostname over the personal tailnet

1. Choose an always-on LAN host with connectivity to both destinations, preferably an existing NixOS machine independent of K3s. Enable IP forwarding, configure a [Tailscale subnet router](https://tailscale.com/docs/features/subnet-routers) and approve only the two host routes below. Leave Phyrexia off the tailnet.
2. Review existing additive grants and ACLs. Allow approved household identities TCP 443 to `10.0.10.231/32` and TCP and UDP 53 to `10.10.10.10/32`. Verify client route acceptance and Pi-hole's response to forwarded queries. No route to the NAS or the entire LAN is needed.
3. Configure [split DNS](https://tailscale.com/docs/reference/dns-in-tailscale) with restricted nameserver `10.10.10.10` for `us-drig-1.drigs.org`. Confirm approved devices accept Tailscale DNS and can still resolve unrelated names. This rule covers the entire internal suffix. Check its effect on devices without resolver access.
4. **Shared ingress scope** — A grant to 10.0.10.231 on TCP 443 also reaches other HTTPS hosts on that listener. Review those hosts before granting access. If remote users should reach only OpenCloud, provision a dedicated ingress listener and IP serving only this host, then point DNS and the approved route and grants at that IP instead. Test with an unauthorized device.

## Rollout and rollback

Provision the datasets and app settings, then verify the listener and source restrictions. Build the Kubernetes package, inspect the synthesized manifest for the three routing resources and dry-run against the explicit `homelab` context. Apply only the reviewed resources. Allow DNS and TLS to converge before completing login tests. Validate LAN access before enabling remote routes and DNS. Keep the router configuration and non-secret deployment settings in source control.

If remote testing fails, revert only the newly added DNS rule, grants and route approvals and confirm LAN access remains intact. If the pilot fails, disconnect test clients, remove the dedicated ingress resources, verify DNS cleanup and stop the TrueNAS app. Preserve the datasets and snapshots. After real writes begin, export and verify changes before switching users back to the original shares.

## Recovery and upgrades

Target at most 24 hours of data loss after NAS failure. Nightly, stop OpenCloud cleanly, take a recursive snapshot of the dedicated parent covering config and data together, restart the app and verify a file read. Copy the matched snapshots off-site with encryption and preserved ZFS attributes. Include the package version, settings and recovery key references. Keep 14 daily sets initially. Alert on failed restarts, quota pressure, incomplete sets or a last verified copy older than 24 hours.

Before each upgrade, take a fresh recovery set and rehearse the [version change](https://docs.opencloud.eu/docs/admin/maintenance/update/) on isolated restored datasets. Restore the matching app version, secrets, configuration and data together if migration fails. Use isolated DNS for the original hostname, block production clients and verify the restored instance with a disposable account.

## Pilot and migration

| Test | Pass condition |
| --- | --- |
| Daily use | A browser upload reaches a selected Mac folder. An unselected archive stays off disk. Offline edits sync on reconnect and conflicting edits remain recoverable. |
| Access | The same HTTPS URL works on Wi-Fi and cellular over Tailscale. With Wi-Fi off, confirm that switching to the Pitchstack tailnet or disconnecting Tailscale prevents access. Verify private folder isolation and the intended reachability of other ingress hosts. |
| Faults | Resume an interrupted multi-GiB upload and verify its hash. Restart the app and separately interrupt the test proxy and router. Confirm expected access loss, automatic reconnection and no propagated deletions. |
| Recovery | Restore the off-site set independently of the original pool. Verify users, shares, extended attributes, versions and hashes. Record elapsed time and recovery point. |

After all four tests pass, copy one folder through the desktop client or WebDAV. Compare counts, sizes and hashes against a source manifest. Pause source edits for a final delta and retain the original read-only through a successful backup and restore. Expand one folder at a time.
