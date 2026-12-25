#!/bin/bash
# Admin: SSH-ключи и inventory. Запуск от ans_admin: bash ssh.sh
set -e

[ "$(whoami)" = "ans_admin" ] || { echo "Сначала: su - ans_admin"; exit 1; }

HOSTS="srv1.aa.exam srv2.aa.exam srv3.aa.exam"

# ключ создаётся один раз
[ -f ~/.ssh/id_ed25519 ] || ssh-keygen -t ed25519 -N "" -f ~/.ssh/id_ed25519

for h in $HOSTS; do
    echo "=== $h: введи пароль ssh_user ==="
    ssh-copy-id -o StrictHostKeyChecking=accept-new ssh_user@$h
done

echo "=== Вход без пароля ==="
for h in $HOSTS; do
    ssh -o BatchMode=yes ssh_user@$h hostname
done

mkdir -p ~/ansible
cd ~/ansible

cat > hosts <<'INV'
[main_srv]
srv1.aa.exam

[main_srv:children]
child_srv

[child_srv]
srv2.aa.exam

[dmz_srv]
srv3.aa.exam

[all:vars]
ansible_user=ssh_user
INV

cat > ansible.cfg <<'CFG'
[defaults]
inventory = hosts
CFG

ansible-inventory --graph
for g in all main_srv child_srv dmz_srv; do
    echo "=== $g ==="
    ansible $g -m ping
done
