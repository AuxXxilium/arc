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

arc_mode

# The build runs from Arc Control as well, inside a chroot under a DSM CGI,
# and inherits the web server's umask there. Every file created below - the
# addons.sh redirect, each addon's cp'd install.sh, the files addons copy into
# the ramdisk - takes it, and a plain "chmod +x" leaves the bits it masks
# alone. With the owner's x masked, addons.sh goes into the ramdisk as 0600
# and linuxrc fails every hook with "Permission denied": no addon runs, no
# model.dtb slots, DISK NOT INSTALLED.
umask 022

set -o pipefail # Get exit code from process piped

# Read Model Data
PLATFORM="$(readConfigKey "platform" "${USER_CONFIG_FILE}")"
MODEL="$(readConfigKey "model" "${USER_CONFIG_FILE}")"
LKM="$(readConfigKey "lkm" "${USER_CONFIG_FILE}")"
LAYOUT="$(readConfigKey "layout" "${USER_CONFIG_FILE}")"
KEYMAP="$(readConfigKey "keymap" "${USER_CONFIG_FILE}")"
# shellcheck disable=SC2034 # read by unpackModules
KERNEL="$(readConfigKey "kernel" "${USER_CONFIG_FILE}")"
RD_COMPRESSED="$(readConfigKey "rd-compressed" "${USER_CONFIG_FILE}")"
PRODUCTVER="$(readConfigKey "productver" "${USER_CONFIG_FILE}")"
BUILDNUM="$(readConfigKey "buildnum" "${USER_CONFIG_FILE}")"
SMALLNUM="$(readConfigKey "smallnum" "${USER_CONFIG_FILE}")"

# Read kver data
KVER="$(readConfigKey "platforms.${PLATFORM}.productvers.\"${PRODUCTVER}\".kver" "${P_FILE}")"
KPRE="$(readConfigKey "platforms.${PLATFORM}.productvers.\"${PRODUCTVER}\".kpre" "${P_FILE}")"

# Sanity check
if [ -z "${PLATFORM}" ] || [ -z "${KVER}" ]; then
  echo "Error: Configuration for Model ${MODEL} and Version ${PRODUCTVER} not found." >"${LOG_FILE}"
  exit 1
fi

# Read new PAT Info from Config
PAT_URL="$(readConfigKey "paturl" "${USER_CONFIG_FILE}")"
PAT_HASH="$(readConfigKey "pathash" "${USER_CONFIG_FILE}")"

[ "${PAT_URL:0:1}" = "#" ] && PAT_URL=""
[ "${PAT_HASH:0:1}" = "#" ] && PAT_HASH=""

# Sanity check
if [ ! -f "${ORI_RDGZ_FILE}" ]; then
  echo "Error: ${ORI_RDGZ_FILE} not found!"
  exit 1
fi

# Unzipping ramdisk
rm -rf "${RAMDISK_PATH}" # Force clean
mkdir -p "${RAMDISK_PATH}"
(cd "${RAMDISK_PATH}" && xz -dc <"${ORI_RDGZ_FILE}" | cpio -idm; exit "${PIPESTATUS[1]}") >"${LOG_FILE}" 2>&1
if [ $? -ne 0 ] || [ ! -f "${RAMDISK_PATH}/etc/VERSION" ]; then
  echo "Error: failed to unpack ${ORI_RDGZ_FILE}!" | tee -a "${LOG_FILE}"
  exit 1
fi

# Check for DSM Version
if [ ! -f "${RAMDISK_PATH}/etc/VERSION" ]; then
  echo "Error: ${RAMDISK_PATH}/etc/VERSION not found after unpacking ramdisk!" | tee -a "${LOG_FILE}"
  exit 1
fi
. "${RAMDISK_PATH}/etc/VERSION"
if [ -z "${majorversion}" ] || [ -z "${minorversion}" ] || [ -z "${buildnumber}" ]; then
  echo "Error: ${RAMDISK_PATH}/etc/VERSION is incomplete!" | tee -a "${LOG_FILE}"
  exit 1
