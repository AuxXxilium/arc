#!/usr/bin/env bash
#
# Copyright (C) 2026 AuxXxilium <https://github.com/AuxXxilium>
#
# This is free software, licensed under the MIT License.
# See /LICENSE for more information.
#

###############################################################################
# Initialize environment
[[ -z "${ARC_PATH}" || ! -d "${ARC_PATH}/include" ]] && ARC_PATH="$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd)"

. "${ARC_PATH}/include/functions.sh"

# VMware time sync
if type vmware-toolbox-cmd >/dev/null 2>&1; then
  if [ "Disabled" = "$(vmware-toolbox-cmd timesync status 2>/dev/null)" ]; then
    vmware-toolbox-cmd timesync enable >/dev/null 2>&1 || true
  fi
  if [ "Enabled" = "$(vmware-toolbox-cmd timesync status 2>/dev/null)" ]; then
    vmware-toolbox-cmd timesync disable >/dev/null 2>&1 || true
  fi
fi

# Get Loader Disk Bus
[ -z "${LOADER_DISK}" ] && die "Loader Disk not found!"
checkBootLoader || die "The loader is corrupted, please rewrite it!"
arc_mode || die "No bootmode found!"

if [ -f "${USER_CONFIG_FILE}" ]; then
  case "$(readConfigKey "kernel" "${USER_CONFIG_FILE}")" in
  custom|full|upstreamed) writeConfigKey "kernel" "legacy" "${USER_CONFIG_FILE}" ;;
  esac
fi

[ -f "${HOME}/.initialized" ] && arc.sh && exit 0 || true

BUS=$(getBus "${LOADER_DISK}")
EFI=$([ -d /sys/firmware/efi ] && echo 1 || echo 0)

# Print Title centralized
clear
COLUMNS=$(ttysize 2>/dev/null | awk '{print $1}')
COLUMNS=${COLUMNS:-120}
BANNER="$(figlet -c -w "${COLUMNS}" "Arc Loader")"
TITLE="Version:"
TITLE+=" ${ARC_VERSION} (${ARC_BUILD})"
echo -e "\033[1;30m$(printf '%*s' ${COLUMNS} '')\033[0m"
echo -e "\033[1;30m$(printf '%*s' ${COLUMNS} '')\033[A\033[0m"
echo -e "\033[1;34m${BANNER}\033[0m"
echo -e "\033[1;37m$(printf '%*s' $(((${#TITLE} + ${COLUMNS}) / 2)) "${TITLE}")\033[0m"
TITLE="Boot:"
[ "${EFI}" = "1" ] && TITLE+=" UEFI" || TITLE+=" BIOS"
TITLE+=" | Device: ${BUS} | Mode: ${ARC_MODE}"
echo -e "\033[1;37m$(printf '%*s' $(((${#TITLE} + ${COLUMNS}) / 2)) "${TITLE}")\033[0m"

# Check for Config File
if [ ! -f "${USER_CONFIG_FILE}" ]; then
  touch "${USER_CONFIG_FILE}"
