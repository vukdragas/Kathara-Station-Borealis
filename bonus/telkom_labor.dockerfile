FROM kathara/frr
RUN apt-get update && apt-get install -y kea-dhcp4-server apache2 bind9 bind9-utils && \
    setcap "cap_net_bind_service,cap_net_raw=+ep" /usr/sbin/kea-dhcp4
