# Access to a worker from home goes through OpenSSH over Tailscale.
# The gateway's Internal zone currently includes every other home LAN.
locals {
  home_zones = {
    internal = "6c9378db-f691-4cfe-8e1f-46a418b4ddd3"
    vpn      = "3dd3ad8a-ceb6-424f-9523-24be88c58527"
    hotspot  = "c6dba751-4522-473e-a8f1-740f66ada4fd"
    dmz      = "5612508c-3590-44b4-bf21-39ef76d673f9"
  }
  gateway_zone = "3f9518d6-c84b-4146-81c3-c57ecdb09bdb"
}

resource "unifi_firewall_zone" "workers" {
  name = "Residential Workers"

  # unifi_network owns zone membership.
  lifecycle {
    prevent_destroy = true
  }
}

resource "unifi_firewall_policy" "workers_out" {
  for_each   = local.home_zones
  name       = "Block workers to ${each.key}"
  action     = "BLOCK"
  protocol   = "all"
  ip_version = "BOTH"
  source = {
    zone_id         = unifi_firewall_zone.workers.id
    matching_target = "ANY"
  }
  destination = {
    zone_id         = each.value
    matching_target = "ANY"
  }
}

resource "unifi_firewall_policy" "workers_in" {
  for_each   = local.home_zones
  name       = "Block ${each.key} to workers"
  action     = "BLOCK"
  protocol   = "all"
  ip_version = "BOTH"
  source = {
    zone_id         = each.value
    matching_target = "ANY"
  }
  destination = {
    zone_id         = unifi_firewall_zone.workers.id
    matching_target = "ANY"
  }
}

# UniFi appends custom policies within each zone pair. Permit DHCP first.
resource "unifi_firewall_policy" "worker_dhcp" {
  name       = "Allow worker DHCP"
  action     = "ALLOW"
  protocol   = "udp"
  ip_version = "IPV4"
  source = {
    zone_id            = unifi_firewall_zone.workers.id
    matching_target    = "ANY"
    port_matching_type = "SPECIFIC"
    port               = 68
  }
  destination = {
    zone_id            = local.gateway_zone
    matching_target    = "ANY"
    port_matching_type = "SPECIFIC"
    port               = 67
  }
}

resource "unifi_firewall_policy" "worker_gateway" {
  name       = "Block workers to gateway"
  action     = "BLOCK"
  protocol   = "all"
  ip_version = "BOTH"
  source = {
    zone_id         = unifi_firewall_zone.workers.id
    matching_target = "ANY"
  }
  destination = {
    zone_id         = local.gateway_zone
    matching_target = "ANY"
  }

  depends_on = [unifi_firewall_policy.worker_dhcp]
}

# Network 11 manages mDNS globally. Preserve discovery on the original LANs.
resource "unifi_setting" "worker_mdns_boundary" {
  site = "default"
  mdns = {
    enabled_for = "some"
    enabled_for_network_ids = [
      unifi_network.guest.id,
      unifi_network.iot.id,
      unifi_network.local_dns.id,
      unifi_network.homelab.id,
      unifi_network.security.id,
      unifi_network.management.id,
    ]
    mode = "all"
  }
  lifecycle {
    prevent_destroy = true
  }
}

resource "unifi_network" "workers" {
  site               = "default"
  name               = "TCGStack"
  purpose            = "corporate"
  enabled            = true
  setting_preference = "manual"
  auto_scale         = false
  subnet             = "10.0.50.1/24"
  vlan               = 50
  firewall_zone_id   = unifi_firewall_zone.workers.id
  internet_access    = true
  multicast_dns      = false
  upnp_lan_enabled   = false
  ipv6 = {
    interface_type = "none"
  }
  dhcp_server = {
    enabled           = true
    conflict_checking = true
    start             = "10.0.50.6"
    stop              = "10.0.50.254"
    leasetime         = "24h0m0s"
    dns = {
      enabled = true
      servers = ["1.1.1.1", "9.9.9.9"]
    }
  }

  depends_on = [
    unifi_firewall_policy.worker_gateway,
    unifi_firewall_policy.workers_in,
    unifi_firewall_policy.workers_out,
    unifi_setting.worker_mdns_boundary,
  ]
  lifecycle {
    prevent_destroy = true
  }
}

import {
  to = unifi_client.metrix
  id = "e8:ff:1e:d6:79:eb"
}

resource "unifi_client" "metrix" {
  mac                    = "e8:ff:1e:d6:79:eb"
  name                   = "Metrix"
  fixed_ip_network_id    = unifi_network.workers.id
  fixed_ip               = "10.0.50.201"
  skip_forget_on_destroy = true
  lifecycle {
    prevent_destroy = true
  }
}