fi
initConfigKey "addons" "{}" "${USER_CONFIG_FILE}"
initConfigKey "arc" "{}" "${USER_CONFIG_FILE}"
initConfigKey "arc.backup" "false" "${USER_CONFIG_FILE}"
initConfigKey "arc.builddone" "false" "${USER_CONFIG_FILE}"
initConfigKey "arc.confdone" "false" "${USER_CONFIG_FILE}"
initConfigKey "arc.consoleblank" "600" "${USER_CONFIG_FILE}"
initConfigKey "arc.dev" "false" "${USER_CONFIG_FILE}"
initConfigKey "arc.discordnotify" "false" "${USER_CONFIG_FILE}"
initConfigKey "arc.accesstoken" "" "${USER_CONFIG_FILE}"
initConfigKey "arc.offline" "false" "${USER_CONFIG_FILE}"
initConfigKey "arc.msifix" "false" "${USER_CONFIG_FILE}"
initConfigKey "arc.patch" "false" "${USER_CONFIG_FILE}"
initConfigKey "arc.remoteassistance" "" "${USER_CONFIG_FILE}"
initConfigKey "arc.userid" "" "${USER_CONFIG_FILE}"
initConfigKey "arc.version" "${ARC_VERSION}" "${USER_CONFIG_FILE}"
initConfigKey "arc.webhooknotify" "false" "${USER_CONFIG_FILE}"
initConfigKey "arc.webhookurl" "" "${USER_CONFIG_FILE}"
initConfigKey "bootscreen" "{}" "${USER_CONFIG_FILE}"
initConfigKey "bootscreen.dsminfo" "true" "${USER_CONFIG_FILE}"
initConfigKey "bootscreen.systeminfo" "true" "${USER_CONFIG_FILE}"
initConfigKey "bootscreen.diskinfo" "false" "${USER_CONFIG_FILE}"
initConfigKey "bootscreen.accesstokeninfo" "false" "${USER_CONFIG_FILE}"
initConfigKey "bootscreen.dsmlogo" "true" "${USER_CONFIG_FILE}"
initConfigKey "bootipwait" "60" "${USER_CONFIG_FILE}"
initConfigKey "device" "{}" "${USER_CONFIG_FILE}"
initConfigKey "directboot" "false" "${USER_CONFIG_FILE}"
initConfigKey "dsmfullver" "" "${USER_CONFIG_FILE}"
initConfigKey "emmcboot" "false" "${USER_CONFIG_FILE}"
initConfigKey "fancontrol" "false" "${USER_CONFIG_FILE}"
initConfigKey "governor" "performance" "${USER_CONFIG_FILE}"
initConfigKey "iommupt" "false" "${USER_CONFIG_FILE}"
initConfigKey "kernel" "official" "${USER_CONFIG_FILE}"
initConfigKey "kernelload" "power" "${USER_CONFIG_FILE}"
initConfigKey "kernelpanic" "5" "${USER_CONFIG_FILE}"
initConfigKey "odp" "false" "${USER_CONFIG_FILE}"
initConfigKey "pathash" "" "${USER_CONFIG_FILE}"
initConfigKey "paturl" "" "${USER_CONFIG_FILE}"
initConfigKey "sn" "" "${USER_CONFIG_FILE}"
initConfigKey "cmdline" "{}" "${USER_CONFIG_FILE}"
initConfigKey "keymap" "" "${USER_CONFIG_FILE}"
initConfigKey "layout" "" "${USER_CONFIG_FILE}"
initConfigKey "lkm" "prod" "${USER_CONFIG_FILE}"
initConfigKey "modblacklist" "evbug,cdc_ether" "${USER_CONFIG_FILE}"
initConfigKey "modulesunload" "false" "${USER_CONFIG_FILE}"
# Every module of the package goes into the build now (include/modules.sh,
# installModules); the saved selection is gone. A selection without any GPU
# driver (GPU modules deselected, or only the loaded ones kept on a machine
# without one) becomes the GPU switch, so that build stays as it was.
if [ -n "$(readConfigMap "modules" "${USER_CONFIG_FILE}" 2>/dev/null)" ]; then
  if [ -z "$(readConfigKey "nogpumodules" "${USER_CONFIG_FILE}")" ] &&
    ! readConfigMap "modules" "${USER_CONFIG_FILE}" | grep -qE '^(update/)?(i915|xe|amdgpu|radeon|nouveau|nvidia|ast|mgag200)[:[:space:]]'; then
    writeConfigKey "nogpumodules" "true" "${USER_CONFIG_FILE}"
  fi
fi
deleteConfigKey "modules" "${USER_CONFIG_FILE}"
# eudev copies every module of the pack to DSM now; a modulelist uploaded for
# the old per-module copy has nothing left to choose.
rm -f "${USER_UP_PATH}/modulelist" 2>/dev/null || true
initConfigKey "nogpumodules" "false" "${USER_CONFIG_FILE}"
initConfigKey "model" "" "${USER_CONFIG_FILE}"
initConfigKey "network" "{}" "${USER_CONFIG_FILE}"
initConfigKey "platform" "" "${USER_CONFIG_FILE}"
initConfigKey "productver" "" "${USER_CONFIG_FILE}"
initConfigKey "buildnum" "" "${USER_CONFIG_FILE}"
initConfigKey "smallnum" "" "${USER_CONFIG_FILE}"
initConfigKey "sortnetif" "" "${USER_CONFIG_FILE}"
initConfigKey "ramdisk-hash" "" "${USER_CONFIG_FILE}"
initConfigKey "rd-compressed" "false" "${USER_CONFIG_FILE}"
initConfigKey "satadom" "2" "${USER_CONFIG_FILE}"
initConfigKey "synoinfo" "{}" "${USER_CONFIG_FILE}"
initConfigKey "time" "{}" "${USER_CONFIG_FILE}"
initConfigKey "usbmount" "false" "${USER_CONFIG_FILE}"
initConfigKey "zimage-hash" "" "${USER_CONFIG_FILE}"

