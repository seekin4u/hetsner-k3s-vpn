Author of the module:
https://upvpn.app/articles/post/wireguard-vpn-on-hetzner-terraform/
https://github.com/upvpn/upvpn-app

---
terraform output -raw ssh_private_key > wireguard_private_key
chmod 600 ./wireguard_private_key
ssh -i ./wireguard_private_key root@ip

Specific for this integration with k3s and hetzner:
cloud-master usually has ip 0.2, because 0.1 is taken by hetzner.

maxsauce@192 ~$ ping 10.0.0.2                                      
PING 10.0.0.2 (10.0.0.2): 56 data bytes
64 bytes from 10.0.0.2: icmp_seq=0 ttl=62 time=70.794 ms
64 bytes from 10.0.0.2: icmp_seq=1 ttl=62 time=68.109 ms
64 bytes from 10.0.0.2: icmp_seq=2 ttl=62 time=68.053 ms
^C
--- 10.0.0.2 ping statistics ---
3 packets transmitted, 3 packets received, 0.0% packet loss
round-trip min/avg/max/stddev = 68.053/68.985/70.794/1.279 ms
maxsauce@192 ~$ curl -k https://10.0.0.2:6443/healthz                                                                                                                                                                                        
{
  "kind": "Status",
  "apiVersion": "v1",
  "metadata": {},
  "status": "Failure",
  "message": "Unauthorized",
  "reason": "Unauthorized",
  "code": 401
}

^Unauthorized due to epsent header. CA-key authorization is possible using kube context.