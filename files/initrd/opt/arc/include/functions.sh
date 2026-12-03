#!/usr/bin/env bash
#
# Copyright (C) 2026 AuxXxilium <https://github.com/AuxXxilium>
#
# This is free software, licensed under the MIT License.
# See /LICENSE for more information.
#

###############################################################################
# Initialize environment
[[ -z "${ARC_PATH}" || ! -d "${ARC_PATH}/include" ]] && ARC_PATH="$(cd "$(dirname "${BASH_SOURCE[0]}")/../" 2>/dev/null && pwd)"

. "${ARC_PATH}/include/consts.sh"
. "${ARC_PATH}/include/configFile.sh"
. "${ARC_PATH}/include/addons.sh"
. "${ARC_PATH}/include/modules.sh"

###############################################################################
# Check loader disk
function checkBootLoader() {
  while read KNAME RO; do
    [ -z "${KNAME}" ] && continue
    [ "${RO}" -eq 0 ] && continue
    hdparm -r0 "${KNAME}" >/dev/null 2>&1 || true
  done <<<"$(lsblk -pno KNAME,RO 2>/dev/null)"
  [ ! -w "${PART1_PATH}" ] && return 1
  [ ! -w "${PART2_PATH}" ] && return 1
  [ ! -w "${PART3_PATH}" ] && return 1
  type -p awk >/dev/null || return 1
  type -p cut >/dev/null || return 1
  type -p sed >/dev/null || return 1
  type -p tar >/dev/null || return 1
  return 0
}

###############################################################################
# Check boot mode
function arc_mode() {
  if grep -q 'automated_arc' /proc/cmdline; then
    ARC_MODE="automated"
  elif grep -q 'update_arc' /proc/cmdline; then
    ARC_MODE="update"
  elif grep -q 'force_arc' /proc/cmdline; then
    ARC_MODE="config"
  elif grep -q 'force_junior' /proc/cmdline; then
    ARC_MODE="reinstall"
  elif grep -q 'recovery' /proc/cmdline; then
    ARC_MODE="recovery"
  elif grep -q 'dsm_arc' /proc/cmdline; then
    ARC_MODE="dsm"
  else
    ARC_MODE="config"
  fi
}

###############################################################################
# Check for NIC and IP
# Waits up to bootipwait (60s at most) for the NICs' addresses, all NICs at
# once rather than one after another. A NIC with no cable in holds it up only
# while no other NIC has an address; one with a link but no lease yet gets 10s
# more after the first address. Link-local is no address: dhcpcd keeps asking.
# 1 - "first": stop at the first address, without the 10s for the other NICs
#     (a VM booting DSM needs one address to show, DSM brings up the rest)
function checkNIC() {
  IPCON=""
  ETHX="$(find /sys/class/net/ -mindepth 1 -maxdepth 1 -name 'eth*' -exec basename {} \; | sort -V)"
  # Without a NIC there is nothing to wait for
  [ -z "${ETHX}" ] && return 0
  sleep 3 # Wait for network to initialize
  BOOTIPWAIT="$(readConfigKey "bootipwait" "${USER_CONFIG_FILE}")"
  # Anything but a number would never compare as reached and wait forever
  [[ "${BOOTIPWAIT}" =~ ^[0-9]{1,3}$ ]] || BOOTIPWAIT="60"
  BOOTIPWAIT=$((10#${BOOTIPWAIT}))
  [ "${BOOTIPWAIT}" -gt 60 ] && BOOTIPWAIT="60"
  local N IP WAITING ELAPSED START FIRST=""
  START="$(date +%s)"
  while true; do
    IPCON=""
    WAITING=0
    for N in ${ETHX}; do
      IP="$(getIP "${N}")"
      if [ -n "${IP}" ] && ! echo "${IP}" | grep -q "^169\.254\."; then
        [ -z "${IPCON}" ] && IPCON="${IP}"
      elif [ "$(cat /sys/class/net/${N}/carrier 2>/dev/null)" = "1" ]; then
        WAITING=1
      fi
    done
    ELAPSED=$(($(date +%s) - START))
    if [ -n "${IPCON}" ]; then
      [ -z "${FIRST}" ] && FIRST="${ELAPSED}"
      [ "${WAITING}" = "0" ] && break
      [ "${1}" = "first" ] && break
      [ $((ELAPSED - FIRST)) -ge 10 ] && break
    fi
    [ "${ELAPSED}" -ge "${BOOTIPWAIT}" ] && break
    echo -en "\rWaiting for IP: ${ELAPSED}s"
    sleep 1
  done
  echo -en "\r\033[K"
  for N in ${ETHX}; do
    DRIVER="$(ls -ld /sys/class/net/${N}/device/driver 2>/dev/null | awk -F '/' '{print $NF}')"
    IP="$(getIP "${N}")"
    if [ -z "$(cat /sys/class/net/${N}/carrier 2>/dev/null)" ]; then
      echo -e "${DRIVER}: \033[1;37mDOWN\033[0m"
    elif [ "$(cat /sys/class/net/${N}/carrier 2>/dev/null)" -eq 0 ]; then
      echo -e "${DRIVER}: \033[1;37mNOT CONNECTED\033[0m"
    elif [ -z "${IP}" ]; then
      echo -e "${DRIVER}: \033[1;37mTIMEOUT\033[0m"
    else
      SPEED="$(/usr/sbin/ethtool ${N} 2>/dev/null | grep "Speed:" | awk '{print $2}')"
      if echo "${IP}" | grep -q "^169\.254\."; then
        echo -e "${DRIVER} (${SPEED}): \033[1;37mLINK LOCAL (No DHCP server found.)\033[0m"
      else
        echo -e "${DRIVER} (${SPEED}): \033[1;37m${IP}\033[0m"
      fi
    fi
  done
}

###############################################################################
# Just show error message and dies
function die() {
  echo -e "\033[1;41m${*}\033[0m"
  exit 1
}

###############################################################################
# Make a file in the ramdisk executable, or report why not
# 1 - File
# Return 0 if it is executable afterwards
#
# A script without its execute bit fails at boot as "/addons/addons.sh:
# Permission denied", and linuxrc then runs no addon at all - so chmod's
# failure is the build's. Run by Arc Control under DSM's kernel, the loader's
# chmod failed with "Function not implemented" and the build went on.
function makeExecutable() {
  local ERR
  ERR="$(chmod a+x "${1}" 2>&1)"
  if [ ! -x "${1}" ]; then
    echo "ERROR: Ramdisk: cannot make ${1#"${RAMDISK_PATH}"} executable${ERR:+ (${ERR})}" | tee -a "${LOG_FILE}"
    return 1
  fi
  return 0
}

###############################################################################
# Check if a item exists into array
# 1 - Item
# 2.. - Array
# Return 0 if exists
function arrayExistItem() {
  EXISTS=1
  ITEM="${1}"
  shift
  for i in "$@"; do
    [ "${i}" = "${ITEM}" ] || continue
    EXISTS=0
    break
  done
  return ${EXISTS}
}

###############################################################################
# Check if a item exists into array
# 1 - Item
# 2.. - Array
# Return 0 if exists
function arrayExistItem() {
  EXISTS=1
  ITEM="${1}"
  shift
  for i in "$@"; do
    [ "${i}" = "${ITEM}" ] || continue
    EXISTS=0
    break
  done
  return ${EXISTS}
}

###############################################################################
# Version compare, 7.10 counts as newer than 7.9
# 1 - version
# 2 - minimum version
# Return 0 if 1 is 2 or newer
function versionGE() {
  [ "$(printf '%s\n' "${2}" "${1}" | sort -V | sed -n 1p)" = "${2}" ]
}

###############################################################################
# Check if a custom kernel is offered for the platform
# 1 - Platform
# 2 - DSM version (optional, any version if empty)
# Return 0 if offered
function isCustomKernelPlatform() {
  if arrayExistItem "${1}" "${CUSTOMKERNEL72L[@]}"; then
    [ -z "${2}" ] || versionGE "${2}" "7.2"
  elif arrayExistItem "${1}" "${CUSTOMKERNEL73L[@]}"; then
    [ -z "${2}" ] || versionGE "${2}" "7.3"
  elif arrayExistItem "${1}" "${CUSTOMKERNEL74L[@]}"; then
    [ -z "${2}" ] || versionGE "${2}" "7.4"
  else
    return 1
  fi
}

###############################################################################
# PAS7700 (epyc7003ntb) on the custom kernel: DSM Enterprise formats and mounts
# its volumes with btrfs features of its own kernel (snap-tree and
# converged-backref, syno_grc), which the custom kernel's btrfs does not have.
# With these keys "no", DSM makes and mounts a plain btrfs volume. On the
# official kernel they are removed again, so DSM's own values apply.
# Called wherever the synoinfo or the kernel changes, and by every build.
PASKERNELSYNOINFO=(support_btrfs_cbackref support_btrfs_syno_grc)
function applyPasKernelSynoinfo() {
  local KEY KERNEL
  [ "$(readConfigKey "platform" "${USER_CONFIG_FILE}")" = "epyc7003ntb" ] || return 0
  KERNEL="$(readConfigKey "kernel" "${USER_CONFIG_FILE}")"
  for KEY in "${PASKERNELSYNOINFO[@]}"; do
    if [ -n "${KERNEL}" ] && [ "${KERNEL}" != "official" ]; then
      writeConfigKey "synoinfo.\"${KEY}\"" "no" "${USER_CONFIG_FILE}"
    else
      deleteConfigKey "synoinfo.\"${KEY}\"" "${USER_CONFIG_FILE}"
    fi
  done
}

###############################################################################
# PAS7700: the kernel is chosen once, before DSM is installed. Volumes made on
# the official kernel use btrfs features the custom kernel cannot mount, and
# DSM is not meant to change kernels under its volumes either way.
PASKERNELNOTE="\Z1PAS7700: choose the kernel before installing DSM.\Zn\nSwitching between the official and the custom kernel\nafterwards is not supported: the volumes can stop working."

# Ask before the kernel of a PAS7700 changes
# Return 0 to go on, 1 to keep the current kernel
function confirmPasKernelSwitch() {
  [ "$(readConfigKey "platform" "${USER_CONFIG_FILE}")" = "epyc7003ntb" ] || return 0
  dialog --backtitle "$(backtitle)" --title "Kernel" --colors --defaultno \
    --yesno "${PASKERNELNOTE}\n\nOnly go on if DSM is not installed yet,\nor its disks are to be wiped. Switch the kernel?" 0 0
}

###############################################################################
# Get values in .conf K=V file
# 1 - file
# 2 - key
function _get_conf_kv() {
  grep "^${2}=" "${1}" 2>/dev/null | cut -d'=' -f2- | sed 's/^"//;s/"$//' 2>/dev/null
  return $?
}

###############################################################################
# Replace/remove/add values in .conf K=V file
# 1 - file
# 2 - key
# 3 - value
function _set_conf_kv() {
  # Delete
  if [ -z "${3}" ]; then
    sed -i "/^${2}=/d" "${1}" 2>/dev/null
    return $?
  fi

  # Replace
  if grep -q "^${2}=" "${1}" 2>/dev/null; then
    sed -i "s#^${2}=.*#${2}=\"${3}\"#" "${1}" 2>/dev/null
    return $?
  fi

  # Add if doesn't exist
  mkdir -p "$(dirname "${1}" 2>/dev/null)" 2>/dev/null
  echo "${2}=\"${3}\"" >>"${1}" 2>/dev/null
}

###############################################################################
# NIC order. The loader puts its NICs in bus order, pinned MACs first, and
# boot.sh hands DSM the same order as sortnetif=, so a port is the same ethN
# in the loader and in DSM, and stays it across boots whatever order the
# drivers probe in.

# MAC of interface ${1}, lower case without colons.
function _netif_mac() {
  cat "/sys/class/net/${1}/address" 2>/dev/null | sed 's/://g' | tr '[:upper:]' '[:lower:]'
}

# Sort key of interface ${1}: the PCI address its device sits on, as decimals
# (bus addresses are hex, which sort -V puts wrong at 09 against 0a), a virtio
# NIC by the virtio-pci device it is behind. A USB NIC sorts after every PCI
# one, by its path, and one with no device at all last.
function _netif_key() {
  local P A D B S F
  P="$(readlink -f "/sys/class/net/${1}/device" 2>/dev/null)"
  [ -z "${P}" ] && echo "3 ${1}" && return
  case "${P}" in */usb*) echo "2 ${P}" && return ;; esac
  A="$(echo "${P}" | tr '/' '\n' | grep -E '^[0-9a-f]{4}:[0-9a-f]{2}:[0-9a-f]{2}\.[0-7]$' | tail -1)"
  [ -z "${A}" ] && echo "2 ${P}" && return
  IFS=':.' read -r D B S F <<<"${A}"
  printf '1 %05d %03d %03d %d\n' "$((16#${D}))" "$((16#${B}))" "$((16#${S}))" "$((16#${F}))"
}

# Prints the eth* interfaces in the order they should have: the MACs in ${1}
# (comma separated) first, in that order, then the rest by _netif_key.
# 1 - mac1,mac2,mac3...
function _netif_order() {
  local N PIN I
  local -a REST=()
  while read -r N; do
    [ -n "${N}" ] && REST+=("${N}")
  done <<<"$(for N in /sys/class/net/eth*; do
    [ -e "${N}" ] || continue
    echo "$(_netif_key "${N##*/}") ${N##*/}"
  done | LC_ALL=C sort | awk '{print $NF}')"
  for PIN in $(echo "${1}" | sed 's/[: ]//g; s/,/ /g' | tr '[:upper:]' '[:lower:]'); do
    for I in "${!REST[@]}"; do
      if [ "$(_netif_mac "${REST[${I}]}")" = "${PIN}" ]; then
        echo "${REST[${I}]}"
        unset "REST[${I}]"
        break
      fi
    done
  done
  for N in "${REST[@]}"; do
    echo "${N}"
  done
}

# Renames the eth* interfaces into _netif_order: the first becomes eth0.
# 1 - mac1,mac2,mac3...
function _sort_netif() {
  local -a ORDER=()
  local N I SORTED=true
  while read -r N; do
    [ -n "${N}" ] && ORDER+=("${N}")
  done <<<"$(_netif_order "${1}")"
  for I in "${!ORDER[@]}"; do
    [ "${ORDER[${I}]}" = "eth${I}" ] || SORTED=false
  done
  [ "${SORTED}" = "true" ] && return

  /etc/init.d/S41dhcpcd stop >/dev/null 2>&1
  /etc/init.d/S40network stop >/dev/null 2>&1
  # Through temporary names: eth0 cannot become eth1 while eth1 is there.
  for I in "${!ORDER[@]}"; do
    ip link set dev "${ORDER[${I}]}" down 2>/dev/null
    ip link set dev "${ORDER[${I}]}" name "arctmp${I}"
  done
  for I in "${!ORDER[@]}"; do
    ip link set dev "arctmp${I}" name "eth${I}"
  done
  /etc/init.d/S40network start >/dev/null 2>&1
  /etc/init.d/S41dhcpcd start >/dev/null 2>&1
}

###############################################################################
# Static addresses: network.<mac> in the user config, address/netmask/
# gateway/dns, keyed by the NIC's MAC. The loader takes them from dhcpcd,
# which then leaves DHCP alone on that NIC; DSM from boot.sh's network.<mac>
# cmdline entries, which the misc addon writes into DSM's ifcfg.

# Whether ${1} is an IPv4 address.
function _ip_valid() {
  local O
  [[ "${1}" =~ ^[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}$ ]] || return 1
  for O in ${1//./ }; do
    [ "$((10#${O}))" -le 255 ] || return 1
  done
}

# IPv4 address ${1} without leading zeros, which some tools read as octal.
function _ip_norm() {
  local A B C D
  IFS='.' read -r A B C D <<<"${1}"
  echo "$((10#${A})).$((10#${B})).$((10#${C})).$((10#${D}))"
}

# IPv4 address ${1} as a number.
function _ip_int() {
  local A B C D
  IFS='.' read -r A B C D <<<"${1}"
  echo "$(((10#${A} << 24) | (10#${B} << 16) | (10#${C} << 8) | 10#${D}))"
}

# Prefix length of netmask ${1}, given as 255.255.255.0, 24 or /24.
# Fails for anything that is not a netmask.
function _mask_bits() {
  local M="${1#/}" O BITS=0 END=false
  if [[ "${M}" =~ ^[0-9]{1,2}$ ]]; then
    [ "$((10#${M}))" -ge 1 ] && [ "$((10#${M}))" -le 32 ] || return 1
    echo "$((10#${M}))"
    return
  fi
  _ip_valid "${M}" || return 1
  for O in ${M//./ }; do
    O="$((10#${O}))"
    if [ "${END}" = "true" ]; then
      [ "${O}" -eq 0 ] || return 1
      continue
    fi
    case "${O}" in
      255) BITS=$((BITS + 8)) ;;
      254 | 252 | 248 | 240 | 224 | 192 | 128 | 0)
        while [ "${O}" -gt 0 ]; do
          BITS=$((BITS + 1))
          O=$(((O << 1) & 255))
        done
        END=true
        ;;
      *) return 1 ;;
    esac
  done
  [ "${BITS}" -ge 1 ] || return 1
  echo "${BITS}"
}

