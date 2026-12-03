#!/bin/sh
# ramboot.sh: DSM's synoboot on a network boot (written by Arc)
# redpill's RAM disk is the only block device registered as "synoboot": a
# stick or a SATA boot disk is an sd disk that udev names synoboot (on 5.10
# SATA with no /sys/block/synoboot at all)
ramboot() { grep -qE '^ *[0-9]+ synoboot$' /proc/devices 2>/dev/null; }
U=/tmpRoot/usr/lib/systemd/system
case "${1}" in
early)
  rm -f /synoboot.img
  ;;
late)
  [ -d /tmpRoot/usr ] || exit 0
  if ! ramboot; then
    rm -f "${U}/arc-ramboot.service" "${U}/multi-user.target.wants/arc-ramboot.service" /tmpRoot/usr/arc/ramboot-save.sh
    rm -rf /tmpRoot/usr/arc/synoboot2 /tmpRoot/usr/arc/synoboot2.new /tmpRoot/usr/arc/synoboot2.old
    exit 0
  fi
  echo "Installing ramboot - synoboot is RAM: arc-ramboot.service keeps synoboot2 in /usr/arc/synoboot2"
  mkdir -p /tmpRoot/usr/arc "${U}/multi-user.target.wants"
  cat >/tmpRoot/usr/arc/ramboot-save.sh <<'EOS'
#!/bin/sh
# ramboot-save.sh start|stop (arc-ramboot.service, written by Arc)
# Network boot: synoboot is a RAM disk and lost at every reboot. Keeps a
# copy of synoboot2 in /usr/arc/synoboot2, which the loader puts back
# before it builds: at stop always (an update writes synoboot2, then
# reboots), at start only when there is no copy yet. The first start after
# the install also gives synoboot2 the 32-byte machine key DSM's installer
# writes there, if it has none: the one the installer wrote was in RAM.
D=/usr/arc/synoboot2
M=/run/arc-ramboot
F=/proc/sys/kernel/syno_install_flag
[ -b /dev/synoboot2 ] && grep -qE '^ *[0-9]+ synoboot$' /proc/devices || exit 0
[ "${1}" = "start" ] && [ -f "${D}/zImage" ] && [ -f "${D}/machine.key" ] && exit 0
mkdir -p "${M}"
# DSM's kernel refuses to mount synoboot unless the install flag is set.
# DSM's own services (synoencvolume, synolicensemigr, ...) mount it for a
# moment at start: retried while it is busy.
N=0
while :; do
  OLD="$(cat "${F}" 2>/dev/null)"
  echo 1 >"${F}"
  mount /dev/synoboot2 "${M}" 2>/dev/null
  RET=$?
  echo "${OLD:-0}" >"${F}"
  [ ${RET} -eq 0 ] && break
  N=$((N + 1))
  [ ${N} -ge 20 ] && { echo "ramboot: cannot mount synoboot2"; exit 1; }
  sleep 2
done
if [ ! -f "${M}/machine.key" ]; then
  if [ -f "${D}/machine.key" ]; then
    cp -p "${D}/machine.key" "${M}/machine.key"
  else
    head -c 32 /dev/urandom >"${M}/machine.key" && chmod 644 "${M}/machine.key"
  fi
fi
rm -rf "${D}.new" && mkdir -p "${D}.new"
for f in "${M}"/*; do
  [ -f "${f}" ] && cp -p "${f}" "${D}.new/"
done
umount "${M}"
if [ -f "${D}.new/zImage" ] && [ -f "${D}.new/rd.gz" ]; then
  rm -rf "${D}.old"
  [ -d "${D}" ] && mv "${D}" "${D}.old"
  mv "${D}.new" "${D}" && rm -rf "${D}.old"
  sync
  echo "ramboot: synoboot2 saved to ${D}"
else
  rm -rf "${D}.new"
  echo "ramboot: synoboot2 has no zImage/rd.gz; the copy in ${D} is kept"
fi
EOS
  chmod 755 /tmpRoot/usr/arc/ramboot-save.sh
  cat >"${U}/arc-ramboot.service" <<'EOS'
[Unit]
Description=Arc: keep the RAM synoboot2 of a network boot on the system partition
After=local-fs.target

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/usr/arc/ramboot-save.sh start
ExecStop=/usr/arc/ramboot-save.sh stop
TimeoutStopSec=60

[Install]
WantedBy=multi-user.target
EOS
  ln -sf ../arc-ramboot.service "${U}/multi-user.target.wants/arc-ramboot.service"
  ;;
esac
exit 0
