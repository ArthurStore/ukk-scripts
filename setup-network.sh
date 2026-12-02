#!/bin/bash
# --- UKK-Scripts Interactive Network & DNS Config ---

# Warna
CYAN='\033[0;36m'
GREEN='\033[0;32m'
NC='\033[0m'

echo -e "${CYAN}------------------------------------------${NC}"
echo -e "${CYAN}   SETUP INTERAKTIF IP STATIC & DNS      ${NC}"
echo -e "${CYAN}------------------------------------------${NC}"

# 1. Input Data Secara Interaktif
read -p "[ ? ] Masukkan Nama Interface (contoh: eth0 / ens33): " IFACE
read -p "[ ? ] Masukkan IP Static (contoh: 10.209.10.70): " STATIC_IP
read -p "[ ? ] Masukkan Netmask (contoh: 255.255.255.0): " NETMASK
read -p "[ ? ] Masukkan Gateway (contoh: 10.209.10.1): " GATEWAY

# Ekstrak data untuk Reverse DNS
IP_OCTETS=(${STATIC_IP//./ })
REVERSE_ZONE="${IP_OCTETS[2]}.${IP_OCTETS[1]}.${IP_OCTETS[0]}.in-addr.arpa"
LAST_OCTET=${IP_OCTETS[3]}

echo -e "\n${CYAN}[ 1/3 ] Mengatur IP Static pada $IFACE...${NC}"
cat <<EOF > /etc/network/interfaces
auto lo
iface lo inet loopback

auto $IFACE
iface $IFACE inet static
    address $STATIC_IP
    netmask $NETMASK
    gateway $GATEWAY
EOF

echo -e "${CYAN}[ 2/3 ] Konfigurasi DNS Server + Forwarders...${NC}"
# Ensure packages are up-to-date before installation
apt update && apt install bind9 bind9utils dnsutils -y

# Konfigurasi Options (FORWARDERS UNTUK INTERNET)
cat <<EOF > /etc/bind/named.conf.options
options {
        directory "/var/cache/bind";

        forwarders {
                8.8.8.8;
                8.8.4.4;
        };

        dnssec-validation auto;
        listen-on-v6 { any; };
};
EOF

# Konfigurasi Zone
cat <<EOF > /etc/bind/named.conf.local
zone "gerald.net" { type master; file "/etc/bind/db.gerald"; };
zone "$REVERSE_ZONE" { type master; file "/etc/bind/db.ip"; };
EOF

# Membuat file Forward Zone
cat <<EOF > /etc/bind/db.gerald
\$TTL    604800
@ IN SOA gerald.net. root.gerald.net. ( 2 604800 86400 2419200 604800 )
@ IN NS gerald.net.
@ IN A $STATIC_IP
www IN A $STATIC_IP
EOF

# Membuat file Reverse Zone
cat <<EOF > /etc/bind/db.ip
\$TTL    604800
@ IN SOA gerald.net. root.gerald.net. ( 1 604800 86400 2419200 604800 )
@ IN NS gerald.net.
$LAST_OCTET IN PTR gerald.net.
$LAST_OCTET IN PTR www.gerald.net.
EOF

echo -e "${CYAN}[ 3/3 ] Menerapkan Konfigurasi & Restart Service...${NC}"
# Set DNS local
echo -e "search gerald.net\nnameserver $STATIC_IP" > /etc/resolv.conf

# Restart Layanan
systemctl restart bind9
systemctl restart networking

echo -e "\n${GREEN}=========================================="
echo -e "         KONFIGURASI SELESAI              "
echo -e "==========================================${NC}"
echo -e "IP Address   : $STATIC_IP"
echo -e "DNS Forwarder: 8.8.8.8 (Google)"
echo -e "Domain       : gerald.net"
echo -e "------------------------------------------"
echo -e "Cek lokal    : nslookup gerald.net"
echo -e "Cek internet : nslookup google.com"
echo -e "=========================================="