fi

if [ -f "${MOD_RDGZ_FILE}" ]; then
  if [ -n "${PRODUCTVER}" ] && [ -n "${BUILDNUM}" ] && [ -n "${SMALLNUM}" ] && ([ "${PRODUCTVER}" != "${majorversion:-0}.${minorversion:-0}" ] || [ "${BUILDNUM}" != "${buildnumber:-0}" ] || [ "${SMALLNUM}" != "${smallfixnumber:-0}" ]); then
    OLDVER="${PRODUCTVER}(${BUILDNUM}$([[ ${SMALLNUM:-0} -ne 0 ]] && echo "u${SMALLNUM}"))"
    NEWVER="${majorversion}.${minorversion}(${buildnumber}$([[ ${smallfixnumber:-0} -ne 0 ]] && echo "u${smallfixnumber}"))"
    NEWFULLVER="${productversion:-${majorversion}.${minorversion}.0}"
    PAT_URL_UPDATE="$(readConfigKey "${PLATFORM}.\"${MODEL}\".\"${NEWFULLVER}-${buildnumber}-${smallfixnumber:-0}\".url" "${D_FILE}")"
    PAT_HASH_UPDATE="$(readConfigKey "${PLATFORM}.\"${MODEL}\".\"${NEWFULLVER}-${buildnumber}-${smallfixnumber:-0}\".hash" "${D_FILE}")"
    # DSM updated itself: the .pat the ramdisk names is the new version's, and
    # the config follows, or the next livepatch takes the old one for a change.
    # A version the catalog does not know names none.
    if [ -n "${PAT_URL_UPDATE}" ] && [ -n "${PAT_HASH_UPDATE}" ]; then
      PAT_URL="${PAT_URL_UPDATE}"
      PAT_HASH="${PAT_HASH_UPDATE}"
      writeConfigKey "paturl" "${PAT_URL}" "${USER_CONFIG_FILE}"
      writeConfigKey "pathash" "${PAT_HASH}" "${USER_CONFIG_FILE}"
    else
      PAT_URL=""
      PAT_HASH=""
    fi
    echo -e ">> DSM Version changed from ${OLDVER} to ${NEWVER}"
  fi
fi

# Update buildnumber
# /etc/VERSION defines majorversion/minorversion/productversion - there are no
# bare major/minor/micro variables, so those must not be used here.
PRODUCTVER="${majorversion}.${minorversion}"
DSMFULLVER="${productversion:-${PRODUCTVER}.0}"
BUILDNUM="${buildnumber}"
SMALLNUM="${smallfixnumber:-0}"
writeConfigKey "productver" "${PRODUCTVER}" "${USER_CONFIG_FILE}"
writeConfigKey "dsmfullver" "${DSMFULLVER}" "${USER_CONFIG_FILE}"
writeConfigKey "buildnum" "${BUILDNUM}" "${USER_CONFIG_FILE}"
writeConfigKey "smallnum" "${SMALLNUM}" "${USER_CONFIG_FILE}"

# Re-read kver data for the actual DSM version found in the ramdisk
# (KVER/KPRE above were derived from the previously stored productver,
# which may be stale on a DSM version upgrade)
KVER="$(readConfigKey "platforms.${PLATFORM}.productvers.\"${PRODUCTVER}\".kver" "${P_FILE}")"
KPRE="$(readConfigKey "platforms.${PLATFORM}.productvers.\"${PRODUCTVER}\".kpre" "${P_FILE}")"
if [ -z "${KVER}" ]; then
  echo "Error: Configuration for Model ${MODEL} and Version ${PRODUCTVER} not found." | tee -a "${LOG_FILE}"
  exit 1
fi

# Read addons, modules and synoinfo
declare -A ADDONS
declare -A SYNOINFO

while IFS=': ' read -r KEY VALUE; do
  [ -n "${KEY}" ] && ADDONS["${KEY}"]="${VALUE}"
