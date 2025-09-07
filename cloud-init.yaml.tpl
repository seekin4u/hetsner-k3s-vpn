#cloud-config
package_update: true
package_upgrade: false

packages:
  - wireguard
  - ufw

write_files:
  - path: /etc/wireguard/wg0.conf
    content: |
      [Interface]
      Address = ${server_ipv4_address}
      PrivateKey = ${server_private_key}
      ListenPort = 51820

      PostUp = ufw route allow in on wg0 out on ${interface}
      PostUp = iptables -A FORWARD -i wg0 -o ${interface} -d 10.0.0.0/16 -j ACCEPT
      PostUp = iptables -A FORWARD -i ${interface} -o wg0 -m state --state ESTABLISHED,RELATED -j ACCEPT
      PostUp = iptables -t nat -A POSTROUTING -s 10.10.0.0/24 -d 10.0.0.0/16 -o ${interface} -j MASQUERADE

      PostDown = ufw route delete allow in on wg0 out on ${interface}
      PostDown = iptables -D FORWARD -i wg0 -o ${interface} -d 10.0.0.0/16 -j ACCEPT
      PostDown = iptables -D FORWARD -i ${interface} -o wg0 -m state --state ESTABLISHED,RELATED -j ACCEPT
      PostDown = iptables -t nat -D POSTROUTING -s 10.10.0.0/24 -d 10.0.0.0/16 -o ${interface} -j MASQUERADE
      ${peer_configs}
    owner: root:root
    permissions: '0600'

runcmd:
  - ufw allow 51820/udp
  - ufw allow OpenSSH
  - yes | ufw enable
  - echo "net.ipv4.ip_forward=1" >> /etc/sysctl.conf
  - echo "net.ipv6.conf.all.forwarding=1" >> /etc/sysctl.conf
  - sysctl -p
  - systemctl enable wg-quick@wg0
  - systemctl start wg-quick@wg0