# The NIC order's pinned MACs used to be the sortnetif addon's value. The addon
# is a system addon now, so it is no longer in the addons map, and the next
# confirm of the addon checklist would drop the value with it.
if readConfigMap "addons" "${USER_CONFIG_FILE}" | grep -q "^sortnetif:"; then
  [ -z "$(readConfigKey "sortnetif" "${USER_CONFIG_FILE}")" ] &&
    writeConfigKey "sortnetif" "$(readConfigKey "addons.sortnetif" "${USER_CONFIG_FILE}")" "${USER_CONFIG_FILE}"
  deleteConfigKey "addons.sortnetif" "${USER_CONFIG_FILE}"
fi
# netfix is gone; drop its switch.
deleteConfigKey "arc.netfix" "${USER_CONFIG_FILE}"
# notification is a system addon, which took over notify and updatenotify:
# none of the three is the user's to choose any more.
deleteConfigKey "addons.notification" "${USER_CONFIG_FILE}"
deleteConfigKey "addons.notify" "${USER_CONFIG_FILE}"
deleteConfigKey "addons.updatenotify" "${USER_CONFIG_FILE}"

# Sort network interfaces: bus order, pinned MACs first. Always, so a port is
# the same ethN in the loader and in DSM, which boot.sh gives the same order.
if [ ! -f "/.dockerenv" ]; then
  _sort_netif "$(readConfigKey "sortnetif" "${USER_CONFIG_FILE}")"
fi

# Read/Write IP/Mac to config
ETHX="$(find /sys/class/net/ -mindepth 1 -maxdepth 1 -name 'eth*' -exec basename {} \; | sort -V)"
ETHN=0
for N in ${ETHX}; do
  MACR="$(_netif_mac "${N}")"
  [ "${N:0:3}" = "eth" ] && ethtool -s "${N}" wol g 2>/dev/null || true
  initConfigKey "${N}" "${MACR}" "${USER_CONFIG_FILE}"
  ETHN=$((ETHN + 1))
done

# Static addresses, by MAC: dhcpcd applies them in place of a lease. Done
# through dhcpcd rather than with ip, as dhcpcd puts a lease address that
# disappears back.
STATICIF="$(_static_dhcpcd)"
if [ -n "${STATICIF}" ]; then
  _dhcpcd_reload ${STATICIF}
  sleep 1
fi

echo

# Bus Check
BUSLIST="usb sata sas scsi nvme mmc ide virtio vmbus xen docker"
if [ "${BUS}" = "usb" ]; then
  VID="0x$(udevadm info --query property --name "${LOADER_DISK}" 2>/dev/null | grep "ID_VENDOR_ID" | cut -d= -f2)"
  PID="0x$(udevadm info --query property --name "${LOADER_DISK}" 2>/dev/null | grep "ID_MODEL_ID" | cut -d= -f2)"
  [ "${VID}" = "0x" ] || [ "${PID}" = "0x" ] && die "The loader disk does not support the current USB Portable Hard Disk."
elif [ "${BUS}" = "docker" ]; then
  : # Docker has no loader disk bus to check