done <<<"$(readConfigMap "addons" "${USER_CONFIG_FILE}")"

# Every build, so a config made before or a kernel switched outside the menu
# gets the PAS7700's custom-kernel keys right too.
applyPasKernelSynoinfo
while IFS=': ' read -r KEY VALUE; do
  [ -n "${KEY}" ] && SYNOINFO["${KEY}"]="${VALUE}"
done <<<"$(readConfigMap "synoinfo" "${USER_CONFIG_FILE}")"
# PAS7700: no SSD cache. DSM Enterprise ships support_ssd_cache "no" (an
# all-flash model); with "yes" its checks pass but creating a cache fails
# without a reason and rolls back. "no" here also takes back a "yes" set in
# the synoinfo editor, on the installed DSM too (misc applies this list).
if [ "${PLATFORM}" = "epyc7003ntb" ]; then
  [ "${SYNOINFO[support_ssd_cache]}" = "no" ] || echo "PAS7700: SSD cache not supported, support_ssd_cache=no" >>"${LOG_FILE}"
  SYNOINFO["support_ssd_cache"]="no"
fi

# Patches (diff -Naru OLDFILE NEWFILE > xxx.patch)
PATCHES=(
  "ramdisk-etc-rc-*.patch"
  "ramdisk-init-script-*.patch"
  "ramdisk-post-init-script-*.patch"
)

for PE in "${PATCHES[@]}"; do
  RET=1
  for PF in ${PATCH_PATH}/${PE}; do
    [ ! -e "${PF}" ] && continue

    # These patches are hand-authored diffs pinned to one specific DSM
    # build's exact file content (see arc-patches/README), matched here only
    # by filename glob, not by the ramdisk's actual buildnumber. busybox
    # patch has no --dry-run, and applying a mismatched build's diff can
    # still "succeed" via fuzzy context matching while inserting the hunk
    # at the wrong location - corrupting scripts like /etc/rc or
    # linuxrc.syno in a way that only surfaces as an unrelated-looking
    # runtime failure much later in boot. Verify on a scratch copy of just
    # the target file first, and only touch the real ramdisk if that
    # verification copy patches cleanly.
    PATCH_TARGET="$(sed -n '1{s/^--- a\///p}' "${PF}")"
    if [ -z "${PATCH_TARGET}" ] || [ ! -f "${RAMDISK_PATH}/${PATCH_TARGET}" ]; then
      echo "ERROR: cannot determine/find patch target for ${PF}" | tee -a "${LOG_FILE}"
      exit 1
    fi
    VERIFY_DIR="$(mktemp -d)"
    mkdir -p "${VERIFY_DIR}/$(dirname "${PATCH_TARGET}")"
    cp -f "${RAMDISK_PATH}/${PATCH_TARGET}" "${VERIFY_DIR}/${PATCH_TARGET}"
    (cd "${VERIFY_DIR}" && busybox patch -p1 -i "${PF}") >>"${LOG_FILE}" 2>&1
    RET=$?
    rm -rf "${VERIFY_DIR}"
    if [ ${RET} -ne 0 ]; then
      echo "WARNING: ${PF} does not apply cleanly against ${PATCH_TARGET} (build ${BUILDNUM}), skipping" >>"${LOG_FILE}"
      continue
    fi

    (cd "${RAMDISK_PATH}" && busybox patch -p1 -i "${PF}") >>"${LOG_FILE}" 2>&1
    RET=$?
    [ ${RET} -eq 0 ] && break
  done
  [ ${RET} -ne 0 ] && exit 1
done

# Kernel patches
[ "${ARC_MODE}" != "dsm" ] && echo -e ">> Ramdisk: apply Linux ${KVER:0:1}.x fixes"
if [ "${KVER:0:1}" -eq 5 ]; then
  sed -i 's#/dev/console#/var/log/lrc#g' "${RAMDISK_PATH}/usr/bin/busybox"
  sed -i '/^echo "START/a \\nmknod -m 0666 /dev/console c 1 3' "${RAMDISK_PATH}/linuxrc.syno"
