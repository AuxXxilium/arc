#!/usr/bin/env bash
#
# Copyright (C) 2026 AuxXxilium <https://github.com/AuxXxilium>
#
# This is free software, licensed under the MIT License.
# See /LICENSE for more information.
#

###############################################################################
# Initialize environment
LOCKFILE="/tmp/.bootlock"
exec 200>"$LOCKFILE"
flock -n 200 || { echo "Boot is in progress. Exiting."; exit 0; }

[[ -z "${ARC_PATH}" || ! -d "${ARC_PATH}/include" ]] && ARC_PATH="$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd)"

. "${ARC_PATH}/include/functions.sh"

arc_mode || die "Bootmode not found!"

# Clear logs for dbgutils addons
rm -rf "${PART1_PATH}/logs" >/dev/null 2>&1 || true

# Get Loader Disk Bus
[ -z "${LOADER_DISK}" ] && die "Loader Disk not found!"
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
[ "${EFI}" -eq 1 ] && TITLE+=" UEFI" || TITLE+=" BIOS"
TITLE+=" | Device: ${BUS} | Mode: ${ARC_MODE}"
echo -e "\033[1;37m$(printf '%*s' $(((${#TITLE} + ${COLUMNS}) / 2)) "${TITLE}")\033[0m"

# A network boot: DSM's synoboot2 was RAM; what it saved of it goes back first
[ "${BUS}" = "pxe" ] && restoreRamBoot

# Check if DSM zImage/Ramdisk is changed, patch it if necessary, update Files if necessary
ZIMAGE_HASH="$(readConfigKey "zimage-hash" "${USER_CONFIG_FILE}")"
ZIMAGE_HASH_CUR="$(sha256sum "${ORI_ZIMAGE_FILE}" 2>/dev/null | awk '{print $1}')"
RAMDISK_HASH="$(readConfigKey "ramdisk-hash" "${USER_CONFIG_FILE}")"
RAMDISK_HASH_CUR="$(sha256sum "${ORI_RDGZ_FILE}" 2>/dev/null | awk '{print $1}')"
if [ "${ZIMAGE_HASH_CUR}" != "${ZIMAGE_HASH}" ] || [ "${RAMDISK_HASH_CUR}" != "${RAMDISK_HASH}" ]; then
  echo
  livepatch
fi
echo

# Read model/system variables
PLATFORM="$(readConfigKey "platform" "${USER_CONFIG_FILE}")"
MODEL="$(readConfigKey "model" "${USER_CONFIG_FILE}")"
PRODUCTVER="$(readConfigKey "productver" "${USER_CONFIG_FILE}")"
BUILDNUM="$(readConfigKey "buildnum" "${USER_CONFIG_FILE}")"
SMALLNUM="$(readConfigKey "smallnum" "${USER_CONFIG_FILE}")"
KERNEL="$(readConfigKey "kernel" "${USER_CONFIG_FILE}")"
KVER="$(readConfigKey "platforms.${PLATFORM}.productvers.\"${PRODUCTVER}\".kver" "${P_FILE}")"
# A network boot: DSM's synoboot in RAM needs a 5.10 kernel (see makearc)
[ "${BUS}" = "pxe" ] && [ "${KVER:0:1}" != "5" ] && die "Network boot needs a model with a 5.10 kernel: ${MODEL} has ${KVER}"
CPU="$(grep -m1 'model name' /proc/cpuinfo 2>/dev/null | cut -d: -f2 | sed -E 's/@ [0-9.]+[[:space:]]*GHz//g' | sed -E 's/ CPU//g' | sed -E 's/^[[:space:]]*//')"
CPUCHT="$(grep -c ^processor /proc/cpuinfo 2>/dev/null)"
CPUCNT="$(awk -F': ' '/^physical id/{p=$2} /^core id/{print p","$2}' /proc/cpuinfo 2>/dev/null | sort -u | wc -l)"
[ -z "${CPUCNT}" ] || [ "${CPUCNT}" -eq 0 ] && CPUCNT="${CPUCHT}"
RAMTOTAL="$(awk '/MemTotal:/ {printf "%.0f\n", $2 / 1024 / 1024 + 0.5}' /proc/meminfo 2>/dev/null)"
BOARD="$(getBoardName)"
MEV="$(virt-what 2>/dev/null | head -1)"
GOVERNOR="$(readConfigKey "governor" "${USER_CONFIG_FILE}")"
USBMOUNT="$(readConfigKey "usbmount" "${USER_CONFIG_FILE}")"
BUILDDONE="$(readConfigKey "arc.builddone" "${USER_CONFIG_FILE}")"

