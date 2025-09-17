#!/bin/bash
#1) Přidejte další tři pevné disky o kapacitě alespoň 200MB. Z těchto disků vytvořte v systému RAID který bude odolný proti výpadku dvou disků. Na RAID vytvořte jeden oddíl a naformátujte ho souborovým systémem ext4. Tento souborový systém připojte jako složku /home. Nakonfigurujte systém tak, aby připojení diskového pole proběhlo vždy po startu systému, pro identifikaci raidu použijte UUID.
#Řešení:
#Vytvoření RAIDu a napojení na /home
mdadm --create /dev/md0 --level=1 --devices=3 /dev/sdb /dev/sdc /dev/sdd
mount /dev/md0 /mnt
mv /home/* /mnt
umount /mnt
mount /dev/md0

#Konfigurace fstab a mdadm.conf
#Pro zjištění UUID:
blkid | grep md

echo "UUID=3ef47776-4199-477b-8e91-31e8e24136b6  /home          ext4     defaults,usrquota,grpquota      0       2" >> /etc/fstab
echo "ARRAY /dev/md0 metadata=1.2 UUID=53f81979:cebf714d:df2ebf02:2c24106c" >> /etc/mdadm/mdadm.conf


#2) Vytvořte spustitelný skript v jazyce bash, který do systému přidá definovaný počet uživatelských účtů ve tvaru uz001 až uz###, kde ### bude číslo zadané jako parametr skriptu. Zařiďte, aby číslo nemohlo přesáhnout 3 cifry. Interpret pro všechny uživatele bude /bin/bash a uživatelům se vytvoří domovský adresář ve složce /home. Uživatelé budou mít prázdné heslo a budou nuceni si ho po prvním přihlášení změnit. Každému uživateli se při vytvoření účtu vytvoří v domovské složce soubor READ_ME.txt . Všem uživatelů definujte diskové kvóty.
#Řešení:
#Tvorba vzorového uživatele.
useradd -m -s /bin/bash -p "" bezny_uzivatel
service quota start                        
quotacheck /dev/md0                    
quotaon /dev/md0                           
edquota bezny_uzivatel

#Skript vytvoří uživatele podle s kvótami podle vzoru.
n=$1

if [ $n -gt 999 ];then
echo Pocet uživatelů musí být méně než 1000.
else
for (( i=1; i<=$n; i++ )); do
if [ $i -gt 99 ]; then
useradd -m -s /bin/bash -p "" "user$i"
passwd -e user$i
edquota -p bezny_uzivatel user$i
elif [ $i -gt 9 ]; then
useradd -m -s /bin/bash -p "" "user0$i"
passwd -e user0$i
edquota -p bezny_uzivatel user0$i
else
useradd -m -s /bin/bash -p "" "user00$i"
passwd -e user00$i
edquota -p bezny_uzivatel user00$i
fi
done
fi


#3) V kořenovém adresáři vytvořte složku /projekty. V systému vytvořte skupinu projekty a přidejte do ní deset uživatelů. Složka /projekty bude umožňovat přístup (rwx) jen uživatelům patřícím do skupiny projekty. Pokud některý z uživatelů vytvoří v této složce soubor, tento bude automaticky patřit skupině projekty a nikoli domovské skupině uživatele, který ho vytvořil.
mkdir /projekty
groupeadd projekty
chown root:projekty /projekty
chmod g+rws
chmod o-rwx
for (( i=10; i<=20; i++ ));do
usermod -aG projekty user0$i

#4) Nainstalujte webový server Apache2 s podporou PHP, https.
Řešení:
apt install apache2
apt install libapache2-mod-php
a2enmod php
a2enmod ssl
a2ensite default ssl


#5) Vytvořte skript, který nastaví firewall systému tak, aby defaultní politika pro INPUT a OUTPUT na všech rozhraních byla DROP.

#Povolte do systému přístup (INPUT, OUTPUT) pro službu SSH (port 22 tcp)a NFS (port 2049 tcp,udp) pouze prostřednictvím rozhraní „Host-only network“.
#Povolte přístup (INPUT, OUTPUT) na http a https ze všech rozhraní a IP adres.
#Povolte provoz ICMP (INPUT, OUTPUT) na všech rozhraních.
#Na rozhraní připojeném k síti NAT nakonfigurujte překlad síťových adres (source nat).
#Funkčnost firewallu demonstrujte.
#Vytvořte jednotku pro systemd, které zavede pravidla firewalu, vždy po startu systému.

#Řešení:

iptables -F
#Nastavení defaultní politiky na DROP
iptables -P INPUT DROP
iptables -P OUTPUT DROP

#Povolení SSH na rozhraní enp0s8 a http a https na všech rozhraních
iptables -A OUTPUT -o enp0s8 -p tcp --sport 22 -j ACCEPT
iptables -A INPUT -i enp0s8 -p tcp --dport 22 -j ACCEPT
iptables -A INPUT -p tcp --dport 80 -j ACCEPT
iptables -A OUTPUT -p tcp --sport 80 -j ACCEPT
iptables -A INPUT -p tcp --dport 443 -j ACCEPT
iptables -A OUTPUT -p tcp --sport 443 -j ACCEPT

#Povolení NFS na enp0s9
iptables -A OUTPUT -o enp0s9 -p tcp --dport 2049 -j ACCEPT
iptables -A OUTPUT -o enp0s9 -p udp --dport 2049 -j ACCEPT
iptables -A OUTPUT -o enp0s9 -p tcp --sport 2049 -j ACCEPT
iptables -A OUTPUT -o enp0s9 -p udp --sport 2049 -j ACCEPT
iptables -A INPUT -i enp0s9 -p tcp --dport 2049 -j ACCEPT
iptables -A INPUT -i enp0s9 -p udp --dport 2049 -j ACCEPT
iptables -A INPUT  -p icmp -j ACCEPT
iptables -A OUTPUT -p icmp -j ACCEPT

#Konfigurace NAT
iptables -t nat -A POSTROUTING -o enp0s3 -j MASQUERADE
echo 1 > /proc/sys/net/ipv4/ip_forward

#Povolíme forwardování z host-only sítě ven přes NAT
iptables -A FORWARD -i enp0s9 -o enp0s3 -j ACCEPT
iptables -A FORWARD -i enp0s3 -o enp0s9 -m state --state ESTABLISHED,RELATED -j ACCEPT

#Povolíme DHCP (UDP 67 pro server, UDP 68 pro klienty)
iptables -A INPUT -i enp0s9 -p udp --dport 67 -j ACCEPT
iptables -A OUTPUT -o enp0s9 -p udp --sport 67 -j ACCEPT
iptables -A INPUT -i enp0s9 -p udp --dport 68 -j ACCEPT
iptables -A OUTPUT -o enp0s9 -p udp --sport 68 -j ACCEPT

#6) Nainstalujte server DHCP a nakonfigurujte ho tak, aby v síti Host only network dynamicky přiřazoval 100 ipv4 adres. Spolu s IP adresou předávejte klientským počítačům také všechna potřebná nastavení pro jejich práci v síti.

#Řešení:
apt install isc-dhcp-server

#Konfigurační soubor /etc/default/isc-dhcp-server
# INTERFACESv4="enp0s9"

#Konfigurační soubor /etc/dhcp/dhcp.conf
#subnet 192.168.62.0 netmask 255.255.255.0 {
#  range 192.168.62.100 192.168.62.200;
#  option broadcast-address 192.168.62.255;
#  option routers 192.168.62.1;
#
#}


#7) Nainstalujte server NFS a vyexportujte složku /var/www/html pro všechny počítače v síti „Host-only network“. Správnou funkci demonstrujte.

#Řešení
apt install nfs-kernel-server

#Konfigurační soubor /etc/exports
#/var/www/html      192.168.62.0/24 (rw,sync,no_subtree_check,no_root_squash)
