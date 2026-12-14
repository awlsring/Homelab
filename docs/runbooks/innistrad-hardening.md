# Innistrad hardening and isolation plan

Proposed 2026-12-13. Keep both public HTTPS domains working for family members and preserve direct Jellyfin access at `http://10.0.10.120:8096` from the trusted LAN without client changes. Assume either web app could be compromised. The first milestone limits what its service account can do. The second contains a compromise of the entire media OS.

## Applied on 2026-12-13

Movies and Series now have empty `MetadataSavers` and `SaveSubtitlesWithMedia=false`. NFO reading remains enabled. All 5,219 existing NFO files remain on the NAS. Defer archival until a controlled metadata refresh confirms which titles depend on local overrides.

Jellyfin's running mount namespace now sees `/mnt/media` read-only. The host and Syncthing still see it read-write. The persistent host override is `/etc/systemd/system.control/jellyfin.service.d/50-innistrad-media.conf`. After deploying the equivalent NixOS unit, verify the generated unit independently before retiring that override. No reboot or full NixOS switch was performed. The NAS export itself is still writable from Innistrad. Complete NAS isolation requires the separate ingest host below.

The pre-change backup is in `/var/backups/innistrad-20261213T233428Z` and `/Users/awlsring/Backups/innistrad/20261213T233428Z` on the administration Mac. The archive includes metadata, plugins, config and local subtitles. Current databases are separate SQLite snapshots. Regenerable trickplay, logs and retired database copies are excluded. Both databases passed integrity checks and the off-host hashes matched. Recurring full backups remain unverified.

For rollback, remove only the override above and revert the NixOS policy if deployed. Reload systemd, restart Jellyfin when idle and verify its mount is writable before restoring the NFO saver and subtitle preference in both libraries. Compare against `libraries.json` in the backup. Avoid restoring the databases for a settings-only rollback.

## What the checkout shows

- [Host](../../machines/innistrad/default.nix) enables Jellyfin, Seerr, Syncthing, Home Assistant and an NFS mount at `/mnt/media`. [Nginx](../../machines/innistrad/access.nix) serves `jellyfin.drigs.org` and `requests.drigs.org` plus internal names. [Gatus](../../kubernetes/src/modules/application.ts) checks `requesterr.us-drig-1.drigs.org` while Nginx declares `requests.us-drig-1.drigs.org`. Trace both names before changing DNS or assuming the check covers Seerr.
- [Inventory](../../inventory.json) and [network defaults](../../nix/modules/machine/networking.nix) place Innistrad (10.0.10.120) and Phyrexia (10.0.10.180) on 10.0.10.0/24. Same-subnet traffic can bypass the gateway. The shared module hardcodes /24, gateway 10.0.10.1 and resolver 10.10.10.10. Parameterize these per host before assigning a new subnet.
- [Media](../../nix/modules/roles/jellyfin.nix) opens backend ports despite the local proxy. [Syncthing](../../nix/modules/roles/syncthing.nix) binds its GUI to all IPv4 addresses. [Tailnet](../../nix/modules/machine/tailnet.nix) trusts the entire Tailscale interface locally. These settings alone do not establish WAN reachability.
- [Home Assistant](../../nix/modules/roles/home-assistant-docker.nix) uses privileged host networking and D-Bus. The [upgrade record](innistrad-jellyfin-upgrade.md) also reports Frigate and an unresolved database recovery issue. This branch still enables Frigate. Reconcile the separate retirement change with live state before a full host deployment to avoid re-enabling a retired service.

## 1. Establish the baseline and recovery path

Record effective NixOS generation, firewall including Podman forwarding, listeners and owners, mounts and NFS version, DNS answers, WAN forwards, UPnP mappings, IPv6 policy, switch capabilities, tailnet routes/grants and admin paths. Compare against source. Confirm the actual proxy chain and Seerr destinations from redacted settings. Check running OS, plugins, applications and containers against supported security releases. Prioritize exposed fixes separately from network changes.

Collect connection metadata by service for a week including a library scan, request, sync, backup and update cycle. Exercise certificate renewal in staging. Record source, destination, protocol, owner and purpose. Review each exception. Exclude tokens, query strings and viewing history. Expedite obvious exposure fixes once dependencies are known.

Before enforcement, prove local console access and a second admin session. Save firewall, DNS, switch and router configurations. Keep a bootable previous generation. Verify off-host, application-consistent backups and a test restore of state and secrets before migrations. Resolve or explicitly account for the Frigate gap first. Use timed rollback on both network and host for each access change.

## 2. Reduce exposure on the existing host

1. Scope Nix changes to Innistrad. Allow public TCP 443 only to the two public virtual hosts. Reject unknown hosts and restrict internal aliases by source or separate listener. Retire 80 after checking redirects and clients. ACME uses DNS-01. Check both address families and remove redundant forwards.
2. Replace automatic media firewall openings with explicit rules. Keep Jellyfin reachable on loopback and allow TCP 8096 from the verified trusted LAN interface and source range only. Exclude guest, IoT, WAN and tailnet traffic. Confirm these networks are distinguishable before enforcement. Keep Seerr TCP 5055 loopback-only. Direct HTTP bypasses Nginx TLS, logging and rate limits. Require Jellyfin authentication and never trust forwarded headers from direct clients. Overwrite untrusted forwarding headers, trust only verified proxy addresses, test WebSockets and remote IP classification, and redact URL credentials. Rate-limit failed sign-ins without throttling streams. Separate admin and playback accounts, restrict remote admin use where supported, disable unused accounts and plugins, and limit Seerr request permissions.
3. Restrict SSH to designated admin devices. Preserve forced-command diagnostics and dashboard access through tested replacements before removing existing access. Replace tailnet interface trust with explicit rules and narrow grants in both directions. Check inherited broad permissions. Give media a dedicated identity without subnet routing. Scope metrics to actual collectors. Move Syncthing GUI to loopback with an admin tunnel and replace the Gatus 8384 check with a narrow health endpoint first.
4. Apply per-service outbound restrictions to Nginx, Jellyfin and Seerr before tightening the whole host. Cover localhost, host addresses, container networks and tailnet routes. Allow only required local backend connections. Use service-specific systemd sandboxing and nftables rules with tested identities. Deny access to other services' state, credentials, sockets and management APIs. Keep Jellyfin's render device, cache and transcode paths. Keep the applied read-only media restriction and verify it after each deployment. Preserve Syncthing writes separately.