else
  cp -f "${PATCH_PATH}/iosched-trampoline.sh" "${RAMDISK_PATH}/usr/sbin/modprobe"
fi

# Broadwellntbap patches
[ "${ARC_MODE}" != "dsm" ] && echo -e ">> Ramdisk: apply ${PLATFORM} fixes"
if [ "${PLATFORM}" = "broadwellntbap" ]; then
  sed -i 's/IsUCOrXA="yes"/XIsUCOrXA="yes"/g; s/IsUCOrXA=yes/XIsUCOrXA=yes/g' "${RAMDISK_PATH}/usr/syno/share/environments.sh"
fi

# DSM 7.3
[ "${ARC_MODE}" != "dsm" ] && echo -e ">> Ramdisk: apply DSM ${PRODUCTVER:0:3} fixes"
if [ "${PRODUCTVER}" != "7.2" ] && versionGE "${PRODUCTVER}" "7.2"; then
  sed -i 's#/usr/syno/sbin/broadcom_update.sh#/usr/syno/sbin/broadcom_update.sh.arc#g' "${RAMDISK_PATH}/linuxrc.syno.impl"
fi

# linuxrc compares the ramdisk's VERSION with the installed system's
# .syno/patch/VERSION on every boot: model, build, small fix, then packing
# and packing_id. The .pat on Synology's download site, which arc-dsm's
# boot files come from, has no packing; the one DSM's installer fetches
# itself, on an install with no .pat uploaded, has packing="Epyc7003web".
# A system installed that way failed the check on every boot ("root not
# matched with junior") and DSM showed "Welcome back" with Restore, which
# reinstalled the same build and failed again. The packing is not compared,
# as DSM itself skips it when the system has .SkipCheckPackingMatch; the
# model, build and small fix still are.
if [ -f "${RAMDISK_PATH}/usr/syno/sbin/check_root_junior_match.sh" ]; then
  sed -i 's/\[ ! -f \${RootMnt}\.SkipCheckPackingMatch \]/false/' "${RAMDISK_PATH}/usr/syno/sbin/check_root_junior_match.sh"
fi

# Addons
mkdir -p "${RAMDISK_PATH}/addons"
echo "Create addons.sh" >>"${LOG_FILE}"
{
  echo "#!/bin/sh"
  echo 'echo "addons.sh called with params ${@}"'
  echo "export LLABEL=\"ARC\""
  echo "export LVERSION=\"${ARC_VERSION}\""
  echo "export LBUILD=\"${ARC_BUILD}\""
  echo "export PLATFORM=\"${PLATFORM}\""
  echo "export MODEL=\"${MODEL}\""
  echo "export PRODUCTVER=\"${PRODUCTVER}\""
  echo "export MLINK=\"${PAT_URL}\""
  echo "export MCHECKSUM=\"${PAT_HASH}\""
  echo "export LAYOUT=\"${LAYOUT:-qwerty}\""
  echo "export KEYMAP=\"${KEYMAP:-en}\""
} >"${RAMDISK_PATH}/addons/addons.sh"
makeExecutable "${RAMDISK_PATH}/addons/addons.sh" || exit 1

# System Addons
[ "${ARC_MODE}" != "dsm" ] && echo -e ">> Ramdisk: install addons"
# sortnetif goes before misc: both run at the "patches" stage, and misc's
# static address for the installer goes to the ifcfg of whichever interface
# has the MAC at that moment -- the wrong one after a rename.
# notification is DSM's notification category and the daemon behind the
# webhook, Discord and DSM notifications and the loader update check, all set
# in Arc Control. It took over notify and updatenotify. The loader's own
# webhook and Discord settings are for its messages before DSM runs and are
# not passed to it.
SYSADDONS="revert sortnetif misc eudev disks localrss notification mountloader"
if [ "${KVER:0:1}" = "5" ]; then
  SYSADDONS="redpill ${SYSADDONS}"
