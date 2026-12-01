#!/usr/bin/env bash
#
# Copyright (C) 2026 AuxXxilium <https://github.com/AuxXxilium>
#
# This is free software, licensed under the MIT License.
# See /LICENSE for more information.
#

###############################################################################
# Unpack modules from a tgz file
# 1 - Platform
# 2 - Kernel Version
# 3 - Path
function unpackModules() {
  local PLATFORM="${1}"
  local KVERP="${2}"
  local UNPATH=${3:-"${TMP_PATH}/modules"}
  local KERNEL
  KERNEL="$(readConfigKey "kernel" "${USER_CONFIG_FILE}")"

  rm -rf "${UNPATH}"
  mkdir -p "${UNPATH}"
  if [ "${KERNEL}" != "official" ]; then
    tar -zxf "${CUSTOM_PATH}/modules-${PLATFORM}-${KVERP}-${KERNEL}.tgz" -C "${UNPATH}"
  else
    tar -zxf "${MODULES_PATH}/${PLATFORM}-${KVERP}.tgz" -C "${UNPATH}"
  fi
}

###############################################################################
# Pack modules to a tgz file
# 1 - Platform
# 2 - Kernel Version
# 3 - Path
function packModules() {
  local PLATFORM=${1}
  local KVERP=${2}
  local KERNEL
  local UNPATH=${3:-"${TMP_PATH}/modules"}
  KERNEL="$(readConfigKey "kernel" "${USER_CONFIG_FILE}")"

  if [ "${KERNEL}" != "official" ]; then
    tar -zcf "${CUSTOM_PATH}/modules-${PLATFORM}-${KVERP}-${KERNEL}.tgz" -C "${UNPATH}" .
  else
    tar -zcf "${MODULES_PATH}/${PLATFORM}-${KVERP}.tgz" -C "${UNPATH}" .
  fi
}

###############################################################################
# Search order of module folders inside a modules tgz.
# "update" comes first, it takes precedence over the root folder just like
# the kernel does, so a module shipped in both is resolved to the newer one.
MODULE_DIRS=("update" "")

###############################################################################
# GPU drivers the "GPU Modules" switch of the modules menu leaves out (nogpumodules).
# Only the top level drivers are listed, getdepends pulls in what they need
# (drm, drm_kms_helper, ttm, video, ...) and skips the ones a platform's tgz
# does not carry.
# shellcheck disable=SC2034 # read by gpuModulesDrop
GPUMODULES=(
  "i915"          # Intel integrated graphics
  "xe"            # Intel Xe, Arc and newer integrated graphics
  "amdgpu"        # AMD GCN 1.2 and newer
  "radeon"        # AMD/ATI legacy
  "nouveau"       # Nvidia open source
  "nvidia"        # Nvidia proprietary
  "nvidia_drm"
  "nvidia_modeset"
  "nvidia_uvm"
  "ast"           # ASPEED server BMC graphics
  "mgag200"       # Matrox server BMC graphics
  "cirrus"        # QEMU/virtual
  "bochs"
  "virtio_gpu"
  "vmwgfx"
)

###############################################################################
# Resolve a module name to its file inside an unpacked modules folder
# Accepts a bare name (drm), a folder prefixed name (update/drm) and an
# optional .ko suffix. Prints the path of the first match, empty if none.
# 1 - Unpacked modules path
# 2 - Module name
function resolveModule() {
  local UNPATH="${1}"
  local KONAME="${2}"

  [ -z "${UNPATH}" ] || [ -z "${KONAME}" ] && return 0
  KONAME="$(basename "${KONAME}" .ko)"
  for D in "${MODULE_DIRS[@]}"; do
    if [ -f "${UNPATH}/${D:+${D}/}${KONAME}.ko" ]; then
      echo "${UNPATH}/${D:+${D}/}${KONAME}.ko"
      return 0
    fi
  done
  return 0
}

