locals {
  dns_gateway_v6 = "fd56:936e:1ee9:1010::1"
  pihole_v6      = "fd56:936e:1ee9:1010::10"
}

# blueb is a Debian host managed by NetworkManager. Keep replies from the
# Pi-hole address on this VLAN without changing its general default route.
resource "terraform_data" "pihole_ipv6" {
  triggers_replace = [local.pihole_v6, local.dns_gateway_v6, filesha256("${path.module}/pihole-ipv6.sh")]
  depends_on       = [unifi_network.local_dns]

  provisioner "local-exec" {
    command = "bash ./pihole-ipv6.sh"
    environment = {
      PIHOLE_V6 = local.pihole_v6
      ROUTER_V6 = local.dns_gateway_v6
    }
  }
}