# Build Sanity Check
if [ "${BUILDDONE}" = "false" ]; then
  echo "Build not completed!"
  echo "Please run the loader build script again!"
  echo "Rebooting to config mode in 10 seconds..."
  sleep 10
  rebootTo "config"
  exit 0
fi

# Show Loader Info
DSMINFO="$(readConfigKey "bootscreen.dsminfo" "${USER_CONFIG_FILE}")"
SYSTEMINFO="$(readConfigKey "bootscreen.systeminfo" "${USER_CONFIG_FILE}")"
DISKINFO="$(readConfigKey "bootscreen.diskinfo" "${USER_CONFIG_FILE}")"
ACCESSTOKENINFO="$(readConfigKey "bootscreen.accesstokeninfo" "${USER_CONFIG_FILE}")"
if [ -f "${PART1_PATH}/GRUB_VER" ]; then
  SYS_MODEL="$(_get_conf_kv "${PART1_PATH}/GRUB_VER" "MODEL")"
fi
if [ "${DSMINFO}" = "true" ]; then
  echo -e "\033[1;34mDSM\033[0m"
  echo -e "Model: \033[1;37m${MODEL} (${SYS_MODEL})\033[0m"
  echo -e "Platform: \033[1;37m${PLATFORM}\033[0m"
  echo -e "Version: \033[1;37m${PRODUCTVER} (${BUILDNUM}$([ "${SMALLNUM:-0}" = "0" ] && echo "u${SMALLNUM:-0}"))\033[0m"
  echo -e "Kernel: \033[1;37m${KERNEL} (${KVER})\033[0m"
  echo
fi
if [ "${SYSTEMINFO}" = "true" ]; then
  echo -e "\033[1;34mSystem\033[0m"
  echo -e "CPU: \033[1;37m${CPU} (Cores: ${CPUCNT} | Threads: ${CPUCHT})\033[0m"
  echo -e "Board: \033[1;37m${BOARD}\033[0m"
  echo -e "Memory: \033[1;37m${RAMTOTAL}GB\033[0m"
  echo -e "Governor: \033[1;37m${GOVERNOR:-performance}\033[0m"
  echo -e "Type: \033[1;37m${MEV:-physical}\033[0m"
  [ "${USBMOUNT}" = "true" ] && echo -e "USB Mount: \033[1;37m${USBMOUNT}\033[0m"
  echo -e "Boottime: \033[1;37m$(date +"%Y-%m-%d %H:%M:%S")\033[0m"
  echo
fi
if [ "${DISKINFO}" = "true" ]; then
  echo -e "\033[1;34mDisks\033[0m"
  echo -e "Disks: \033[1;37m$(lsblk -dpno NAME | grep -v "${LOADER_DISK}" | wc -l)\033[0m"
  echo
fi
if [ "${ACCESSTOKENINFO}" = "true" ]; then
  echo -e "\033[1;34mAccess Token\033[0m"
  echo -e "Access Token: \033[1;37m$(genAccessToken)\033[0m"
  echo
fi