###############################################################################
# Resolve a module name to the name used in the module list, that is the
# name including its folder prefix (i915 -> update/i915). Falls back to the
# plain name if the module is not part of the tgz.
# 1 - Unpacked modules path
# 2 - Module name
function moduleName() {
  local UNPATH="${1}"
  local KONAME="${2}"
  local KOFILE

  [ -z "${UNPATH}" ] || [ -z "${KONAME}" ] && return 0
  KONAME="$(basename "${KONAME}" .ko)"
  KOFILE="$(resolveModule "${UNPATH}" "${KONAME}")"
  if [ -n "${KOFILE}" ]; then
    # strip the unpack path and the .ko suffix, keep a leading update/
    KOFILE="${KOFILE#${UNPATH}/}"
    echo "${KOFILE%.ko}"
  else
    echo "${KONAME}"
  fi
  return 0
}

###############################################################################
# Return list of all modules available
# 1 - Platform
# 2 - Kernel Version
function getAllModules() {
  local PLATFORM=${1}
  local KVERP=${2}

  if [ -z "${PLATFORM}" ] || [ -z "${KVERP}" ]; then
    return 1
  fi

  UNPATH="${TMP_PATH}/modules"
  unpackModules "${PLATFORM}" "${KVERP}"

  for D in "${MODULE_DIRS[@]}"; do
    for F in $(LC_ALL=C printf '%s\n' ${UNPATH}/${D:+${D}/}*.ko | sort -V); do
      [ ! -e "${F}" ] && continue
      local N DESC
      N="$(basename "${F}" .ko)"
      DESC="$(modinfo -F description "${F}" 2>/dev/null)"
      DESC="$(echo "${DESC}" | tr -d '\n\r\t\\' | sed "s/\"/'/g" | sed -E 's/\(Compiled by RR for DSM\)//g')"
      echo "${D:+${D}/}${N} \"${DESC:-${D:+${D}/}${N}}\""
    done
  done
  rm -rf "${TMP_PATH}/modules"
}

###############################################################################
# The GPU drivers to leave out with "nogpumodules": the GPUMODULES of the
# package and the GPU stack they bring (drm, drm_*, ttm, gpu-sched, intel-gtt,
# amdxcp, i915-compat), less what any other module still needs. Only those:
# a generic module a GPU driver also uses stays, because hardware or an addon
# loads it by name - button (the ACPI power button, acpid copies it), video,
# backlight, fb and the sys* drawing helpers, i2c-algo-bit (ledcontrol),
# dmabuf. Printed one per line, with the folder prefix installModules matches
# against.
# 1 - Platform
# 2 - Kernel Version
function gpuModulesDrop() {
  local PLATFORM=${1} KVERP=${2} GPU KEEP NEED M B
  GPU=" $(getdepends "${PLATFORM}" "${KVERP}" "${GPUMODULES[@]}" | tr '\n' ' ') "
  [ -z "${GPU// /}" ] && return 0
  KEEP=""
  for M in $(getAllModules "${PLATFORM}" "${KVERP}" | awk '{print $1}'); do
    [[ "${GPU}" == *" ${M} "* ]] || KEEP="${KEEP} ${M}"
  done
  NEED=" $(getdepends "${PLATFORM}" "${KVERP}" ${KEEP} | tr '\n' ' ') "
  for M in ${GPU}; do
    [[ "${NEED}" == *" ${M} "* ]] && continue
    B="$(basename "${M}")"
    if is_in_array "${B}" "${GPUMODULES[@]}"; then
      echo "${M}"
      continue
    fi
    case "${B}" in
    drm | drm_* | drm-* | ttm | gpu-sched | gpu_sched | intel-gtt | intel_gtt | amdxcp | i915-compat | i915_compat) echo "${M}" ;;
    esac
  done
}