# Netmask of prefix length ${1}, as 255.255.255.0.
function _bits_mask() {
  local M
  M="$(((0xffffffff << (32 - ${1})) & 0xffffffff))"
  echo "$((M >> 24 & 255)).$((M >> 16 & 255)).$((M >> 8 & 255)).$((M & 255))"
}

# Checks a static address as typed and prints it as stored:
# address/netmask/gateway/dns, the netmask as a dotted quad. On a problem,
# prints that instead and fails.
# 1 - address, 2 - netmask (255.255.255.0, 24 or empty for /24), 3 - gateway, 4 - dns
function _static_value() {
  local IP="${1}" MASK="${2}" GW="${3}" DNS="${4}" BITS NET
  [ -z "${IP}" ] && echo "An address is required." && return 1
  if [ "${IP}" != "${IP%/*}" ]; then
    [ -n "${MASK}" ] && echo "Give the prefix or the netmask, not both." && return 1
    MASK="${IP#*/}"
    IP="${IP%/*}"
  fi
  _ip_valid "${IP}" || { echo "${IP} is not an IPv4 address." && return 1; }
  IP="$(_ip_norm "${IP}")"
  BITS="$(_mask_bits "${MASK:-24}")" || { echo "${MASK} is not a netmask." && return 1; }
  MASK="$(_bits_mask "${BITS}")"
  NET=$(($(_ip_int "${IP}") & $(_ip_int "${MASK}")))
  if [ "${BITS}" -lt 31 ] && [ "$(_ip_int "${IP}")" -eq "${NET}" ]; then
    echo "${IP} is the network address of its subnet, not a host on it." && return 1
  fi
  if [ -n "${GW}" ]; then
    _ip_valid "${GW}" || { echo "Gateway ${GW} is not an IPv4 address." && return 1; }
    GW="$(_ip_norm "${GW}")"
    [ "${GW}" = "${IP}" ] && echo "The gateway cannot be the address itself." && return 1
    if [ $(($(_ip_int "${GW}") & $(_ip_int "${MASK}"))) -ne "${NET}" ]; then
      echo "Gateway ${GW} is not on ${IP}/${BITS}." && return 1
    fi
  fi
  if [ -n "${DNS}" ]; then
    _ip_valid "${DNS}" || { echo "DNS server ${DNS} is not an IPv4 address." && return 1; }
    DNS="$(_ip_norm "${DNS}")"
  fi
  echo "${IP}/${MASK}/${GW}/${DNS}"
}