## 3. Isolate the media OS

Preferred layout keeps Jellyfin on the Intel NUC for Quick Sync. Move Home Assistant and any active Frigate instance to trusted compute after proving device access, camera feeds, recording and restore. Move Syncthing to an ingest host with write access limited to its destination. If hardware is scarce, use separate VMs with independently filtered interfaces and validate GPU sharing before cutover. A proxy alone leaves the backend's LAN access intact.

Put the media OS alone on a routed VLAN or dedicated firewall interface. Use a switch access port with no trusted LAN attachment. Enforce default deny at the upstream firewall and on the host. Allow established replies, essential network control traffic including IPv6 neighbor discovery and path MTU handling, then the reviewed flows below. Apply equivalent controls to IPv6, overlay paths and forwarded container traffic. If segmentation is unavailable, retain host restrictions and document that host root can remove them.

| Initiator | Permitted destination | Conditions |
|---|---|---|
| Internet and approved clients | Nginx TCP 443 | Public names only from WAN |
| Trusted LAN clients | Jellyfin TCP 8096 via 10.0.10.120 | Permit client-initiated sessions and replies only. No new media-to-LAN access |
| Nginx | Jellyfin TCP 8096 and Seerr TCP 5055 | Use loopback for both proxy upstreams |
| Seerr | Jellyfin and confirmed Sonarr/Radarr APIs | Verify actual URLs and ports. Use dedicated endpoints or an API relay if ingress is shared. Restrict methods and paths to required operations and keep upstream keys at the relay where feasible |
| Media OS NFS client | Phyrexia library export | TCP 2049 only after confirming NFSv4 without extra RPC dependencies. Enforce read-only and root squashing on NAS, restrict client and audit every other export accessible to that IP. Exclude completed downloads, backups and camera data |
| Media OS | Approved DNS and time servers | TCP/UDP 53 and UDP 123 as required. Reconcile ACME's explicit 1.1.1.1 resolver |
| Individual services | Approved external dependencies | Metadata, notifications, ACME, updates and overlay transport as observed. Use a controlled proxy for changing HTTPS destinations where practical. Block internal destinations independently of DNS. Restrict DNS credentials to validation records via delegation where possible |
| Admin devices and monitoring | SSH, HTTPS health and exporter | Source-specific rules. Confirm configured 9090 and identify the 4243 scrape target before retaining either |

Deny all other new sessions, including to home automation, cameras, NAS management, cluster nodes and APIs, other VLANs, gateway administration and tailnet peers. Review shared ingress and NAS exceptions as access to every resource reachable through them. Avoid blanket HTTPS to the cluster or general LAN access for troubleshooting.

Before moving Innistrad off the LAN, verify the firewall can take over 10.0.10.120 as a LAN virtual IP and forward only trusted LAN TCP 8096 to the new media address with client source addresses preserved. Test with a spare IP first. Transfer ownership only after Innistrad releases the old address. If this cannot be done, defer the VLAN cutover and retain host controls.

## 4. Cut over and verify

- Build and test the NixOS configuration in isolation. Use counters before drops. Move one dependency at a time. Stage a temporary media address and validate upstream rules before changing DNS, NAT, NAS client permissions, monitoring and SSH targets. Retain the LAN virtual IP and remove temporary exceptions after acceptance.
- Before and after each phase, verify sign-in, playback and seeking from an existing trusted LAN client using `http://10.0.10.120:8096` without changing its settings. Roll back if direct access fails. For VLAN rollback, release the firewall virtual IP before restoring the original host address.
- From an external client verify both names, sign-in, playback, seeking, subtitles, hardware transcode and a request through library availability. Repeat on a household TV. Confirm renewal, monitoring, sync, dashboards, automations, cameras and independent admin reconnect.
- Use controlled test endpoints and firewall counters to demonstrate denied access from each service identity and the media OS to representative forbidden LAN, local, IPv6 and tailnet destinations. Confirm WAN, guest, IoT and tailnet clients cannot reach TCP 8096 over IPv4 or IPv6. Confirm ordinary clients cannot reach TCP 5055, GUI, SSH or metrics ports. Verify NAS write denial on a disposable fixture. Repeat after reboot in a maintenance window.
- Roll back the latest change on admin loss, broken playback, missing recordings, failed sync or unexpected reachability. Restore the prior network and NixOS configuration together as needed. Keep unsafe public routes disabled if containment fails. Restore matching application state if a schema changed.
- Alert off-host on failed authentication bursts, unexpected allowed flows, repeated denies, certificate expiry and failed health checks. Review exceptions after 24 hours, after a week and quarterly. Assign an owner and expiration to temporary rules.

References include [Jellyfin proxy guidance](https://jellyfin.org/docs/general/post-install/networking/reverse-proxy/), [Tailscale access controls](https://tailscale.com/docs/features/access-control/acls) and [NIST firewall policy guidance](https://csrc.nist.gov/pubs/sp/800/41/r1/final).
