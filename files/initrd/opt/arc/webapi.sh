#!/usr/bin/env bash
#
# Copyright (C) 2026 AuxXxilium <https://github.com/AuxXxilium>
#
# This is free software, licensed under the MIT License.
# See /LICENSE for more information.
#
# The setup steps of arc.sh's menu without the menu: what the web interface
# (arc-ui) calls. Each command does what its dialog does once the user has
# answered, writes user-config.yml the same way, and prints JSON on stdout.
# A failure prints {"error": "..."} and exits 1.
#
#   webapi.sh models                  every model with its columns and checks
#   webapi.sh versions                DSM versions of the chosen model
#   webapi.sh kernels                 kernels the chosen platform/version offers
#   webapi.sh state                   config, hardware facts, what is done
#   webapi.sh setmodel <model>        arcModel once a model is picked
#   webapi.sh setversion <ver>        arcVersion once a version is picked
#   webapi.sh setkernel <kernel>      the Custom Kernel question
#   webapi.sh setpatch <arc|random|user> [serial]
#   webapi.sh setmac <ethN> <mac>     a MAC for "user" SN/MAC
#   webapi.sh portmap                 the SATA PortMap options
#   webapi.sh setportmap <acports|maxports|remap|ahci|user>
#   webapi.sh addons                  addons offered on the platform
#   webapi.sh setaddons <name>...     the addon selection
#   webapi.sh set <key> <value>       one of the menu's simple options
#   webapi.sh build                   arcSettings + makearc, unattended
#   webapi.sh boot [dsm|junior|config|recovery]
#   webapi.sh keymaps                 keymapMenu's layouts and keymaps
#   webapi.sh setentry <cmdline|synoinfo> <name> <value>
#   webapi.sh delentry <cmdline|synoinfo> <name>...
#   webapi.sh netstatic               the static addresses, by MAC
#   webapi.sh setstatic <mac> <static|dhcp> [addr mask gw dns] [now]
#   webapi.sh notify | setnotify <wh> <url> <dc> | notifytest <kind> [url] | token
#   webapi.sh loaderpw                loaderPassword, the password on stdin
#   webapi.sh addonparams | setaddonparam <name> <value>
#   webapi.sh updatecheck [beta] | update [tag|zip] [beta] | upgrade [tag|zip]
#   webapi.sh deps | depsupdate <repo>...
#   webapi.sh clonetargets | clone <disk>
#   webapi.sh bootfile | hwinfo       what arc-ui's boot-file upload and
#                                     hardware check need to know
#
# build prints its progress as lines; "@@stage <name>" starts a stage,
# "@@done" ends a build that worked and "@@error <text>" one that did not.

[[ -z "${ARC_PATH}" || ! -d "${ARC_PATH}/include" ]] && ARC_PATH="$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd)"

# consts.sh removes p1/automated when it is read: keep it for init.sh.
_AUTOMATED=""
[ -f /mnt/p1/automated ] && _AUTOMATED="$(cat /mnt/p1/automated 2>/dev/null)"
. "${ARC_PATH}/arc-functions.sh"
[ -n "${_AUTOMATED}" ] && echo "${_AUTOMATED}" >/mnt/p1/automated

# The menu's answers come from here, never from a dialog. An unattended path
# that still reaches one (an old function, a rare branch) prints its text
# instead of waiting on a terminal nobody looks at.
ARC_MODE="config"
WEBAPI="true"
function dialog() {
  local TEXT="" MODE=""
  while [ $# -gt 0 ]; do
    case "${1}" in
      --infobox | --msgbox | --yesno | --progressbox)
        MODE="${1}"
        TEXT="${2}"
        shift 2
        ;;
      *) shift ;;
    esac
  done
  [ -n "${TEXT}" ] && printf '%b\n' "${TEXT}" | sed 's/\\Z[0-9bnBuUrR]//g' >&2
  # A progressbox is fed what it shows.
  [ "${MODE}" = "--progressbox" ] && cat >&2
  # A yes/no nobody can answer is a no.
  [ "${MODE}" = "--yesno" ] && return 1
  return 0
}
function backtitle() { echo "${ARC_TITLE}"; }

function fail() {
  jq -cn --arg e "${*}" '{error: $e}'
  exit 1
}

function ok() {
  jq -cn '{status: "ok"}'
}