# Writes the static addresses into dhcpcd.conf, for the NICs this machine
# has, and prints the interfaces written. Everything from the marker down is
# replaced, so writing again leaves one copy. With no DNS server the gateway
# is asked, as before.
function _static_dhcpcd() {
  local CONF="/etc/dhcpcd.conf" MARK="# arc: static addresses, rewritten by arc"
  local N IPR IP MASK GW DNS BITS OUT=""
  [ -f "${CONF}" ] || return 0
  sed -i "/^${MARK}\$/,\$d" "${CONF}"
  for N in $(find /sys/class/net/ -mindepth 1 -maxdepth 1 -name 'eth*' -exec basename {} \; 2>/dev/null | sort -V); do
    IPR="$(readConfigKey "network.$(_netif_mac "${N}")" "${USER_CONFIG_FILE}")"
    [ -z "${IPR}" ] && continue
    IFS='/' read -r IP MASK GW DNS <<<"${IPR}"
    _ip_valid "${IP}" || continue
    BITS="$(_mask_bits "${MASK:-24}")" || continue
    [ -z "${OUT}" ] && echo "${MARK}" >>"${CONF}"
    {
      echo
      echo "interface ${N}"
      echo "static ip_address=${IP}/${BITS}"
      [ -n "${GW}" ] && echo "static routers=${GW}"
      [ -n "${DNS:-${GW}}" ] && echo "static domain_name_servers=${DNS:-${GW}}"
    } >>"${CONF}"
    OUT="${OUT} ${N}"
  done
  echo "${OUT# }"
}

# Has dhcpcd take up the current dhcpcd.conf on interfaces ${@}: a NIC newly
# static drops its lease for the address, one no longer static goes back to
# DHCP.
function _dhcpcd_reload() {
  [ $# -eq 0 ] && return 0
  if [ -f /var/run/dhcpcd/pid ]; then
    dhcpcd -n "$@" >/dev/null 2>&1
  else
    /etc/init.d/S41dhcpcd restart >/dev/null 2>&1
  fi
}

###############################################################################
# A network (PXE) boot: S45pxe fetched the image named by pxe_img= on the
# kernel command line and attached it as a loop device backed by
# /pxe/loader.img, and that is the loader disk. Every PXE path asks this
# (through getBus "pxe"), so none of it runs on a boot from a disk: not with
# pxe_img= on the command line and an ARC1 disk present (S45pxe leaves it
# alone), not with some other loop device about.
# 1 - loader disk (default: ${LOADER_DISK}, else the disk of ARC1)
function isPxeBoot() {
  local D="${1:-${LOADER_DISK}}"
  [ -z "${D}" ] && D="$(blkid -L ARC1 2>/dev/null | sed -E 's/p?1$//')"
  D="${D#/dev/}"
  case "${D}" in loop[0-9]*) ;; *) return 1 ;; esac
  grep -qE '(^| )pxe_img=' /proc/cmdline 2>/dev/null || return 1
  [ "$(cat "/sys/block/${D}/loop/backing_file" 2>/dev/null)" = "/pxe/loader.img" ]
}

###############################################################################
# get bus of disk
# 1 - device path
function getBus() {
  local BUS=""
  [ -f "/.dockerenv" ] && BUS="docker"
  # A network boot (PXE): the loader's image as a loop device in RAM
  [ -z "${BUS}" ] && isPxeBoot "${1}" && BUS="pxe"
  # usb/ata(ide)/sata/sas/spi(scsi)/virtio/mmc/nvme
  [ -z "${BUS}" ] && BUS=$(lsblk -dpno KNAME,TRAN 2>/dev/null | grep "${1} " | awk '{print $2}' | sed 's/^ata$/ide/' | sed 's/^spi$/scsi/')
  # usb/scsi(ide/sata/sas)/virtio/mmc/nvme/vmbus/xen(xvd)
  [ -z "${BUS}" ] && BUS=$(lsblk -dpno KNAME,SUBSYSTEMS 2>/dev/null | grep "${1} " | awk '{split($2,a,":"); if(length(a)>1) print a[length(a)-1]}' | sed 's/_host//' | sed 's/^.*xen.*$/xen/')
  [ -z "${BUS}" ] && BUS="unknown"
  echo "${BUS}"
  return 0
}

###############################################################################
# DSM's synoboot in RAM, for a network (PXE) boot
# 1 - loader disk (/dev/loopN), 2 - DSM's initrd, 3 - output
#
# There is no disk to become synoboot, and the loader's RAM disk is gone once
# DSM's kernel runs. The loader's p1 and p2 (DSM's zImage/rd.gz, which DSM's
# installer and updates rewrite) are copied, a small empty p3 added, all behind
# an MBR, and the image appended to DSM's initrd as a gzipped cpio. With
# synoboot_ram on the command line redpill turns /synoboot.img into
# /dev/synoboot{,1,2,3} (arc-lkm-source shim/boot_dev/ram_boot_shim.c).
# Nothing DSM writes there survives a reboot.
function makeRamBootInitrd() {
  local D="${1}" IN="${2}" OUT="${3}" W="${TMP_PATH}/ramboot"
  local N="${D#/dev/}" S1 S2 O1 O2 O3 P3 TOTAL SZ RET=0
  rm -rf "${W}" && mkdir -p "${W}" || return 1
  S1="$(cat "/sys/block/${N}/${N}p1/size" 2>/dev/null)"
  S2="$(cat "/sys/block/${N}/${N}p2/size" 2>/dev/null)"
  [ -z "${S1}" ] || [ -z "${S2}" ] && return 1
  P3=32768 # 16 MiB in sectors
  O1=2048
  O2=$(((O1 + S1 + 2047) / 2048 * 2048))
  O3=$(((O2 + S2 + 2047) / 2048 * 2048))
  TOTAL=$((O3 + P3))
  truncate -s $((TOTAL * 512)) "${W}/synoboot.img" || return 1
  printf 'label: dos\n%s,%s,c,*\n%s,%s,83\n%s,%s,83\n' "${O1}" "${S1}" "${O2}" "${S2}" "${O3}" "${P3}" |
    sfdisk -q "${W}/synoboot.img" >/dev/null 2>&1 || return 1
  # Read-only for the copy: a mounted ext4 copied as it is needs a journal replay
  sync
  mount -o remount,ro "${PART1_PATH}" 2>/dev/null || true
  mount -o remount,ro "${PART2_PATH}" 2>/dev/null || true
  dd if="${D}p1" of="${W}/synoboot.img" bs=512 seek="${O1}" count="${S1}" conv=notrunc,sparse status=none || RET=1
  dd if="${D}p2" of="${W}/synoboot.img" bs=512 seek="${O2}" count="${S2}" conv=notrunc,sparse status=none || RET=1
  mount -o remount,rw "${PART1_PATH}" 2>/dev/null || true
  mount -o remount,rw "${PART2_PATH}" 2>/dev/null || true
  [ ${RET} -eq 0 ] || return 1
  truncate -s $((P3 * 512)) "${W}/p3.img" && mkfs.ext4 -q -F -L ARC3 -m 0 "${W}/p3.img" >/dev/null 2>&1 || return 1
  dd if="${W}/p3.img" of="${W}/synoboot.img" bs=512 seek="${O3}" conv=notrunc,sparse status=none || return 1
  rm -f "${W}/p3.img"
  cp -f "${IN}" "${OUT}" || return 1
  # The next archive starts on a 4-byte boundary; the kernel skips the zeros
  SZ=$(stat -c %s "${OUT}")
  [ $((SZ % 4)) -ne 0 ] && head -c $((4 - SZ % 4)) /dev/zero >>"${OUT}"
  SZ=$(stat -c %s "${OUT}")
  (cd "${W}" && echo synoboot.img | cpio -o -H newc --quiet | gzip -1) >>"${OUT}" || return 1
  rm -rf "${W}"
  # A cut-short archive (a full /tmp) is only a warning to the kernel, which
  # then keeps the whole initrd in RAM as /initrd.image: checked here
  tail -c +$((SZ + 1)) "${OUT}" | gzip -t 2>/dev/null || { echo "synoboot image archive is incomplete ($(df -h "${TMP_PATH}" | awk 'NR==2 {print $4}') free in ${TMP_PATH})"; return 1; }
  # Zeros after it, which the kernel skips: DSM's kernel got the initrd 64
  # bytes short from kexec here (seen in QEMU), which cut off the end of the
  # gzip stream - only DSM's own cpio padding is lost that way otherwise
  head -c 4096 /dev/zero >>"${OUT}" || return 1
  return 0
}

###############################################################################
# get IP
# 1 - ethN
function getIP() {
  local IP=""
  if [ -n "${1}" ] && [ -d "/sys/class/net/${1}" ]; then
    IP=$(ip addr show "${1}" scope global 2>/dev/null | grep -E "inet .* eth" | awk '{print $2}' | cut -d'/' -f1 | head -1)
    [ -z "${IP}" ] && IP=$(ip route show dev "${1}" 2>/dev/null | sed -n 's/.* via .* src \(.*\) metric .*/\1/p' | head -1)
  else
    IP=$(ip addr show scope global 2>/dev/null | grep -E "inet .* eth" | awk '{print $2}' | cut -d'/' -f1 | head -1)
    [ -z "${IP}" ] && IP=$(ip route show 2>/dev/null | sed -n 's/.* via .* src \(.*\) metric .*/\1/p' | head -1)
  fi
  echo "${IP}"
}

###############################################################################
# get vendor:device id of a pci slot
# 1 - pci slot (e.g. 00:1f.2)
function getPciId() {
  local ID=""
  [ -n "${1}" ] && ID=$(lspci -n -s "${1}" 2>/dev/null | awk '{print $3}' | head -1)
  echo "${ID}"
  return 0
}