elif ! (echo "${BUSLIST}" | grep -wq "${BUS}"); then
  die "$(printf "The loader disk does not support the current %s, only %s are supported." "${BUS}" "${BUSLIST// /\/}")"
fi

# Save variables to user config file
writeConfigKey "vid" "${VID:-"0x46f4"}" "${USER_CONFIG_FILE}"
writeConfigKey "pid" "${PID:-"0x0001"}" "${USER_CONFIG_FILE}"

# Inform user and check bus
echo -e "Loader Disk: \033[1;34m${LOADER_DISK}\033[0m"
echo -e "Loader Disk Type: \033[1;34m${BUS}\033[0m"
echo

# Decide if boot automatically
BUILDDONE="$(readConfigKey "arc.builddone" "${USER_CONFIG_FILE}")"

case "${ARC_MODE}" in
  config)
    echo -e "\033[1;34mStarting Config Mode...\033[0m"
    ;;
  automated)
    echo -e "\033[1;34mStarting automated Build Mode...\033[0m"
    ;;
  update)
    echo -e "\033[1;34mStarting Update Mode...\033[0m"
    ;;
  dsm|reinstall|recovery)
    if [ "${BUILDDONE}" = "true" ] && [ -f "${MOD_ZIMAGE_FILE}" ] && [ -f "${MOD_RDGZ_FILE}" ]; then
      echo -e "\033[1;34mStarting DSM Mode...\033[0m"
      boot.sh
      exit 0
    else
      [ "${BUILDDONE}" != "true" ] && echo -e "\033[1;31mBuild not completed.\033[0m"
      [ ! -f "${MOD_ZIMAGE_FILE}" ] && echo -e "\033[1;31mMissing patched zImage: ${MOD_ZIMAGE_FILE}\033[0m"
      [ ! -f "${MOD_RDGZ_FILE}" ] && echo -e "\033[1;31mMissing patched ramdisk: ${MOD_RDGZ_FILE}\033[0m"
      echo -e "\033[1;34mRebooting to Config Mode to complete build...\033[0m"
      sleep 5
      rebootTo "config" || die "Reboot to Config Mode failed!"
      exit 0
    fi
    ;;
  *)
    echo -e "\033[1;34mStarting Config Mode...\033[0m"
    ;;
esac
echo

# No network devices: DSM brings its own drivers and boots above without
# one, the loader's own modes need it
[ "${ETHN}" = "0" ] && die "No NIC found! - Loader does not work without Network connection."

BOOTIPWAIT="$(readConfigKey "bootipwait" "${USER_CONFIG_FILE}")"
[ -z "${BOOTIPWAIT}" ] && BOOTIPWAIT=60
echo -e "\033[1;34mNetwork (${ETHN} NIC)\033[0m"
RESTARTED=0
if [ ! -f "/.dockerenv" ]; then
  [ ! -f /var/run/dhcpcd/pid ] && /etc/init.d/S41dhcpcd restart >/dev/null 2>&1 && RESTARTED=1
fi
# The web interface: arc-ui (Arx's page and server, with webapi.sh for the
# setup), kept running by a loop of its own. lighttpd's Web Config only on
# an image without it.
if [ -x /usr/bin/arc-ui ]; then
  /etc/init.d/S90lighttpd stop >/dev/null 2>&1 || true
  if ! pgrep -f "^/usr/bin/arc-ui" >/dev/null 2>&1; then
    # The port is read on every start, so a changed Loader Port takes
    # effect when arc-ui is stopped (loaderPorts).
    setsid sh -c 'while true; do P="$(grep -i "^HTTP_PORT=" /etc/arc.conf 2>/dev/null | cut -d= -f2)"; /usr/bin/arc-ui -port "${P:-7080}" >>/tmp/arc-ui.log 2>&1; sleep 2; done' \
      </dev/null >/dev/null 2>&1 &
    RESTARTED=1
  fi
# lighttpd can leave its pidfile behind when it dies, so check the process, not the file
elif [ ! -f /var/run/lighttpd.pid ] || ! kill -0 "$(cat /var/run/lighttpd.pid 2>/dev/null)" 2>/dev/null; then
  rm -f /var/run/lighttpd.pid
  /etc/init.d/S90lighttpd restart >/dev/null 2>&1 && RESTARTED=1
fi
[ "${RESTARTED}" = "1" ] && sleep 5
IPCON=""
checkNIC
onlineCheck
echo -e "Offline Mode: \033[1;34m$(readConfigKey "arc.offline" "${USER_CONFIG_FILE}")\033[0m"
echo

# Tell webterminal that the loader is ready
touch "${HOME}/.initialized"

mkdir -p "${ADDONS_PATH}"
mkdir -p "${CUSTOM_PATH}"
mkdir -p "${LKMS_PATH}"
mkdir -p "${CONFIGS_PATH}"
mkdir -p "${MODULES_PATH}"
mkdir -p "${PATCH_PATH}"
mkdir -p "${USER_UP_PATH}"