if [ "${PLATFORM}" = "epyc7003ntb" ]; then
  # PAS7700: the system goes on NVMe drives (both storage modes) or, in
  # classic mode, on SATA/SAS disks too. No M.2 addon is involved.
  if [ "$(readConfigKey "pasmode" "${USER_CONFIG_FILE}")" = "nvme" ]; then
    if [ -z "$(lsblk -dpno NAME 2>/dev/null | grep -E '^/dev/nvme[0-9]+n[0-9]+$' | grep -vx "${LOADER_DISK}")" ]; then
      printf "\033[1;31m*** %s ***\033[0m\n" "Warning: PAS Storage Mode NVMe only needs NVMe drives for system installation."
    fi
  elif [ -z "$(lsblk -dpno NAME 2>/dev/null | grep -E '^/dev/(nvme[0-9]+n[0-9]+|sd[a-z]+)$' | grep -vx "${LOADER_DISK}")" ]; then
    printf "\033[1;31m*** %s ***\033[0m\n" "Warning: Please insert at least one NVMe, SATA or SAS disk for system installation."
  fi
elif readConfigMap "addons" "${USER_CONFIG_FILE}" | grep -q nvmesystem; then
  [ -z "$(find /dev -maxdepth 1 -name 'nvme*' 2>/dev/null | grep -vE "${LOADER_DISK}[0-9]?$")" ] && printf "\033[1;31m*** %s ***\033[0m\n" "Warning: Please insert at least one m.2 disk for system installation."
else
  if [ -z "$(find /dev -maxdepth 1 \( -name 'sd*' -o -name 'sg*' \) 2>/dev/null | grep -vE "${LOADER_DISK}[0-9]?$")" ]; then
    printf "\033[1;31m*** %s ***\033[0m\n" "Warning: Please insert at least one SATA, SAS or SCSI disk for system installation."
  fi
fi

if checkBIOS_VT_d && [ "${KVER:0:1}" -lt 5 ]; then
  echo -e "\033[1;31m*** Warning: Recommend disabling Intel(VT-d)/AMD(AMD-V) in BIOS/UEFI settings. ***\033[0m"
  echo
fi

# Read boot variables
VID="$(readConfigKey "vid" "${USER_CONFIG_FILE}")"
PID="$(readConfigKey "pid" "${USER_CONFIG_FILE}")"
SN="$(readConfigKey "sn" "${USER_CONFIG_FILE}")"
KERNELPANIC="$(readConfigKey "kernelpanic" "${USER_CONFIG_FILE}")"
DT="$(readConfigKey "platforms.${PLATFORM}.dt" "${P_FILE}")"
KVER="$(readConfigKey "platforms.${PLATFORM}.productvers.\"${PRODUCTVER}\".kver" "${P_FILE}")"
MODBLACKLIST="$(readConfigKey "modblacklist" "${USER_CONFIG_FILE}")"

declare -A CMDLINE

# Cap CPU threads to what the kernel supports
PLTCNT="$(readConfigKey "platforms.${PLATFORM}.ccnt" "${P_FILE}")"
# Fall back to the lowest count any platform ships if ccnt is missing or invalid
echo "${PLTCNT}" | grep -qE '^[0-9]+$' || PLTCNT=8
if [ "${PLTCNT}" -gt 0 ] && [ "${CPUCHT:-0}" -gt "${PLTCNT}" ]; then
  echo -e "[1;31mWarning: CPU Threads (${CPUCHT}) exceed the maximum supported threads (${PLTCNT}) for ${PLATFORM}.[0m"
  echo
fi

# Automated Cmdline
CMDLINE['vid']="${VID:-"0x46f4"}"
CMDLINE['pid']="${PID:-"0x0001"}"
CMDLINE['syno_hw_version']="${MODEL}"
CMDLINE['sn']="${SN}"

