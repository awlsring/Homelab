resource "unifi_network" "security" {
  auto_scale = false
  dhcp_server = {
    boot = {
      enabled = false
    }
    conflict_checking = true
    dns = {
      enabled = false
    }
    enabled         = true
    gateway_enabled = false
    leasetime       = "24h0m0s"
    ntp = {
      enabled = false
    }
    start               = "10.0.40.6"
    stop                = "10.0.40.254"
    time_offset_enabled = false
    wins = {
      enabled = false
    }
  }
  enabled          = true
  firewall_zone_id = "6c9378db-f691-4cfe-8e1f-46a418b4ddd3"
  gateway_type     = "default"
  igmp_snooping    = false
  internet_access  = true
  ipv6 = {
    client_address_assignment = "slaac"
    interface_type            = "none"
    pd = {
      auto_prefixid_enabled = false
      start                 = "::2"
      stop                  = "::7d1"
    }
    ra = {
      enabled            = true
      preferred_lifetime = "4h0m0s"
      priority           = "high"
    }
    setting_preference = "auto"
  }
  lte_lan             = true
  multicast_dns       = true
  name                = "Security"
  network_isolation   = false
  purpose             = "corporate"
  setting_preference  = "manual"
  site                = "default"
  subnet              = "10.0.40.1/24"
  third_party_gateway = false
  upnp_lan_enabled    = false
  vlan                = 40

  lifecycle {
    prevent_destroy = true
  }
}

resource "unifi_network" "iot" {
  auto_scale = true
  dhcp_server = {
    boot = {
      enabled = false
    }
    conflict_checking = true
    dns = {
      enabled = true
      servers = ["10.10.10.10", "1.1.1.1"]
    }
    enabled         = true
    gateway_enabled = false
    leasetime       = "24h0m0s"
    ntp = {
      enabled = false
    }
    start               = "10.0.30.6"
    stop                = "10.0.30.254"
    time_offset_enabled = false
    wins = {
      enabled = false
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
    interface_type            = "none"
    pd = {
      auto_prefixid_enabled = false
      start                 = "::2"
      stop                  = "::7d1"
    }
    ra = {
      enabled            = true
      preferred_lifetime = "4h0m0s"
      priority           = "high"
    }
    setting_preference = "auto"
  }
  lte_lan             = true
  multicast_dns       = true
  name                = "IoT"
  network_isolation   = false
  purpose             = "corporate"
  setting_preference  = "manual"
  site                = "default"
  subnet              = "10.0.30.1/24"
  third_party_gateway = false
  upnp_lan_enabled    = false
  vlan                = 30

  lifecycle {
    prevent_destroy = true
  }
}

resource "unifi_network" "homelab" {
  auto_scale = false
  dhcp_server = {
    boot = {
      enabled = false
    }
    conflict_checking = true
    dns = {
      enabled = true
      servers = ["10.10.10.10", "1.1.1.1"]
    }
    enabled         = true
    gateway_enabled = false
    leasetime       = "24h0m0s"
    ntp = {
      enabled = false
    }
    start               = "10.0.100.6"
    stop                = "10.0.100.254"
    time_offset_enabled = false
    wins = {
      enabled = false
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
    interface_type            = "none"
    pd = {
      auto_prefixid_enabled = false
      start                 = "::2"
      stop                  = "::7d1"
    }
    ra = {
      enabled            = true
      preferred_lifetime = "4h0m0s"
      priority           = "high"
    }
    setting_preference = "auto"
  }
  lte_lan             = true
  multicast_dns       = true
  name                = "Homelab"
  network_isolation   = false
  purpose             = "corporate"
  setting_preference  = "manual"
  site                = "default"
  subnet              = "10.0.100.1/24"
  third_party_gateway = false
  upnp_lan_enabled    = false
  vlan                = 100

  lifecycle {
    prevent_destroy = true
  }
}

resource "unifi_network" "local_dns" {
  auto_scale = false
  dhcp_server = {
    boot = {
      enabled = false
    }
    conflict_checking = true
    dns = {
      enabled = false
    }
    enabled         = true
    gateway_enabled = false
    leasetime       = "24h0m0s"
    ntp = {
      enabled = false
    }
    start               = "10.10.10.11"
    stop                = "10.10.10.254"
    time_offset_enabled = false
    wins = {
      enabled = false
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
    interface_type            = "static"
    static_subnet             = "${local.dns_gateway_v6}/64"
    pd = {
      auto_prefixid_enabled = true
      start                 = "::2"
      stop                  = "::7d1"
    }
    ra = {
      enabled            = false
      preferred_lifetime = "4h0m0s"
      priority           = "high"
    }
    setting_preference = "manual"
  }
  lte_lan             = true
  multicast_dns       = true
  name                = "Local DNS"
  network_isolation   = false
  purpose             = "corporate"
  setting_preference  = "manual"
  site                = "default"
  subnet              = "10.10.10.1/24"
  third_party_gateway = false
  upnp_lan_enabled    = false
  vlan                = 1010

  lifecycle {
    prevent_destroy = true
  }
}

resource "unifi_network" "guest" {
  auto_scale = true
  dhcp_server = {
    boot = {
      enabled = false
    }
    conflict_checking = true
    dns = {
      enabled = true
      servers = ["10.10.10.10", "1.1.1.1"]
    }
    enabled         = true
    gateway_enabled = false
    leasetime       = "24h0m0s"
    ntp = {
      enabled = false
    }
    start               = "10.0.20.6"
    stop                = "10.0.20.254"
    time_offset_enabled = false
    wins = {
      enabled = false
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
    interface_type            = "none"
    pd = {
      auto_prefixid_enabled = false
      start                 = "::2"
      stop                  = "::7d1"
    }
    ra = {
      enabled            = true
      preferred_lifetime = "4h0m0s"
      priority           = "high"
    }
    setting_preference = "auto"
  }
  lte_lan             = true
  multicast_dns       = true
  name                = "Guest"
  network_isolation   = false
  purpose             = "corporate"
  setting_preference  = "manual"
  site                = "default"
  subnet              = "10.0.20.1/24"
  third_party_gateway = false
  upnp_lan_enabled    = false
  vlan                = 20

  lifecycle {
    prevent_destroy = true
  }
}
