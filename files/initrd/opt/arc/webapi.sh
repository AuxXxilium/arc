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
  jq -cn \
    --argjson cfg "$(yq -o=json '.' "${USER_CONFIG_FILE}")" \
    --arg version "${ARC_VERSION}" --arg build "${ARC_BUILD}" \
    --arg mev "${MEV}" --arg bus "${BUS}" --argjson threads "${CPUCHT:-0}" \
    --argjson aes "${AESSYS}" --argjson cpufreq "${CPUFREQ}" --argjson pwm "${PWM}" \
    --argjson igfx "${IGFX}" --argjson built "${BUILT}" --arg dt "${DT}" --arg kver "${KVER}" \
    --argjson nics "${NICS}" '
    {
      arc: {version: $version, build: $build},
      hw: {machine: $mev, bus: $bus, threads: $threads, aes: $aes, cpufreq: $cpufreq,
           pwm: $pwm, gpu_passthrough: $igfx, nics: $nics},
      platform: {dt: ($dt == "true"), kver: $kver},
      built: $built,
      config: ($cfg | del(.sn) | del(.addons.setrootpw) | . as $c |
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

# set: the menu's own switches and values. Only these keys.
function cmd_set() {
  local K="${1}" V="${2}"
  case "${K}" in
    governor | fancontrol | nogpumodules | iommupt | sortnetif | emmcboot | odp | hddsort | \
      usbmount | kernelload | kernelpanic | bootwait | bootipwait | arc.offline | arc.backup | \
      arc.discordnotify | arc.consoleblank | rd-compressed | satadom | modulesunload | layout | keymap)
      ;;
    *) fail "${K} cannot be set here" ;;
  esac
  writeConfigKey "${K}" "${V}" "${USER_CONFIG_FILE}"
  resetBuildstatus
  ok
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
    portmap | setportmap | addons | setaddons | set | build | boot)
    "cmd_${CMD}" "$@"
    ;;
  *)
    fail "unknown command ${CMD}"
    ;;
esac