###############################################################################
# get pci slots of all devices matching a pci class prefix
# matches any subclass/prog-if, so 03 covers 0300/0301/0302/0380 ...
# 1 - class prefix in hex (e.g. 03 for display, 0106 for sata)
function getPciClass() {
  local PREFIX="" CLASS="" SLOT=""
  [ -z "${1}" ] && return 0
  PREFIX="$(echo "${1}" | tr '[:upper:]' '[:lower:]')"
  for DEV in /sys/bus/pci/devices/*; do
    [ -e "${DEV}/class" ] || continue
    # class is 0xCCSSPP (class, subclass, prog-if)
    CLASS="$(sed 's/^0x//' "${DEV}/class" 2>/dev/null | tr '[:upper:]' '[:lower:]')"
    [ "${CLASS:0:${#PREFIX}}" = "${PREFIX}" ] || continue
    # sysfs uses full domain (0000:00:02.0), lspci -s accepts it
    SLOT="$(basename "${DEV}")"
    echo "${SLOT}"
  done
  return 0
}

###############################################################################
# get vendordevice id (8086xxxx) of the first intel display device
# checks all display subclasses, not only vga (0300)
function getIgpuId() {
  local ID=""
  for SLOT in $(getPciClass 03); do
    ID="$(getPciId "${SLOT}" | sed 's/://g')"
    case "${ID}" in
      8086*) echo "${ID}"; return 0 ;;
    esac
  done
  return 0
}

###############################################################################
# get vendordevice id (1002xxxx) of the first amd display device
# checks all display subclasses, not only vga (0300)
function getAmdGpuId() {
  local ID=""
  for SLOT in $(getPciClass 03); do
    ID="$(getPciId "${SLOT}" | sed 's/://g')"
    case "${ID}" in
      1002*) echo "${ID}"; return 0 ;;
    esac
  done
  return 0
}

###############################################################################
# get vendor:device id of a network interface
# 1 - ethN
function getNicId() {
  local DEV="" VID="" PID=""
  [ -n "${1}" ] && DEV="$(realpath "/sys/class/net/${1}/device" 2>/dev/null)"
  [ -z "${DEV}" ] && return 0
  if [ -f "${DEV}/vendor" ] && [ -f "${DEV}/device" ]; then
    # pci device
    VID="$(cat "${DEV}/vendor" 2>/dev/null)"
    PID="$(cat "${DEV}/device" 2>/dev/null)"
  elif [ -f "${DEV}/../idVendor" ] && [ -f "${DEV}/../idProduct" ]; then
    # usb device, ids live on the parent of the interface
    VID="$(cat "${DEV}/../idVendor" 2>/dev/null)"
    PID="$(cat "${DEV}/../idProduct" 2>/dev/null)"
  fi
  VID="$(echo "${VID}" | sed 's/^0x//')"
  PID="$(echo "${PID}" | sed 's/^0x//')"
  [ -n "${VID}" ] && [ -n "${PID}" ] && echo "${VID}:${PID}"
  return 0
}

###############################################################################
# A network boot: put back on p2 what DSM saved of its synoboot2 on md0
# (/usr/arc/synoboot2, arc-ramboot.service from include/ramboot.sh). Its
# synoboot is a RAM disk, so an update's zImage and rd.gz and the machine key
# are gone at every reboot without it. Read-only: md0 is not written.
function restoreRamBoot() {
  local DSMROOTS I T F N=0
  DSMROOTS="$(findDSMRoot)"
  [ -z "${DSMROOTS}" ] && return 0
  mkdir -p "${TMP_PATH}/mdX"
  for I in ${DSMROOTS}; do
    T="$(blkid -o value -s TYPE "${I}" 2>/dev/null | sed 's/linux_raid_member/ext4/')"
    # noload: a raw RAID1 member (findDSMRoot falls back to sdX1) must not
    # get a journal replay that its mirror never sees
    mount -o "ro$([ "${T:-ext4}" = "ext4" ] && echo ,noload)" -t "${T:-ext4}" "${I}" "${TMP_PATH}/mdX" 2>/dev/null || continue
    if [ -f "${TMP_PATH}/mdX/usr/arc/synoboot2/zImage" ]; then
      for F in "${TMP_PATH}/mdX/usr/arc/synoboot2/"*; do
        [ -f "${F}" ] || continue
        cmp -s "${F}" "${PART2_PATH}/$(basename "${F}")" && continue
        cp -f "${F}" "${PART2_PATH}/.$(basename "${F}").part" &&
          mv -f "${PART2_PATH}/.$(basename "${F}").part" "${PART2_PATH}/$(basename "${F}")" && N=$((N + 1))
      done
      umount "${TMP_PATH}/mdX"
      break
    fi
    umount "${TMP_PATH}/mdX"
  done
  rmdir "${TMP_PATH}/mdX" 2>/dev/null
  [ ${N} -gt 0 ] && echo "Network boot: ${N} of DSM's boot files restored from its system partition"
  sync
  return 0
}

###############################################################################
# Find and mount the DSM root filesystem
function findDSMRoot() {
  local DSMROOTS=""
  # mdadm 4.2 printed "ARRAY /dev/md0 ... name=SynologyNAS:0", mdadm 4.3 (Buildroot 2026.02)
  # prints the name only in the path, "ARRAY /dev/md/SynologyNAS:0 ...": match both, and
  # resolve the /dev/md/<name> link to the md device it points to.
  [ -z "${DSMROOTS}" ] && DSMROOTS="$(mdadm --detail --scan 2>/dev/null | grep -v "INACTIVE-ARRAY" | grep -E "(name=|/dev/md/)(SynologyNAS|DiskStation|SynologyNVR|BeeStation):0( |$)" | awk '{print $2}' | while read -r D; do readlink -f "${D}" 2>/dev/null || echo "${D}"; done | uniq)"
  [ -z "${DSMROOTS}" ] && DSMROOTS="$(lsblk -pno KNAME,PARTN,FSTYPE,FSVER,LABEL | grep -E "sd[a-z]{1,2}1" | grep -w "linux_raid_member" | grep "0.9" | awk '{print $1}')"
  echo "${DSMROOTS}"
}

###############################################################################
# Convert Netmask eq. 255.255.255.0 to /24
# 1 - Netmask
function convert_netmask() {
  bits=0
  for octet in $(echo $1| sed 's/\./ /g'); do
      binbits=$(echo "obase=2; ibase=10; ${octet}"| bc | sed 's/0//g')
      bits=$((${bits} + ${#binbits}))
  done
  echo "${bits}"
}

###############################################################################
# check Cmdline
# 1 - key name
# 2 - key string
function checkCmdline() {
  grub-editenv "${USER_GRUBENVFILE}" list 2>/dev/null | grep "^${1}=" | cut -d'=' -f2- | grep -q "${2}"
}

###############################################################################
# get logo of model
# 1 - key name
# 2 - key string
function setCmdline() {
  [ -z "${1}" ] && return 1
  if [ -n "${2}" ]; then
    grub-editenv ${USER_GRUBENVFILE} set "${1}=${2}"
  else
    grub-editenv ${USER_GRUBENVFILE} unset "${1}"
  fi
}

###############################################################################
# get logo of model
# check Cmdline
# 1 - key name
# 2 - key string
function addCmdline() {
  local CMDLINE
  CMDLINE="$(grub-editenv "${USER_GRUBENVFILE}" list 2>/dev/null | grep "^${1}=" | cut -d'=' -f2-)"
  [ -n "${CMDLINE}" ] && CMDLINE="${CMDLINE} ${2}" || CMDLINE="${2}"
  setCmdline "${1}" "${CMDLINE}"
}

###############################################################################
# get logo of model
# 1 - model
function delCmdline() {
  local CMDLINE
  CMDLINE="$(grub-editenv "${USER_GRUBENVFILE}" list 2>/dev/null | grep "^${1}=" | cut -d'=' -f2-)"
  CMDLINE="$(echo "${CMDLINE}" | sed "s/ *${2}//; s/^[[:space:]]*//;s/[[:space:]]*$//")"
  setCmdline "${1}" "${CMDLINE}"
}

###############################################################################
# a ramdisk's format by its magic, in the names file --mime-type gives them:
# the image has no file(1)
# 1 - path
function ramdiskFormat() {
  case "$(od -An -tx1 -N6 "${1}" 2>/dev/null | tr -d ' \n')" in
  303730373031* | 303730373032*) echo "application/x-cpio" ;;
  fd377a585a00*) echo "application/x-xz" ;;
  04224d18*) echo "application/x-lz4" ;;
  5d0000*) echo "application/x-lzma" ;;
  425a68*) echo "application/x-bzip2" ;;
  1f8b*) echo "application/gzip" ;;
  28b52ffd*) echo "application/zstd" ;;
  esac
}

###############################################################################
# check for a server's BMC (iDRAC, iLO, XCC, ...): ACPI's IPI0001 device or
# SPMI table, its IPMI interface. As arx's hwscan.hasBMC.
function hasBMC() {
  ls /sys/bus/acpi/devices/IPI0001:* >/dev/null 2>&1 && return 0
  [ -e /sys/firmware/acpi/tables/SPMI ]
}

###############################################################################
# check for a fan the sensors addon can drive: a pwmN control channel. A
# fanN_input alone is a fan it can only read, like 6.18's acpi_fan.
# The loader only autoloads modules by modalias, so the Super I/O chips
# (nct6775, it87, ...) have no driver until one is loaded here: always, once
# per boot, as arx's hwscan.FanChips, since acpi_fan's fan1_input would
# otherwise hide an it8613 that was never looked for. Not where a BMC owns
# the Super I/O and the fans: blind probes poke what it drives.
# The entries under /sys/class/hwmon are symlinks into /sys/devices, so find
# needs -L to descend into them. Keep -maxdepth 2: the attributes sit directly
# below the hwmonN symlink, and sysfs symlink cycles (device/wakeup/device/...)
# would otherwise send find on a long walk through the whole device tree.
function checkPWMSignal() {
  local M SIG
  if [ ! -f "/tmp/.fanprobe" ] && ! hasBMC; then
    # Not every board has every chip; a driver that finds nothing refuses
    # to load, which is the expected outcome.
    for M in it87 nct6683 nct6775 w83627ehf f71882fg dell-smm-hwmon asus-wmi-sensors it5571; do
      modprobe "${M}" >/dev/null 2>&1
    done
  fi
  touch "/tmp/.fanprobe"

  SIG="$(find -L /sys/class/hwmon/ -maxdepth 2 \( -name 'pwm[0-9]' -o -name 'pwm[0-9][0-9]' \) 2>/dev/null | head -1)"
  [ -n "${SIG}" ]
}

