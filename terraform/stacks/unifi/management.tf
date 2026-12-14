resource "unifi_network" "management" {
  auto_scale = false
  dhcp_server = {
    boot = {
      enabled = false
    }
    conflict_checking = true
    dns = {
      enabled = true
      servers = ["10.10.10.10"]
    }
    enabled         = true
    gateway_enabled = false
    leasetime       = "24h0m0s"
    ntp = {
      enabled = false
    }
    start               = "10.0.10.6"
    stop                = "10.0.10.254"
    time_offset_enabled = false
    wins = {
      enabled = false
    }
  }
  # With automatic DNS off, an empty list still advertises the gateway.
  dhcp_v6_server = {
    enabled = false
    lease   = 86400
    dns = {
      auto    = false
      servers = [local.pihole_v6]
    }
  }
  domain_name      = "awlsring-sea.drigs.org"
  enabled          = true
  firewall_zone_id = "6c9378db-f691-4cfe-8e1f-46a418b4ddd3"
  gateway_type     = "default"
  igmp_snooping    = false
  internet_access  = true
  ipv6 = {
    client_address_assignment = "slaac"
    interface_type            = "pd"
    pd = {
      auto_prefixid_enabled = true
      interface             = "wan"
      start                 = "::2"
      stop                  = "::7d1"
    }
    ra = {
      enabled            = true
      preferred_lifetime = "4h0m0s"
      priority           = "high"
    }
    setting_preference = "manual"
  }
  lte_lan             = true
  multicast_dns       = true
  name                = "Management"
  network_isolation   = false
  purpose             = "corporate"
  setting_preference  = "manual"
  site                = "default"
  subnet              = "10.0.10.1/24"
  third_party_gateway = false
  upnp_lan_enabled    = false

  depends_on = [terraform_data.pihole_ipv6]

  lifecycle {
    prevent_destroy = true
  }
}