# NIC Cmdline. One order for both lists: every NIC, connected or not, in the
# order init.sh gives the loader's NICs, bus order with the pinned MACs first.
# Worked out from the config rather than read from the current names, so a
# pin changed since the loader started still applies.
#
# Position i gets mac(i+1), the MAC set for that position (eth<i> in the
# config, the Arc Patch MACs in order), and its card's real MAC goes to the
# same position in sortnetif=. The sortnetif system addon hands DSM's
# eth0..ethN to those real MACs in this order, so DSM's eth<i> is the card
# the loader gave mac(i+1). Built in one loop, as two lists from two orders
# put one card's MAC on another. On the cmdline rather than as an addon
# parameter: addons.sh is generated at build time, the cmdline here on every
# boot.
#
# DSM's kernel takes mac1= to mac4= only and drops a mac5= and on without a
# word; a real SA6400 reads its MACs from the vendor flash instead, which a
# loader has none of. Past four NICs every MAC goes in one macs=, the
# kernel's own list for up to the eight its table holds. The two forms are
# never mixed: the LKM reads both, and says mixing them is undefined.
MACS=()
SORTNETIF=""
for N in $(_netif_order "$(readConfigKey "sortnetif" "${USER_CONFIG_FILE}")"); do
  REAL="$(_netif_mac "${N}")"
  MAC="$(readConfigKey "eth${#MACS[@]}" "${USER_CONFIG_FILE}")"
  [ -z "${MAC}" ] && MAC="${REAL}"
  MACS+=("${MAC}")
  if [ -n "${REAL}" ] && [ "${REAL}" != "000000000000" ]; then
    SORTNETIF="${SORTNETIF},${REAL}"
  else
    echo "Warning: ${N} has no MAC of its own; DSM may order the NICs after it differently"
  fi
done
[ "${#MACS[@]}" -gt 8 ] && MACS=("${MACS[@]:0:8}")
ETHN="${#MACS[@]}"
if [ "${ETHN}" -gt 4 ]; then
  CMDLINE['macs']="$(IFS=,; echo "${MACS[*]}")"
else
  for I in "${!MACS[@]}"; do
    CMDLINE["mac$((I + 1))"]="${MACS[${I}]}"
  done
fi
CMDLINE['netif_num']="${ETHN}"
[ -n "${SORTNETIF}" ] && CMDLINE['sortnetif']="${SORTNETIF#,}" || true

# Boot Cmdline
if [ "${ARC_MODE}" = "reinstall" ]; then
  CMDLINE['force_junior']=""
elif [ "${ARC_MODE}" = "recovery" ]; then
  CMDLINE['recovery']=""
  CMDLINE['force_junior']=""
fi

if [ "${EFI}" -eq 1 ]; then
  CMDLINE['withefi']=""
else
  CMDLINE['noefi']=""
fi

# DSM Cmdline
if [ -z "${KVER}" ]; then
  echo "Error: DSM ${PRODUCTVER} on ${PLATFORM} is not supported."
  exit 1
fi
if [ "${KVER:0:1}" -lt 5 ]; then
  if [ "${BUS}" != "usb" ] && [ "${BUS}" != "pxe" ]; then
    SZ=$(blockdev --getsz "${LOADER_DISK}" 2>/dev/null) # SZ=$(cat /sys/block/${LOADER_DISK/\/dev\//}/size)
    SS=$(blockdev --getss "${LOADER_DISK}" 2>/dev/null) # SS=$(cat /sys/block/${LOADER_DISK/\/dev\//}/queue/hw_sector_size)
    SIZE=$((${SZ:-0} * ${SS:-0} / 1024 / 1024 + 10))
    # Read SATADoM type
    SATADOM="$(readConfigKey "satadom" "${USER_CONFIG_FILE}")"
    CMDLINE['synoboot_satadom']="${SATADOM:-2}"
    CMDLINE['dom_szmax']="${SIZE}"
  fi
  CMDLINE['elevator']="elevator"
else
  CMDLINE['split_lock_detect']="off"
fi

MSIFIX="$(readConfigKey "arc.msifix" "${USER_CONFIG_FILE}")"

if [ "${DT}" = "true" ]; then
  if [ "${MSIFIX}" = "true" ]; then
    CMDLINE['syno_ttyS0']="serial,0x2e8"
  else
    CMDLINE['syno_ttyS0']="serial,0x3f8"
  fi
  CMDLINE['syno_ttyS1']="serial,0x2f8"
else
  CMDLINE['SMBusHddDynamicPower']="1"
  CMDLINE['syno_hdd_detect']="0"
  CMDLINE['syno_hdd_powerup_seq']="0"
fi

CMDLINE['HddHotplug']="1"
CMDLINE['vender_format_version']="2"
CMDLINE['skip_vender_mac_interfaces']="0,1,2,3,4,5,6,7"
CMDLINE['earlyprintk']=""
if [ "${MSIFIX}" = "true" ]; then
  CMDLINE['earlycon']="uart8250,io,0x2e8,115200n8"
else
  CMDLINE['earlycon']="uart8250,io,0x3f8,115200n8"
fi

CMDLINE['console']="ttyS0,115200n8"
CMDLINE['consoleblank']="${CONSOLEBLANK:-600}"
CMDLINE['root']="/dev/md0"
CMDLINE['loglevel']="15"
CMDLINE['log_buf_len']="32M"
CMDLINE['rootwait']=""
CMDLINE['panic']="${KERNELPANIC:-0}"
CMDLINE['pcie_aspm']="off"
CMDLINE['nowatchdog']=""
CMDLINE['modprobe.blacklist']="${MODBLACKLIST}"
CMDLINE['mev']="${MEV:-physical}"
CMDLINE['governor']="${GOVERNOR:-performance}"
#CMDLINE['intel_pstate']="disable"
#CMDLINE['amd_pstate']="disable"

if [ "${MEV:-physical}" = "vmware" ]; then
  CMDLINE['tsc']="reliable"
  CMDLINE['pmtmr']="0x0"
fi

USBMOUNT="$(readConfigKey "usbmount" "${USER_CONFIG_FILE}")"
if [ "${USBMOUNT:-false}" = "true" ]; then
  CMDLINE['usbinternal']=""
fi

FANCONTROL="$(readConfigKey "fancontrol" "${USER_CONFIG_FILE}")"
if [ "${FANCONTROL:-false}" = "true" ]; then
  CMDLINE['fancontrol']=""
fi

if is_in_array "${PLATFORM}" "${XAPICRL[@]}"; then
  CMDLINE['nox2apic']=""
fi

if is_in_array "${PLATFORM}" "${I2CI801BL[@]}"; then
  CMDLINE['initcall_blacklist']="i2c_i801_init"
fi

IOMMUPT="$(readConfigKey "iommupt" "${USER_CONFIG_FILE}")"
if is_in_array "${PLATFORM}" "${IGFXRL[@]}" && [ ! "${IOMMUPT:-false}" = "true" ]; then
  if [ -n "$(getIgpuId)" ]; then
    CMDLINE['intel_iommu']="igfx_off"
  fi
  if [ -n "$(getAmdGpuId)" ]; then
    CMDLINE['amd_iommu']="off"
  fi
fi

if [ "${PLATFORM}" = "purley" ] || [ "${PLATFORM}" = "broadwellnkv2" ]; then
  CMDLINE['SASmodel']="1"
fi

if [ "${DT}" = "true" ] && ! is_in_array "${PLATFORM}" "${MPT3PL[@]}"; then
  if ! echo "${CMDLINE['modprobe.blacklist']}" | grep -q "mpt3sas"; then
    [ ! "${CMDLINE['modprobe.blacklist']}" = "" ] && CMDLINE['modprobe.blacklist']+=","
    CMDLINE['modprobe.blacklist']+="mpt3sas"
  fi
fi

# Static addresses, network.<mac>=address/netmask/gateway/dns, which the misc
# addon writes into DSM's ifcfg -- and puts back on DHCP once one is gone. The
# netmask as a dotted quad, as ifcfg wants it, and the gateway as the DNS
# server when none was given, as the loader uses it: misc writes the field as
# it comes, and an empty one left DSM with no DNS server at all.
while IFS=': ' read -r KEY VALUE; do
  [ -z "${KEY}" ] && continue
  IFS='/' read -r IP MASK GW DNS <<<"${VALUE}"
  _ip_valid "${IP}" || continue
  BITS="$(_mask_bits "${MASK:-24}")" || continue
  CMDLINE["network.${KEY}"]="${IP}/$(_bits_mask "${BITS}")/${GW}/${DNS:-${GW}}"
done <<<"$(readConfigMap "network" "${USER_CONFIG_FILE}")"

# Read user cmdline
while IFS=': ' read -r KEY VALUE; do
  [ -n "${KEY}" ] && CMDLINE["${KEY}"]="${VALUE}"
done <<<"$(readConfigMap "cmdline" "${USER_CONFIG_FILE}")"

# Prepare command line
CMDLINE_LINE=""
for KEY in "${!CMDLINE[@]}"; do
  VALUE="${CMDLINE[${KEY}]}"
  CMDLINE_LINE+=" ${KEY}"
  [ -n "${VALUE}" ] && CMDLINE_LINE+="=${VALUE}"
done
CMDLINE_LINE="$(echo "${CMDLINE_LINE}" | sed 's/^ //')"
echo "${CMDLINE_LINE}" >"${PART1_PATH}/cmdline.yml"

# DSM's kernel holds 2047 bytes of command line (its bzImage's cmdline_size)
# and redpill reads all of them. A longer line does not start DSM, or not
# with all of it:
# - kexec -l refuses it: kexec_file_load past 2016 bytes (it keeps 30 for
#   elfcorehdr=), kexec_load, which kexec-tools falls back to, past 2046.
# - On Directboot, GRUB's linux puts "BOOT_IMAGE=/zImage-dsm " in front and
#   drops every parameter past 2024 bytes without a word.
# The parameters go in the associative array's order, not the order they are
# set in above, so what is dropped can be root= or sn=. Each static address
# (network.<mac>=) takes about 85 bytes: the warning comes 128 before.
checkCmdlineLength() {
  local MAX="${1}"
  if [ "${#CMDLINE_LINE}" -gt "${MAX}" ]; then
    die "DSM's command line is ${#CMDLINE_LINE} bytes, over the ${MAX} it can be started with. Remove static addresses or user cmdline entries."
  elif [ "${#CMDLINE_LINE}" -gt $((MAX - 128)) ]; then
    echo -e "\033[1;33mWarning: DSM's command line is ${#CMDLINE_LINE} of the ${MAX} bytes it can be started with.\033[0m"
    echo
  fi
}

# Boot
DIRECTBOOT="$(readConfigKey "directboot" "${USER_CONFIG_FILE}")"
# A network boot has no GRUB to come back to with the loader: kexec only
[ "${BUS}" = "pxe" ] && DIRECTBOOT="false"
# hyperv joins parallels/xen here: kexec is not reliable on any of them. A
# Hyper-V guest shares mutable state with the host -- the VP Assist Pages, the
# hypercall page and the TSC reference page -- and the outgoing kernel has to
# tear all of it down before the jump, or the hypervisor keeps writing into
# physical pages the new kernel now owns. That lands as corruption at a random
# address, so it shows up as a hang or a panic well into DSM rather than as a
# failed kexec. Directboot sidesteps it: the reboot makes Hyper-V rebuild that
# state from scratch, and GRUB starts the DSM kernel on a clean machine.
if [ "${DIRECTBOOT}" = "true" ] || echo "parallels xen hyperv" | grep -qw "${MEV:-physical}"; then
  grub-editenv "${USER_RSYSENVFILE}" create 2>/dev/null || true
  grub-editenv "${USER_RSYSENVFILE}" set arc_version="${ARC_VERSION} (${ARC_BUILD})"
  grub-editenv "${USER_RSYSENVFILE}" set dsm_model="${MODEL} (${PLATFORM})"
  grub-editenv "${USER_RSYSENVFILE}" set dsm_version="${PRODUCTVER} (${BUILDNUM}$([ "${SMALLNUM:-0}" = "0" ] && echo "u${SMALLNUM:-0}"))"
  grub-editenv "${USER_RSYSENVFILE}" set dsm_kernel="${KERNEL} (${KVER})"
  grub-editenv "${USER_RSYSENVFILE}" set sys_mev="${MEV:-physical}"
  grub-editenv "${USER_RSYSENVFILE}" set sys_cpu="${CPU} (Cores: ${CPUCNT} | Threads: ${CPUCHT})"
  grub-editenv "${USER_RSYSENVFILE}" set sys_board="${BOARD}"
  grub-editenv "${USER_RSYSENVFILE}" set sys_mem="${RAMTOTAL} GiB"

  checkCmdlineLength 2024
  CMDLINE_DIRECT=$(echo ${CMDLINE_LINE} | sed 's/>/\\\\>/g') # Escape special chars
  # The line goes to rsysenv, which grub.cfg loads for the Direct entry only
  # and never writes. In grubenv it had some 840 bytes: that block is 1024,
  # GRUB's own variables included, and grub-editenv keeps a block's size, so a
  # longer line was refused while next_entry was still set, and GRUB started
  # DSM with the previous line or none. rsysenv is padded to 4096 for it.
  PAD=$((4096 - $(stat -c%s "${USER_RSYSENVFILE}" 2>/dev/null || echo 4096)))
  [ "${PAD}" -gt 0 ] && printf '%*s' "${PAD}" '' | tr ' ' '#' >>"${USER_RSYSENVFILE}"
  grub-editenv ${USER_GRUBENVFILE} unset dsm_cmdline 2>/dev/null || true
  if ! grub-editenv "${USER_RSYSENVFILE}" set dsm_cmdline="${CMDLINE_DIRECT}" ||
    ! grub-editenv ${USER_GRUBENVFILE} set next_entry="direct"; then
    grub-editenv ${USER_GRUBENVFILE} unset next_entry 2>/dev/null || true
    die "Could not write DSM's command line for Directboot."
  fi

  sleep 2

  echo -e "\033[1;34mReboot with Directboot\033[0m"
  [ ! -f "/.dockerenv" ] && exec reboot
  exit 0
else
  grub-editenv ${USER_GRUBENVFILE} unset dsm_cmdline 2>/dev/null || true
  grub-editenv ${USER_GRUBENVFILE} unset next_entry 2>/dev/null || true
  checkCmdlineLength 2046

  BOOTIPWAIT="$(readConfigKey "bootipwait" "${USER_CONFIG_FILE}")"
  [ -z "${BOOTIPWAIT}" ] && BOOTIPWAIT=60
  echo -e "\033[1;34mNetwork (${ETHN} NIC)\033[0m"
  RESTARTED=0
  if [ ! -f "/.dockerenv" ]; then
    [ ! -f /var/run/dhcpcd/pid ] && /etc/init.d/S41dhcpcd restart >/dev/null 2>&1 && RESTARTED=1
  fi
  [ "${RESTARTED}" = "1" ] && sleep 5
  IPCON=""
  # A VM booting DSM only needs one address to show: don't hold the handoff
  # for NICs that get theirs from DSM later anyway
  if [ "${ARC_MODE}" = "dsm" ] && echo "kvm qemu" | grep -qw "${MEV:-physical}"; then
    checkNIC "first" || true
  else
    checkNIC || true
  fi
  echo

  # As the notification addon's "DSM (Arc x.y) is running @ ..." once DSM
  # is up, without the interface. init.sh's own notification is never
  # reached on a DSM boot.
  if [ -n "${IPCON}" ] && [ ! -f "/.dockerenv" ]; then
    if [ "$(readConfigKey "arc.webhooknotify" "${USER_CONFIG_FILE}")" = "true" ]; then
      sendWebhook "$(readConfigKey "arc.webhookurl" "${USER_CONFIG_FILE}")" "DSM is booting @ ${IPCON}" || true
    fi
    if [ "$(readConfigKey "arc.discordnotify" "${USER_CONFIG_FILE}")" = "true" ]; then
      DISCORDUSER="$(readConfigKey "arc.userid" "${USER_CONFIG_FILE}")"
      [ -n "${DISCORDUSER}" ] && sendDiscord "${DISCORDUSER}" "DSM is booting @ ${IPCON}" || true
    fi
  fi

  # Executes DSM kernel via KEXEC
  if [ -f "${MOD_ZIMAGE_FILE}" ] && [ -f "${MOD_RDGZ_FILE}" ]; then
    BOOT_RDGZ_FILE="${MOD_RDGZ_FILE}"
    if [ "${BUS}" = "pxe" ]; then
      # A network boot: DSM's synoboot in RAM (see makeRamBootInitrd)
      BOOT_RDGZ_FILE="${TMP_PATH}/initrd-dsm-ram"
      makeRamBootInitrd "${LOADER_DISK}" "${MOD_RDGZ_FILE}" "${BOOT_RDGZ_FILE}" || die "Failed to give DSM a boot disk in RAM!"
      CMDLINE_LINE+=" synoboot_ram"
    fi
    kexec -l "${MOD_ZIMAGE_FILE}" --initrd "${BOOT_RDGZ_FILE}" --command-line="${CMDLINE_LINE}" >"${LOG_FILE}" 2>&1 || die "Failed to load DSM Kernel!"
  else
    echo -e "\033[1;31mDSM Kernel or Ramdisk not found!\033[0m"
    sleep 5
    rebootTo "config"
  fi

  for T in $(busybox w 2>/dev/null | grep -v 'TTY' | awk '{print $2}'); do
    if [ -w "/dev/${T}" ]; then
      [ -n "${IPCON}" ] && echo -e "Use \033[1;34mhttp://${IPCON}:5000\033[0m or try \033[1;34mhttp://find.synology.com/ \033[0mto find DSM and proceed.\n\n\033[1;37mThis interface will not be operational. Network will be unreachable until DSM boot.\033[0m\n" >"/dev/${T}" 2>/dev/null \
      || echo -e "Try \033[1;34mhttp://find.synology.com/ \033[0mto find DSM and proceed.\n\n\033[1;37mThis interface will not be operational. Network will be unreachable until DSM boot.\nNo IP found - DSM will not work properly!\033[0m\n" >"/dev/${T}" 2>/dev/null
    fi
  done

  echo -e "\033[1;37mLoading DSM Kernel...\033[0m"

  MODULESUNLOAD="$(readConfigKey "modulesunload" "${USER_CONFIG_FILE}")"
  if [ "${MODULESUNLOAD}" = "true" ]; then
    # Unload all network drivers
    for N in /sys/class/net/*/device/driver; do
      [ -e "${N}" ] || continue
      DRV="$(basename "$(readlink -f "${N}")")"
      [ -n "${DRV}" ] && modprobe -r "${DRV}" >>"${LOG_FILE}" 2>&1 || true
    done

    # Unload all graphics drivers
    for D in $(lsmod | grep -E '^(nouveau|amdgpu|radeon|i915)' | awk '{print $1}'); do rmmod -f "${D}" 2>/dev/null || true; done
    while read -r I; do
      I="$(dirname "${I}")"
      [ -e "${I}/reset" ] && grep -iq 0x10de "${I}/vendor" && echo 1 >"${I}/reset" || true # Proc open nvidia driver when booting
    done < <(find /sys/devices -name uevent -exec grep -lE "PCI_CLASS=0?30[0|1|2]00" {} + 2>/dev/null)
  fi

  KERNELLOAD="$(readConfigKey "kernelload" "${USER_CONFIG_FILE}")"
  [ -z "${KERNELLOAD}" ] && KERNELLOAD="kexec"
  echo -e "\033[1;37mBooting DSM...\033[0m"
  [ "${KERNELLOAD}" = "kexec" ] && kexec -e || poweroff
  exit 0
fi