fi

for ADDON in ${SYSADDONS}; do
  if [ "${ADDON}" = "disks" ]; then
    [ -f "${USER_UP_PATH}/model.dts" ] && cp -f "${USER_UP_PATH}/model.dts" "${RAMDISK_PATH}/addons/model.dts"
    [ -f "${USER_UP_PATH}/${MODEL}.dts" ] && cp -f "${USER_UP_PATH}/${MODEL}.dts" "${RAMDISK_PATH}/addons/model.dts"
  fi
  if ! isAddonAvailable "${ADDON}" "${PLATFORM}"; then
    echo "ERROR: System addon ${ADDON} not available for ${PLATFORM}" | tee -a "${LOG_FILE}"
    exit 1
  fi
  if installAddon "${ADDON}" "${PLATFORM}" "${PRODUCTVER}" "${KVER}"; then
    if [ ! -f "${RAMDISK_PATH}/addons/${ADDON}.sh" ]; then
      echo "ERROR: System addon ${ADDON} install.sh missing after install" | tee -a "${LOG_FILE}"
      exit 1
    fi
    echo "/addons/${ADDON}.sh \${1}" >>"${RAMDISK_PATH}/addons/addons.sh" 2>>"${LOG_FILE}" || { echo "ERROR: Addon ${ADDON} failed to register" | tee -a "${LOG_FILE}" && exit 1; }
    # A network boot: ramboot.sh drops the synoboot image redpill has copied
    # into its RAM disk, and gives DSM arc-ramboot.service, which keeps
    # synoboot2 on md0 (restoreRamBoot puts it back at the next boot)
    # Only on a network boot: a boot from a disk gets nothing of it.
    if [ "${ADDON}" = "redpill" ] && isPxeBoot; then
      cp -f "${ARC_PATH}/include/ramboot.sh" "${RAMDISK_PATH}/addons/ramboot.sh" && makeExecutable "${RAMDISK_PATH}/addons/ramboot.sh" || exit 1
      echo "/addons/ramboot.sh \${1}" >>"${RAMDISK_PATH}/addons/addons.sh"
    fi
  else
    echo "ERROR: System addon ${ADDON} failed to install" | tee -a "${LOG_FILE}"
    exit 1
  fi
done

# User Addons
for ADDON in "${!ADDONS[@]}"; do
  # Once a user addon, now a system one (sortnetif, notification): installed
  # above already.
  [[ " ${SYSADDONS} " == *" ${ADDON} "* ]] && continue
  PARAMS=""
  # An addon's value in user-config.yml (addons.<name>) is handed to it as
  # ${2}, for the addons that take one, and only in the form each expects:
  #   setrootpw  root's password hash, $6$... (the addon menu writes it)
  #   i915       the iGPU's PCI id to add, 8086:a782 or 8086a782
  #   ups        -f or -e
  #   beep       -m
  # Single-quoted, or addons.sh would expand a $ in it; none of these forms
  # has a quote in it, and a value that does not match is not passed.
  case "${ADDON}" in
    setrootpw) PARAM_RE='^\$6\$[./A-Za-z0-9=$]+$' ;;
    i915) PARAM_RE='^[0-9a-fA-F]{4}:?[0-9a-fA-F]{4}$' ;;
    ups) PARAM_RE='^-[ef]$' ;;
    beep) PARAM_RE='^-m$' ;;
    *) PARAM_RE='' ;;
  esac
  if [ -n "${PARAM_RE}" ] && [ -n "${ADDONS["${ADDON}"]}" ]; then
    if printf '%s' "${ADDONS["${ADDON}"]}" | grep -qE "${PARAM_RE}"; then
      PARAMS="'${ADDONS["${ADDON}"]}'"
    else
      echo "WARNING: ${ADDON}: its value in the config is not in the form it takes, not passed" | tee -a "${LOG_FILE}"
    fi
  fi
  if ! isAddonAvailable "${ADDON}" "${PLATFORM}"; then
    echo "WARNING: User addon ${ADDON} not available for ${PLATFORM}, skipping" | tee -a "${LOG_FILE}"
    continue
  fi
  if installAddon "${ADDON}" "${PLATFORM}" "${PRODUCTVER}" "${KVER}"; then
    if [ ! -f "${RAMDISK_PATH}/addons/${ADDON}.sh" ]; then
      echo "WARNING: User addon ${ADDON} has no install.sh, skipping" | tee -a "${LOG_FILE}"
      continue
    fi
    echo "/addons/${ADDON}.sh \${1} ${PARAMS}" >>"${RAMDISK_PATH}/addons/addons.sh" 2>>"${LOG_FILE}" || { echo "ERROR: Addon ${ADDON} failed to register" | tee -a "${LOG_FILE}" && exit 1; }
  else
    echo "WARNING: User addon ${ADDON} failed to install, skipping" | tee -a "${LOG_FILE}"
  fi