# The hardware the menu reads at its start (systemCheck), without the
# network wait of getnetinfo.
function hwfacts() {
  [ -f "/usr/arc/.mountloader" ] && . "/usr/arc/.mountloader"
  BUS="$(getBus "${LOADER_DISK}")"
  MEV="$(virt-what 2>/dev/null | head -1)"
  [ -z "${MEV}" ] && MEV="physical"
  grep -q "^flags.*aes.*" /proc/cpuinfo && AESSYS="true" || AESSYS="false"
  ls /sys/devices/system/cpu/cpufreq/*/* >/dev/null 2>&1 && CPUFREQ="true" || CPUFREQ="false"
  CPUCHT="$(grep -c ^processor /proc/cpuinfo 2>/dev/null)"
  SATADRIVES="$(readConfigKey "device.satadrives" "${USER_CONFIG_FILE}")"
  NVMEDRIVES="$(readConfigKey "device.nvmedrives" "${USER_CONFIG_FILE}")"
  SASDRIVES="$(readConfigKey "device.sasdrives" "${USER_CONFIG_FILE}")"
  SATACONTROLLER="$(readConfigKey "device.satacontroller" "${USER_CONFIG_FILE}")"
  SASCONTROLLER="$(readConfigKey "device.sascontroller" "${USER_CONFIG_FILE}")"
  SCSICONTROLLER="$(readConfigKey "device.scsicontroller" "${USER_CONFIG_FILE}")"
  RAIDCONTROLLER="$(readConfigKey "device.raidcontroller" "${USER_CONFIG_FILE}")"
  EXTERNALCONTROLLER="$(readConfigKey "device.externalcontroller" "${USER_CONFIG_FILE}")"
  SATADRIVES="${SATADRIVES:-0}" NVMEDRIVES="${NVMEDRIVES:-0}" SASDRIVES="${SASDRIVES:-0}"
  SATACONTROLLER="${SATACONTROLLER:-0}" SASCONTROLLER="${SASCONTROLLER:-0}"
  SCSICONTROLLER="${SCSICONTROLLER:-0}" RAIDCONTROLLER="${RAIDCONTROLLER:-0}"
  EXTERNALCONTROLLER="${EXTERNALCONTROLLER:-false}"
}

function readcfg() {
  MODEL="$(readConfigKey "model" "${USER_CONFIG_FILE}")"
  PLATFORM="$(readConfigKey "platform" "${USER_CONFIG_FILE}")"
  PRODUCTVER="$(readConfigKey "productver" "${USER_CONFIG_FILE}")"
  DT="$(readConfigKey "platforms.${PLATFORM}.dt" "${P_FILE}")"
  KVER="$(readConfigKey "platforms.${PLATFORM}.productvers.\"${PRODUCTVER}\".kver" "${P_FILE}")"
  KPRE="$(readConfigKey "platforms.${PLATFORM}.productvers.\"${PRODUCTVER}\".kpre" "${P_FILE}")"
  ARC_PATCH="$(readConfigKey "arc.patch" "${USER_CONFIG_FILE}")"
  CONFDONE="$(readConfigKey "arc.confdone" "${USER_CONFIG_FILE}")"
  BUILDDONE="$(readConfigKey "arc.builddone" "${USER_CONFIG_FILE}")"
}

function cpuflag() {
  grep -q "^flags.*\b${1}\b" /proc/cpuinfo
}

###############################################################################
# models: arcModel's table, every model, with its "supported" verdict and the
# reasons the menu shows before it lets one be chosen anyway.
function cmd_models() {
  hwfacts
  local IGPUID IGPU="" AMD="" FLAGS
  IGPUID="$(getIntelGpuId)"
  if [ -n "${IGPUID}" ]; then grep -iq "${IGPUID}" "${ARC_PATH}/include/i915ids" && IGPU="all" || IGPU="igpuv5"; fi
  [ -n "$(getAmdGpuId)" ] && AMD="true"
  FLAGS="$(grep -m1 '^flags' /proc/cpuinfo | cut -d: -f2)"
  local SERIALS
  SERIALS="$(yq -o=json 'keys' "${S_FILE}" 2>/dev/null || echo '[]')"
  # genArc knows which models have an Arc Patch.
  local ARCM=""
  while read -r M; do
    [ -z "${M}" ] && continue
    S="$(genArc true "${M}" sn 2>/dev/null)"
    [ "${#S}" -eq 13 ] && ARCM="${ARCM} ${M}"
  done <<<"$(yq -o=json 'explode(.) | to_entries | map(.value | keys) | flatten | .[]' "${D_FILE}" 2>/dev/null | tr -d '"')"
  local CUSTOMS=""
  for P in "${CUSTOMKERNEL72L[@]}" "${CUSTOMKERNEL73L[@]}" "${CUSTOMKERNEL74L[@]}"; do CUSTOMS="${CUSTOMS} ${P}"; done

  jq -cn \
    --argjson plat "$(yq -o=json 'explode(.) | .platforms' "${P_FILE}")" \
    --argjson data "$(yq -o=json 'explode(.) | map_values(keys)' "${D_FILE}")" \
    --argjson serials "${SERIALS}" \
    --arg arcm "${ARCM}" --arg customs "${CUSTOMS}" --arg flags " ${FLAGS} " \
    --arg igpu "${IGPU}" --arg amd "${AMD}" --arg mev "${MEV}" --arg bus "${BUS}" \
    --argjson threads "${CPUCHT:-0}" --argjson sata "${SATADRIVES}" --argjson nvme "${NVMEDRIVES}" \
    --argjson satac "${SATACONTROLLER}" --argjson sasc "${SASCONTROLLER}" \
    --argjson scsic "${SCSICONTROLLER}" --argjson raidc "${RAIDCONTROLLER}" \
    --arg ext "${EXTERNALCONTROLLER}" \
    --arg igpu1 "${IGPU1L[*]}" --arg igpu2 "${IGPU2L[*]}" --arg nvmecache "${NVMECACHE[*]}" '
    def words($s): $s | split(" ") | map(select(. != ""));
    def has($list; $x): words($list) | index($x) != null;
    [ $data | to_entries[] | .key as $p | select($plat[$p] != null) | .value[] | . as $m |
      ($plat[$p]) as $pl |
      ([$pl.productvers | to_entries[] | .value.kver // empty][0] // "") as $kver |
      ($pl.dt == true) as $dt |
      ((($pl.ccnt // "0") | tostring | tonumber? ) // 0) as $ccnt |
      ($kver | startswith("5")) as $k5 |
      ([($pl.flags // [])[] | . as $f | select(($flags | contains(" " + $f + " ")) | not)]) as $missing |
      ([
        (if ($missing | length) > 0 then "CPU flags missing: " + ($missing | join(", ")) else empty end),
        (if ($serials | index($m)) == null then "not tested with the loader" else empty end),
        (if $k5 then
          (if ($nvme == 0 and $bus == "usb" and $sata == 0 and $ext == "false") or
              ($nvme == 0 and $bus == "sata" and $sata == 1 and $ext == "false")
           then "no disk for DSM found" else empty end)
         else
          (if ($dt and $ext == "true") then "DT model with a SAS/SCSI/RAID controller in use"
           elif ($satac == 0 and $ext == "false") then "no SATA controller"
           elif ($nvme > 0 and $bus == "usb" and $sata == 0 and $ext == "false") or
                ($nvme > 0 and $bus == "sata" and $sata == 1 and $ext == "false")
           then "NVMe only works with a 5.x kernel platform" else empty end)
         end),
        (if (has($customs; $p) | not) and $mev == "hyperv" then "Hyper-V needs a custom kernel platform" else empty end)
      ]) as $blocks |
      ([
        (if ($scsic >= 1 or $raidc >= 1) then
          (if $k5 then "Linux 5.x model: RAID/SCSI is experimental"
           elif $dt then "DT model: RAID/SCSI is not supported" else empty end) else empty end),
        (if ($k5 | not) and $dt and $sasc >= 1 then "DT model: HBA/SAS is experimental" else empty end),
        (if $threads > $ccnt and $ccnt > 0 then "CPU threads (\($threads)) exceed the supported \($ccnt)" else empty end),
        (if has($customs; $p) and $mev == "hyperv" then "Hyper-V VM: choose the custom kernel" else empty end)
      ]) as $warns |
      {
        name: $m, platform: $p, kver: $kver, dt: $dt, ccnt: $ccnt,
        arc_patch: has($arcm; $m),
        source: (if ($serials | index($m)) != null then "loader" else "syno" end),
        custom_kernel: has($customs; $p),
        productvers: ($pl.productvers | keys),
        igpu: (if has($igpu1; $p) and $igpu == "all" then "addon"
               elif has($igpu2; $p) and ($igpu == "igpuv5" or $igpu == "all") then "yes" else "no" end),
        hba: (if ($dt | not) or $k5 then "yes" else "no" end),
        usb: (if $dt then "ext" else "int/ext" end),
        m2cache: (if ($m == "DS220+" or $m == "DS224+" or $m == "DVA1622") then "no"
                  elif has($nvmecache; $m) then "addon" else "yes" end),
        m2volume: (if ($m == "DS220+" or $m == "DS224+" or ($dt | not)) then "no" else "yes" end),
        compatible: (($blocks | length) == 0),
        blocks: $blocks, warnings: $warns
      }
    ]'
}

###############################################################################
# versions: arcVersion's list for the chosen model.
function cmd_versions() {
  readcfg
  [ -z "${MODEL}" ] && fail "no model chosen yet"
  local MOVBE="false" BMI2="false"
  cpuflag movbe && MOVBE="true"
  cpuflag bmi2 && BMI2="true"
  jq -cn \
    --argjson rels "$(yq -o=json "explode(.) | .${PLATFORM}.\"${MODEL}\" // {}" "${D_FILE}")" \
    --argjson pvs "$(yq -o=json "explode(.) | .platforms.${PLATFORM}.productvers | keys" "${P_FILE}")" \
    --argjson movbe "${MOVBE}" --argjson bmi2 "${BMI2}" '
    [ $rels | to_entries[] | .key as $v | ($v[0:3]) as $pv | select($pvs | index($pv) != null) |
      {
        version: $v, productver: $pv, url: .value.url, hash: .value.hash,
        supported: (if ($pv == "7.3" or $pv == "7.4") and ($movbe | not) then false
                    elif $pv == "7.4" and ($bmi2 | not) then false else true end)
      }
    ] | sort_by(.version | split("-") | map(split(".") | map(tonumber? // 0))) | reverse'
}

###############################################################################
# kernels: the Custom Kernel question's options.
function cmd_kernels() {
  readcfg
  local K="$(readConfigKey "kernel" "${USER_CONFIG_FILE}")"
  local LIST='["official"]'
  if [ -n "${PRODUCTVER}" ] && [ "${KVER:0:1}" = "5" ] && isCustomKernelPlatform "${PLATFORM}" "${PRODUCTVER}" &&
    [ -f "${CUSTOM_PATH}/bzImage-${PLATFORM}-${KPRE:+${KPRE}-}${KVER}-legacy.gz" ]; then
    LIST='["official","legacy"]'
  fi
  jq -cn --argjson k "${LIST}" --arg cur "${K:-official}" --arg kver "${KVER}" \
    --arg note "$([ "${PLATFORM}" = "epyc7003ntb" ] && echo "${PASKERNELNOTE}")" \
    '{kernels: $k, kernel: $cur, kver: $kver, note: $note}'
}

###############################################################################
# state: the config as JSON, with what the menu shows beside it.
function cmd_state() {
  hwfacts
  readcfg
  local PWM="false" IGFX="false"
  [ "${MEV}" = "physical" ] && checkPWMSignal && PWM="true"
  is_in_array "${PLATFORM}" "${IGFXRL[@]}" && { [ -n "$(getIntelGpuId)" ] || [ -n "$(getAmdGpuId)" ]; } && IGFX="true"
  local BUILT="false"
  [ "${BUILDDONE}" = "true" ] && [ -f "${MOD_ZIMAGE_FILE}" ] && [ -f "${MOD_RDGZ_FILE}" ] && BUILT="true"
  local NICS
  NICS="$(find /sys/class/net/ -mindepth 1 -maxdepth 1 -name 'eth*' -exec basename {} \; | sort -V | jq -R . | jq -cs .)"
  # boot.sh's check: DSM replaced its kernel or ramdisk on p2 (an update
  # it installed itself) since the loader was built.
  local CHANGED="false" ZH RH
  if [ "${BUILT}" = "true" ] && [ -f "${ORI_ZIMAGE_FILE}" ] && [ -f "${ORI_RDGZ_FILE}" ]; then
    ZH="$(readConfigKey "zimage-hash" "${USER_CONFIG_FILE}")"
    RH="$(readConfigKey "ramdisk-hash" "${USER_CONFIG_FILE}")"
    if [ -n "${ZH}${RH}" ] && { [ "$(sha256sum "${ORI_ZIMAGE_FILE}" | awk '{print $1}')" != "${ZH}" ] ||
      [ "$(sha256sum "${ORI_RDGZ_FILE}" | awk '{print $1}')" != "${RH}" ]; }; then
      CHANGED="true"
    fi
  fi
  jq -cn \
    --argjson cfg "$(yq -o=json '.' "${USER_CONFIG_FILE}")" \
    --arg version "${ARC_VERSION}" --arg build "${ARC_BUILD}" \
    --arg mev "${MEV}" --arg bus "${BUS}" --argjson threads "${CPUCHT:-0}" \
    --argjson aes "${AESSYS}" --argjson cpufreq "${CPUFREQ}" --argjson pwm "${PWM}" \
    --argjson igfx "${IGFX}" --argjson built "${BUILT}" --arg dt "${DT}" --arg kver "${KVER}" \
    --argjson nics "${NICS}" --argjson changed "${CHANGED}" '
    {
      dsm_changed: $changed,
      arc: {version: $version, build: $build},
      hw: {machine: $mev, bus: $bus, threads: $threads, aes: $aes, cpufreq: $cpufreq,
           pwm: $pwm, gpu_passthrough: $igfx, nics: $nics},
      platform: {dt: ($dt == "true"), kver: $kver},
      built: $built,
      config: ($cfg | del(.sn) | (if ((.addons // {}) | has("setrootpw")) then .addons.setrootpw = "" else . end) | del(.arc.accesstoken) | . as $c |
        .eth = ([$nics[] as $n | {key: $n, value: ($c[$n] // "")}] | from_entries)),
      serial_set: (($cfg.sn // "") | length == 13)
    }'
}

###############################################################################
# setmodel: arcModel after the model list, for a different model.
function cmd_setmodel() {
  local M="${1}" P
  [ -z "${M}" ] && fail "no model given"
  P="$(yq -o=json "explode(.) | to_entries[] | select(.value | has(\"${M}\")) | .key" "${D_FILE}" 2>/dev/null | tr -d '"' | head -1)"
  [ -z "${P}" ] && fail "unknown model ${M}"
  [ -z "$(readConfigKey "platforms.${P}.dt" "${P_FILE}")" ] && fail "platform ${P} is not in platforms.yml"
  if [ "$(readConfigKey "model" "${USER_CONFIG_FILE}")" != "${M}" ]; then
    writeConfigKey "addons" "{}" "${USER_CONFIG_FILE}"
    writeConfigKey "arc.confdone" "false" "${USER_CONFIG_FILE}"
    writeConfigKey "arc.remap" "" "${USER_CONFIG_FILE}"
    writeConfigKey "arc.patch" "false" "${USER_CONFIG_FILE}"
    writeConfigKey "buildnum" "" "${USER_CONFIG_FILE}"
    writeConfigKey "cmdline" "{}" "${USER_CONFIG_FILE}"
    writeConfigKey "emmcboot" "false" "${USER_CONFIG_FILE}"
    writeConfigKey "governor" "" "${USER_CONFIG_FILE}"
    writeConfigKey "kernel" "official" "${USER_CONFIG_FILE}"
    writeConfigKey "odp" "false" "${USER_CONFIG_FILE}"
    writeConfigKey "model" "${M}" "${USER_CONFIG_FILE}"
    writeConfigKey "paturl" "" "${USER_CONFIG_FILE}"
    writeConfigKey "pathash" "" "${USER_CONFIG_FILE}"
    writeConfigKey "productver" "" "${USER_CONFIG_FILE}"
    writeConfigKey "dsmfullver" "" "${USER_CONFIG_FILE}"
    writeConfigKey "ramdisk-hash" "" "${USER_CONFIG_FILE}"
    writeConfigKey "smallnum" "" "${USER_CONFIG_FILE}"
    writeConfigKey "sn" "" "${USER_CONFIG_FILE}"
    writeConfigKey "zimage-hash" "" "${USER_CONFIG_FILE}"
    rm -f "${ORI_ZIMAGE_FILE}" "${ORI_RDGZ_FILE}" "${MOD_ZIMAGE_FILE}" "${MOD_RDGZ_FILE}" >/dev/null 2>&1 || true
  fi
  writeConfigKey "platform" "${P}" "${USER_CONFIG_FILE}"
  resetBuildstatus
  # As the menu: the SN/MAC choice starts at Arc Patch where the model has one.
  local SN
  SN="$(genArc true "${M}" sn 2>/dev/null)"
  if [ "$(readConfigKey "arc.patch" "${USER_CONFIG_FILE}")" != "user" ]; then
    if [ "${#SN}" -eq 13 ]; then
      writeConfigKey "arc.patch" "true" "${USER_CONFIG_FILE}"
    else
      writeConfigKey "arc.patch" "false" "${USER_CONFIG_FILE}"
      SN="$(genArc false "${M}" sn 2>/dev/null)"
    fi
    writeConfigKey "sn" "${SN}" "${USER_CONFIG_FILE}"
  fi
  ok
}

###############################################################################
# setversion: arcVersion after the version list, then its "Reconfiguring
# Addons, Modules and Synoinfo".
function cmd_setversion() {
  local resp="${1}"
  readcfg
  hwfacts
  [ -z "${MODEL}" ] && fail "no model chosen yet"
  local URL HASH
  URL="$(readConfigKey "${PLATFORM}.\"${MODEL}\".\"${resp}\".url" "${D_FILE}")"
  HASH="$(readConfigKey "${PLATFORM}.\"${MODEL}\".\"${resp}\".hash" "${D_FILE}")"
  [ -z "${URL}" ] || [ -z "${HASH}" ] && fail "DSM ${resp} is not known for ${MODEL}"
  local BUILDNUM SMALLNUM
  BUILDNUM="$(readConfigKey "buildnum" "${USER_CONFIG_FILE}")"
  SMALLNUM="$(readConfigKey "smallnum" "${USER_CONFIG_FILE}")"
  if [ "${PRODUCTVER}" != "${resp:0:3}" ] || [ "${BUILDNUM}" != "$(echo "${resp}" | cut -d'-' -f2)" ] || [ "${SMALLNUM}" != "$(echo "${resp}" | cut -d'-' -f3)" ]; then
    rm -f "${ORI_ZIMAGE_FILE}" "${ORI_RDGZ_FILE}" "${MOD_ZIMAGE_FILE}" "${MOD_RDGZ_FILE}" >/dev/null 2>&1 || true
    resetBuildstatus
  fi
  PRODUCTVER="${resp:0:3}"
  writeConfigKey "productver" "${PRODUCTVER}" "${USER_CONFIG_FILE}"
  writeConfigKey "dsmfullver" "$(echo "${resp}" | cut -d'-' -f1)" "${USER_CONFIG_FILE}"
  writeConfigKey "buildnum" "$(echo "${resp}" | cut -d'-' -f2)" "${USER_CONFIG_FILE}"
  writeConfigKey "smallnum" "$(echo "${resp}" | cut -d'-' -f3)" "${USER_CONFIG_FILE}"
  writeConfigKey "ramdisk-hash" "" "${USER_CONFIG_FILE}"
  writeConfigKey "zimage-hash" "" "${USER_CONFIG_FILE}"
  KVER="$(readConfigKey "platforms.${PLATFORM}.productvers.\"${PRODUCTVER}\".kver" "${P_FILE}")"
  KPRE="$(readConfigKey "platforms.${PLATFORM}.productvers.\"${PRODUCTVER}\".kpre" "${P_FILE}")"
  local KERNEL
  KERNEL="$(readConfigKey "kernel" "${USER_CONFIG_FILE}")"
  if [ "${KERNEL}" != "official" ] && [ ! -f "${CUSTOM_PATH}/bzImage-${PLATFORM}-${KPRE:+${KPRE}-}${KVER}-${KERNEL}.gz" ]; then
    KERNEL="official"
  fi
  writeConfigKey "kernel" "${KERNEL:-official}" "${USER_CONFIG_FILE}"
  if [ "$(readConfigKey "paturl" "${USER_CONFIG_FILE}")" != "${URL}" ] || [ "$(readConfigKey "pathash" "${USER_CONFIG_FILE}")" != "${HASH}" ]; then
    writeConfigKey "paturl" "${URL}" "${USER_CONFIG_FILE}"
    writeConfigKey "pathash" "${HASH}" "${USER_CONFIG_FILE}"
    rm -f "${ORI_ZIMAGE_FILE}" "${ORI_RDGZ_FILE}" "${MOD_ZIMAGE_FILE}" "${MOD_RDGZ_FILE}" >/dev/null 2>&1 || true
    rm -f "${PART1_PATH}/grub_cksum.syno" "${PART1_PATH}/GRUB_VER" >/dev/null 2>&1 || true
    rm -f "${USER_UP_PATH}/"*.tar >/dev/null 2>&1 || true
  fi
  DT="$(readConfigKey "platforms.${PLATFORM}.dt" "${P_FILE}")"
  if [ "$(readConfigKey "addons" "${USER_CONFIG_FILE}")" = "{}" ]; then
    init_default_addons
  fi
  while IFS=': ' read -r ADDON _; do
    [ -z "${ADDON}" ] && continue
    if ! isAddonAvailable "${ADDON}" "${PLATFORM}" || isPasM2Addon "${ADDON}"; then
      deleteConfigKey "addons.\"${ADDON}\"" "${USER_CONFIG_FILE}"
    fi
  done <<<"$(readConfigMap "addons" "${USER_CONFIG_FILE}")"
  writeConfigKey "synoinfo" "{}" "${USER_CONFIG_FILE}"
  while IFS=': ' read -r KEY VALUE; do
    [ -z "${KEY}" ] && continue
    writeConfigKey "synoinfo.\"${KEY}\"" "${VALUE}" "${USER_CONFIG_FILE}"
  done <<<"$(readConfigMap "platforms.${PLATFORM}.synoinfo" "${P_FILE}")"
  applyPasMode
  applyPasKernelSynoinfo
  ok
}

###############################################################################
function cmd_setkernel() {
  local K="${1}"
  readcfg
  [ "${K}" = "official" ] || [ "${K}" = "legacy" ] || fail "unknown kernel ${K}"
  if [ "${K}" != "official" ] && [ ! -f "${CUSTOM_PATH}/bzImage-${PLATFORM}-${KPRE:+${KPRE}-}${KVER}-${K}.gz" ]; then
    fail "no ${K} kernel for ${PLATFORM} and DSM ${PRODUCTVER}"
  fi
  if [ "$(readConfigKey "kernel" "${USER_CONFIG_FILE}")" != "${K}" ]; then
    writeConfigKey "kernel" "${K}" "${USER_CONFIG_FILE}"
    applyPasKernelSynoinfo
    resetBuild
  fi
  ok
}

###############################################################################
# setpatch: the SN/Mac Options, then getnet's MACs.
function cmd_setpatch() {
  local MODE="${1}" SN="${2}"
  readcfg
  [ -z "${MODEL}" ] && fail "no model chosen yet"
  case "${MODE}" in
    arc)
      SN="$(genArc true "${MODEL}" sn 2>/dev/null)"
      [ "${#SN}" -eq 13 ] || fail "${MODEL} has no Arc Patch"
      ARC_PATCH="true"
      ;;
    random)
      SN="$(genArc false "${MODEL}" sn 2>/dev/null)"
      ARC_PATCH="false"
      ;;
    user)
      SN="$(echo "${SN}" | tr '[:lower:]' '[:upper:]')"
      [ "${#SN}" -eq 13 ] || fail "a serial has 13 characters"
      ARC_PATCH="user"
      ;;
    *) fail "unknown mode ${MODE}" ;;
  esac
  writeConfigKey "sn" "${SN}" "${USER_CONFIG_FILE}"
  writeConfigKey "arc.patch" "${ARC_PATCH}" "${USER_CONFIG_FILE}"
  # "user" keeps what is set per NIC (setmac), the NIC's own MAC otherwise.
  ARC_MODE="automated" getnet >/dev/null 2>&1
  resetBuildstatus
  ok
}

function cmd_setmac() {
  local N="${1}" MAC
  MAC="$(echo "${2}" | tr -d ':-' | tr '[:upper:]' '[:lower:]')"
  [ -e "/sys/class/net/${N}" ] || fail "no network adapter ${N}"
  echo "${MAC}" | grep -qE '^[0-9a-f]{12}$' || fail "a MAC has 12 hex digits"
  [ "$(readConfigKey "arc.patch" "${USER_CONFIG_FILE}")" = "user" ] || fail "own MACs need your own serial"
  writeConfigKey "${N}" "${MAC}" "${USER_CONFIG_FILE}"
  resetBuildstatus
  ok
}

###############################################################################
# portmap: getmapSelection's choices, with what each would write.
function cmd_portmap() {
  readcfg
  hwfacts
  getmap >/dev/null 2>&1
  local MAX CON REMAP REC
  MAX="$(awk '{print $1}' "${TMP_PATH}/drivesmax")"
  CON="$(awk '{print $1}' "${TMP_PATH}/drivescon")"
  REMAP="$(awk '{print $1}' "${TMP_PATH}/remap" | sed 's/.$//')"
  if [ -n "${REMAP}" ] && [ "${EXTERNALCONTROLLER}" = "true" ]; then
    REC="maxports"
  elif [ -n "${REMAP}" ]; then
    REC="remap"
  else
    REC="acports"
  fi
  jq -cn --arg dt "${DT}" --arg cur "$(readConfigKey "arc.remap" "${USER_CONFIG_FILE}")" --arg rec "${REC}" \
    --arg con "${CON}" --arg max "${MAX}" --arg idx "${DISKIDXMAP}" --arg idxmax "${DISKIDXMAPMAX}" --arg remap "${REMAP}" \
    --argjson cmd "$(yq -o=json '.cmdline // {}' "${USER_CONFIG_FILE}")" '
    {
      applies: ($dt != "true"),
      current: $cur, recommended: $rec,
      options: [
        {id: "acports", label: "DiskIdxMap: active ports", value: ("SataPortMap=" + $con + " DiskIdxMap=" + $idx)},
        {id: "maxports", label: "DiskIdxMap: all ports", value: ("SataPortMap=" + $max + " DiskIdxMap=" + $idxmax)},
        {id: "remap", label: "SataRemap: leave out empty ports", value: (if $remap == "" then "" else "sata_remap=" + $remap end)},
        {id: "ahci", label: "AhciRemap: leave out empty ports (new)", value: (if $remap == "" then "" else "ahci_remap=" + $remap end)},
        {id: "user", label: "My own, from the command line", value: ""}
      ],
      cmdline: ($cmd | with_entries(select(.key == "SataPortMap" or .key == "DiskIdxMap" or .key == "sata_remap" or .key == "ahci_remap")))
    }'
}

function cmd_setportmap() {
  local R="${1}"
  case "${R}" in acports | maxports | remap | ahci | user) ;; *) fail "unknown port map ${R}" ;; esac
  readcfg
  hwfacts
  getmap >/dev/null 2>&1
  writeConfigKey "arc.remap" "${R}" "${USER_CONFIG_FILE}"
  # getmapSelection's write, with the answer given here.
  SATAPORTMAPMAX="$(awk '{print $1}' "${TMP_PATH}/drivesmax")"
  SATAPORTMAP="$(awk '{print $1}' "${TMP_PATH}/drivescon")"
  SATAREMAP="$(awk '{print $1}' "${TMP_PATH}/remap" | sed 's/.$//')"
  if [ "${R}" != "user" ]; then
    deleteConfigKey "cmdline.SataPortMap" "${USER_CONFIG_FILE}"
    deleteConfigKey "cmdline.DiskIdxMap" "${USER_CONFIG_FILE}"
    deleteConfigKey "cmdline.sata_remap" "${USER_CONFIG_FILE}"
    deleteConfigKey "cmdline.ahci_remap" "${USER_CONFIG_FILE}"
  fi
  case "${R}" in
    acports)
      writeConfigKey "cmdline.SataPortMap" "${SATAPORTMAP}" "${USER_CONFIG_FILE}"
      writeConfigKey "cmdline.DiskIdxMap" "${DISKIDXMAP}" "${USER_CONFIG_FILE}"
      ;;
    maxports)
      writeConfigKey "cmdline.SataPortMap" "${SATAPORTMAPMAX}" "${USER_CONFIG_FILE}"
      writeConfigKey "cmdline.DiskIdxMap" "${DISKIDXMAPMAX}" "${USER_CONFIG_FILE}"
      ;;
    remap) [ -n "${SATAREMAP}" ] && writeConfigKey "cmdline.sata_remap" "${SATAREMAP}" "${USER_CONFIG_FILE}" ;;
    ahci) [ -n "${SATAREMAP}" ] && writeConfigKey "cmdline.ahci_remap" "${SATAREMAP}" "${USER_CONFIG_FILE}" ;;
  esac
  resetBuildstatus
  ok
}

###############################################################################
# addons: availableAddons, as data.
function cmd_addons() {
  readcfg
  [ -z "${PLATFORM}" ] && fail "no model chosen yet"
  local MACHINE OUT="[]"
  MACHINE="$(virt-what 2>/dev/null | head -1)"
  [ -z "${MACHINE}" ] && MACHINE="physical"
  local SEL
  SEL="$(yq -o=json '.addons // {} | keys' "${USER_CONFIG_FILE}")"
  for D in $(find "${ADDONS_PATH}" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | sort); do
    [ -f "${D}/manifest.yml" ] || continue
    OUT="$(jq -c --argjson m "$(yq -o=json 'explode(.)' "${D}/manifest.yml" 2>/dev/null || echo '{}')" \
      --arg name "$(basename "${D}")" --arg plat "${PLATFORM}" --arg mach "${MACHINE}" --argjson sel "${SEL}" '
      if ($m[$plat] == true) and ($m.system != true) and
         (($mach == "physical") or (["cpufreqscaling", "ledcontrol"] | index($name) == null))
      then . + [{name: $name, description: ($m.description // ""), beta: ($m.beta == true),
                 selected: ($sel | index($name) != null)}]
      else . end' <<<"${OUT}")"
  done
  echo "${OUT}"
}

function cmd_setaddons() {
  readcfg
  [ -z "${PLATFORM}" ] && fail "no model chosen yet"
  declare -A OLD
  while IFS=': ' read -r KEY VALUE; do
    [ -n "${KEY}" ] && OLD["${KEY}"]="${VALUE}"
  done <<<"$(readConfigMap "addons" "${USER_CONFIG_FILE}")"
  for A in "$@"; do
    isAddonAvailable "${A}" "${PLATFORM}" || fail "addon ${A} is not available on ${PLATFORM}"
  done
  writeConfigKey "addons" "{}" "${USER_CONFIG_FILE}"
  for A in "$@"; do
    writeConfigKey "addons.\"${A}\"" "${OLD["${A}"]}" "${USER_CONFIG_FILE}"
  done
  resetBuildstatus
  ok
}

# set: the menu's own switches and values. Only these keys, each with the
# values its menu offers, and each with what its menu does afterwards: a
# full resetBuild where the menu drops the built files, resetBuildstatus
# where it asks for a build, nothing where boot.sh reads the key at every
# start.
function cmd_set() {
  local K="${1}" V="${2}" RESET="status"
  case "${K}" in
    fancontrol | nogpumodules | iommupt | emmcboot | odp | hddsort | usbmount | rd-compressed | \
      modulesunload | arc.offline | arc.backup | directboot | arc.msifix)
      [ "${V}" = "true" ] || [ "${V}" = "false" ] || fail "${K} is true or false"
      ;;
    governor) [[ "${V}" =~ ^(schedutil|conservative|ondemand|performance|powersave|userspace)$ ]] || fail "no governor ${V}" ;;
    sortnetif) [[ "${V}" =~ ^([0-9a-f]{12}(,[0-9a-f]{12})*)?$ ]] || fail "sortnetif is a list of MACs" ;;
    kernelload) [[ "${V}" =~ ^(kexec|power)$ ]] || fail "kernelload is kexec or power" ;;
    kernelpanic) [[ "${V}" =~ ^(-1|0|5)$ ]] || fail "kernelpanic is -1, 0 or 5" ;;
    bootwait | bootipwait | arc.consoleblank) [[ "${V}" =~ ^[0-9]{1,4}$ ]] || fail "${K} is a number of seconds" ;;
    satadom) [[ "${V}" =~ ^[012]$ ]] || fail "satadom is 0, 1 or 2" ;;
    lkm) [[ "${V}" =~ ^(prod|dev)$ ]] || fail "lkm is prod or dev" ;;
    layout | keymap) [[ "${V}" =~ ^[A-Za-z0-9_.-]+$ ]] || fail "no ${K} ${V}" ;;
    *) fail "${K} cannot be set here" ;;
  esac
  case "${K}" in
    usbmount | rd-compressed | odp | emmcboot) RESET="build" ;;
    sortnetif | kernelload | bootwait | bootipwait | arc.offline | arc.backup | arc.consoleblank | \
      directboot | satadom | layout | keymap) RESET="" ;;
  esac
  if [ "${K}" = "keymap" ]; then
    local LAYOUT
    LAYOUT="$(readConfigKey "layout" "${USER_CONFIG_FILE}")"
    [ -f "/usr/share/keymaps/i386/${LAYOUT:-qwerty}/${V}.map.gz" ] || fail "no keymap ${V} in ${LAYOUT:-qwerty}"
  fi
  writeConfigKey "${K}" "${V}" "${USER_CONFIG_FILE}"
  case "${K}" in
    emmcboot)
      if [ "${V}" = "true" ]; then
        writeConfigKey "synoinfo.disk_swap" "no" "${USER_CONFIG_FILE}"
        writeConfigKey "synoinfo.supportraid" "no" "${USER_CONFIG_FILE}"
        writeConfigKey "synoinfo.support_emmc_boot" "yes" "${USER_CONFIG_FILE}"
        writeConfigKey "synoinfo.support_install_only_dev" "yes" "${USER_CONFIG_FILE}"
      else
        deleteConfigKey "synoinfo.disk_swap" "${USER_CONFIG_FILE}"
        deleteConfigKey "synoinfo.supportraid" "${USER_CONFIG_FILE}"
        deleteConfigKey "synoinfo.support_emmc_boot" "${USER_CONFIG_FILE}"
        deleteConfigKey "synoinfo.support_install_only_dev" "${USER_CONFIG_FILE}"
      fi
      ;;
    directboot) grub-editenv "${USER_GRUBENVFILE}" create ;;
    keymap) loadkeys "/usr/share/keymaps/i386/$(readConfigKey "layout" "${USER_CONFIG_FILE}")/${V}.map.gz" >/dev/null 2>&1 ;;
  esac
  case "${RESET}" in
    build) resetBuild ;;
    status) resetBuildstatus ;;
  esac
  ok
}

###############################################################################
# keymaps: keymapMenu's two lists, the layouts and each one's keymaps.
function cmd_keymaps() {
  local L OUT="{}"
  for L in azerty bepo carpalx colemak dvorak fgGIod neo olpc qwerty qwertz; do
    OUT="$(jq -c --arg l "${L}" --argjson k "$(find "/usr/share/keymaps/i386/${L}" -maxdepth 1 -name '*.map.gz' 2>/dev/null |
      sed 's|.*/||; s|\.map\.gz$||' | sort | jq -R . | jq -cs .)" '. + {($l): $k}' <<<"${OUT}")"
  done
  echo "${OUT}"
}