###############################################################################
# Put the package's modules into the ramdisk: every one of them, as arx does,
# so nothing a module needs can be missing. A saved selection went stale with
# every new package (snd-hda-codec-generic needs ledtrig-audio since the
# modules are built from source, and a list saved before missed it: "Unknown
# symbol" in DSM, the onboard codec unbound, no beep). The one choice is
# "nogpumodules": the GPU drivers and their GPU stack are left out.
# 1 - Platform
# 2 - Kernel Version
function installModules() {
  local PLATFORM=${1}
  local KVERP=${2}

  if [ -z "${PLATFORM}" ] || [ -z "${KVERP}" ]; then
    echo "ERROR: Platform or Kernel Version not defined" >>"${LOG_FILE}"
    return 1
  fi
  local ODP DROP M N

  # Before the unpack below: getdepends and getAllModules unpack into the
  # same folder and remove it again.
  DROP=""
  if [ "$(readConfigKey "nogpumodules" "${USER_CONFIG_FILE}")" = "true" ]; then
    DROP=" $(gpuModulesDrop "${PLATFORM}" "${KVERP}" | tr '\n' ' ') "
    echo "modules: GPU modules left out:${DROP% }" >>"${LOG_FILE}"
  fi

  UNPATH="${TMP_PATH}/modules"
  unpackModules "${PLATFORM}" "${KVERP}"

  ODP="$(readConfigKey "odp" "${USER_CONFIG_FILE}")"
  for D in "${MODULE_DIRS[@]}"; do
    for F in $(LC_ALL=C printf '%s\n' ${UNPATH}/${D:+${D}/}*.ko | sort -V); do
      [ ! -e "${F}" ] && continue
      M=$(basename "${F}")
      N="${D:+${D}/}$(basename "${M}" .ko)"
      # exact token match: leaving out update/drm must not also drop the
      # root drm ("grep -w" would treat the slash as a word boundary)
      # Left out: the package's copy only. DSM's own module of the same name,
      # in the ramdisk unpacked fresh for this build, stays, as in arx.
      [[ "${DROP}" == *" ${N} "* ]] && continue
      [ "${ODP}" = "true" ] && [ -f "${RAMDISK_PATH}/usr/lib/modules/${D:+${D}/}${M}" ] && continue
      mkdir -p "${RAMDISK_PATH}/usr/lib/modules/${D:+${D}/}"
      cp -f "${F}" "${RAMDISK_PATH}/usr/lib/modules/${D:+${D}/}${M}" 2>>"${LOG_FILE}"
    done
  done

  # modules.order and modprobe.d/arc-modules.conf of the package (arc-modules
  # README, "modules.order"; the custom kernel's tgz carries the kernel's
  # order): depmod ranks the modules that claim one device by the order, the
  # snippet loads the specific drivers before a fallback. The package's lines,
  # which also rank DSM's own modules on its system partition (the eudev addon
  # merges them into DSM's tree), then the modules of this ramdisk it does not
  # list (DSM's rd.gz modules outside the kernel tree, one added by hand), by
  # name - what eudev builds at boot from it as well. Without one eudev falls
  # back to the alphabet.
  local MO="${RAMDISK_PATH}/usr/lib/modules/modules.order"
  rm -f "${MO}" "${RAMDISK_PATH}/usr/lib/modprobe.d/arc-modules.conf" "${RAMDISK_PATH}/etc/modprobe.d/arc-modules.conf"
  if [ -s "${UNPATH}/modules.order" ]; then
    {
      cat "${UNPATH}/modules.order"
      (cd "${RAMDISK_PATH}/usr/lib/modules" && find . -path ./update -prune -o -type f -name '*.ko' -print | sed 's|^\./||' | LC_ALL=C sort)
    } | awk 'NF && !seen[$0]++' >"${MO}"
  fi
  # /usr/lib/modprobe.d (/lib is usr/lib): read by eudev's kmod and by DSM's
  # own, which does not read /etc/modprobe.d
  if [ -f "${UNPATH}/modprobe.d/arc-modules.conf" ]; then
    mkdir -p "${RAMDISK_PATH}/usr/lib/modprobe.d"
    cp -f "${UNPATH}/modprobe.d/arc-modules.conf" "${RAMDISK_PATH}/usr/lib/modprobe.d/arc-modules.conf" 2>>"${LOG_FILE}"
  fi

  mkdir -p "${RAMDISK_PATH}/usr/lib/firmware"
  tar -zxf "${MODULES_PATH}/firmware.tgz" -C "${RAMDISK_PATH}/usr/lib/firmware" 2>>"${LOG_FILE}"
  if [ $? -ne 0 ]; then
    return 1
  fi

  rm -rf "${TMP_PATH}/modules"
  return 0
}