done

# Extract modules to ramdisk
[ "${ARC_MODE}" != "dsm" ] && echo -e ">> Ramdisk: install modules"
installModules "${PLATFORM}" "${KPRE:+${KPRE}-}${KVER}" || exit 1
if ! gzip -dc "${LKMS_PATH}/rp-${PLATFORM}-${KPRE:+${KPRE}-}${KVER}-${LKM}.ko.gz" >"${RAMDISK_PATH}/usr/lib/modules/redpill.ko" 2>>"${LOG_FILE}"; then
  echo "ERROR: redpill LKM not found: rp-${PLATFORM}-${KPRE:+${KPRE}-}${KVER}-${LKM}.ko.gz" | tee -a "${LOG_FILE}"
  exit 1
fi

# Patch synoinfo.conf
echo -n "" >"${RAMDISK_PATH}/addons/synoinfo.conf"
for KEY in "${!SYNOINFO[@]}"; do
  echo "Set synoinfo ${KEY}" >>"${LOG_FILE}"
  echo "${KEY}=\"${SYNOINFO[${KEY}]}\"" >>"${RAMDISK_PATH}/addons/synoinfo.conf"
  _set_conf_kv "${RAMDISK_PATH}/etc/synoinfo.conf" "${KEY}" "${SYNOINFO[${KEY}]}" || exit 1
  _set_conf_kv "${RAMDISK_PATH}/etc.defaults/synoinfo.conf" "${KEY}" "${SYNOINFO[${KEY}]}" || exit 1
done
# Back on the official kernel the PAS7700's custom-kernel keys are gone from
# the user's synoinfo, but an installed DSM still holds the "no" an earlier
# build gave it. misc sets what this file lists on the installed system, so
# it gets DSM's own values (from this ramdisk, still unpatched for them).
if [ "${PLATFORM}" = "epyc7003ntb" ] && [ "${KERNEL}" = "official" ]; then
  for KEY in "${PASKERNELSYNOINFO[@]}"; do
    [ -n "${SYNOINFO[${KEY}]}" ] && continue
    VALUE="$(_get_conf_kv "${RAMDISK_PATH}/etc.defaults/synoinfo.conf" "${KEY}")"
    [ -n "${VALUE}" ] && echo "${KEY}=\"${VALUE}\"" >>"${RAMDISK_PATH}/addons/synoinfo.conf"
  done
fi
if [ ! -x "${RAMDISK_PATH}/usr/bin/get_key_value" ]; then
  rm -rf "${RAMDISK_PATH}/usr/bin/get_key_value"
  printf '#!/bin/sh\n%s\n_get_conf_kv "$@"' "$(declare -f _get_conf_kv)" >"${RAMDISK_PATH}/usr/bin/get_key_value"
  makeExecutable "${RAMDISK_PATH}/usr/bin/get_key_value" || exit 1