###############################################################################
# check CPU Intel(VT-d)/AMD(AMD-Vi)
function checkCPU_VT_d() {
  lsmod | grep -q msr || modprobe msr 2>/dev/null
  # rdmsr prints bare hex without a 0x prefix: bash arithmetic reads "ff07"
  # as a variable name (0) and a zero padded "0000000000000008" as octal (an
  # error). Prefix it and reject anything that is not hex.
  local MSRVAL
  if grep -q "GenuineIntel" /proc/cpuinfo 2>/dev/null; then
    MSRVAL="$(rdmsr 0x3a 2>/dev/null | tr -d '[:space:]')"
    case "${MSRVAL}" in '' | *[!0-9A-Fa-f]*) return 1 ;; esac
    [ "$((0x${MSRVAL} & 0x5))" -eq "$((0x5))" ] && return 0
  elif grep -q "AuthenticAMD" /proc/cpuinfo 2>/dev/null; then
    MSRVAL="$(rdmsr 0xC0010114 2>/dev/null | tr -d '[:space:]')"
    case "${MSRVAL}" in '' | *[!0-9A-Fa-f]*) return 1 ;; esac
    [ "$((0x${MSRVAL} & 0x1))" -eq "$((0x1))" ] && return 0
  fi
  return 1
}

###############################################################################
# check BIOS Intel(VT-d)/AMD(AMD-Vi)
function checkBIOS_VT_d() {
  if grep -q "GenuineIntel" /proc/cpuinfo 2>/dev/null; then
    dmesg 2>/dev/null | grep -iq "DMAR-IR.*DRHD base" && return 0
  elif grep -q "AuthenticAMD" /proc/cpuinfo 2>/dev/null; then
    dmesg 2>/dev/null | grep -iq "AMD-Vi.*enabled" && return 0
  else
    return 1
  fi
}

###############################################################################
# Rebooting
function rebootTo() {
  BUILDDONE="$(readConfigKey "arc.builddone" "${USER_CONFIG_FILE}")"
  # Update and automated mode run unattended: never block on a prompt there, as
  # nobody is at the console to answer it. Rebooting to automated Build Mode with
  # an incomplete build is the expected flow after an update - the build is what
  # the next boot is for.
  if [ "${CONFDONE}" = "true" ] && ([ "${1}" = "automated" ] || [ "${1}" = "junior" ] || [ "${1}" = "dsm" ]); then
    if [ "${BUILDDONE}" != "true" ] || [ ! -f "${MOD_ZIMAGE_FILE}" ] || [ ! -f "${MOD_RDGZ_FILE}" ]; then
      if [ "${ARC_MODE}" = "update" ] || [ "${ARC_MODE}" = "automated" ]; then
        dialog --backtitle "$(backtitle)" --title "Reboot" \
          --infobox "Build is not complete.\nRebooting to finish the build..." 4 45
        sleep 3
      else
        dialog --backtitle "$(backtitle)" --title "Reboot" \
          --aspect 18 --yesno "Build is not complete!\nDSM will not boot.\nDo you want to continue?" 0 0
        if [ $? -ne 0 ]; then
          return 1
        fi
      fi
    fi
  fi
  local MODES="config recovery junior automated update uefi memtest dsm"
  [ -z "${1}" ] && exit 1
  if ! echo "${MODES}" | grep -wq "${1}"; then exit 1; fi
  [ "${1}" = "automated" ] && echo "arc-${MODEL}-${PRODUCTVER}-${ARC_VERSION}" >"${PART1_PATH}/automated"
  [ ! -f "${USER_GRUBENVFILE}" ] && grub-editenv "${USER_GRUBENVFILE}" create
  grub-editenv "${USER_GRUBENVFILE}" set next_entry="${1}"
  exec reboot
}

###############################################################################
# Copy DSM files to the boot partition
# 1 - DSM root path
function copyDSMFiles() {
  if [ -f "${1}/VERSION" ] && [ -f "${1}/grub_cksum.syno" ] && [ -f "${1}/GRUB_VER" ] && [ -f "${1}/zImage" ] && [ -f "${1}/rd.gz" ]; then
    # Remove old model files
    rm -f "${PART1_PATH}/grub_cksum.syno" "${PART1_PATH}/GRUB_VER" "${PART2_PATH}/grub_cksum.syno" "${PART2_PATH}/GRUB_VER" >/dev/null
    rm -f "${ORI_ZIMAGE_FILE}" "${ORI_RDGZ_FILE}" >/dev/null
    # Remove old build files
    rm -f "${MOD_ZIMAGE_FILE}" "${MOD_RDGZ_FILE}" >/dev/null
    # Copy new model files
    cp -f "${1}/grub_cksum.syno" "${PART1_PATH}" || return 1
    cp -f "${1}/GRUB_VER" "${PART1_PATH}" || return 1
    cp -f "${1}/grub_cksum.syno" "${PART2_PATH}" || return 1
    cp -f "${1}/GRUB_VER" "${PART2_PATH}" || return 1
    cp -f "${1}/zImage" "${ORI_ZIMAGE_FILE}" || return 1
    cp -f "${1}/rd.gz" "${ORI_RDGZ_FILE}" || return 1
    # Verify copies landed bit-identical (size match alone can't catch silent
    # bit-flips from flaky media/controllers, so hash the actual content)
    SRC_ZIMAGE_HASH="$(sha256sum "${1}/zImage" 2>/dev/null | awk '{print $1}')"
    DST_ZIMAGE_HASH="$(sha256sum "${ORI_ZIMAGE_FILE}" 2>/dev/null | awk '{print $1}')"
    SRC_RDGZ_HASH="$(sha256sum "${1}/rd.gz" 2>/dev/null | awk '{print $1}')"
    DST_RDGZ_HASH="$(sha256sum "${ORI_RDGZ_FILE}" 2>/dev/null | awk '{print $1}')"
    if [ -z "${SRC_ZIMAGE_HASH}" ] || [ "${DST_ZIMAGE_HASH}" != "${SRC_ZIMAGE_HASH}" ] || [ -z "${SRC_RDGZ_HASH}" ] || [ "${DST_RDGZ_HASH}" != "${SRC_RDGZ_HASH}" ]; then
      rm -f "${ORI_ZIMAGE_FILE}" "${ORI_RDGZ_FILE}" >/dev/null 2>&1
      return 1
    fi
    return 0
  else
    return 1
  fi
}