###############################################################################
# cmdline and synoinfo: cmdlineMenu's and synoinfoMenu's entries, set or
# deleted one at a time. Both are kept in user-config.yml as maps.
function cmd_setentry() {
  local MAP="${1}" NAME="${2}" VALUE="${3}"
  case "${MAP}" in cmdline | synoinfo) ;; *) fail "no map ${MAP}" ;; esac
  NAME="${NAME%=}"
  VALUE="${VALUE#=}"
  [[ "${NAME}" =~ ^[A-Za-z0-9_.:-]+$ ]] || fail "${NAME:-an empty name} is not a parameter name"
  [[ "${VALUE}" == *$'\n'* || "${VALUE}" == *'"'* ]] && fail "the value cannot have a quote or a line break"
  writeConfigKey "${MAP}.\"${NAME}\"" "${VALUE}" "${USER_CONFIG_FILE}"
  resetBuildstatus
  ok
}

function cmd_delentry() {
  local MAP="${1}" NAME
  case "${MAP}" in cmdline | synoinfo) ;; *) fail "no map ${MAP}" ;; esac
  shift
  for NAME in "$@"; do
    [[ "${NAME}" =~ ^[A-Za-z0-9_.:-]+$ ]] || fail "${NAME} is not a parameter name"
    deleteConfigKey "${MAP}.\"${NAME}\"" "${USER_CONFIG_FILE}"
  done
  resetBuildstatus
  ok
}