fi
if [ ! -x "${RAMDISK_PATH}/usr/bin/set_key_value" ]; then
  rm -rf "${RAMDISK_PATH}/usr/bin/set_key_value"
  printf '#!/bin/sh\n%s\n_set_conf_kv "$@"' "$(declare -f _set_conf_kv)" >"${RAMDISK_PATH}/usr/bin/set_key_value"
  makeExecutable "${RAMDISK_PATH}/usr/bin/set_key_value" || exit 1
fi

# backup current loader configs
mkdir -p "${RAMDISK_PATH}/usr/arc"
{
  echo "LLABEL=\"ARC\""
  echo "LVERSION=\"${ARC_VERSION}\""
  echo "LBUILD=\"${ARC_BUILD}\""
  echo "LACCESSTOKEN=\"$(genAccessToken)\""
} >"${RAMDISK_PATH}/usr/arc/VERSION"
BACKUP_PATH="${RAMDISK_PATH}/usr/arc/backup"
rm -rf "${BACKUP_PATH}"
if [ -f "${USER_GRUB_CONFIG}" ] && [ -f "${USER_CONFIG_FILE}" ] && [ -f "${ORI_ZIMAGE_FILE}" ] && [ -f "${ORI_RDGZ_FILE}" ]; then
  if [ -d "${PART1_PATH}" ]; then
    mkdir -p "${BACKUP_PATH}/p1"
    cp -rf "${PART1_PATH}/." "${BACKUP_PATH}/p1/"
    rm -f "${BACKUP_PATH}/p1/ARC-VERSION" "${BACKUP_PATH}/p1/ARC-BUILD"
    rm -f "${BACKUP_PATH}/p1/boot/grub/grub.cfg"
  fi
  if [ -d "${PART2_PATH}" ]; then
    mkdir -p "${BACKUP_PATH}/p2"
    cp -rf "${PART2_PATH}/." "${BACKUP_PATH}/p2/"
  fi
fi

# Network card configuration file
for N in $(seq 0 7); do
  echo -e "DEVICE=eth${N}\nBOOTPROTO=dhcp\nONBOOT=yes\nIPV6INIT=no\nIPV6_ACCEPT_RA=0" >"${RAMDISK_PATH}/etc/sysconfig/network-scripts/ifcfg-eth${N}"
done

# Reassembly ramdisk
rm -f "${MOD_RDGZ_FILE}"
if [ "${RD_COMPRESSED}" = "true" ]; then
  (cd "${RAMDISK_PATH}" && find . 2>/dev/null | cpio -o -H newc -R root:root | xz -9 --format=lzma >"${MOD_RDGZ_FILE}") >"${LOG_FILE}" 2>&1 || exit 1
else
  (cd "${RAMDISK_PATH}" && find . 2>/dev/null | cpio -o -H newc -R root:root >"${MOD_RDGZ_FILE}") >"${LOG_FILE}" 2>&1 || exit 1
fi

# Sanity check: reassembled ramdisk must exist and be reasonably sized
if [ ! -s "${MOD_RDGZ_FILE}" ]; then
  echo "Error: ${MOD_RDGZ_FILE} was not created!" | tee -a "${LOG_FILE}"
  exit 1
fi
MOD_RDGZ_SIZE="$(stat -c%s "${MOD_RDGZ_FILE}" 2>/dev/null || echo 0)"
ORI_RDGZ_SIZE="$(stat -c%s "${ORI_RDGZ_FILE}" 2>/dev/null || echo 0)"
if [ "${MOD_RDGZ_SIZE}" -lt $((ORI_RDGZ_SIZE / 2)) ]; then
  echo "Error: ${MOD_RDGZ_FILE} looks truncated (${MOD_RDGZ_SIZE} bytes vs original ${ORI_RDGZ_SIZE} bytes)!" | tee -a "${LOG_FILE}"
  exit 1
fi

sync

# Clean
rm -rf "${RAMDISK_PATH}"