###############################################################################
# The DSM boot files of a PAT are checked against the loader's DSM table,
# configs/data.yml: for each PAT (by the md5 that names its tar) it lists the
# SHA-256 of its zImage and rd.gz ("zimage", "ramdisk"). The tar carries
# hashes too, but they come with the files they describe: whoever can change
# the one changes the other. data.yml comes with the configs release, so a
# tar changed in arc-dsm afterwards does not match it. The same check as
# fetch_dsm_files in Arc Control's loader-update.lib.sh.
# 1 - model, 2 - pathash, 3 - zimage|ramdisk
# Prints the SHA-256, or nothing
function dsmBootHash() {
  local H
  H="$(yq eval "[.[] | select(tag == \"!!map\" and has(\"${1}\")) | .[\"${1}\"][] | select(.hash == \"${2}\") | .${3}] | .[0] // \"\"" \
    "${D_FILE}" 2>/dev/null | tr -d '[:space:]' | tr 'A-F' 'a-f')"
  [ "${#H}" -eq 64 ] && [ -z "${H//[0-9a-f]/}" ] && printf '%s' "${H}"
}

###############################################################################
# The boot file tar holds only plain files with plain names (and "./"), as
# arc-dsm makes them, so unpacking it cannot write anywhere else or leave a
# symlink behind.
# 1 - tar
function dsmTarOk() {
  tar -tvf "${1}" 2>/dev/null | awk '
    { n++ }
    NF != 6 { bad = 1 }
    substr($1, 1, 1) == "d" && $NF != "./" && $NF != "." { bad = 1 }
    substr($1, 1, 1) != "-" && substr($1, 1, 1) != "d" { bad = 1 }
    substr($1, 1, 1) == "-" && $NF !~ /^(\.\/)?[A-Za-z0-9._-]+$/ { bad = 1 }
    END { exit (bad || !n) }'
}

###############################################################################
# The boot files unpacked in ${1} are the ones data.yml lists for the PAT.
# 1 - directory, 2 - model, 3 - pathash
# Return 0 if both match; the reason goes to stdout otherwise
function checkDSMFiles() {
  local HF WANT HAVE
  for HF in "ramdisk rd.gz" "zimage zImage"; do
    set -- "${1}" "${2}" "${3}" ${HF}
    WANT="$(dsmBootHash "${2}" "${3}" "${4}")"
    if [ -z "${WANT}" ]; then
      echo "The DSM table (configs/data.yml) lists no checksum for this ${5}: update the Configs or the Loader."
      return 1
    fi
    HAVE="$(sha256sum "${1}/${5}" 2>/dev/null | awk '{print $1}')"
    if [ "${WANT}" != "${HAVE}" ]; then
      echo "The DSM Boot File ${5} does not match the checksum in the DSM table."
      return 1
    fi
  done
  return 0
}

###############################################################################
# Fetch the DSM boot set of the configured version and copy it to p2: the
# one kept in users, else arc-dsm's, kept in users for the next build.
# Progress, and why it failed, go to stdout.
# Return 0 if zImage and rd.gz are in place
function fetchDSMFiles() {
  local MODEL PRODUCTVER DSMFULLVER PAT_HASH ARC_OFFLINE DSM_FILE DSM_URL SPACELEFT FILESIZE DLSIZE
  MODEL="$(readConfigKey "model" "${USER_CONFIG_FILE}")"
  PRODUCTVER="$(readConfigKey "productver" "${USER_CONFIG_FILE}")"
  DSMFULLVER="$(readConfigKey "dsmfullver" "${USER_CONFIG_FILE}")"
  [ -z "${DSMFULLVER}" ] && DSMFULLVER="${PRODUCTVER}"
  PAT_HASH="$(readConfigKey "pathash" "${USER_CONFIG_FILE}")"
  ARC_OFFLINE="$(readConfigKey "arc.offline" "${USER_CONFIG_FILE}")"
  if [ -z "${PAT_HASH}" ] || [ "${PAT_HASH:0:1}" = "#" ]; then
    echo "No DSM Boot File is known for this DSM version."
    return 1
  fi
  mkdir -p "${USER_UP_PATH}"
  DSM_FILE="${USER_UP_PATH}/${PAT_HASH}.tar"
  if [ ! -f "${DSM_FILE}" ]; then
    rm -f "${USER_UP_PATH}/"*.tar >/dev/null 2>&1
    if [ "${ARC_OFFLINE}" = "true" ]; then
      echo "Offline Mode: DSM Boot File is missing."
      return 1
    fi
    echo "Downloading DSM Boot Files..."
    DSM_URL="https://raw.githubusercontent.com/AuxXxilium/arc-dsm/new/files/${MODEL/+/%2B}/${DSMFULLVER}/${PAT_HASH}.tar"
    SPACELEFT=$(df --block-size=1 "${PART3_PATH}" 2>/dev/null | awk 'NR==2 {print $4}')
    FILESIZE=$(curl -sLI --proto '=https' -m 10 "${DSM_URL}" | grep -i Content-Length | tail -n 1 | tr -d '\r\n' | awk '{print $2}')
    if [ ${FILESIZE:-0} -ge ${SPACELEFT:-0} ]; then
      DSM_FILE="${TMP_PATH}/${PAT_HASH}.tar"
    fi
    # A failed download leaves no partial file to be taken for a kept one
    if ! curl -fsL --proto '=https' --proto-redir '=https' --retry 3 --retry-delay 5 -m 300 "${DSM_URL}" -o "${DSM_FILE}" 2>/dev/null; then
      rm -f "${DSM_FILE}"
      echo "DSM Boot Files download failed. Check the network, and the date and time (a wrong clock fails the certificate check)."
      return 1
    fi
    DLSIZE=$(stat -c%s "${DSM_FILE}" 2>/dev/null || echo 0)
    if [ -n "${FILESIZE}" ] && [ "${FILESIZE}" -gt 0 ] && [ "${DLSIZE}" -lt "${FILESIZE}" ]; then
      rm -f "${DSM_FILE}"
      echo "Download incomplete (${DLSIZE}/${FILESIZE} bytes). Please retry."
      return 1
    fi
  fi
  echo "Copying DSM Boot Files..."
  rm -rf "${UNTAR_PAT_PATH}"
  mkdir -p "${UNTAR_PAT_PATH}"
  if ! dsmTarOk "${DSM_FILE}" || ! tar -xf "${DSM_FILE}" -C "${UNTAR_PAT_PATH}" 2>/dev/null; then
    rm -f "${DSM_FILE}"
    rm -rf "${UNTAR_PAT_PATH}"
    echo "DSM Boot Files are corrupt or incomplete."
    return 1
  fi
  # Checked against data.yml before anything reaches p2, also a tar kept from
  # an earlier download. Until now only against the hashes in the same tar.
  if ! checkDSMFiles "${UNTAR_PAT_PATH}" "${MODEL}" "${PAT_HASH}"; then
    rm -f "${DSM_FILE}"
    rm -rf "${UNTAR_PAT_PATH}"
    return 1
  fi
  if ! copyDSMFiles "${UNTAR_PAT_PATH}" 2>/dev/null; then
    rm -f "${DSM_FILE}"
    rm -rf "${UNTAR_PAT_PATH}"
    echo "DSM Boot Files are corrupt or incomplete."
    return 1
  fi
  rm -rf "${UNTAR_PAT_PATH}"
  return 0
}

###############################################################################
# Patch the DSM ramdisk and kernel on p2 into initrd-dsm and zImage-dsm
# Return 0 on success, 1 if the ramdisk failed, 2 if the kernel did
function patchDSMImage() {
  echo -e ">> patching Ramdisk..."
  if ! ${ARC_PATH}/ramdisk-patch.sh || [ ! -s "${MOD_RDGZ_FILE}" ]; then
    echo -e ">> Ramdisk patching failed!"
    [ -f "${LOG_FILE}" ] && echo -e ">> Error details:" && cat "${LOG_FILE}"
    echo
    return 1
  fi
  echo
  echo -e ">> patching Kernel..."
  if ! ${ARC_PATH}/zimage-patch.sh || [ ! -s "${MOD_ZIMAGE_FILE}" ]; then
    echo -e ">> Kernel patching failed!"
    [ -f "${LOG_FILE}" ] && echo -e ">> Error details:" && cat "${LOG_FILE}"
    echo
    return 2
  fi
  echo
  return 0
}

###############################################################################
# After a failed patch: the version's boot set once more, when it is known to
# be the version on p2, so a DSM update is never swapped for an older set.
# - zImage or rd.gz missing: the configured version's, as a build fetches it.
# - the kernel failed: the ramdisk patched, so the config holds the version
#   it names; a zImage DSM wrote incompletely, or a damaged copy, is replaced
#   from a fresh download, or the kept set when offline.
# A ramdisk that does not unpack names no version, and nothing is fetched.
# 1 - patchDSMImage's return code
# Return 0 if the boot set was fetched and copied to p2
function refetchDSMFiles() {
  local PLATFORM MODEL DSMFULLVER BUILDNUM SMALLNUM PAT_HASH HASH_CUR
  PAT_HASH="$(readConfigKey "pathash" "${USER_CONFIG_FILE}")"
  if [ ! -f "${ORI_ZIMAGE_FILE}" ] || [ ! -f "${ORI_RDGZ_FILE}" ]; then
    echo -e ">> DSM Boot Files are missing - fetching them..."
  elif [ "${1}" = "2" ]; then
    PLATFORM="$(readConfigKey "platform" "${USER_CONFIG_FILE}")"
    MODEL="$(readConfigKey "model" "${USER_CONFIG_FILE}")"
    DSMFULLVER="$(readConfigKey "dsmfullver" "${USER_CONFIG_FILE}")"
    BUILDNUM="$(readConfigKey "buildnum" "${USER_CONFIG_FILE}")"
    SMALLNUM="$(readConfigKey "smallnum" "${USER_CONFIG_FILE}")"
    HASH_CUR="$(readConfigKey "${PLATFORM}.\"${MODEL}\".\"${DSMFULLVER}-${BUILDNUM}-${SMALLNUM}\".hash" "${D_FILE}")"
    if [ -z "${HASH_CUR}" ] || [ "${HASH_CUR}" != "${PAT_HASH}" ]; then
      echo -e ">> No DSM Boot Files are known for DSM ${DSMFULLVER}-${BUILDNUM}-${SMALLNUM} - nothing to fetch."
      return 1
    fi
    echo -e ">> fetching the DSM Boot Files of DSM ${DSMFULLVER}-${BUILDNUM}-${SMALLNUM} again..."
    [ "$(readConfigKey "arc.offline" "${USER_CONFIG_FILE}")" = "false" ] && rm -f "${USER_UP_PATH}/${PAT_HASH}.tar" >/dev/null 2>&1
  else
    return 1
  fi
  if ! fetchDSMFiles; then
    echo
    return 1
  fi
  echo
  return 0
}

###############################################################################
# Livepatch
function livepatch() {
  PVALID="false"
  PRODUCTVER="$(readConfigKey "productver" "${USER_CONFIG_FILE}")"
  MODEL="$(readConfigKey "model" "${USER_CONFIG_FILE}")"
  PLATFORM="$(readConfigKey "platform" "${USER_CONFIG_FILE}")"
  DSMFULLVER="$(readConfigKey "dsmfullver" "${USER_CONFIG_FILE}")"
  BUILDNUM="$(readConfigKey "buildnum" "${USER_CONFIG_FILE}")"
  SMALLNUM="$(readConfigKey "smallnum" "${USER_CONFIG_FILE}")"
  PAT_URL="$(readConfigKey "paturl" "${USER_CONFIG_FILE}")"
  PAT_HASH="$(readConfigKey "pathash" "${USER_CONFIG_FILE}")"

  PAT_URL_UPDATE="$(readConfigKey "${PLATFORM}.\"${MODEL}\".\"${DSMFULLVER}-${BUILDNUM}-${SMALLNUM}\".url" "${D_FILE}")"
  PAT_HASH_UPDATE="$(readConfigKey "${PLATFORM}.\"${MODEL}\".\"${DSMFULLVER}-${BUILDNUM}-${SMALLNUM}\".hash" "${D_FILE}")"

  if [ -n "${PAT_URL_UPDATE}" ] && [ -n "${PAT_HASH_UPDATE}" ] && { [ "${PAT_URL}" != "${PAT_URL_UPDATE}" ] || [ "${PAT_HASH}" != "${PAT_HASH_UPDATE}" ]; }; then
    PAT_URL="${PAT_URL_UPDATE}"
    PAT_HASH="${PAT_HASH_UPDATE}"
    writeConfigKey "paturl" "${PAT_URL}" "${USER_CONFIG_FILE}"
    writeConfigKey "pathash" "${PAT_HASH}" "${USER_CONFIG_FILE}"
    # The zImage and rd.gz on p2 are the ones DSM's own update wrote, and an
    # update package has no full boot set to take them from again: they stay
    # and are what gets patched. Only the old version's kept boot set goes.
    rm -f "${USER_UP_PATH}/"*.tar >/dev/null 2>&1 || true
  fi

  patchDSMImage
  PRC=$?
  if [ ${PRC} -ne 0 ] && refetchDSMFiles ${PRC}; then
    echo -e ">> patching again with the fetched DSM Boot Files..."
    echo
    patchDSMImage
    PRC=$?
  fi
  [ ${PRC} -eq 0 ] && PVALID="true" || PVALID="false"
  if [ "${PVALID}" = "false" ]; then
    echo -e ">> DSM Image patching failed - aborting build."
    # Remove partial/invalid build outputs so a stale MOD file is never booted
    rm -f "${MOD_ZIMAGE_FILE}" "${MOD_RDGZ_FILE}" >/dev/null 2>&1
    sleep 5
    exit 1
  elif [ "${PVALID}" = "true" ]; then
    ZIMAGE_HASH="$(sha256sum "${ORI_ZIMAGE_FILE}" 2>/dev/null | awk '{print $1}')"
    writeConfigKey "zimage-hash" "${ZIMAGE_HASH}" "${USER_CONFIG_FILE}"
    RAMDISK_HASH="$(sha256sum "${ORI_RDGZ_FILE}" 2>/dev/null | awk '{print $1}')"
    writeConfigKey "ramdisk-hash" "${RAMDISK_HASH}" "${USER_CONFIG_FILE}"
    echo -e ">> DSM Image patched!"
  fi
}

