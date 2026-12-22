#!/bin/sh
# Adds Claude's deploy key (public key only) to root's authorized_keys.
mkdir -p /root/.ssh
chmod 700 /root/.ssh
grep -qxF 'ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFz0WXt8YV+QtLo4ny6s5gwVWXoEkzy5qYK8XKXWcgGA gravelstats-deploy' /root/.ssh/authorized_keys 2>/dev/null || echo 'ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFz0WXt8YV+QtLo4ny6s5gwVWXoEkzy5qYK8XKXWcgGA gravelstats-deploy' >> /root/.ssh/authorized_keys
chmod 600 /root/.ssh/authorized_keys
command -v restorecon >/dev/null 2>&1 && restorecon -R /root/.ssh
echo
echo '*** KEY-INSTALLED-OK: tell Claude key lag gayi ***'