# Dedicated access port. Never allow a worker to select a different VLAN.
resource "unifi_device_port" "metrix" {
  device_mac            = "78:45:58:81:68:96"
  index                 = 14
  name                  = "Metrix"
  native_networkconf_id = unifi_network.workers.id
  forward               = "native"
  tagged_vlan_mgmt      = "block_all"

  depends_on = [unifi_client.metrix]
}

import {
  to = unifi_client.misteria
  id = "e8:ff:1e:d3:16:7a"
}

resource "unifi_client" "misteria" {
  mac                    = "e8:ff:1e:d3:16:7a"
  name                   = "Misteria"
  fixed_ip_network_id    = unifi_network.workers.id
  fixed_ip               = "10.0.50.156"
  skip_forget_on_destroy = true
  lifecycle {
    prevent_destroy = true
  }
}

# Dedicated access port. Never allow a worker to select a different VLAN.
resource "unifi_device_port" "misteria" {
  device_mac            = "78:45:58:81:68:96"
  index                 = 12
  name                  = "Misteria"
  native_networkconf_id = unifi_network.workers.id
  forward               = "native"
  tagged_vlan_mgmt      = "block_all"

  depends_on = [unifi_client.misteria]
}

import {
  to = unifi_client.eldraine
  id = "48:21:0b:59:a6:4a"
}

resource "unifi_client" "eldraine" {
  mac                    = "48:21:0b:59:a6:4a"
  name                   = "Eldraine"
  fixed_ip_network_id    = unifi_network.workers.id
  fixed_ip               = "10.0.50.103"
  skip_forget_on_destroy = true
  lifecycle {
    prevent_destroy = true
  }
}

# Dedicated access port. Never allow a worker to select a different VLAN.
resource "unifi_device_port" "eldraine" {
  device_mac            = "78:45:58:81:68:96"
  index                 = 17
  name                  = "Eldraine"
  native_networkconf_id = unifi_network.workers.id
  forward               = "native"
  tagged_vlan_mgmt      = "block_all"

  depends_on = [unifi_client.eldraine]
}

import {
  to = unifi_client.volcor
  id = "2c:cf:67:57:b9:05"
}

resource "unifi_client" "volcor" {
  mac                    = "2c:cf:67:57:b9:05"
  name                   = "Volcor"
  fixed_ip_network_id    = unifi_network.workers.id
  fixed_ip               = "10.0.50.8"
  skip_forget_on_destroy = true
  lifecycle {
    prevent_destroy = true
  }
}

import {
  to = unifi_device_port.volcor
  id = "78:45:58:81:68:96/5"
}

# Dedicated access port. Never allow a worker to select a different VLAN.
resource "unifi_device_port" "volcor" {
  device_mac            = "78:45:58:81:68:96"
  index                 = 5
  name                  = "Volcor"
  native_networkconf_id = unifi_network.workers.id
  forward               = "native"
  tagged_vlan_mgmt      = "block_all"
  poe_mode              = "auto"

  depends_on = [unifi_client.volcor]
}

import {
  to = unifi_client.solana
  id = "d8:3a:dd:bb:1d:cf"
}

resource "unifi_client" "solana" {
  mac                    = "d8:3a:dd:bb:1d:cf"
  name                   = "Solana"
  fixed_ip_network_id    = unifi_network.workers.id
  fixed_ip               = "10.0.50.153"
  skip_forget_on_destroy = true
  lifecycle {
    prevent_destroy = true
  }
}

import {
  to = unifi_device_port.solana
  id = "78:45:58:81:68:96/19"
}

# Dedicated access port. Never allow a worker to select a different VLAN.
resource "unifi_device_port" "solana" {
  device_mac            = "78:45:58:81:68:96"
  index                 = 19
  name                  = "Solana"
  native_networkconf_id = unifi_network.workers.id
  forward               = "native"
  tagged_vlan_mgmt      = "block_all"
  poe_mode              = "auto"

  depends_on = [unifi_client.solana]
}

import {
  to = unifi_client.aria
  id = "d8:3a:dd:bb:1d:d2"
}

resource "unifi_client" "aria" {
  mac                    = "d8:3a:dd:bb:1d:d2"
  name                   = "Aria"
  fixed_ip_network_id    = unifi_network.workers.id
  fixed_ip               = "10.0.50.158"
  skip_forget_on_destroy = true
  lifecycle {
    prevent_destroy = true
  }
}

# Dedicated access port. Never allow a worker to select a different VLAN.
resource "unifi_device_port" "aria" {
  device_mac            = "78:45:58:81:68:96"
  index                 = 23
  name                  = "Aria"
  native_networkconf_id = unifi_network.workers.id
  forward               = "native"
  tagged_vlan_mgmt      = "block_all"
  poe_mode              = "auto"

  depends_on = [unifi_client.aria]
}