###############################################################################
# Region, Timezone, Keyboard Layout and Offline Mode, once per boot (init.sh).
# The region lookup is the online check: no answer means offline. The user
# can switch Offline Mode in the menu afterwards, until the next boot.
###############################################################################
# Set the clock from NTP once the network is up. The loader checks the
# certificate of everything it downloads, and a clock far off - a flat CMOS
# battery, a VM without its host's time - makes every certificate look
# expired or not yet valid. Only the running loader's clock: the RTC, which
# DSM reads, is left as it is. A clock still earlier than this loader was
# built is reported, never worked around.
function syncClock() {
  [ -f "/.dockerenv" ] && return 0
  timeout 15 ntpd -n -q -p pool.ntp.org -p time.cloudflare.com >/dev/null 2>&1 || true
  local BUILT
  BUILT="$(stat -c %Y "${ARC_PATH}/init.sh" 2>/dev/null || echo 0)"
  if [ "$(date +%s)" -lt "${BUILT}" ]; then
    echo -e "\033[1;31mThe clock reads $(date '+%Y-%m-%d %H:%M'), before this loader was built: downloads will fail their certificate check. Set the date and time in the BIOS.\033[0m"
  fi
  return 0
}

function onlineCheck() {
  local GEO TZ COUNTRY
  GEO="$(curl -m 10 -s "http://ip-api.com/line?fields=countryCode,timezone" 2>/dev/null)"
  TZ="$(echo "${GEO}" | grep -m1 -E '^[A-Za-z_]+/[A-Za-z0-9_/+-]+$')"
  COUNTRY="$(echo "${GEO}" | grep -m1 -E '^[A-Z]{2}$')"
  if [ -n "${TZ}" ]; then
    writeConfigKey "arc.offline" "false" "${USER_CONFIG_FILE}"
    syncClock
    REGION="${TZ%%/*}"
    TIMEZONE="${TZ#*/}"
    writeConfigKey "time.region" "${REGION}" "${USER_CONFIG_FILE}"
    writeConfigKey "time.timezone" "${TIMEZONE}" "${USER_CONFIG_FILE}"
  else
    writeConfigKey "arc.offline" "true" "${USER_CONFIG_FILE}"
    REGION="$(readConfigKey "time.region" "${USER_CONFIG_FILE}")"
    TIMEZONE="$(readConfigKey "time.timezone" "${USER_CONFIG_FILE}")"
  fi
  [ -n "${TIMEZONE}" ] && [ -n "${REGION}" ] && ln -sf "/usr/share/zoneinfo/${REGION}/${TIMEZONE}" /etc/localtime
  KEYMAP="$(echo "${COUNTRY}" | tr '[:upper:]' '[:lower:]')"
  [ -z "${KEYMAP}" ] && KEYMAP="$(readConfigKey "keymap" "${USER_CONFIG_FILE}")"
  [ -z "${KEYMAP}" ] && KEYMAP="us"
  LAYOUT="$(readConfigKey "layout" "${USER_CONFIG_FILE}")"
  if [ -z "${LAYOUT}" ]; then
    [ -n "${KEYMAP}" ] && KEYMAP="$(echo ${KEYMAP} | tr '[:upper:]' '[:lower:]' | tr -d '[:space:]' | tr -d '[:punct:]' | tr -d '[:digit:]')"
    loadkeys "${KEYMAP}" 2>/dev/null
    writeConfigKey "keymap" "${KEYMAP}" "${USER_CONFIG_FILE}"
  fi
}

###############################################################################
# Latest release tag into NEWTAG, empty if not newer or in Offline Mode
function updateCheck() {
  NEWTAG=""
  [ "$(readConfigKey "arc.offline" "${USER_CONFIG_FILE}")" = "true" ] && return 0
  local ARC_VERSION_BASE="${ARC_VERSION%%[a-z]*}"
  local ARC_VERSION_BETA="${ARC_VERSION#${ARC_VERSION_BASE}}"
  NEWTAG="$(curl -m 10 -sL "${API_URL}" | jq -r 'if type=="array" then .[].tag_name // empty else empty end' 2>/dev/null | grep -v "dev" | sort -rV | sed -n 1p)"
  if [ -n "${ARC_VERSION_BETA}" ] && [ -n "${BETA_API_URL}" ]; then
    local BETANEWTAG
    BETANEWTAG="$(curl -m 10 -sL "${BETA_API_URL}" | jq -r 'if type=="array" then .[].tag_name // empty else empty end' 2>/dev/null | grep -v "dev" | sort -rV | sed -n 1p)"
    if [ -n "${BETANEWTAG}" ] && [ -n "${NEWTAG}" ]; then
      versionGE "${NEWTAG%%[a-z]*}" "${BETANEWTAG%%[a-z]*}" || NEWTAG="${BETANEWTAG}"
    elif [ -n "${BETANEWTAG}" ]; then
      NEWTAG="${BETANEWTAG}"
    fi
  fi
  if [ -n "${NEWTAG}" ]; then
    versionGE "${ARC_VERSION_BASE}" "${NEWTAG%%[a-z]*}" && NEWTAG=""
  fi
}

