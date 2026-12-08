#!/usr/bin/env bash
# Formats and mounts only the fresh data disk this stack attaches; refuses
# any disk with a signature.
set -euo pipefail
device=/dev/disk/by-id/google-mornadb-data
mountpoint=/mnt/disks/mornadb
install -d -m 0755 /var/lib/mornadb-bootstrap
rm -f /var/lib/mornadb-bootstrap/ready
for _ in $(seq 1 60); do
  [[ -b "$device" ]] && break
  sleep 2
done
[[ -b "$device" ]] || { echo 'Dedicated data disk missing'; exit 1; }
filesystem=$(blkid -s TYPE -o value "$device" || true)
if [[ -z "$filesystem" ]]; then
  # Refuse partition tables or any existing signatures. No force-format option.
  [[ -z "$(wipefs --noheadings --output TYPE "$device")" ]] || { echo 'Disk has an existing signature'; exit 1; }
  mkfs.ext4 -L mornadb-data "$device"
elif [[ "$filesystem" != ext4 ]]; then
  echo "Refusing unexpected filesystem: $filesystem"
  exit 1
fi
uuid=$(blkid -s UUID -o value "$device")
[[ -n "$uuid" ]]
install -d -m 0755 "$mountpoint"
if mountpoint -q "$mountpoint"; then
  [[ "$(findmnt -n -o UUID --target "$mountpoint")" == "$uuid" ]] || { echo 'Wrong disk mounted'; exit 1; }
else
  [[ -z "$(find "$mountpoint" -mindepth 1 -maxdepth 1 -print -quit)" ]] || { echo 'Mount directory contains files'; exit 1; }
  mount -U "$uuid" "$mountpoint"
fi
entry="UUID=$uuid $mountpoint ext4 defaults,nofail 0 2"
if ! grep -Fxq "$entry" /etc/fstab; then
  if awk -v m="$mountpoint" '$1 !~ /^#/ && $2 == m {found=1} END {exit !found}' /etc/fstab; then
    echo 'Conflicting fstab entry; manual review required'; exit 1
  fi
  printf '%s\n' "$entry" >> /etc/fstab
fi
systemctl daemon-reload
touch /var/lib/mornadb-bootstrap/ready
echo 'Disk ready. Transfer the verified binary package through IAP and run setup.'
