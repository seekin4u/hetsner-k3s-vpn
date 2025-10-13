resource "tls_private_key" "ssh" {
  algorithm = "ED25519"
}

resource "hcloud_ssh_key" "vpn" {
  name       = "wireguard-vpn-key"
  public_key = tls_private_key.ssh.public_key_openssh
}

resource "wireguard_asymmetric_key" "server" {}

resource "wireguard_asymmetric_key" "clients" {
  count = var.client_count
}

###---
# https://registry.terraform.io/providers/hetznercloud/hcloud/latest/docs/resources/server_network

#we have `apply_to` in firewall, for this we need to pull k3s master node
data "hcloud_server" "master1" {
  name = "cloud-master1"
}

#General firewall for the cluster and vpn
# resource "hcloud_firewall" "vpn" {
#   name = "cloud"

#   rule {
#     description     = "Allow ICMP (ping)"
#     destination_ips = []
#     direction       = "in"
#     protocol        = "icmp"
#     source_ips      = [
#       "0.0.0.0/0",
#       "::/0",
#     ]
#   }

#   rule {
#     description     = "Allow Wireguard trafic in"
#     destination_ips = []
#     direction       = "in"
#     protocol        = "udp"
#     port            = "51820"
#     source_ips      = [
#       "0.0.0.0/0",
#       "::/0"
#     ]
#   }

#   rule {
#     description     = "Allow Kubernetes API access to allowed networks"
#     destination_ips = []
#     direction       = "in"
#     port            = "6443"
#     protocol        = "tcp"
#     source_ips      = [
#       "0.0.0.0/0",
#     ]
#   }

#   rule {
#     description     = "Allow SSH port"
#     destination_ips = []
#     direction       = "in"
#     port            = "22"
#     protocol        = "tcp"
#     source_ips      = [
#       "0.0.0.0/0",
#     ]
#   }

#   rule {
#     description     = "Allow all TCP traffic between nodes on the private network"
#     destination_ips = []
#     direction       = "in"
#     port            = "any"
#     protocol        = "tcp"
#     source_ips      = [
#       "10.0.0.0/16",
#     ]
#   }
#   rule {
#     description     = "Allow all UDP traffic between nodes on the private network"
#     destination_ips = []
#     direction       = "in"
#     port            = "any"
#     protocol        = "udp"
#     source_ips      = [
#       "10.0.0.0/16",
#     ]
#   }

#   rule {
#     description     = "Node port range TCP"
#     destination_ips = []
#     direction       = "in"
#     port            = "30000-32767"
#     protocol        = "tcp"
#     source_ips      = [
#       "0.0.0.0/0",
#       "::/0",
#     ]
#   }

#   rule {
#     description     = "Node port range UDP"
#     destination_ips = []
#     direction       = "in"
#     port            = "30000-32767"
#     protocol        = "udp"
#     source_ips      = [
#       "0.0.0.0/0",
#       "::/0",
#     ]
#   }

#   apply_to {
#     label_selector = "cluster=cloud"
#   }
# }

# Rendered cloud-init for VPN server
data "template_file" "cloud_init" {
  template = file("cloud-init.yaml.tpl")

  vars = {
    server_private_key  = wireguard_asymmetric_key.server.private_key
    server_ipv4_address = "${local.server_ipv4_address}/32"
    server_ipv6_address = "${local.server_ipv6_address}/128"
    peer_configs        = local.peer_configs
    interface           = var.interface
  }
}

######################################
# VPN server itself with rendered cloud-init.yaml
######################################
resource "hcloud_server" "wireguard" {
  name        = "wireguard-vpn"
  server_type = var.server_type
  image       = var.image
  location    = var.location
  ssh_keys    = [hcloud_ssh_key.vpn.id]
  public_net {
    ipv4_enabled = true
    ipv6_enabled = true
  }

  user_data = data.template_file.cloud_init.rendered
  labels = { cluster = "cloud" }
}

######################################
# Adding VPN server to same network as k3s is in
######################################

# We get a network via data because it already exists, created by `hetzner-k3s create`
data "hcloud_network" "cloud" {
  name = "cloud"
}

# To this bit nwtwork, we integrate our VPN server into the same subnet with k3s worker/master nodes
resource "hcloud_server_network" "private_wireguard_network" {
  server_id  = hcloud_server.wireguard.id
  network_id = data.hcloud_network.cloud.id
}

######################################
# Configs for Wireguard client. Without it you cant use VPN.
######################################

# TODO: pass AllowedIPs, we get them from var.vpn_ipv4_cidr and 10.0.0.0/16 (default hetzner network cidr)
resource "local_file" "client_configs" {
  count = var.client_count

  content = templatefile("client-config.tpl", {
    client_private_key  = wireguard_asymmetric_key.clients[count.index].private_key
    client_ipv4_address = local.client_configs[count.index].ipv4_address
    client_ipv6_address = local.client_configs[count.index].ipv6_address
    server_public_key   = wireguard_asymmetric_key.server.public_key
    server_public_ip = (var.use_ipv6_endpoint ?
      "[${hcloud_server.wireguard.ipv6_address}]" :
    hcloud_server.wireguard.ipv4_address)
  })

  filename = "./configs/client${count.index + 1}.conf"
}