###############################################################################
# netstatic / setstatic: staticIPMenu and staticIPNic. The addresses as
# configured, by MAC; arc-ui reads the live ones itself.
function cmd_netstatic() {
  local OUT="{}" MAC IPR IP MASK GW DNS
  while IFS=': ' read -r MAC IPR; do
    [ -z "${MAC}" ] && continue
    IFS='/' read -r IP MASK GW DNS <<<"${IPR}"
    OUT="$(jq -c --arg m "${MAC}" --arg a "${IP}" --arg n "${MASK}" --arg g "${GW}" --arg d "${DNS}" \
      '. + {($m): ({address: $a, netmask: $n} + (if $g != "" then {gateway: $g} else {} end) +
                   (if $d != "" then {dns: $d} else {} end))}' <<<"${OUT}")"
  done <<<"$(readConfigMap "network" "${USER_CONFIG_FILE}")"
  jq -cn --argjson s "${OUT}" --arg sort "$(readConfigKey "sortnetif" "${USER_CONFIG_FILE}")" \
    '{static: $s, sortnetif: $sort}'
}

# setstatic <mac> <static|dhcp> [address netmask gateway dns] [now]
function cmd_setstatic() {
  local MAC="${1}" MODE="${2}" VALUE="" N NOW="${7}"
  [[ "${MAC}" =~ ^[0-9a-f]{12}$ ]] || fail "${MAC} is not a MAC address"
  if [ "${MODE}" = "static" ]; then
    VALUE="$(_static_value "${3}" "${4}" "${5}" "${6}")" || fail "${VALUE}"
    writeConfigKey "network.${MAC}" "${VALUE}" "${USER_CONFIG_FILE}"
  elif [ "${MODE}" = "dhcp" ]; then
    deleteConfigKey "network.${MAC}" "${USER_CONFIG_FILE}"
  else
    fail "the mode is static or dhcp"
  fi
  if [ "${NOW}" = "now" ]; then
    for N in $(find /sys/class/net/ -mindepth 1 -maxdepth 1 -name 'eth*' -exec basename {} \; 2>/dev/null); do
      [ "$(_netif_mac "${N}")" = "${MAC}" ] && break
      N=""
    done
    [ -z "${N}" ] && fail "saved for the next start, but this machine has no NIC with that MAC to apply it to now"
    _static_dhcpcd >/dev/null
    # After the answer: the browser may be on the address about to go.
    (sleep 1; _dhcpcd_reload "${N}") >/dev/null 2>&1 </dev/null &
  fi
  cmd_netstatic
}