# Symlink *-7.3-* files to *-7.4-* in custom, modules and lkms
#for DIR in "${MODULES_PATH}" "${CUSTOM_PATH}"; do
#  while IFS= read -r -d '' SRC; do
#    SRCB="$(basename "${SRC}")"
#    DSTB="${SRCB/-7.3-/-7.4-}"
#    DST="${DIR}/${DSTB}"
#    [ "${DST}" != "${SRC}" ] && [ ! -e "${DST}" ] && ln -sf "${SRC}" "${DST}" || true
#  done < <(find "${DIR}" -maxdepth 1 -type f -name '*-7.3-*' -print0)
#done

# Development Mode
DEVELOPMENT_MODE="$(readConfigKey "arc.dev" "${USER_CONFIG_FILE}")"
if [ "${DEVELOPMENT_MODE}" = "true" ]; then
  echo -e "\033[1;34mDevelopment Mode is enabled.\033[0m"
  curl -sL https://github.com/AuxXxilium/arc/archive/refs/heads/dev.zip -o /tmp/arc-dev.zip 2>/dev/null || true
  unzip -q /tmp/arc-dev.zip -d /tmp 2>/dev/null || true
  # Swap the directory, never write into it: bash reads this script as it runs,
  # and an init.sh rewritten in place is read on at the old offset.
  rm -rf /opt/arc.new
  if cp -rf /tmp/arc-dev/files/initrd/opt/arc /opt/arc.new 2>/dev/null; then
    rm -rf /opt/arc.old
    if mv -f /opt/arc /opt/arc.old; then
      mv -f /opt/arc.new /opt/arc || mv -f /opt/arc.old /opt/arc
    fi
    rm -rf /opt/arc.old
  fi
  rm -rf /opt/arc.new /tmp/arc-dev /tmp/arc-dev.zip
fi

# Notification System
WEBHOOKNOTIFY="$(readConfigKey "arc.webhooknotify" "${USER_CONFIG_FILE}")"
if [ "${WEBHOOKNOTIFY}" = "true" ] && [ ! -f "/.dockerenv" ]; then
  WEBHOOKURL="$(readConfigKey "arc.webhookurl" "${USER_CONFIG_FILE}")"
  sendWebhook "${WEBHOOKURL}" "${ARC_MODE} is running @ ${IPCON}" || true
  echo -e "\033[1;34mWebhook Notification enabled.\033[0m"
  echo
fi
DISCORDNOTIFY="$(readConfigKey "arc.discordnotify" "${USER_CONFIG_FILE}")"
if [ "${DISCORDNOTIFY}" = "true" ] && [ ! -f "/.dockerenv" ]; then
  DISCORDUSER="$(readConfigKey "arc.userid" "${USER_CONFIG_FILE}")"
  if [ -n "${DISCORDUSER}" ]; then
    sendDiscord "${DISCORDUSER}" "${ARC_MODE} is running @ ${IPCON}" || true
    echo -e "\033[1;34mDiscord Notification enabled.\033[0m"
    echo
  fi
fi

# Load Arc Overlay
echo -e "\033[1;34mLoading Arc Overlay...\033[0m"
echo
echo -e "Use \033[1;34mDisplay Output\033[0m or \033[1;34mhttp://${IPCON}:${HTTPPORT:-7080}\033[0m to configure Loader."
if [ -x /usr/bin/arc-ui ]; then
  # arc-ui signs in as root with root's password ("arc" unless changed).
  echo -e "Web sign-in: \033[1;34mroot\033[0m and the loader's root password (default \033[1;34marc\033[0m)."
fi
echo

# Check memory and load Arc
RAM=$(awk '/MemTotal:/ {printf "%.0f", $2 / 1024}' /proc/meminfo 2>/dev/null)
if [ "${RAM:-0}" -le 3500 ]; then
  echo -e "\033[1;31mYou have less than 4GB of RAM, if errors occur in loader creation, please increase the amount of RAM.\033[0m"
  sleep 5
fi
if [ "${RAM:-0}" -le 7000 ]; then
  mount -o remount,size=${RAM}M /tmp 2>/dev/null || true
fi
arc.sh