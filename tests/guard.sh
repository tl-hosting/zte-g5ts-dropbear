#!/bin/sh
set -eu
iptables(){ printf '%s\n' "-P INPUT ACCEPT" "$ipv4"; }
ip6tables(){ printf '%s\n' "-P INPUT ACCEPT" "$ipv6"; }
ipv4='-A INPUT ! -i br-lan -p tcp -m tcp --dport 22 -m comment --comment g5ts_ssh_v1 -j DROP'
ipv6='-A INPUT -p tcp -m tcp --dport 22 -m comment --comment g5ts_ssh_v1 -j DROP'
mode=check
eval "$(sed -n '/^rule() {/,/^}/p; /^both() {/,/^}/p' router/etc/g5ts-ssh/firewall)"
check_rules(){ both; }
check_rules
reject(){ if check_rules; then exit 1; fi; }
(ipv4=''; reject)
(ipv6=''; reject)
(ipv4="-A INPUT -j ACCEPT
$ipv4"; reject)
(ipv4='-A INPUT -i wan1 -p tcp -m tcp --dport 22 -m comment --comment g5ts_ssh_v1 -j DROP'; reject)
(ip6tables(){ return 1; }; reject)
. ./router/etc/init.d/g5ts_ssh
config_load(){ :; }
config_get(){ case "$2/$3" in main/enable) enable=$enabled;; main/interface) interface=$dev;; main/listen_address) address=$addr;; main/port) port=$number;; *) exit 1;; esac; }
ip(){ exit 1; }
procd_open_instance(){ exit 1; }
enabled=0 dev=br-lan addr=192.168.0.1 number=22
start_service
enabled=1
for bad in dev addr number lan_down; do
 (case "$bad" in dev) dev=wan1;; addr) addr=0.0.0.0;; number) number=2222;; esac
 if start_service; then exit 1; fi)
done
echo 'Firewall and UCI negative tests OK'
# Exercise the launcher with synthetic interfaces, firewall and server.
launcher=$(sed -e 's|^/etc/g5ts-ssh/check-firewall |check_rules |' -e 's|^exec /etc/g5ts-ssh/bin/dropbear |fake_server |' router/etc/g5ts-ssh/launch)
ip(){ echo "inet $lan/24 scope global br-lan"; }
fake_server(){ echo "$*"; }
launch_test(){ (set -eu; eval "$launcher"); }
lan=192.168.0.1
[ "$(launch_test)" = "-F -l br-lan -p 192.168.0.1:22 -P /var/run/g5ts-ssh.pid -D ~/.g5ts-ssh -r /etc/g5ts-ssh/host_ed25519" ]
(ipv4=''; if launch_test; then exit 1; fi)
(ipv6=''; if launch_test; then exit 1; fi)
(lan=192.168.0.2; if launch_test; then exit 1; fi)
echo 'Launcher tests OK'
