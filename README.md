# Station Borealis: reference solution

Twelve devices form a polar research station: an STP switch triangle for the crew, a science lab
reachable over fibre with a radio backup, DHCP and DNS, and a satellite link to headquarters
with NAT, port forwarding and a firewall around the lab.

## Run
    docker build -t telkom_labor -f telkom_labor.dockerfile .
    kathara lstart
    kathara connect crew1      # any device name
    kathara lclean             # stop

Wait about a minute for STP and DHCP. If a crew PC has no address, run `dhclient eth0` on it.

## Files
- `lab.conf`, `*.startup`: topology and device configuration
- `hub/etc/kea/`: DHCP server
- `dns/etc/bind/`: the `station.lan` zone
- `bonus/`: complete OSPF variant (run `kathara lstart` inside it)

## Check
| On | Command | Expected |
|---|---|---|
| sw2 | `bridge link show` | eth0 blocking |
| crew1 | `ip -br a; ip route` | address .100 to .150, gateway 10.20.1.1 |
| crew1 | `dig +short data.station.lan @10.20.2.53` | 10.20.2.10 |
| crew1 | `links http://data.station.lan` | status page |
| crew1 | `ping -c2 10.20.2.10` | no reply (firewall) |
| crew1 | `ping -c2 198.51.100.10` | replies (NAT) |
| hq | `links http://203.0.113.2` | status page (port forward) |
| hq | `ping -c2 10.20.2.10` | unreachable |

## Report answers
**STP.** Bridge priorities are set so the result is the same on every start: sw3 (4096) is root,
as it is next to the gateway. sw1 (8192) and sw2 (32768) each reach the root directly. On the
sw1-sw2 link sw1 has the better bridge ID, so sw2's eth0 is blocked.

**Failover.** Cut: `ip link set eth1 down` on hub and `ip link set eth0 down` on labgw.
`traceroute -n -T -p 80 10.20.2.10` from crew1 then goes 10.20.1.1, 172.16.1.2, 172.16.2.2,
10.20.2.10.

Bringing the links up restores the connected subnet but not the static routes, which Linux
removed when the interface went down. Traffic stays on the radio until you run:

    hub:    ip route add 10.20.2.0/24 via 172.16.0.2 metric 10
    labgw:  ip route add 10.20.1.0/24 via 172.16.0.1 metric 10
    labgw:  ip route add default via 172.16.0.1 metric 10

**A problem we hit.** With the fibre cut, hq could no longer open the status page although the
crew could. The request reached data, but the reply to 198.51.100.10 died on radio, which only
knew the station subnets. A default route on radio towards hub fixed it.

## Testing
The static solution was checked in Linux network namespaces, not in Kathara: STP, DHCP, DNS,
firewall, NAT, port forwarding, failover and restore. A small Python web server stood in for
Apache. The Docker image, the service startup lines and the OSPF bonus are untested.

## Bonus notes
OSPF costs make the fibre (10) preferred over the radio (50 per hop). If only hub's end is
taken down, expect hub to switch at once and labgw and radio to wait for the 40 s dead timer.
This is the expected behaviour, not a measurement: time it and compare with static routes,
where labgw keeps sending into the dead fibre indefinitely.