###############################################################################
# Check System
# shellcheck disable=SC2034 # AESSYS and CPUFREQ are read by sysinfo
function systemCheck() {
  # Get Loader Disk Bus
  [ -f "/usr/arc/.mountloader" ] && . "/usr/arc/.mountloader"
  BUS=$(getBus "${LOADER_DISK}")
  [ -z "${LOADER_DISK}" ] && die "Loader Disk not found!"
  # Check for Hypervisor
  MEV="$(virt-what 2>/dev/null | head -1)"
  [ -z "${MEV}" ] && MEV="physical"
  # Check for AES Support
  if grep -q "^flags.*aes.*" /proc/cpuinfo; then
    AESSYS="true"
  else
    AESSYS="false"
  fi
  # Check for CPU Frequency Scaling
  if ls /sys/devices/system/cpu/cpufreq/*/* 1>/dev/null 2>&1; then
    CPUFREQ="true"
  else
    CPUFREQ="false"
  fi
  # Check for CPU Count
  CPUCHT="$(grep -c ^processor /proc/cpuinfo 2>/dev/null)"
  CPUCNT="$(awk -F': ' '/^physical id/{p=$2} /^core id/{print p","$2}' /proc/cpuinfo 2>/dev/null | sort -u | wc -l)"
  [ -z "${CPUCNT}" ] || [ "${CPUCNT}" -eq 0 ] && CPUCNT="${CPUCHT}"
  # Check for Arc Patch
  ARC_PATCH="$(readConfigKey "arc.patch" "${USER_CONFIG_FILE}")"
  KEYMAP="$(readConfigKey "keymap" "${USER_CONFIG_FILE}")"
  arc_mode
  getnetinfo
  getdiskinfo
  getmap
}

###############################################################################
# Generate Access Token
function genAccessToken () {
  CPU_ID="$(dmidecode -t 4 | grep ID | sed 's/.*ID://;s/ //g' | head -1)"
  NIC_MACS=$(find /sys/class/net/ -mindepth 1 -maxdepth 1 -name 'eth*' -exec basename {} \; | sort | while read NIC; do
    MAC=$(cat "/sys/class/net/${NIC}/address" 2>/dev/null | sed 's/://g')
    echo "${MAC}"
  done | sort)
  NIC_MAC="$(echo "${NIC_MACS}" | head -1)"
  echo "${CPU_ID} ${NIC_MAC}" | sha256sum | awk '{print $1}' | cut -c1-16
}

###############################################################################
# Check if port is valid
function check_port() {
  if [ -z "${1}" ]; then
    return 0
  else
    if [[ "${1}" =~ ^[0-9]+$ ]] && [ "${1}" -ge 0 ] && [ "${1}" -le 65535 ]; then
      return 0
    else
      return 1
    fi
  fi
}

###############################################################################
# bootwait SSH/Web
function _bootwait() {
  BOOTWAIT="$(readConfigKey "bootwait" "${USER_CONFIG_FILE}")"
  [ -z "${BOOTWAIT}" ] && BOOTWAIT="5"
  busybox w 2>/dev/null | awk '{print $1" "$2" "$4" "$5" "$6}' >WB
  MSG=""
  while [ "${BOOTWAIT}" -gt 0 ]; do
    sleep 1
    BOOTWAIT=$((BOOTWAIT - 1))
    echo -en "\r${MSG}"
    busybox w 2>/dev/null | awk '{print $1" "$2" "$4" "$5" "$6}' >WC
    if ! diff WB WC >/dev/null 2>&1; then
      echo -en "\r\033[1;33mAccess to SSH/Web detected and boot is interrupted. Rebooting to config...\033[0m\n"
      rm -f WB WC
      sleep 5
      rebootTo "config"
    fi
  done
  rm -f WB WC
}

###############################################################################
# check and fix the DSM root partition
# 1 - DSM root path
function fixDSMRootPart() {
  if mdadm --detail "${1}" 2>/dev/null | grep -i "State" | grep -iEq "active|FAILED|Not Started"; then
    mdadm --stop "${1}" >/dev/null 2>&1
    mdadm --assemble --scan >/dev/null 2>&1
    T="$(blkid -o value -s TYPE "${1}" 2>/dev/null | sed 's/linux_raid_member/ext4/')"
    if [ "${T}" = "btrfs" ]; then
      btrfs check --readonly "${1}" >/dev/null 2>&1
    else
      fsck "${1}" >/dev/null 2>&1
    fi
  fi
}

###############################################################################
# Read Data
# shellcheck disable=SC2034 # the values are read by arc.sh and arc-functions.sh
function readData() {
  # Get DSM Data from Config
  MODEL="$(readConfigKey "model" "${USER_CONFIG_FILE}")"
  LKM="$(readConfigKey "lkm" "${USER_CONFIG_FILE}")"
  if [ -n "${MODEL}" ]; then
    PLATFORM="$(readConfigKey "platform" "${USER_CONFIG_FILE}")"
    DT="$(readConfigKey "platforms.${PLATFORM}.dt" "${P_FILE}")"
    PRODUCTVER="$(readConfigKey "productver" "${USER_CONFIG_FILE}")"
    KVER="$(readConfigKey "platforms.${PLATFORM}.productvers.\"${PRODUCTVER}\".kver" "${P_FILE}")"
    KPRE="$(readConfigKey "platforms.${PLATFORM}.productvers.\"${PRODUCTVER}\".kpre" "${P_FILE}")"
    BUILDNUM="$(readConfigKey "buildnum" "${USER_CONFIG_FILE}")"
    SMALLNUM="$(readConfigKey "smallnum" "${USER_CONFIG_FILE}")"
  fi

  # Get Arc Data from Config
  ARC_PATCH="$(readConfigKey "arc.patch" "${USER_CONFIG_FILE}")"
  ACCESS_TOKEN="$(genAccessToken)"
  USERID="$(readConfigKey "arc.userid" "${USER_CONFIG_FILE}")"
  EXTERNALCONTROLLER="$(readConfigKey "device.externalcontroller" "${USER_CONFIG_FILE}")"
  SATACONTROLLER="$(readConfigKey "device.satacontroller" "${USER_CONFIG_FILE}")"
  SASCONTROLLER="$(readConfigKey "device.sascontroller" "${USER_CONFIG_FILE}")"
  SCSICONTROLLER="$(readConfigKey "device.scsicontroller" "${USER_CONFIG_FILE}")"
  RAIDCONTROLLER="$(readConfigKey "device.raidcontroller" "${USER_CONFIG_FILE}")"

  # Advanced Config
  ARC_OFFLINE="$(readConfigKey "arc.offline" "${USER_CONFIG_FILE}")"
  BOOTIPWAIT="$(readConfigKey "bootipwait" "${USER_CONFIG_FILE}")"
  DIRECTBOOT="$(readConfigKey "directboot" "${USER_CONFIG_FILE}")"
  EMMCBOOT="$(readConfigKey "emmcboot" "${USER_CONFIG_FILE}")"
  USBMOUNT="$(readConfigKey "usbmount" "${USER_CONFIG_FILE}")"
  FANCONTROL="$(readConfigKey "fancontrol" "${USER_CONFIG_FILE}")"
  KERNEL="$(readConfigKey "kernel" "${USER_CONFIG_FILE}")"
  KERNELLOAD="$(readConfigKey "kernelload" "${USER_CONFIG_FILE}")"
  KERNELPANIC="$(readConfigKey "kernelpanic" "${USER_CONFIG_FILE}")"
  GOVERNOR="$(readConfigKey "governor" "${USER_CONFIG_FILE}")"
  ODP="$(readConfigKey "odp" "${USER_CONFIG_FILE}")"
  RD_COMPRESSED="$(readConfigKey "rd-compressed" "${USER_CONFIG_FILE}")"
  SATADOM="$(readConfigKey "satadom" "${USER_CONFIG_FILE}")"
  REMAP="$(readConfigKey "arc.remap" "${USER_CONFIG_FILE}")"
  CONSOLEBLANK="$(readConfigKey "arc.consoleblank" "${USER_CONFIG_FILE}")"

  # Get Config/Build Status
  CONFDONE="$(readConfigKey "arc.confdone" "${USER_CONFIG_FILE}")"
  [ "${CONFDONE}" = "false" ] && writeConfigKey "arc.builddone" "false" "${USER_CONFIG_FILE}"
  BUILDDONE="$(readConfigKey "arc.builddone" "${USER_CONFIG_FILE}")"

  # Development Mode
  DEVELOPMENT_MODE="$(readConfigKey "arc.dev" "${USER_CONFIG_FILE}")"

  # Remote Assistance
  REMOTEASSISTANCE="$(readConfigKey "arc.remoteassistance" "${USER_CONFIG_FILE}")"
  if [ "${ARC_MODE}" = "config" ] && [ "${REMOTEASSISTANCE}" = "true" ] && [ ! -f "${TMP_PATH}/remote.lock" ]; then
    remoteAssistance
  fi
}

###############################################################################
# Menu functions
function write_menu() {
  echo "${1} \"${2}\" " >>"${TMP_PATH}/menu"
}

function write_menu_value() {
  echo "${1} \"${2}: \Z4${3:-none}\Zn\" " >>"${TMP_PATH}/menu"
}

################################################################################
# Function to check if a value exists in an array
# Arguments:
#   1 - Value to search for
#   2 - Array elements
# Returns:
#   0 if the value exists in the array, 1 otherwise
function is_in_array() {
  local value="${1}"
  shift
  local array=("$@")

  # Check if the array is non-empty
  if [ "${#array[@]}" -eq 0 ]; then
    return 1
  fi

  # Iterate through the array to find the value
  for element in "${array[@]}"; do
    if [[ "${element}" == "${value}" ]]; then
      return 0
    fi
  done

  return 1
}

###############################################################################
# Send a webhook notification
# 1 - webhook url
# 2 - message (optional)
function sendWebhook() {
  local URL="${1}"
  local MSGT="${ARC_TITLE}"
  local MSGC="${2:-"test at $(date +'%Y-%m-%d %H:%M:%S')"}"

  [ -z "${URL}" ] && return 1

  # Discord's webhooks post "content" and answer title and text with 400
  local DATA="{\"title\":\"${MSGT}\", \"text\":\"${MSGC}\"}"
  case "${URL}" in
  *discord.com/api/webhooks* | *discordapp.com/api/webhooks*) DATA="{\"content\":\"**${MSGT}**: ${MSGC}\"}" ;;
  esac
  curl -sL -m 15 -X POST -H "Content-Type: application/json" -d "${DATA}" "${URL}" >/dev/null 2>&1
  return $?
}

###############################################################################
# Send a discord notification
# 1 - userid
# 2 - message (optional)
function sendDiscord() {
  local USERID="${1}"
  local MSGT="${ARC_TITLE}"
  local MSGC="${2:-"test at $(date +'%Y-%m-%d %H:%M:%S')"}"
  [ -z "${USERID}" ] && return 1

  local MESSAGE="**${MSGT}**: ${MSGC}"
  local ENCODED_MSG
  ENCODED_MSG="$(echo "${MESSAGE}" | jq -sRr @uri)"
  curl -sL -m 15 "https://arc.auxxxilium.tech/notify.php?id=${USERID}&message=${ENCODED_MSG}" >/dev/null 2>&1
  return $?
}

###############################################################################
# Get Board Name
function getBoardName() {
  local b v
  b="$(dmidecode -s system-product-name 2>/dev/null || true)"
  b="$(echo "${b}" | awk '{$1=$1; print}')"
  if [ -z "${b}" ] || echo "${b}" | grep -Eq "O\.E\.M\.|System|Synoden|Default string"; then
    b="$(dmidecode -s baseboard-product-name 2>/dev/null || true)"
    b="$(echo "${b}" | awk '{$1=$1; print}')"
  fi
  v="$(dmidecode -s system-manufacturer 2>/dev/null || true)"
  v="$(echo "${v}" | awk '{$1=$1; print}')"
  if [ -z "${v}" ] || echo "${v}" | grep -Eq "O\.E\.M\.|System|Synoden|Default string"; then
    v="$(dmidecode -s baseboard-manufacturer 2>/dev/null || true)"
    v="$(echo "${v}" | awk '{$1=$1; print}')"
  fi
  if [ -n "${v}" ] && [ -n "${b}" ]; then
    BOARD="${v} ${b}"
  elif [ -n "${v}" ]; then
    BOARD="${v}"
  elif [ -n "${b}" ]; then
    BOARD="${b}"
  else
    BOARD="not available"
  fi
  echo "${BOARD}" | awk '{$1=$1; print}'
}

###############################################################################
# Reset build
function resetBuild() {
  writeConfigKey "arc.builddone" "false" "${USER_CONFIG_FILE}"
  BUILDDONE="$(readConfigKey "arc.builddone" "${USER_CONFIG_FILE}")"
  rm -f "${MOD_ZIMAGE_FILE}" "${MOD_RDGZ_FILE}" >/dev/null 2>&1 || true
}

function resetBuildstatus() {
  writeConfigKey "arc.builddone" "false" "${USER_CONFIG_FILE}"
  BUILDDONE="$(readConfigKey "arc.builddone" "${USER_CONFIG_FILE}")"
}

