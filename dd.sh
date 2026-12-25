#!/bin/bash
# DNS на RTR, домен aa.exam. Запуск от root: bash dns.sh
set -e

CONF=/etc/named.conf
ZONE=/var/named/aa.exam
EXT=ens18                 # внешний (внутренний ens19 = 192.168.10.1)

rpm -q bind bind-utils || dnf install -y bind bind-utils
[ -f $CONF.bak ] || cp $CONF $CONF.bak

# заменить строку в options, а если её нет, то добавить
set_opt() {
    if grep -qE "^[[:space:]]*$1[[:space:]]" $CONF; then
        sed -i -E "s|^([[:space:]]*)$1[[:space:]].*|\1$1 $2|" $CONF
    else
        sed -i "/^options/a\    $1 $2" $CONF
    fi
}

set_opt "listen-on port 53" "{ any; };"
set_opt "allow-query"       "{ localhost; 192.168.10.0/24; };"
set_opt "recursion"         "yes;"
set_opt "forwarders"        "{ 77.88.8.8; 8.8.8.8; };"
set_opt "dnssec-validation" "no;"

# убрать обратную зону из вики, если её файла нет
[ -f /var/named/172.db ] || sed -i '/^zone "16.172.in-addr.arpa"/,/^};/d' $CONF

# наша зона (старый блок заменяется, дублей не будет)
sed -i '/^zone "aa.exam"/,/^};/d' $CONF
cat >> $CONF <<'BLOCK'
zone "aa.exam" IN {
    type master;
    file "aa.exam";
};
BLOCK

cat > $ZONE <<'RECORDS'
$TTL 1D
@      IN SOA rtr.aa.exam. root.aa.exam. ( 2026122501 1D 1H 1W 3H )
@      IN NS  rtr.aa.exam.
rtr    IN A   192.168.10.1
admin  IN A   192.168.10.10
srv1   IN A   192.168.10.11
srv2   IN A   192.168.10.12
srv3   IN A   192.168.10.13
RECORDS
chown named:named $ZONE

named-checkconf -z

if systemctl is-active -q firewalld; then
    firewall-cmd --permanent --add-service=dns
    firewall-cmd --reload
fi

systemctl enable named
systemctl restart named

echo "=== Проверка DNS ==="
for h in rtr admin srv1 srv2 srv3; do nslookup $h.aa.exam 192.168.10.1; done
nslookup ya.ru 192.168.10.1

# RTR переходит на свой DNS
CON=$(nmcli -g GENERAL.CONNECTION device show $EXT)
nmcli con mod "$CON" ipv4.dns 127.0.0.1 ipv4.ignore-auto-dns yes
nmcli con up "$CON"
cat /etc/resolv.conf
echo "DNS настроен"