###############################################################################
# add a ko of modules.tgz
# 1 - Platform
# 2 - Kernel Version
# 3 - ko file
function addToModules() {
  local PLATFORM=${1}
  local PKVER=${2}
  local KOFILE=${3}

  if [ -z "${PLATFORM}" ] || [ -z "${PKVER}" ] || [ -z "${KOFILE}" ]; then
    echo ""
    return 1
  fi

  UNPATH="${TMP_PATH}/modules"
  unpackModules "${PLATFORM}" "${PKVER}" "${UNPATH}"

  # replace in place if the module already exists, so a ko shipped in
  # update/ keeps its precedence instead of being shadowed by a root copy
  local TARGET
  TARGET="$(resolveModule "${UNPATH}" "$(basename "${KOFILE}")")"
  if [ -n "${TARGET}" ]; then
    cp -f "${KOFILE}" "${TARGET}"
  else
    cp -f "${KOFILE}" "${UNPATH}"
  fi

  packModules "${PLATFORM}" "${PKVER}" "${UNPATH}"
}

###############################################################################
# del a ko of modules.tgz
# 1 - Platform
# 2 - Kernel Version
# 3 - ko name
function delToModules() {
  local PLATFORM=${1}
  local PKVER=${2}
  local KONAME=${3}

  if [ -z "${PLATFORM}" ] || [ -z "${PKVER}" ] || [ -z "${KONAME}" ]; then
    echo ""
    return 1
  fi

  UNPATH="${TMP_PATH}/modules"
  unpackModules "${PLATFORM}" "${PKVER}" "${UNPATH}"

  # drop every copy, removing only the update/ one would bring the older
  # root module back into play
  KONAME="$(basename "${KONAME}" .ko)"
  for D in "${MODULE_DIRS[@]}"; do
    rm -f "${UNPATH}/${D:+${D}/}${KONAME}.ko"
  done

  packModules "${PLATFORM}" "${PKVER}" "${UNPATH}"
}

###############################################################################
# get depends of ko
# 1 - Platform
# 2 - Kernel Version
# 3.. - ko name(s), the modules are unpacked once for all of them
function getdepends() {
  # resolves each module through MODULE_DIRS, so dependencies living in
  # update/ are followed and shadowed ones are read from the newer copy.
  # Names are printed with the folder prefix they were resolved to, that is
  # what getAllModules stores and what installModules matches against.
  function _getdepends() {
    local KOFILE NAME depends k
    KOFILE="$(resolveModule "${UNPATH}" "${1}")"
    [ -z "${KOFILE}" ] && return 0
    NAME="$(basename "${1}" .ko)"
    # guard against dependency cycles
    case " ${_SEEN_KO} " in
      *" ${NAME} "*) return 0 ;;
    esac
    _SEEN_KO="${_SEEN_KO} ${NAME}"
    depends="$(modinfo -F depends "${KOFILE}" 2>/dev/null | sed 's/,/\n/g')"
    if [ "$(echo "${depends}" | wc -w)" -gt 0 ]; then
      for k in ${depends}; do
        moduleName "${UNPATH}" "${k}"
        _getdepends "${k}"
      done
    fi
  }

  local PLATFORM=${1}
  local PKVER=${2}
  shift 2

  if [ -z "${PLATFORM}" ] || [ -z "${PKVER}" ] || [ $# -eq 0 ]; then
    echo ""
    return 1
  fi

  UNPATH="${TMP_PATH}/modules"
  unpackModules "${PLATFORM}" "${PKVER}" "${UNPATH}"

  _SEEN_KO=""
  {
    local KONAME
    for KONAME in "${@}"; do
      # skip names that are not part of this platform's tgz, moduleName would
      # fall back to the bare name and produce an entry that matches nothing
      [ -z "$(resolveModule "${UNPATH}" "${KONAME}")" ] && continue
      _getdepends "${KONAME}"
      moduleName "${UNPATH}" "${KONAME}"
    done
  } | sort -u
  rm -rf "${UNPATH}"
}