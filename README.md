# Station Borealis

This is the completed lab. All configuration loads from the `.startup` files and device folders.

## Run it
    docker build -t telkom_labor -f telkom_labor.dockerfile .
    kathara lstart          # wait about a minute for STP and DHCP
    kathara connect crew1
    kathara lclean

## Mission 1: switching and addressing
*Files: `sw1.startup`, `sw2.startup`, `sw3.startup`, and the `ip addr` lines elsewhere.*

Each switch bridges eth0 to eth2 with STP on. Priorities fix the outcome: sw3 (4096) is root
because it is next to the gateway, sw1 is 8192 and sw2 is 32768. On the sw1-sw2 link sw1 has
the better bridge ID, so **sw2 eth0 is blocked**.

Check on sw2: `bridge link show`

## Mission 2: DHCP
*File: `hub/etc/kea/kea-dhcp4.conf`*

Kea serves 10.20.1.100-150 on hub eth0 with gateway 10.20.1.1, DNS 10.20.2.53, search domain
`station.lan` and leases of 1200 s (maximum 2400 s). Both crew PCs run `dhclient eth0`.

Check on crew1: `ip -br a; ip route`

## Mission 3: routing and failover
*Files: `hub.startup`, `labgw.startup`, `radio.startup`*

hub and labgw each have two routes to the far network: fibre with metric 10, radio with
metric 100. labgw has two default routes the same way. radio routes to both station networks
and has a default route to hub, so replies to headquarters also survive a fibre cut.

To cut the fibre, run `ip link set eth1 down` on hub and `ip link set eth0 down` on labgw.
On crew1, `traceroute -n -T -p 80 10.20.2.10` then goes through 172.16.1.2 and 172.16.2.2.

Bringing the links up does not restore the static routes, because Linux removed them. Re-add:

    hub:    ip route add 10.20.2.0/24 via 172.16.0.2 metric 10
    labgw:  ip route add 10.20.1.0/24 via 172.16.0.1 metric 10
    labgw:  ip route add default via 172.16.0.1 metric 10

## Mission 4: DNS
*Files: `dns/etc/bind/named.conf.local`, `dns/etc/bind/db.station.lan`*

dns is authoritative for `station.lan`, with A records for hub, labgw, data and dns.

Check on crew1: `dig +short data.station.lan @10.20.2.53` returns 10.20.2.10

## Mission 5: NAT and port forwarding
*Files: `hub.startup`, `data.startup`*

hub masquerades 10.20.0.0/16 leaving eth3 and forwards TCP 80 on 203.0.113.2 to data, where
Apache serves the status page. isp and hq have no routes to the private networks.

Check on hq: `links http://203.0.113.2` shows the page; `ping 10.20.2.10` fails.

## Mission 6: firewall
*File: `labgw.startup`*

Three FORWARD rules accept HTTP to data and DNS (UDP and TCP) to dns, then one drops all other
crew traffic to the lab. An INPUT rule also blocks the crew from labgw's lab address. The rules
match addresses, not interfaces, so they hold on fibre and radio.

Check on crew1: `links http://10.20.2.10` works; `ping 10.20.2.10` gets no reply.

## Bonus: OSPF
*Folder: `bonus/` (run `kathara lstart` inside it)*

OSPF replaces the static routes between hub, radio and labgw. The fibre costs 10 and each radio
hop 50. hub advertises the default route. With only hub's end cut, expect labgw and radio to
need up to the 40 s dead timer to switch.

## Testing status
Missions 1 to 6 were checked in a Linux network simulation, not in Kathara, with a Python web
server in place of Apache. The Docker image, service startup lines and OSPF bonus are untested.