###############################################################################
# Notifications and the access token: onlineMenu's, notificationMenu's.
function notifyview() {
  jq -cn --arg wh "$(readConfigKey "arc.webhooknotify" "${USER_CONFIG_FILE}")" \
    --arg url "$(readConfigKey "arc.webhookurl" "${USER_CONFIG_FILE}")" \
    --arg dc "$(readConfigKey "arc.discordnotify" "${USER_CONFIG_FILE}")" \
    --arg uid "$(readConfigKey "arc.userid" "${USER_CONFIG_FILE}")" \
    --arg tok "$(genAccessToken 2>/dev/null)" \
    --arg backup "$(readConfigKey "arc.backup" "${USER_CONFIG_FILE}")" '
    {webhook: ($wh == "true"), webhook_url: $url, discord: ($dc == "true"),
     access_token: $tok, user_id: $uid, register_url: "https://arc.auxxxilium.tech",
     backup: ($backup == "true")}'
}

function cmd_notify() { notifyview; }

# setnotify <webhook true|false> <url> <discord true|false>
function cmd_setnotify() {
  local WH="${1}" URL="${2}" DC="${3}"
  if [ "${WH}" = "true" ]; then
    [[ "${URL}" =~ ^https?://[^[:space:]\"]+$ ]] || fail "the webhook URL must be an http or https address"
  else
    URL=""
  fi
  if [ "${DC}" = "true" ] && [ -z "$(readConfigKey "arc.userid" "${USER_CONFIG_FILE}")" ]; then
    fail "register the access token first"
  fi
  writeConfigKey "arc.webhooknotify" "${WH}" "${USER_CONFIG_FILE}"
  writeConfigKey "arc.webhookurl" "${URL}" "${USER_CONFIG_FILE}"
  writeConfigKey "arc.discordnotify" "${DC}" "${USER_CONFIG_FILE}"
  notifyview
}

# notifytest webhook <url> | notifytest discord
function cmd_notifytest() {
  case "${1}" in
    webhook)
      [[ "${2}" =~ ^https?://[^[:space:]\"]+$ ]] || fail "the webhook URL must be an http or https address"
      sendWebhook "${2}" || fail "the webhook did not answer"
      ;;
    discord)
      local UID_
      UID_="$(readConfigKey "arc.userid" "${USER_CONFIG_FILE}")"
      [ -z "${UID_}" ] && fail "register the access token first"
      sendDiscord "${UID_}" || fail "Discord could not be reached"
      ;;
    *) fail "kind must be webhook or discord" ;;
  esac
  ok
}

# token: checkAccessToken, which registerAccessToken repeats until the
# user has registered it; here the page asks again.
function cmd_token() {
  local WAS
  WAS="$(readConfigKey "arc.userid" "${USER_CONFIG_FILE}")"
  checkAccessToken
  if [ -z "$(readConfigKey "arc.userid" "${USER_CONFIG_FILE}")" ]; then
    writeConfigKey "arc.discordnotify" "false" "${USER_CONFIG_FILE}"
  elif [ -z "${WAS}" ]; then
    resetBuildstatus
  fi
  notifyview
}

###############################################################################
# loaderpw: loaderPassword without its dialogs. The password comes on
# stdin, never as an argument.
function cmd_loaderpw() {
  local PW
  IFS= read -r PW || true
  [[ "${PW}" == *$'\r'* ]] && fail "the password cannot have a line break"
  loaderPassword "root" "${PW}" "false" >/dev/null 2>&1 || fail "the password could not be saved"
  PW=""
  ok
}

###############################################################################
# addonparams / setaddonparam: the addons.<name> values the build hands to
# their addons (setrootpw's is a SHA-512 crypt hash, made by arc-ui).
function cmd_addonparams() {
  jq -cn --argjson a "$(yq -o=json '.addons // {}' "${USER_CONFIG_FILE}")" '
    {values: ($a | del(.setrootpw) | with_entries(select(.value != null and .value != "")) |
              map_values(tostring)),
     rootpw: (($a.setrootpw // "") != "")}'
}

function cmd_setaddonparam() {
  local NAME="${1}" VALUE="${2}"
  [[ "${NAME}" =~ ^(setrootpw|i915|ups|beep)$ ]] || fail "${NAME} takes no value"
  if readConfigMap "addons" "${USER_CONFIG_FILE}" | grep -q "^${NAME}:"; then
    writeConfigKey "addons.\"${NAME}\"" "${VALUE}" "${USER_CONFIG_FILE}"
    resetBuildstatus
  elif [ -n "${VALUE}" ]; then
    fail "${NAME} is not selected"
  fi
  cmd_addonparams
}

###############################################################################
# Update: updateMenu's Update Loader and Update Dependencies, unattended.
# They print "@@step <what>", "@@progress <done> <total>", "@@restart
# <boot entry>" and "@@error <why>" between their lines; arc-ui follows them.

# The download with a progress arc-ui can read instead of a dialog gauge.
# FILE_SIZE is the caller's (updateLoader's, updateAddons'...), as bash
# scopes it.
function downloadWithGauge() {
  local DOWNLOAD_URL="${1}" OUTPUT_PATH="${2}" PID SIZE
  rm -f "${OUTPUT_PATH}" "${OUTPUT_PATH}.part"
  echo "@@step ${3:-Downloading}"
  curl -fsL --proto '=https' --proto-redir '=https' --retry 3 --retry-delay 2 --retry-all-errors \
    "${DOWNLOAD_URL}" -o "${OUTPUT_PATH}.part" &
  PID=$!
  while kill -0 "${PID}" 2>/dev/null; do
    SIZE="$(stat -c%s "${OUTPUT_PATH}.part" 2>/dev/null || echo 0)"
    echo "@@progress ${SIZE} ${FILE_SIZE:-0}"
    sleep 1
  done
  wait "${PID}" || { rm -f "${OUTPUT_PATH}.part"; return 1; }
  [ -s "${OUTPUT_PATH}.part" ] || { rm -f "${OUTPUT_PATH}.part"; return 1; }
  echo "@@progress $(stat -c%s "${OUTPUT_PATH}.part") ${FILE_SIZE:-0}"
  mv -f "${OUTPUT_PATH}.part" "${OUTPUT_PATH}"
}

function latesttag() {
  curl -m 10 -sL "${1}" | jq -r 'if type=="array" then .[].tag_name // empty else empty end' 2>/dev/null |
    grep -v "dev" | sort -rV | sed -n 1p | sed 's/^[v|V]//g'
}

# updatecheck [beta]: the newest release and whether it is newer.
function cmd_updatecheck() {
  local URL="${API_URL}" TAG CUR SIZE=0
  [ "${1}" = "beta" ] && URL="${BETA_API_URL}"
  TAG="$(latesttag "${URL}")"
  [ -z "${TAG}" ] && fail "the releases could not be read from GitHub"
  CUR="${ARC_VERSION#v}"
  SIZE="$(githubAssetSizeRetry "${URL}" "${TAG}" "update-${TAG}.zip" 2>/dev/null || echo 0)"
  local NEWER
  NEWER="$(printf '%s\n%s\n' "${CUR}" "${TAG}" | sort -V | tail -1)"
  jq -cn --arg cur "${CUR}" --arg tag "${TAG}" --argjson size "${SIZE:-0}" \
    --argjson avail "$([ "${TAG}" != "${CUR}" ] && [ "${NEWER}" = "${TAG}" ] && echo true || echo false)" \
    --argjson ahead "$([ "${TAG}" != "${CUR}" ] && [ "${NEWER}" = "${CUR}" ] && echo true || echo false)" \
    '{current: $cur, latest: $tag, available: $avail, ahead: $ahead, size: $size}'
}

# update [tag|zip] [beta]: updateLoader. Its reboot is arc-ui's to ask
# for: rebootTo only picks the boot entry and says which.
function cmd_update() {
  local TAG="${1}" BETA="false"
  [ "${2}" = "beta" ] && BETA="true"
  readcfg
  [ "${TAG}" = "zip" ] && [ ! -f "${TMP_PATH}/update.zip" ] && { echo "@@error The update file is missing."; return 1; }
  [ -z "${TAG}" ] && TAG="$(latesttag "$([ "${BETA}" = "true" ] && echo "${BETA_API_URL}" || echo "${API_URL}")")"
  [ -z "${TAG}" ] && { echo "@@error The releases could not be read from GitHub."; return 1; }
  function rebootTo() {
    local NEW
    NEW="$(head -1 "${PART1_PATH}/ARC-VERSION" 2>/dev/null | tr -d '[:space:]' | sed 's/^[v|V]//g')"
    if [ "${EXTRACT_RET:-0}" -ne 0 ] || { [ "${TAG}" != "zip" ] && [ "${NEW}" != "${TAG}" ]; }; then
      echo "@@error The update could not be installed; the loader starts in its config mode."
      [ ! -f "${USER_GRUBENVFILE}" ] && grub-editenv "${USER_GRUBENVFILE}" create
      grub-editenv "${USER_GRUBENVFILE}" set next_entry="config"
      exit 1
    fi
    [ "${1}" = "automated" ] && echo "arc-${MODEL}-${PRODUCTVER}-${ARC_VERSION}" >"${PART1_PATH}/automated"
    [ ! -f "${USER_GRUBENVFILE}" ] && grub-editenv "${USER_GRUBENVFILE}" create
    grub-editenv "${USER_GRUBENVFILE}" set next_entry="${1}"
    echo "@@tag ${NEW:-${TAG}}"
    echo "@@restart ${1}"
    exit 0
  }
  [ "${TAG}" = "zip" ] && echo "@@step Installing the update" || echo "@@step Looking up the release"
  updateLoader "${BETA}" "${TAG}" 2>&1
  echo "@@error The update did not finish."
  return 1
}

# upgrade [tag|zip]: upgradeLoader, which writes the image over the loader
# disk and restarts.
function cmd_upgrade() {
  local TAG="${1}"
  [ "${TAG}" = "zip" ] && [ ! -f "${TMP_PATH}/arc.img.zip" ] && { echo "@@error The image file is missing."; return 1; }
  [ -f "/usr/arc/.mountloader" ] && . "/usr/arc/.mountloader"
  mkdir -p "${TMP_PATH}/arcui-bin"
  # upgradeLoader ends in "exec reboot": the page hears the end first.
  printf '#!/bin/sh\necho "@@step Restarting"\n(sleep 3; /sbin/reboot) >/dev/null 2>&1 </dev/null &\nexit 0\n' \
    >"${TMP_PATH}/arcui-bin/reboot"
  chmod +x "${TMP_PATH}/arcui-bin/reboot"
  PATH="${TMP_PATH}/arcui-bin:${PATH}"
  echo "@@step Looking up the release"
  upgradeLoader "false" "${TAG}" 2>&1
  echo "@@error The upgrade did not finish; nothing was written."
  return 1
}

# deps: dependenciesUpdate's list; depsupdate <name>...: those updated.
function cmd_deps() {
  local i OUT="[]" LOCAL REMOTE
  for i in "${!DEPENDENCY_NAMES[@]}"; do
    LOCAL=""
    [ -f "${DEPENDENCY_VERSION_FILES[$i]}" ] && LOCAL="$(cat "${DEPENDENCY_VERSION_FILES[$i]}")"
    REMOTE="$(curl -m 10 -sL "https://api.github.com/repos/${DEPENDENCY_REPOS[$i]}/releases" |
      jq -r 'if type=="array" then .[].tag_name // empty else empty end' 2>/dev/null | sort -rV | sed -n 1p | sed 's/^[v|V]//g')"
    OUT="$(jq -c --arg n "${DEPENDENCY_REPOS[$i]#*/}" --arg l "${DEPENDENCY_NAMES[$i]}" --arg lo "${LOCAL}" --arg r "${REMOTE}" \
      '. + [{name: $n, label: $l, local: $lo, remote: $r}]' <<<"${OUT}")"
  done
  jq -cn --argjson d "${OUT}" '{deps: $d}'
}

function cmd_depsupdate() {
  local N i FAILED=""
  for N in "$@"; do
    for i in "${!DEPENDENCY_REPOS[@]}"; do
      [ "${DEPENDENCY_REPOS[$i]#*/}" = "${N}" ] || continue
      echo "@@step Updating ${DEPENDENCY_NAMES[$i]}"
      ${DEPENDENCY_FUNCTIONS[$i]} 2>&1 || FAILED="${FAILED:+${FAILED}, }${DEPENDENCY_NAMES[$i]}"
      continue 2
    done
    echo "@@error no dependency ${N}"
    return 1
  done
  resetBuildstatus
  sync
  [ -n "${FAILED}" ] && { echo "@@error Some updates failed (${FAILED}); try again later."; return 1; }
  return 0
}

###############################################################################
# clonetargets / clone <disk>: cloneLoader without its dialogs and reboot.
function loaderextent() {
  local NAME P START PSIZE END=0
  NAME="$(basename "${LOADER_DISK}")"
  for P in /sys/block/"${NAME}"/"${NAME}"*; do
    [ -f "${P}/start" ] && [ -f "${P}/size" ] || continue
    START="$(cat "${P}/start")"
    PSIZE="$(cat "${P}/size")"
    [ "$((START + PSIZE))" -gt "${END}" ] && END=$((START + PSIZE))
  done
  # In MiB, rounded up.
  echo $(((END + 2047) / 2048))
}

function cmd_clonetargets() {
  [ -f "/usr/arc/.mountloader" ] && . "/usr/arc/.mountloader"
  [ -z "${LOADER_DISK}" ] && fail "the loader disk is not known"
  local COUNT OUT="[]" KNAME TYPE DMODEL BYTES
  COUNT="$(loaderextent)"
  [ "${COUNT}" -eq 0 ] && fail "no partitions found on ${LOADER_DISK}"
  while read -r KNAME TYPE DMODEL; do
    [ "${TYPE}" = "disk" ] || continue
    [ "${KNAME}" = "${LOADER_DISK}" ] && continue
    BYTES="$(cat "/sys/block/$(basename "${KNAME}")/size" 2>/dev/null)"
    [ $((${BYTES:-0} / 2048)) -ge "${COUNT}" ] || continue
    OUT="$(jq -c --arg p "${KNAME}" --arg m "${DMODEL}" --argjson s "$((${BYTES:-0} * 512))" \
      '. + [{path: $p, model: (if $m == "null" then "" else $m end), size_bytes: $s}]' <<<"${OUT}")"
  done <<<"$(lsblk -Jpdno KNAME,TYPE,MODEL 2>/dev/null | jq -r '.blockdevices[] | "\(.kname) \(.type) \(.model)"' 2>/dev/null)"
  jq -cn --arg l "${LOADER_DISK}" --argjson n "$((COUNT * 1048576))" --argjson t "${OUT}" \
    '{loader: $l, need: $n, targets: $t}'
}

function cmd_clone() {
  [ -f "/usr/arc/.mountloader" ] && . "/usr/arc/.mountloader"
  local DEST="${1}" COUNT P RO=""
  cmd_clonetargets | jq -e --arg d "${DEST}" '.targets | map(.path) | index($d) != null' >/dev/null 2>&1 ||
    { echo "@@error ${DEST} cannot take the loader."; return 1; }
  COUNT="$(loaderextent)"
  echo "@@step Copying the loader to ${DEST}"
  sync
  for P in "${PART1_PATH}" "${PART2_PATH}" "${PART3_PATH}"; do
    mount -o remount,ro "${P}" 2>/dev/null && RO="${RO} ${P}"
  done
  wipefs -af "${DEST}" 2>&1
  local RET=0
  dd if="${LOADER_DISK}" of="${DEST}" bs=1M count="${COUNT}" conv=fsync 2>&1 || RET=1
  for P in ${RO}; do
    mount -o remount,rw "${P}"
  done
  partx -d "${DEST}" 2>/dev/null
  partx -a "${DEST}" 2>/dev/null
  [ "${RET}" -ne 0 ] && { echo "@@error Cloning to ${DEST} failed."; return 1; }
  echo "cloned ${LOADER_DISK} (${COUNT} MB) to ${DEST}"
  return 0
}

###############################################################################
# bootfile: what getpatfiles needs for offline mode, for arc-ui to take
# the upload and name the link.
function cmd_bootfile() {
  local DSMFULLVER
  readcfg
  DSMFULLVER="$(readConfigKey "dsmfullver" "${USER_CONFIG_FILE}")"
  jq -cn --arg model "${MODEL}" --arg ver "${DSMFULLVER:-${PRODUCTVER}}" \
    --arg hash "$(readConfigKey "pathash" "${USER_CONFIG_FILE}")" \
    --arg build "$(readConfigKey "buildnum" "${USER_CONFIG_FILE}")" \
    --arg offline "$(readConfigKey "arc.offline" "${USER_CONFIG_FILE}")" \
    --arg users "${USER_UP_PATH}" \
    '{model: $model, fullver: $ver, hash: $hash, build: $build, offline: ($offline == "true"), users: $users}'
}

# hwinfo: what arc-ui's hardware check needs: the platform, its kernel,
# and the modules pack the build will take drivers from.
function cmd_hwinfo() {
  readcfg
  [ -z "${PLATFORM}" ] && fail "no model chosen yet"
  local KERNEL PACK ODP
  KERNEL="$(readConfigKey "kernel" "${USER_CONFIG_FILE}")"
  ODP="$(readConfigKey "odp" "${USER_CONFIG_FILE}")"
  if [ "${KERNEL:-official}" != "official" ]; then
    PACK="${CUSTOM_PATH}/modules-${PLATFORM}-${KPRE:+${KPRE}-}${KVER}-${KERNEL}.tgz"
  else
    PACK="${MODULES_PATH}/${PLATFORM}-${KPRE:+${KPRE}-}${KVER}.tgz"
  fi
  jq -cn --arg p "${PLATFORM}" --arg m "${MODEL}" --arg k "${KVER}" --arg pack "${PACK}" \
    --arg fw "${MODULES_PATH}/firmware.tgz" --arg odp "${ODP}" \
    '{platform: $p, model: $m, kver: $k, pack: $pack, firmware: $fw, odp: ($odp == "true")}'
}

###############################################################################
# build: arcSettings and makearc as the automated mode runs them.
function cmd_build() {
  readcfg
  hwfacts
  ARC_MODE="automated"
  [ -z "${MODEL}" ] && { echo "@@error Choose a model first."; return 1; }
  [ -z "$(readConfigKey "paturl" "${USER_CONFIG_FILE}")" ] && { echo "@@error Choose a DSM version first."; return 1; }

  echo "@@stage validate"
  echo "Generating the network config..."
  getnet 2>&1
  echo "Generating the storage map..."
  getmap >/dev/null 2>&1
  if [ "${DT}" = "false" ] && [ -z "$(readConfigKey "arc.remap" "${USER_CONFIG_FILE}")" ]; then
    getmapSelection >/dev/null 2>&1
    echo "SATA port map: $(readConfigKey "arc.remap" "${USER_CONFIG_FILE}") (recommended)"
  fi
  if readConfigMap "addons" "${USER_CONFIG_FILE}" | grep -q "cpufreqscaling" && [ "${MEV}" = "physical" ] &&
    [ -z "$(readConfigKey "governor" "${USER_CONFIG_FILE}")" ]; then
    [ "${KVER:0:1}" = "5" ] && writeConfigKey "governor" "schedutil" "${USER_CONFIG_FILE}" ||
      writeConfigKey "governor" "conservative" "${USER_CONFIG_FILE}"
  fi
  if [ "${MEV}" != "physical" ]; then
    writeConfigKey "fancontrol" "false" "${USER_CONFIG_FILE}"
  elif readConfigMap "addons" "${USER_CONFIG_FILE}" | grep -q "sensors"; then
    if ! checkPWMSignal; then
      writeConfigKey "fancontrol" "false" "${USER_CONFIG_FILE}"
    elif [ -z "$(readConfigKey "fancontrol" "${USER_CONFIG_FILE}")" ]; then
      writeConfigKey "fancontrol" "true" "${USER_CONFIG_FILE}"
    fi
  fi
  local PAT_URL PAT_HASH
  PAT_URL="$(readConfigKey "paturl" "${USER_CONFIG_FILE}")"
  PAT_HASH="$(readConfigKey "pathash" "${USER_CONFIG_FILE}")"
  if [ -z "${PLATFORM}" ] || [ -z "${KVER}" ] || [ -z "${PAT_URL}" ] || [ -z "${PAT_HASH}" ]; then
    echo "@@error The configuration is not complete: model, DSM version and its download are needed."
    return 1
  fi
  writeConfigKey "arc.confdone" "true" "${USER_CONFIG_FILE}"
  CONFDONE="true"

  while IFS=': ' read -r ADDON _; do
    [ -z "${ADDON}" ] && continue
    if ! isAddonAvailable "${ADDON}" "${PLATFORM}" || isPasM2Addon "${ADDON}"; then
      deleteConfigKey "addons.\"${ADDON}\"" "${USER_CONFIG_FILE}"
    fi
  done <<<"$(readConfigMap "addons" "${USER_CONFIG_FILE}")"

  echo "@@stage fetch"
  if [ ! -f "${ORI_ZIMAGE_FILE}" ] || [ ! -f "${ORI_RDGZ_FILE}" ]; then
    local MSG
    # As getpatfiles: stderr is curl's progress bar.
    if ! MSG="$(fetchDSMFiles 2>/dev/null)"; then
      echo "${MSG}"
      echo "@@error $(echo "${MSG}" | tail -1)"
      return 1
    fi
    echo "${MSG}"
  else
    echo "The DSM boot files are on the disk already."
  fi
  [ -f "${ORI_ZIMAGE_FILE}" ] && [ -f "${ORI_RDGZ_FILE}" ] || { echo "@@error The DSM boot files are missing."; return 1; }

  echo "@@stage ramdisk"
  # livepatch exits on a failure, so it runs in a subshell.
  if ! (livepatch) 2>&1; then
    rm -f "${MOD_ZIMAGE_FILE}" "${MOD_RDGZ_FILE}" >/dev/null 2>&1 || true
    resetBuild
    echo "@@error Patching DSM failed. The log above says where."
    return 1
  fi
  if [ ! -f "${MOD_ZIMAGE_FILE}" ] || [ ! -f "${MOD_RDGZ_FILE}" ]; then
    resetBuild
    echo "@@error Could not build the loader."
    return 1
  fi

  echo "@@stage finalise"
  local ARC_OFFLINE ARC_BACKUP USERID
  ARC_OFFLINE="$(readConfigKey "arc.offline" "${USER_CONFIG_FILE}")"
  ARC_BACKUP="$(readConfigKey "arc.backup" "${USER_CONFIG_FILE}")"
  USERID="$(readConfigKey "arc.userid" "${USER_CONFIG_FILE}")"
  if [ "${ARC_OFFLINE}" = "false" ] && [ "${ARC_BACKUP}" = "true" ] && [ -n "${USERID}" ]; then
    ACCESS_TOKEN="$(genAccessToken)"
    if curl -s -X POST -F "file=@${USER_CONFIG_FILE}" "https://arc.auxxxilium.tech?cup=${ACCESS_TOKEN}&userid=${USERID}" >/dev/null 2>&1; then
      echo "Config online backup done."
    else
      echo "Config online backup failed."
    fi
  fi
  writeConfigKey "arc.builddone" "true" "${USER_CONFIG_FILE}"
  echo "@@done"
  return 0
}

###############################################################################
# boot: bootcheck/juniorboot/rebootTo without their questions; arc-ui has
# asked them.
function cmd_boot() {
  readcfg
  local TO="${1:-dsm}"
  case "${TO}" in
    dsm | junior)
      [ "${BUILDDONE}" = "true" ] && [ -f "${MOD_ZIMAGE_FILE}" ] && [ -f "${MOD_RDGZ_FILE}" ] ||
        fail "The loader is not built: build it first."
      ;;
    config | recovery | update | uefi | memtest | automated) ;;
    *) fail "unknown boot target ${TO}" ;;
  esac
  ok
  # The answer first, then the reboot, so the page gets it.
  (
    sleep 1
    if [ "${TO}" = "dsm" ]; then
      exec reboot
    fi
    [ "${TO}" = "automated" ] && echo "arc-${MODEL}-${PRODUCTVER}-${ARC_VERSION}" >"${PART1_PATH}/automated"
    [ ! -f "${USER_GRUBENVFILE}" ] && grub-editenv "${USER_GRUBENVFILE}" create
    grub-editenv "${USER_GRUBENVFILE}" set next_entry="${TO}"
    exec reboot
  ) >/dev/null 2>&1 </dev/null &
}

###############################################################################
CMD="${1}"
shift
case "${CMD}" in
  models | versions | kernels | state | setmodel | setversion | setkernel | setpatch | setmac | \
    portmap | setportmap | addons | setaddons | set | build | boot | keymaps | setentry | delentry | \
    netstatic | setstatic | notify | setnotify | notifytest | token | loaderpw | addonparams | \
    setaddonparam | updatecheck | update | upgrade | deps | depsupdate | clonetargets | clone | \
    bootfile | hwinfo)
    "cmd_${CMD}" "$@"
    ;;
  *)
    fail "unknown command ${CMD}"
    ;;
esac
