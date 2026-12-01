#!/usr/bin/env bash
#
# Copyright (C) 2026 AuxXxilium <https://github.com/AuxXxilium>
#
# This is free software, licensed under the MIT License.
# See /LICENSE for more information.
#

[[ -z "${ARC_PATH}" || ! -d "${ARC_PATH}/include" ]] && ARC_PATH="$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd)"

. "${ARC_PATH}/include/functions.sh"
. "${ARC_PATH}/include/update.sh"

###############################################################################
# Model Selection
function arcModel() {
  dialog --backtitle "$(backtitle)" --title "Model" \
    --infobox "Reading Models..." 3 25
  RESTRICT=1
  PS="$(readConfigEntriesArray "platforms" "${P_FILE}" | sort)"
  echo -n "" >"${TMP_PATH}/modellist"
  while read -r P; do
    PM="$(readConfigEntriesArray "${P}" "${D_FILE}" | sort)"
    while read -r M; do
      echo "${M} ${P}" >>"${TMP_PATH}/modellist"
    done <<<"$(echo "${PM}")"
  done <<<"$(echo "${PS}")"

  if [ "${ARC_MODE}" = "config" ]; then
    while true; do
      echo -n "" >"${TMP_PATH}/menu"
      while read -r M A; do
        COMPATIBLE=1
        DT="$(readConfigKey "platforms.${A}.dt" "${P_FILE}")"
        KVER="$(readConfigEntriesArray "platforms.${A}.productvers" "${P_FILE}" | while read -r V; do K="$(readConfigKey "platforms.${A}.productvers.\"${V}\".kver" "${P_FILE}")"; [ -n "${K}" ] && echo "${K}" && break; done)"
        KVERM="$(echo "${KVER}" | awk -F'.' '{print $1".x"}')"
        PLTCNT="$(readConfigKey "platforms.${A}.ccnt" "${P_FILE}")"
        FLAGS="$(readConfigArray "platforms.${A}.flags" "${P_FILE}")"
        BETA=""
        ARC_CONFM="$(genArc true "${M}" sn 2>/dev/null)"
        [ "${#ARC_CONFM}" -eq 13 ] && ARC="x" || ARC=""
        [ "${DT}" = "true" ] && DTS="x" || DTS=""
        IGPU=""
        IGPUS=""
        IGPUID="$(getIgpuId)"
        if [ -n "${IGPUID}" ]; then grep -iq "${IGPUID}" "${ARC_PATH}/include/i915ids" && IGPU="all" || IGPU="igpuv5"; else IGPU=""; fi
        if [[ " ${IGPU1L[*]} " == *" ${A} "* ]] && [ "${IGPU}" = "all" ]; then
          IGPUS="+"
        elif [[ " ${IGPU2L[*]} " == *" ${A} "* ]] && [[ "${IGPU}" = "igpuv5" || "${IGPU}" = "all" ]]; then
          IGPUS="x"
        else
          IGPUS=""
        fi
        [ "${DT}" = "true" ] && HBAS="" || HBAS="x"
        [ "${KVER:0:1}" = "5" ] && HBAS="x"
        [ "${DT}" = "false" ] && USBS="int/ext" || USBS="ext"
        is_in_array "${M}" "${NVMECACHE[@]}" && M_2_CACHE="+" || M_2_CACHE="x"
        [[ "${M}" = "DS220+" ||  "${M}" = "DS224+" || "${M}" = "DVA1622" ]] && M_2_CACHE=""
        [[ "${M}" = "DS220+" || "${M}" = "DS224+" || "${DT}" = "false" ]] && M_2_STORAGE="" || M_2_STORAGE="+"
        WARN="" && rm -f "${TMP_PATH}/${M}_warn"
        if [ "${RESTRICT}" -eq 1 ]; then
          [ -z "$(grep -w "${M}" "${S_FILE}")" ] && COMPATIBLE=0
          [ -z "$(grep -w "${A}" "${P_FILE}")" ] && COMPATIBLE=0
          if [ -n "${FLAGS}" ]; then
            for F in ${FLAGS}; do
              grep -q "^flags.*${F}.*" /proc/cpuinfo || COMPATIBLE=0
            done
          fi
          if [ "${KVER:0:1}" = "5" ]; then
            if { [ "${NVMEDRIVES}" -eq 0 ] && [ "${BUS}" = "usb" ] && [ "${SATADRIVES}" -eq 0 ] && [ "${EXTERNALCONTROLLER}" = "false" ]; } ||
               { [ "${NVMEDRIVES}" -eq 0 ] && [ "${BUS}" = "sata" ] && [ "${SATADRIVES}" -eq 1 ] && [ "${EXTERNALCONTROLLER}" = "false" ]; }; then
                COMPATIBLE=0
            fi
          else
            if { [ "${DT}" = "true" ] && [ "${EXTERNALCONTROLLER}" = "true" ]; } ||
               { [ "${SATACONTROLLER}" -eq 0 ] && [ "${EXTERNALCONTROLLER}" = "false" ]; } ||
               { [ "${NVMEDRIVES}" -gt 0 ] && [ "${BUS}" = "usb" ] && [ "${SATADRIVES}" -eq 0 ] && [ "${EXTERNALCONTROLLER}" = "false" ]; } ||
               { [ "${NVMEDRIVES}" -gt 0 ] && [ "${BUS}" = "sata" ] && [ "${SATADRIVES}" -eq 1 ] && [ "${EXTERNALCONTROLLER}" = "false" ]; }; then
                COMPATIBLE=0
            fi
          fi
          if [[ "${SCSICONTROLLER}" -ge 1 || "${RAIDCONTROLLER}" -ge 1 ]]; then
            if [ "${KVER:0:1}" = "5" ]; then
              echo -e "${WARN}- Linux 5.x Model selected: Raid/SCSI is experimental supported.\n" >>"${TMP_PATH}/${M}_warn"
            elif [ "${DT}" = "true" ]; then
              echo -e "${WARN}- DT Model selected: Raid/SCSI is not supported.\n" >>"${TMP_PATH}/${M}_warn"
            fi
          fi
          if [ "${KVER:0:1}" != "5" ] && [ "${DT}" = "true" ] && [ "${SASCONTROLLER}" -ge 1 ]; then
            echo -e "${WARN}- DT Model selected: HBA/SAS is experimental supported.\n" >>"${TMP_PATH}/${M}_warn"
          fi
          if [ "${CPUCHT:-0}" -gt "${PLTCNT:-0}" ]; then
            echo -e "${WARN}- CPU Threads (${CPUCHT}) exceed the maximum supported threads (${PLTCNT}).\n" >>"${TMP_PATH}/${M}_warn"
          fi
          if ! isCustomKernelPlatform "${A}" && [ "${MEV}" = "hyperv" ]; then
            COMPATIBLE=0
          elif isCustomKernelPlatform "${A}" && [ "${MEV}" = "hyperv" ]; then
            echo -e "${WARN}- Hyper-V VM: You need to enable the custom kernel.\n" >>"${TMP_PATH}/${M}_warn"
          fi
        else
          if [ -n "${FLAGS}" ]; then
            for F in ${FLAGS}; do
              grep -q "^flags.*${F}.*" /proc/cpuinfo || echo -e "${WARN}- ${F} support required.\n" >>"${TMP_PATH}/${M}_warn"
            done
          fi
        fi
        [ -n "$(grep -w "${M}" "${S_FILE}")" ] && BETA="Loader" || BETA="Syno"
        [ "${COMPATIBLE}" -eq "1" ] && echo -e "${M} \"\t$(printf "\Zb%-15s\Zn \Zb%-8s\Zn \Zb%-3s\Zn \Zb%-4s\Zn \Zb%-8s\Zn \Zb%-4s\Zn \Zb%-4s\Zn \Zb%-10s\Zn \Zb%-12s\Zn \Zb%-10s\Zn \Zb%-7s\Zn" "${A}" "${KVERM}" "${DTS}" "${ARC}" "${PLTCNT}" "${IGPUS}" "${HBAS}" "${M_2_CACHE}" "${M_2_STORAGE}" "${USBS}" "${BETA}")\" ">>"${TMP_PATH}/menu"
      done <<<"$(cat "${TMP_PATH}/modellist")"
      [ ! -s "${TMP_PATH}/menu" ] && echo "No supported Models found." >"${TMP_PATH}/menu"
      [ "${RESTRICT}" -eq "1" ] && TITLEMSG="Supported Models/Platforms for your Hardware" || TITLEMSG="All Models/Platforms"
      MSG="${TITLEMSG} | Features: \Z4x = supported\Zn / \Z1+ = need Addon\Zn\n$(printf "\Zb%-16s\Zn \Zb%-15s\Zn \Zb%-8s\Zn \Zb%-3s\Zn \Zb%-4s\Zn \Zb%-8s\Zn \Zb%-4s\Zn \Zb%-4s\Zn \Zb%-10s\Zn \Zb%-12s\Zn \Zb%-10s\Zn \Zb%-7s\Zn" "Model" "Platform" "Kernel" "DT" "Arc" "Threads" "iGPU" "HBA" "M.2 Cache" "M.2 Volume" "USB Mount" "Source")"
      [ "${RESTRICT}" -eq "1" ] && SHOWMSG="Show all" || SHOWMSG="Show supported"
      dialog --backtitle "$(backtitle)" --title "DSM Model" --colors \
        --cancel-label "${SHOWMSG}" --help-button --help-label "Exit" \
        --menu "${MSG}" 0 128 0 \
        --file "${TMP_PATH}/menu" 2>"${TMP_PATH}/resp"
      RET=$?
      case ${RET} in
        0)
          resp="$(cat "${TMP_PATH}/resp" 2>/dev/null)"
          [ -z "${resp}" ] && return
          if [ -s "${TMP_PATH}/${resp}_warn" ]; then
            MSG="Your Hardware is not compatible with the selected Model!\n\n\Z1$(cat "${TMP_PATH}/${resp}_warn")\Zn\n\nDo you still want to proceed?"
            dialog --backtitle "$(backtitle)" --title "Arc Warning" --colors \
              --yesno "${MSG}" 0 0
            RET=$?
            if [ $RET -eq 0 ]; then
              break
            fi
          else
            break
          fi
          ;;
        1)
          [ "${RESTRICT}" -eq 1 ] && RESTRICT=0 || RESTRICT=1
          ;;
        *)
          return
          ;;
      esac
    done
  fi

  if [ "${ARC_MODE}" = "config" ] && [ "${MODEL}" != "${resp}" ]; then
    MODEL="${resp}"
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
    writeConfigKey "model" "${MODEL}" "${USER_CONFIG_FILE}"
    writeConfigKey "paturl" "" "${USER_CONFIG_FILE}"
    writeConfigKey "pathash" "" "${USER_CONFIG_FILE}"
    writeConfigKey "platform" "${PLATFORM}" "${USER_CONFIG_FILE}"
    writeConfigKey "productver" "" "${USER_CONFIG_FILE}"
    writeConfigKey "ramdisk-hash" "" "${USER_CONFIG_FILE}"
    writeConfigKey "smallnum" "" "${USER_CONFIG_FILE}"
    writeConfigKey "sn" "" "${USER_CONFIG_FILE}"
    writeConfigKey "zimage-hash" "" "${USER_CONFIG_FILE}"
    rm -f "${ORI_ZIMAGE_FILE}" "${ORI_RDGZ_FILE}" "${MOD_ZIMAGE_FILE}" "${MOD_RDGZ_FILE}" >/dev/null 2>&1 || true
  fi

  resetBuildstatus

  PLATFORM="$(grep -w "${MODEL}" "${TMP_PATH}/modellist" | awk '{print $2}' | head -1)"
  writeConfigKey "platform" "${PLATFORM}" "${USER_CONFIG_FILE}"
  ARC_PATCH="$(readConfigKey "arc.patch" "${USER_CONFIG_FILE}")"
  CONFDONE="$(readConfigKey "arc.confdone" "${USER_CONFIG_FILE}")"
  EMMCBOOT="$(readConfigKey "emmcboot" "${USER_CONFIG_FILE}")"
  KERNEL="$(readConfigKey "kernel" "${USER_CONFIG_FILE}")"
  ODP="$(readConfigKey "odp" "${USER_CONFIG_FILE}")"
  arcVersion
}

###############################################################################
# Arc Version Section
function arcVersion() {
  MODEL="$(readConfigKey "model" "${USER_CONFIG_FILE}")"
  PLATFORM="$(readConfigKey "platform" "${USER_CONFIG_FILE}")"
  DT="$(readConfigKey "platforms.${PLATFORM}.dt" "${P_FILE}")"
  PRODUCTVER="$(readConfigKey "productver" "${USER_CONFIG_FILE}")"
  PAT_URL="$(readConfigKey "paturl" "${USER_CONFIG_FILE}")"
  PAT_HASH="$(readConfigKey "pathash" "${USER_CONFIG_FILE}")"
  BUILDNUM="$(readConfigKey "buildnum" "${USER_CONFIG_FILE}")"
  SMALLNUM="$(readConfigKey "smallnum" "${USER_CONFIG_FILE}")"

  if [ "${ARC_MODE}" = "config" ]; then
    CVS="$(readConfigEntriesArray "platforms.${PLATFORM}.productvers" "${P_FILE}")"
    PVS="$(readConfigEntriesArray "${PLATFORM}.\"${MODEL}\"" "${D_FILE}")"
    SHOW_ALL=0
    EXTRA_LABEL="Show all"

    while true; do
      echo -n "" >"${TMP_PATH}/menu"
      for V in $(echo "${PVS}" | sort -r); do
        if echo "${CVS}" | grep -qx "${V:0:3}"; then
          STATUS="supported"
          if [[ "${V:0:3}" = "7.3" || "${V:0:3}" = "7.4" ]] && ! grep -q "^flags.*movbe.*" /proc/cpuinfo; then
            STATUS="unsupported"
          fi
          if [[ "${V:0:3}" = "7.4" ]] && ! grep -q "^flags.*bmi2.*" /proc/cpuinfo; then
            STATUS="unsupported"
          fi
          # Show all versions if SHOW_ALL, otherwise hide unsupported ones
          if [ "${SHOW_ALL}" -eq 1 ] || [ "${STATUS}" != "unsupported" ]; then
            printf "%s\t%s\n" "${V}" "${STATUS}" >>"${TMP_PATH}/menu"
          fi
        fi
      done

      dialog --nocancel --title "DSM Version" --backtitle "$(backtitle)" \
        --extra-button --extra-label "${EXTRA_LABEL}" \
        --menu "Select DSM Version" 7 50 0 --file "${TMP_PATH}/menu" 2>"${TMP_PATH}/resp"
      RET=$?

      if [ "${RET}" -eq 3 ]; then
        SHOW_ALL=$((1 - SHOW_ALL))
        if [ "${SHOW_ALL}" -eq 1 ]; then
          EXTRA_LABEL="Show less"
        else
          EXTRA_LABEL="Show all"
        fi
        continue
      fi

      [ "${RET}" -ne 0 ] && return 1

      resp="$(cat "${TMP_PATH}/resp" 2>/dev/null)"
      if [ -n "${resp}" ]; then
        if [ "${PRODUCTVER}" != "${resp:0:3}" ] || [ "${BUILDNUM}" != "$(echo "${resp}" | cut -d'-' -f2 | tr -d '-')" ] || [ "${SMALLNUM}" != "$(echo "${resp}" | cut -d'-' -f3 | tr -d '-')" ]; then
          rm -f "${ORI_ZIMAGE_FILE}" "${ORI_RDGZ_FILE}" "${MOD_ZIMAGE_FILE}" "${MOD_RDGZ_FILE}" >/dev/null 2>&1 || true
          resetBuildstatus
        fi
        PRODUCTVER="${resp:0:3}"
        DSMFULLVER="$(echo "${resp}" | cut -d'-' -f1)"
        BUILDNUM="$(echo "${resp}" | cut -d'-' -f2 | tr -d '-')"
        SMALLNUM="$(echo "${resp}" | cut -d'-' -f3 | tr -d '-')"
      fi
      break
    done

    writeConfigKey "productver" "${PRODUCTVER}" "${USER_CONFIG_FILE}"
    writeConfigKey "dsmfullver" "${DSMFULLVER}" "${USER_CONFIG_FILE}"
    writeConfigKey "buildnum" "${BUILDNUM:-0}" "${USER_CONFIG_FILE}"
    writeConfigKey "smallnum" "${SMALLNUM:-0}" "${USER_CONFIG_FILE}"
    writeConfigKey "ramdisk-hash" "" "${USER_CONFIG_FILE}"
    writeConfigKey "zimage-hash" "" "${USER_CONFIG_FILE}"
    # Keep the custom kernel if the new version ships one, else back to official
    KVER="$(readConfigKey "platforms.${PLATFORM}.productvers.\"${PRODUCTVER}\".kver" "${P_FILE}")"
    KPRE="$(readConfigKey "platforms.${PLATFORM}.productvers.\"${PRODUCTVER}\".kpre" "${P_FILE}")"
    KERNEL="$(readConfigKey "kernel" "${USER_CONFIG_FILE}")"
    if [ "${KERNEL}" != "official" ] && [ ! -f "${CUSTOM_PATH}/bzImage-${PLATFORM}-${KPRE:+${KPRE}-}${KVER}-${KERNEL}.gz" ]; then
      KERNEL="official"
    fi
    KERNEL="${KERNEL:-official}"
    writeConfigKey "kernel" "${KERNEL}" "${USER_CONFIG_FILE}"

    PAT_URL_UPDATE="$(readConfigKey "${PLATFORM}.\"${MODEL}\".\"${resp}\".url" "${D_FILE}")"
    PAT_HASH_UPDATE="$(readConfigKey "${PLATFORM}.\"${MODEL}\".\"${resp}\".hash" "${D_FILE}")"

    if [ "${PAT_URL}" != "${PAT_URL_UPDATE}" ] || [ "${PAT_HASH}" != "${PAT_HASH_UPDATE}" ]; then
      PAT_URL="${PAT_URL_UPDATE}"
      PAT_HASH="${PAT_HASH_UPDATE}"
      writeConfigKey "paturl" "${PAT_URL}" "${USER_CONFIG_FILE}"
      writeConfigKey "pathash" "${PAT_HASH}" "${USER_CONFIG_FILE}"
      rm -f "${ORI_ZIMAGE_FILE}" "${ORI_RDGZ_FILE}" "${MOD_ZIMAGE_FILE}" "${MOD_RDGZ_FILE}" >/dev/null 2>&1 || true
      rm -f "${PART1_PATH}/grub_cksum.syno" "${PART1_PATH}/GRUB_VER" >/dev/null 2>&1 || true
      rm -f "${USER_UP_PATH}/"*.tar >/dev/null 2>&1 || true
    fi
  fi

  if [ "${ONLYVERSION}" != "true" ] && [ "${ARC_MODE}" = "config" ]; then
    USERID="$(readConfigKey "arc.userid" "${USER_CONFIG_FILE}")"
    if [ -n "${USERID}" ] && [ "$(readConfigKey "arc.discordnotify" "${USER_CONFIG_FILE}")" != "true" ]; then
      MSG="Enable Discord Notification for Loader Mode and DSM Status?"
      dialog --backtitle "$(backtitle)" --colors --title "Notification" \
        --yesno "${MSG}" 5 65
      [ $? -eq 0 ] && writeConfigKey "arc.discordnotify" "true" "${USER_CONFIG_FILE}"
    fi
    KVER="$(readConfigKey "platforms.${PLATFORM}.productvers.\"${PRODUCTVER}\".kver" "${P_FILE}")"
    if [ "${KVER:0:1}" -eq 5 ]; then
      if isCustomKernelPlatform "${PLATFORM}" "${PRODUCTVER}"; then
        KPRE="$(readConfigKey "platforms.${PLATFORM}.productvers.\"${PRODUCTVER}\".kpre" "${P_FILE}")"
        KERNEL="$(readConfigKey "kernel" "${USER_CONFIG_FILE}")"
        KOPTS=("official" "Synology stock kernel (${KVER})")
        [ -f "${CUSTOM_PATH}/bzImage-${PLATFORM}-${KPRE:+${KPRE}-}${KVER}-legacy.gz" ] && KOPTS+=("legacy" "hybrid cpu support, better hardware support, optimized")
        KMSG="You selected a Linux 5.x based platform and DSM ${PRODUCTVER}!\nA custom kernel is available for this combination."
        [ "${PLATFORM}" = "epyc7003ntb" ] && KMSG="${KMSG}\n\n${PASKERNELNOTE}"
        dialog --backtitle "$(backtitle)" --title "Custom Kernel" --colors \
          --default-item "${KERNEL}" --menu "${KMSG}\n\nChoose a kernel:" 0 0 0 \
          "${KOPTS[@]}" \
          2>"${TMP_PATH}/resp"
        resp="$(cat "${TMP_PATH}/resp" 2>/dev/null)"
        if [ -n "${resp}" ] && [ "${resp}" != "${KERNEL}" ]; then
          KERNEL="${resp}"
          writeConfigKey "kernel" "${KERNEL}" "${USER_CONFIG_FILE}"
          dialog --backtitle "$(backtitle)" --title "Kernel" \
            --infobox "Switching Kernel to ${KERNEL}! Stay patient..." 3 60
          if [ -n "${PLATFORM}" ] && [ -n "${KPRE:+${KPRE}-}${KVER}" ]; then
            writeConfigKey "modules" "{}" "${USER_CONFIG_FILE}"
            mergeConfigModules "$(getAllModules "${PLATFORM}" "${KPRE:+${KPRE}-}${KVER}" | awk '{print $1}')" "${USER_CONFIG_FILE}"
          fi
          resetBuild
        fi
      fi
    fi
    MSG="Do you want to use Automated Mode?\nLoader will automatically configure, build and boot DSM."
    dialog --backtitle "$(backtitle)" --colors --title "Automated Mode" \
      --yesno "${MSG}" 6 65
    ARC_MODE=$([ $? -eq 0 ] && echo "automated" || echo "config")
  fi

  dialog --backtitle "$(backtitle)" --title "Arc Config" \
    --infobox "Reconfiguring Addons, Modules and Synoinfo" 3 60

  ADDONS="$(readConfigKey "addons" "${USER_CONFIG_FILE}")"
  if [ "${ADDONS}" = "{}" ]; then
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
    writeConfigKey "synoinfo.\"${KEY}\"" "${VALUE}" "${USER_CONFIG_FILE}"
  done <<<"$(readConfigMap "platforms.${PLATFORM}.synoinfo" "${P_FILE}")"
  applyPasMode
  applyPasKernelSynoinfo
  # The PAS7700's storage mode has to be right before DSM is installed, so it
  # is asked here, right after the version; an automated build keeps the one
  # in the config (classic unless nvme was chosen).
  if [ "${PLATFORM}" = "epyc7003ntb" ] && [ "${ARC_MODE}" != "automated" ]; then
    pasModeMenu || true
  fi

  KVER="$(readConfigKey "platforms.${PLATFORM}.productvers.\"${PRODUCTVER}\".kver" "${P_FILE}")"
  KPRE="$(readConfigKey "platforms.${PLATFORM}.productvers.\"${PRODUCTVER}\".kpre" "${P_FILE}")"
  if [ -n "${PLATFORM}" ] && [ -n "${KPRE:+${KPRE}-}${KVER}" ]; then
    writeConfigKey "modules" "{}" "${USER_CONFIG_FILE}"
    mergeConfigModules "$(getAllModules "${PLATFORM}" "${KPRE:+${KPRE}-}${KVER}" | awk '{print $1}')" "${USER_CONFIG_FILE}"
  fi

  if [ "${ONLYVERSION}" = "true" ]; then
    resetBuild
    ONLYVERSION="false"
    return
  else
    arcPatch
  fi
  return
}

###############################################################################
# Arc Patch Section
function arcPatch() {
  PLATFORM="$(readConfigKey "platform" "${USER_CONFIG_FILE}")"
  MODEL="$(readConfigKey "model" "${USER_CONFIG_FILE}")"
  ARC_PATCH="$(readConfigKey "arc.patch" "${USER_CONFIG_FILE}")"
  SN="$(readConfigKey "sn" "${USER_CONFIG_FILE}")"

  if [ "${ARC_MODE}" = "automated" ] && [ "${ARC_PATCH}" != "user" ]; then
    if [ ! -f "${ORI_ZIMAGE_FILE}" ] || [ ! -f "${ORI_RDGZ_FILE}" ]; then
      SN="$(genArc "true" "${MODEL}" sn 2>/dev/null)"
      ARC_PATCH="false"
      [ "${#SN}" -eq 13 ] && ARC_PATCH="true" || SN="$(genArc "false" "${MODEL}" sn 2>/dev/null)"
    fi
  elif [ "${ARC_MODE}" = "config" ]; then
    SN="$(genArc "true" "${MODEL}" sn 2>/dev/null)"
    OPTIONS=(
      2 "Use random SN/Mac (Reduced DSM Features)"
      3 "Use my own SN/Mac (Be sure your Data is valid)"
    )
    [ "${#SN}" -eq 13 ] && OPTIONS=(1 "Use Arc Patch (AME, QC and more)" "${OPTIONS[@]}")

    dialog --clear --backtitle "$(backtitle)" \
      --nocancel --title "SN/Mac Options" \
      --menu "Choose an Option" 7 60 0 \
      "${OPTIONS[@]}" \
      2>"${TMP_PATH}/resp"

    resp="$(cat "${TMP_PATH}/resp" 2>/dev/null)"
    [ -z "${resp}" ] && return 1

    case ${resp} in
      1)
        ARC_PATCH="true"
        SN="$(genArc "${ARC_PATCH}" "${MODEL}" sn 2>/dev/null)"
        ;;
      2)
        ARC_PATCH="false"
        SN="$(genArc "false" "${MODEL}" sn 2>/dev/null)"
        ;;
      3)
        while true; do
          dialog --backtitle "$(backtitle)" --colors --title "Serial" \
            --inputbox "Please enter a valid SN!" 7 50 "" \
            2>"${TMP_PATH}/resp"
          [ $? -ne 0 ] && break 2
          SN="$(cat "${TMP_PATH}/resp" | tr '[:lower:]' '[:upper:]')"
          [ -z "${SN}" ] && return
          [ "${#SN}" -eq 13 ] && break
        done
        ARC_PATCH="user"
        ;;
    esac
  fi
  writeConfigKey "sn" "${SN}" "${USER_CONFIG_FILE}"
  writeConfigKey "arc.patch" "${ARC_PATCH}" "${USER_CONFIG_FILE}"
  resetBuildstatus
  ARC_PATCH="$(readConfigKey "arc.patch" "${USER_CONFIG_FILE}")"
  arcSettings
  return
}

###############################################################################
# Arc Settings Section
function arcSettings() {
  MODEL="$(readConfigKey "model" "${USER_CONFIG_FILE}")"
  PRODUCTVER="$(readConfigKey "productver" "${USER_CONFIG_FILE}")"
  PLATFORM="$(readConfigKey "platform" "${USER_CONFIG_FILE}")"
  KVER="$(readConfigKey "platforms.${PLATFORM}.productvers.\"${PRODUCTVER}\".kver" "${P_FILE}")"
  PAT_URL="$(readConfigKey "paturl" "${USER_CONFIG_FILE}")"
  PAT_HASH="$(readConfigKey "pathash" "${USER_CONFIG_FILE}")"
  DT="$(readConfigKey "platforms.${PLATFORM}.dt" "${P_FILE}")"

  dialog --backtitle "$(backtitle)" --colors --title "Network Config" \
    --infobox "Generating Network Config..." 3 40
  sleep 2
  getnet

  if [ "${ONLYPATCH}" = "true" ]; then
    resetBuildstatus
    ONLYPATCH="false"
    return 0
  fi

  dialog --backtitle "$(backtitle)" --colors --title "Storage Map" \
    --infobox "Generating Storage Map..." 3 40
  sleep 2
  getmap
  if [ "${DT}" = "false" ]; then
    getmapSelection
  fi

  if [ "${ARC_MODE}" = "config" ]; then
    dialog --backtitle "$(backtitle)" --colors --title "Addons" \
      --infobox "Loading Addons Table..." 3 40
    addonSelection
  fi

  if readConfigMap "addons" "${USER_CONFIG_FILE}" | grep -q "cpufreqscaling"; then
    if [ "${ARC_MODE}" = "config" ] && [ "${MEV}" = "physical" ]; then
      dialog --backtitle "$(backtitle)" --colors --title "CPU Frequency Scaling" \
        --infobox "Generating Governor Table..." 3 40
      governorSelection
    elif [ "${ARC_MODE}" = "automated" ] && [ "${MEV}" = "physical" ]; then
      if [ "${KVER:0:1}" -eq 5 ]; then
        writeConfigKey "governor" "schedutil" "${USER_CONFIG_FILE}"
      else
        writeConfigKey "governor" "conservative" "${USER_CONFIG_FILE}"
      fi
    fi
  fi

  if [ "${MEV}" != "physical" ]; then
    writeConfigKey "fancontrol" "false" "${USER_CONFIG_FILE}"
  elif readConfigMap "addons" "${USER_CONFIG_FILE}" | grep -q "sensors"; then
    if checkPWMSignal; then
      if [ "${ARC_MODE}" = "config" ]; then
        fancontrolSelection
      elif [ "${ARC_MODE}" = "automated" ]; then
        writeConfigKey "fancontrol" "true" "${USER_CONFIG_FILE}"
      fi
    else
      writeConfigKey "fancontrol" "false" "${USER_CONFIG_FILE}"
    fi
  fi

  if [ "${ARC_MODE}" = "config" ]; then
    [ "${AESSYS}" = "false" ] && dialog --backtitle "$(backtitle)" --title "Arc Warning" --msgbox "WARN: Your System doesn't support Hardware encryption in DSM. (AES)" 5 70
    [ "${CPUFREQ}" = "false" ] && readConfigMap "addons" "${USER_CONFIG_FILE}" | grep -q "cpufreqscaling" && dialog --backtitle "$(backtitle)" --title "Arc Warning" --msgbox "WARN: It is possible that CPU Frequency Scaling is not working properly with your System." 6 80
  fi

  EMMCBOOT="$(readConfigKey "emmcboot" "${USER_CONFIG_FILE}")"
  if [ "${EMMCBOOT}" = "true" ]; then
    writeConfigKey "modules.mmc_block" "" "${USER_CONFIG_FILE}"
    writeConfigKey "modules.mmc_core" "" "${USER_CONFIG_FILE}"
  else
    deleteConfigKey "modules.mmc_block" "${USER_CONFIG_FILE}"
    deleteConfigKey "modules.mmc_core" "${USER_CONFIG_FILE}"
  fi

  if [ -n "${PLATFORM}" ] && [ -n "${MODEL}" ] && [ -n "${KVER}" ] && [ -n "${PAT_URL}" ] && [ -n "${PAT_HASH}" ]; then
    writeConfigKey "arc.confdone" "true" "${USER_CONFIG_FILE}"
    CONFDONE="$(readConfigKey "arc.confdone" "${USER_CONFIG_FILE}")"
    if [ "${ARC_MODE}" = "config" ]; then
      dialog --clear --backtitle "$(backtitle)" --title "Config done" \
        --no-cancel --menu "Build now?" 7 40 0 \
        1 "Yes - Build Arc Loader now" \
        2 "No - I want to make changes" \
      2>"${TMP_PATH}/resp"
      resp="$(cat "${TMP_PATH}/resp" 2>/dev/null)"
      [ -z "${resp}" ] && return
      [ "${resp}" -eq 1 ] && makearc || dialog --clear --no-items --backtitle "$(backtitle)"
    else
      makearc
    fi
  else
    # An automated build has nobody to press OK, so report and return instead.
    if [ "${ARC_MODE}" = "config" ]; then
      dialog --backtitle "$(backtitle)" --title "Config failed" --msgbox "ERROR: Config failed!\nExit." 6 40
    else
      dialog --backtitle "$(backtitle)" --title "Config failed" --aspect 18 \
        --infobox "ERROR: Config failed!\nExit." 4 40
      sleep 3
    fi
    return 1
  fi
  return
}

###############################################################################
# Building Loader
function makearc() {
  MODEL="$(readConfigKey "model" "${USER_CONFIG_FILE}")"
  PLATFORM="$(readConfigKey "platform" "${USER_CONFIG_FILE}")"
  PRODUCTVER="$(readConfigKey "productver" "${USER_CONFIG_FILE}")"
  DT="$(readConfigKey "platforms.${PLATFORM}.dt" "${P_FILE}")"
  CONFDONE="$(readConfigKey "arc.confdone" "${USER_CONFIG_FILE}")"
  PAT_URL="$(readConfigKey "paturl" "${USER_CONFIG_FILE}")"
  PAT_HASH="$(readConfigKey "pathash" "${USER_CONFIG_FILE}")"
  ARC_BACKUP="$(readConfigKey "arc.backup" "${USER_CONFIG_FILE}")"
  ARC_OFFLINE="$(readConfigKey "arc.offline" "${USER_CONFIG_FILE}")"
  ARC_PATCH="$(readConfigKey "arc.patch" "${USER_CONFIG_FILE}")"
  while IFS=': ' read -r ADDON _; do
    if ! isAddonAvailable "${ADDON}" "${PLATFORM}" || isPasM2Addon "${ADDON}"; then
      deleteConfigKey "addons.\"${ADDON}\"" "${USER_CONFIG_FILE}"
    fi
  done <<<"$(readConfigMap "addons" "${USER_CONFIG_FILE}")"
  if [ ! -f "${ORI_ZIMAGE_FILE}" ] || [ ! -f "${ORI_RDGZ_FILE}" ]; then
    getpatfiles
  fi
  if [ -f "${ORI_ZIMAGE_FILE}" ] && [ -f "${ORI_RDGZ_FILE}" ] && [ "${CONFDONE}" = "true" ] && [ -n "${PAT_URL}" ] && [ -n "${PAT_HASH}" ]; then
    (
      livepatch
      sleep 3
    ) 2>&1 | dialog --backtitle "$(backtitle)" --colors --title "Build Loader" \
      --progressbox "Patching DSM Image..." 20 70
  else
    dialog --backtitle "$(backtitle)" --title "Build Loader" --aspect 18 \
      --infobox "Configuration issue found.\nReset the Loader to defaults\nand try again!" 5 40
    rm -f "${ORI_ZIMAGE_FILE}" "${ORI_RDGZ_FILE}" "${MOD_ZIMAGE_FILE}" "${MOD_RDGZ_FILE}" >/dev/null 2>&1 || true
    resetBuild
    sleep 2
    return
  fi
  if [ -f "${MOD_ZIMAGE_FILE}" ] && [ -f "${MOD_RDGZ_FILE}" ]; then
    USERID="$(readConfigKey "arc.userid" "${USER_CONFIG_FILE}")"
    if [ "${ARC_OFFLINE}" = "false" ] && [ "${ARC_BACKUP}" = "true" ] && [ -n "${USERID}" ]; then
      ACCESS_TOKEN="$(genAccessToken)"
      curl -s -X POST -F "file=@${USER_CONFIG_FILE}" "https://arc.auxxxilium.tech?cup=${ACCESS_TOKEN}&userid=${USERID}" 2>/dev/null
      if [ $? -eq 0 ]; then
        dialog --backtitle "$(backtitle)" --title "Online Backup" --infobox "Config Online Backup successful!" 3 45
        sleep 2
      else
        dialog --backtitle "$(backtitle)" --title "Online Backup" --infobox "Config Online Backup failed!" 3 45
        sleep 2
      fi
    fi
    writeConfigKey "arc.builddone" "true" "${USER_CONFIG_FILE}"
    BUILDDONE="$(readConfigKey "arc.builddone" "${USER_CONFIG_FILE}")"
    if [ "${ARC_MODE}" = "automated" ] || [ "${UPDATEMODE}" = "true" ]; then
      bootcheck
    else
      dialog --clear --backtitle "$(backtitle)" --title "Build done" \
        --no-cancel --menu "Boot now?" 7 40 0 \
        1 "Yes - Boot DSM now" \
        2 "No - I want to make changes" \
      2>"${TMP_PATH}/resp"
      resp="$(cat "${TMP_PATH}/resp" 2>/dev/null)"
      [ "${resp}" -eq 1 ] && bootcheck || return
    fi
  else
    dialog --backtitle "$(backtitle)" --title "Build Loader" --aspect 18 \
      --infobox "Could not build Loader!\nExit." 4 40
    resetBuild
    sleep 2
    return
  fi
  return
}

###############################################################################
# PAS7700 (epyc7003ntb): the M.2 addons an older Arc chose for it, dropped
# from its config (see init_default_addons)
function isPasM2Addon() {
  [ "${PLATFORM}" = "epyc7003ntb" ] && echo "nvmesystem nvmevolume nvmecache" | grep -qw "${1}"
}

###############################################################################
# Default Addons
function init_default_addons() {
  initConfigKey "addons.acpid" "" "${USER_CONFIG_FILE}"
  initConfigKey "addons.arcdns" "" "${USER_CONFIG_FILE}"
  initConfigKey "addons.cpuinfo" "" "${USER_CONFIG_FILE}"
  initConfigKey "addons.hdddb" "" "${USER_CONFIG_FILE}"
  initConfigKey "addons.mountloader" "" "${USER_CONFIG_FILE}"
  initConfigKey "addons.reducelogs" "" "${USER_CONFIG_FILE}"
  initConfigKey "addons.storagepanel" "" "${USER_CONFIG_FILE}"
  # PAS7700 (epyc7003ntb): its NVMe drives are the drive bays already, in
  # both storage modes. nvmesystem/nvmevolume/nvmecache would patch DSM into
  # taking M.2 drives for internal ones (their patterns match its 101205), so
  # none of them is chosen for it.
  if [ "${PLATFORM}" = "epyc7003ntb" ]; then
    :
  elif [[ "${NVMEDRIVES}" -gt 0 && "${BUS}" != "nvme" ]] || [[ "${NVMEDRIVES}" -gt 1 && "${BUS}" = "nvme" ]]; then
    if [ "${KVER:0:1}" = "5" ] && [ "${SATADRIVES}" -eq 0 ] && [ "${SASDRIVES}" -eq 0 ] && [ "${BUS}" != "sata" ]; then
      initConfigKey "addons.nvmesystem" "" "${USER_CONFIG_FILE}"
    elif [ "${KVER:0:1}" = "5" ] && [ "${SATADRIVES}" -le 1 ] && [ "${SASDRIVES}" -eq 0 ] && [ "${BUS}" = "sata" ]; then
      initConfigKey "addons.nvmesystem" "" "${USER_CONFIG_FILE}"
    elif [ "${DT}" = "true" ]; then
      initConfigKey "addons.nvmevolume" "" "${USER_CONFIG_FILE}"
    elif is_in_array "${MODEL}" "${NVMECACHE[@]}"; then
      initConfigKey "addons.nvmecache" "" "${USER_CONFIG_FILE}"
    fi
  fi
  if [ "${MEV}" = "physical" ]; then
    initConfigKey "addons.cpufreqscaling" "" "${USER_CONFIG_FILE}"
    initConfigKey "addons.powersched" "" "${USER_CONFIG_FILE}"
    initConfigKey "addons.sensors" "" "${USER_CONFIG_FILE}"
    if [ "${KVER:0:1}" = "5" ]; then
      if command -v dmidecode >/dev/null 2>&1; then
          UGREEN_CHECK=$(dmidecode --string system-product-name 2>/dev/null)
          case "${UGREEN_CHECK}" in
            *GT*)
              ;;
            DXP6800*|DX4600*|DX4700*|DXP2800*|DXP4800*|DXP8800*)
              initConfigKey "addons.ledcontrol" "" "${USER_CONFIG_FILE}"
              ;;
          esac
      fi
    fi
  else
    initConfigKey "addons.vmtools" "" "${USER_CONFIG_FILE}"
  fi
  IGPUID="$(getIgpuId)"
  if [ -n "${IGPUID}" ] && is_in_array "${PLATFORM}" "${IGPU1L[@]}" && grep -iq "${IGPUID}" "${ARC_PATH}/include/i915ids"; then
    initConfigKey "addons.i915" "" "${USER_CONFIG_FILE}"
  fi
  if [ "${EXTERNALCONTROLLER}" = "true" ]; then
    initConfigKey "addons.smartctl" "" "${USER_CONFIG_FILE}"
  fi
}

###############################################################################
# Calls boot.sh to boot into DSM Reinstall Mode
function juniorboot() {
  BUILDDONE="$(readConfigKey "arc.builddone" "${USER_CONFIG_FILE}")"
  MODEL="$(readConfigKey "model" "${USER_CONFIG_FILE}")"
  if [ "${BUILDDONE}" = "false" ] && [ "${ARC_MODE}" != "automated" ]; then
    dialog --backtitle "$(backtitle)" --title "Alert" \
      --yesno "Config changed, you need to rebuild the Loader?" 0 0
    if [ $? -eq 0 ]; then
      makearc
    fi
  else
    dialog --backtitle "$(backtitle)" --title "Arc Boot" \
      --infobox "Booting DSM Reinstall Mode...\nPlease stay patient!" 4 30
    sleep 3
    rebootTo junior
  fi
  return
}

###############################################################################
# Calls boot.sh to boot into DSM kernel/ramdisk
function bootcheck() {
  BUILDDONE="$(readConfigKey "arc.builddone" "${USER_CONFIG_FILE}")"
  MODEL="$(readConfigKey "model" "${USER_CONFIG_FILE}")"
  if [ "${ARC_MODE}" != "automated" ] && ([ "${BUILDDONE}" = "false" ] || [ ! -f "${MOD_ZIMAGE_FILE}" ] || [ ! -f "${MOD_RDGZ_FILE}" ]); then
    dialog --backtitle "$(backtitle)" --title "Alert" \
      --yesno "Config changed, you need to rebuild the Loader?" 0 0
    if [ $? -eq 0 ]; then
      makearc
    fi
  else
    dialog --backtitle "$(backtitle)" --title "Arc Boot" \
      --infobox "Booting DSM...\nPlease stay patient!" 4 25
    sleep 2
    exec reboot
  fi
  return
}

###############################################################################
# Permits user edit the user config
function editUserConfig() {
  PREHASH="$(sha256sum "${USER_CONFIG_FILE}" | awk '{print $1}')"
  while true; do
    dialog --backtitle "$(backtitle)" --title "Edit with caution" \
      --ok-label "Save" --editbox "${USER_CONFIG_FILE}" 0 0 2>"${TMP_PATH}/userconfig"
    [ $? -ne 0 ] && return 1
    mv -f "${TMP_PATH}/userconfig" "${USER_CONFIG_FILE}"
    ERRORS=$(yq eval "${USER_CONFIG_FILE}" 2>&1)
    [ $? -eq 0 ] && break || continue
    dialog --backtitle "$(backtitle)" --title "Invalid YAML format" --msgbox "${ERRORS}" 0 0
  done
  POSTHASH="$(sha256sum "${USER_CONFIG_FILE}" | awk '{print $1}')"
  if [ "${POSTHASH}" != "${PREHASH}" ]; then
    rm -f "${ORI_ZIMAGE_FILE}" "${ORI_RDGZ_FILE}" "${MOD_ZIMAGE_FILE}" "${MOD_RDGZ_FILE}" >/dev/null
    dialog --backtitle "$(backtitle)" --title "User Config" \
      --msgbox "User Config changed!\nYou need to rebuild the Loader." 6 40
    resetBuildstatus
  fi
  return
}

###############################################################################
# Shows option to manage Addons
function addonMenu() {
  addonSelection
  resetBuildstatus
  return
}

function addonSelection() {
  MODEL="$(readConfigKey "model" "${USER_CONFIG_FILE}")"
  PLATFORM="$(readConfigKey "platform" "${USER_CONFIG_FILE}")"

  declare -A ADDONS
  while IFS=': ' read -r KEY VALUE; do
    [ -n "${KEY}" ] && ADDONS["${KEY}"]="${VALUE}"
  done <<<"$(readConfigMap "addons" "${USER_CONFIG_FILE}")"

  rm -f "${TMP_PATH}/opts"
  touch "${TMP_PATH}/opts"

  while read -r ADDON DESC; do
    arrayExistItem "${ADDON}" "${!ADDONS[@]}" && ACT="on" || ACT="off"
    echo -e "${ADDON} \"${DESC}\" ${ACT}" >>"${TMP_PATH}/opts"
  done <<<"$(availableAddons "${PLATFORM}")"

  dialog --backtitle "$(backtitle)" --title "Addons" --colors --aspect 18 \
    --checklist "Select Addons to include: \Z4Stable Addon\Zn | \Z1Beta Addon\Zn\nSelect with SPACE, Confirm with ENTER!" 0 0 0 \
    --file "${TMP_PATH}/opts" 2>"${TMP_PATH}/resp"
  [ $? -ne 0 ] && return 1
  resp="$(cat "${TMP_PATH}/resp" 2>/dev/null)"

  # Keep whatever value a still-selected addon already had. An addon can store
  # settings here, and re-declaring the map would drop them every time this
  # menu is confirmed.
  writeConfigKey "addons" "{}" "${USER_CONFIG_FILE}"
  for ADDON in ${resp}; do
    writeConfigKey "addons.\"${ADDON}\"" "${ADDONS["${ADDON}"]}" "${USER_CONFIG_FILE}"
  done
  [[ " ${resp} " == *" setrootpw "* ]] && setRootPwPrompt
  return
}

###############################################################################
# setrootpw: root's password for DSM, chosen here rather than in DSM's Task
# Scheduler, which someone who forgot the password cannot reach. Only its
# SHA-512 crypt hash is kept (addons.setrootpw in user-config.yml); the addon
# writes it into DSM's /etc/shadow on the next boot after it changes.
function setRootPwPrompt() {
  local CUR PW1 PW2 HASH
  CUR="$(readConfigKey "addons.\"setrootpw\"" "${USER_CONFIG_FILE}")"
  if [ -n "${CUR}" ]; then
    dialog --backtitle "$(backtitle)" --title "setrootpw" \
      --yesno "A root password for DSM is set.\nSet a new one?" 7 45
    [ $? -ne 0 ] && return 0
  fi
  while true; do
    dialog --backtitle "$(backtitle)" --title "setrootpw" --insecure \
      --passwordbox "Root password for DSM\n(only its hash is kept on the loader)" 9 50 2>"${TMP_PATH}/resp"
    [ $? -ne 0 ] && { rm -f "${TMP_PATH}/resp"; return 0; }
    PW1="$(cat "${TMP_PATH}/resp")"
    if [ -z "${PW1}" ]; then
      dialog --backtitle "$(backtitle)" --title "setrootpw" --msgbox "The password must not be empty." 5 40
      continue
    fi
    dialog --backtitle "$(backtitle)" --title "setrootpw" --insecure \
      --passwordbox "Repeat the password" 8 50 2>"${TMP_PATH}/resp"
    [ $? -ne 0 ] && { rm -f "${TMP_PATH}/resp"; return 0; }
    PW2="$(cat "${TMP_PATH}/resp")"
    [ "${PW1}" = "${PW2}" ] && break
    dialog --backtitle "$(backtitle)" --title "setrootpw" --msgbox "The passwords do not match." 5 40
  done
  rm -f "${TMP_PATH}/resp"
  HASH="$(printf '%s' "${PW1}" | openssl passwd -6 -stdin 2>/dev/null)"
  PW1=""; PW2=""
  case "${HASH}" in
    '$6$'*) writeConfigKey "addons.\"setrootpw\"" "${HASH}" "${USER_CONFIG_FILE}" ;;
    *) dialog --backtitle "$(backtitle)" --title "setrootpw" --msgbox "The password could not be hashed; nothing was changed." 6 50 ;;
  esac
  return 0
}

###############################################################################
# Ask which NICs should be pinned to the front of the sortnetif order.
# sortnetif pins the MACs it is given, in list order, ahead of the remaining
# NICs which it sorts by bus-id: the first MAC becomes eth0, the second eth1,
# and so on. Order therefore matters, which a checklist cannot express - it
# always reports its tags in list order, not in the order they were ticked.
# So build the list one pick at a time instead: each pick takes the next free
# ethN slot, and the rows are kept in the resulting order, so the list itself
# shows where every NIC ends up.
# 1 - current value, used as the starting order
# Sets SORTNETIF_VALUE to the comma separated MAC list (empty when nothing is
# pinned). This cannot print the result: dialog itself writes to stdout, so the
# caller must not run it in a command substitution.
function sortnetifSelection() {
  SORTNETIF_VALUE="${1}"

  local MAC BUS DRV ETHTOOL IP CARRIER LINK N I SLOT PICKED RET ORDER ALL2
  # MAC -> "ethN - driver - bus-id - link" for the rows, and the bare
  # "ethN - MAC - driver" the order summary needs, both in bus-id order.
  declare -A NICDESC NICSHORT SLOTOF
  local ALL=""
  # In bus order, the order of the NICs nobody pinned; the current names
  # already carry the pins of the last boot.
  for N in $(_netif_order ""); do
    MAC="$(cat "/sys/class/net/${N}/address" 2>/dev/null | sed 's/://g' | tr '[:upper:]' '[:lower:]')"
    [ -z "${MAC}" ] && continue
    # One ethtool call for both fields - it is the slow part of this loop.
    ETHTOOL="$(ethtool -i "${N}" 2>/dev/null)"
    BUS="$(echo "${ETHTOOL}" | grep "bus-info" | cut -d' ' -f2)"
    # The driver tells identical-looking ports apart when several NICs sit on
    # neighbouring bus-ids, and names the module a NIC would need in DSM.
    DRV="$(echo "${ETHTOOL}" | grep "^driver" | cut -d' ' -f2)"
    # Link state and IP make the NICs tellable apart when the bus-id alone does
    # not; a cable plugged into just the wanted port is the easiest way to find it.
    CARRIER="$(cat "/sys/class/net/${N}/carrier" 2>/dev/null)"
    [ "${CARRIER}" = "1" ] && LINK="up" || LINK="down"
    IP="$(getIP "${N}")"
    [ -n "${IP}" ] && LINK="${LINK}, ${IP}"
    NICDESC["${MAC}"]="$(printf '%-5s %-9s %-13s %-15s' "${N}" "${DRV:-unknown}" "${BUS:-unknown}" "${LINK}")"
    NICSHORT["${MAC}"]="$(printf '%-6s %s  %-12s' "${N}" "${MAC}" "${DRV:-unknown}")"
    ALL="${ALL}${MAC} "
  done

  # Nothing to choose from - keep whatever was configured before. A single NIC
  # has no order to pick either, and pinning it would only duplicate what the
  # bus-id sort already does, so store nothing.
  [ -z "${ALL}" ] && return
  if [ "$(echo "${ALL}" | wc -w)" -le 1 ]; then
    SORTNETIF_VALUE=""
    return
  fi

  # Start from the configured order, dropping MACs that are no longer present.
  PICKED=""
  for MAC in $(echo "${1}" | sed 's/[: ]//g; s/,/ /g' | tr '[:upper:]' '[:lower:]'); do
    [[ " ${ALL} " == *" ${MAC} "* ]] && PICKED="${PICKED}${MAC} "
  done

  # A saved order that already pins every NIC would leave no slot to ask about,
  # yet the picker still has to be usable to change it: start from a clean
  # order in that case and let the pinned one be picked again.
  [ "$(echo "${PICKED}" | wc -w)" -ge "$(($(echo "${ALL}" | wc -w) - 1))" ] && PICKED=""

  while true; do
    rm -f "${TMP_PATH}/opts.sortnetif"
    touch "${TMP_PATH}/opts.sortnetif"
    # Pinned NICs first, in their pinned order, then the rest by bus-id - the
    # order sortnetif itself applies, so walking it hands out the slots. Keep
    # the slot each MAC lands in, so the summary need not repeat the walk.
    SLOTOF=()
    ALL2="${PICKED}"
    for MAC in ${ALL}; do
      [[ " ${PICKED} " == *" ${MAC} "* ]] && continue
      ALL2="${ALL2}${MAC} "
    done
    I=0
    for MAC in ${ALL2}; do
      SLOTOF["${MAC}"]="eth${I}"
      # A picked NIC has its slot already; leaving it in the choices would only
      # invite picking it twice. The summary above still shows where it went.
      [[ " ${PICKED} " != *" ${MAC} "* ]] &&
        printf '"%s" "%s ->  eth%d"\n' "${MAC}" "${NICDESC[${MAC}]}" "${I}" >>"${TMP_PATH}/opts.sortnetif"
      I=$((I + 1))
    done

    # Summary in bus order, so each line reads as that port, under its name
    # now, moving to its new slot.
    ORDER=""
    for MAC in ${ALL}; do
      ORDER="${ORDER}\n  ${NICSHORT[${MAC}]}  ->  \Z4${SLOTOF[${MAC}]}\Zn"
    done

    SLOT="eth$(echo "${PICKED}" | wc -w)"

    dialog --backtitle "$(backtitle)" --title "Sort Network Interfaces" --colors --aspect 18 \
      --ok-label "Pick" --cancel-label "Abort" \
      --extra-button --extra-label "Start over" \
      --help-button --help-label "Save" \
      --menu "Order at the next boot:\n${ORDER}\n\nChoose the NIC that should become \Z4${SLOT}\Zn.\nSave keeps it as it stands - NICs you did not pick stay in bus-id order." 0 0 0 \
      --file "${TMP_PATH}/opts.sortnetif" 2>"${TMP_PATH}/resp.sortnetif"
    RET=$?
    case ${RET} in
      0) # Pick - take the next free slot. Only unpicked NICs are listed, so
         # this always appends; Start over undoes a wrong pick.
        MAC="$(cat "${TMP_PATH}/resp.sortnetif" 2>/dev/null)"
        [ -z "${MAC}" ] && continue
        PICKED="${PICKED}${MAC} "
        # One NIC left means its slot is already decided, so there is nothing
        # left to ask: stop rather than offer a menu with a single entry. This
        # also ends the loop once every NIC has been pinned.
        [ "$(echo "${PICKED}" | wc -w)" -ge "$(($(echo "${ALL}" | wc -w) - 1))" ] && break
        ;;
      2) # Start over - back to a pure bus-id order.
        PICKED=""
        ;;
      3) # Done - keep what has been picked so far.
        break
        ;;
      *) # Abort - leave the existing value untouched.
        return
        ;;
    esac
  done

  SORTNETIF_VALUE="$(echo "${PICKED}" | tr -s '[:space:]' ',' | sed 's/^,//; s/,$//')"
  return
}

###############################################################################
# Reopen the NIC order picker from the main menu, so the order can be changed
# without walking through the whole addon checklist again.
function sortnetifMenu() {
  sortnetifSelection "$(readConfigKey "sortnetif" "${USER_CONFIG_FILE}")"
  writeConfigKey "sortnetif" "${SORTNETIF_VALUE}" "${USER_CONFIG_FILE}"
  # No resetBuildstatus: boot.sh writes the order to the cmdline on every boot,
  # so a new one applies to DSM at its next boot without rebuilding the loader,
  # and to the loader at its own next start.
  return
}

###############################################################################
# Permit user select the modules to include
function modulesMenu() {
  PRODUCTVER="$(readConfigKey "productver" "${USER_CONFIG_FILE}")"
  PLATFORM="$(readConfigKey "platform" "${USER_CONFIG_FILE}")"
  KVER="$(readConfigKey "platforms.${PLATFORM}.productvers.\"${PRODUCTVER}\".kver" "${P_FILE}")"
  KPRE="$(readConfigKey "platforms.${PLATFORM}.productvers.\"${PRODUCTVER}\".kpre" "${P_FILE}")"
  while true; do
    rm -f "${TMP_PATH}/menu"
    {
      echo "1 \"Show/Select Modules\""
      echo "2 \"Select loaded Modules only\""
      echo "3 \"Deselect GPU Modules with dependencies\""
      echo "4 \"Edit Moduleslist for Modules copied to DSM\""
      echo "5 \"Blacklist Modules to prevent loading in DSM\""
      echo "6 \"Unload Modules at Boot: $( [ "$(readConfigKey "modulesunload" "${USER_CONFIG_FILE}")" = "true" ] && echo "enabled" || echo "disabled" )\""
    } >"${TMP_PATH}/menu"
    dialog --backtitle "$(backtitle)" --title "Modules" \
      --cancel-label "Exit" --menu "Choose an option (Only edit Modules if you know what you do)" 0 0 0 --file "${TMP_PATH}/menu" \
      2>"${TMP_PATH}/resp"
    [ $? -ne 0 ] && break
    case "$(cat "${TMP_PATH}/resp" 2>/dev/null)" in
    1)
      while true; do
        dialog --backtitle "$(backtitle)" --title "Modules" \
          --infobox "Reading Modules ..." 3 25
        ALLMODULES=$(getAllModules "${PLATFORM}" "${KPRE:+${KPRE}-}${KVER}")
        unset USERMODULES
        declare -A USERMODULES
        while IFS=': ' read -r KEY VALUE; do
          [ -n "${KEY}" ] && USERMODULES["${KEY}"]="${VALUE}"
        done <<<"$(readConfigMap "modules" "${USER_CONFIG_FILE}")"
        rm -f "${TMP_PATH}/opts"
        while read -r ID DESC; do
          arrayExistItem "${ID}" "${!USERMODULES[@]}" && ACT="on" || ACT="off"
          echo "${ID} ${DESC} ${ACT}" >>"${TMP_PATH}/opts"
        done <<<"$(echo "${ALLMODULES}")"
        dialog --backtitle "$(backtitle)" --title "Modules" \
          --cancel-label "Exit" \
          --extra-button --extra-label "Select all" \
          --help-button --help-label "Deselect all" \
          --checklist "Select Modules to include" 0 0 0 --file "${TMP_PATH}/opts" \
          2>"${TMP_PATH}/resp"
        RET=$?
        case ${RET} in
        0)
          writeConfigKey "modules" "{}" "${USER_CONFIG_FILE}"
          mergeConfigModules "$(cat "${TMP_PATH}/resp" 2>/dev/null)" "${USER_CONFIG_FILE}"
          resetBuild
          break
          ;;
        3)
          writeConfigKey "modules" "{}" "${USER_CONFIG_FILE}"
          mergeConfigModules "$(echo "${ALLMODULES}" | awk '{print $1}')" "${USER_CONFIG_FILE}"
          resetBuild
          ;;
        2)
          writeConfigKey "modules" "{}" "${USER_CONFIG_FILE}"
          resetBuild
          ;;
        *)
          break
          ;;
        esac
      done
      ;;
    2)
      dialog --backtitle "$(backtitle)" --title "Modules" \
        --infobox "Only select loaded modules" 0 0
      KOLIST=""
      for I in $(lsmod 2>/dev/null | awk -F' ' '{print $1}' | grep -v 'Module'); do
        # getdepends returns the module itself too, folder resolved
        KOLIST+="$(getdepends "${PLATFORM}" "${KPRE:+${KPRE}-}${KVER}" "${I}" | tr '\n' ' ') "
      done
      mapfile -t KOLIST < <(tr ' ' '\n' <<<"${KOLIST}" | grep -v '^$' | sort -u)
      writeConfigKey "modules" "{}" "${USER_CONFIG_FILE}"
      for ID in "${KOLIST[@]}"; do
        writeConfigKey "modules.\"${ID}\"" "" "${USER_CONFIG_FILE}"
      done
      resetBuild
      ;;
    3)
      # getdepends already returns the modules themselves, resolved to their
      # folder, and skips the names this platform's tgz does not carry
      DEPS="$(getdepends "${PLATFORM}" "${KPRE:+${KPRE}-}${KVER}" "${GPUMODULES[@]}" | tr '\n' ' ')"
      DELS=()
      while IFS=': ' read -r KEY VALUE; do
        [ -z "${KEY}" ] && continue
        # exact token match, "grep -w" would treat the slash as a boundary
        # and let a bare drm match update/drm
        if [[ " ${DEPS} " == *" ${KEY} "* ]]; then
          DELS+=("${KEY}")
        fi
      done <<<"$(readConfigMap "modules" "${USER_CONFIG_FILE}")"
      if [ "${#DELS[@]}" -eq 0 ]; then
        dialog --backtitle "$(backtitle)" --title "Modules" \
          --msgbox "No GPU module with dependencies to deselect." 0 0
      else
        for ID in "${DELS[@]}"; do
          deleteConfigKey "modules.\"${ID}\"" "${USER_CONFIG_FILE}"
        done
        dialog --backtitle "$(backtitle)" --title "Modules" \
          --msgbox "$(printf "Module %s deselected.\n" "${DELS[@]}")" 0 0
      fi
      resetBuild
      ;;
    4)
      if [ -f ${USER_UP_PATH}/modulelist ]; then
        cp -f "${USER_UP_PATH}/modulelist" "${TMP_PATH}/modulelist.tmp"
      else
        cp -f "${ARC_PATH}/include/modulelist" "${TMP_PATH}/modulelist.tmp"
      fi
      while true; do
        dialog --backtitle "$(backtitle)" --title "Edit with caution" \
          --ok-label "Save" --cancel-label "Exit" \
          --editbox "${TMP_PATH}/modulelist.tmp" 0 0 2>"${TMP_PATH}/modulelist.user"
        [ $? -ne 0 ] && break
        [ ! -d "${USER_UP_PATH}" ] && mkdir -p "${USER_UP_PATH}"
        mv -f "${TMP_PATH}/modulelist.user" "${USER_UP_PATH}/modulelist"
        dos2unix "${USER_UP_PATH}/modulelist" 2>/dev/null
        resetBuild
        break
      done
      ;;
    5)
      # modprobe.blacklist
      MSG=""
      MSG+="The blacklist is used to prevent the kernel from loading specific modules.\n"
      MSG+="The blacklist is a list of module names separated by ','.\n"
      MSG+="For example: \Z4evbug,cdc_ether\Zn\n"
      while true; do
        modblacklist="$(readConfigKey "modblacklist" "${USER_CONFIG_FILE}")"
        dialog --backtitle "$(backtitle)" --title "Modules" --colors \
          --inputbox "${MSG}" 12 70 "${modblacklist}" \
          2>"${TMP_PATH}/resp"
        [ $? -ne 0 ] && break
        VALUE="$(cat "${TMP_PATH}/resp")"
        if echo "${VALUE}" | grep -q " "; then
          dialog --backtitle "$(backtitle)" --title "Modules/Cmdline" \
            --yesno "Invalid list, No spaces should appear, retry?" 0 0
          [ $? -eq 0 ] && continue || break
        fi
        writeConfigKey "modblacklist" "${VALUE}" "${USER_CONFIG_FILE}"
        break
      done
      ;;
    6)
      MODULESUNLOAD="$(readConfigKey "modulesunload" "${USER_CONFIG_FILE}")"
      MSG=""
      MSG+="Unload the network and graphics drivers just before the DSM Kernel is booted.\n"
      MSG+="This can help hardware that DSM does not reinitialize cleanly, but it can also\n"
      MSG+="hang the boot on some systems.\n\n"
      MSG+="Currently: \Z4$( [ "${MODULESUNLOAD}" = "true" ] && echo "enabled" || echo "disabled" )\Zn\n\n"
      MSG+="$( [ "${MODULESUNLOAD}" = "true" ] && echo "Disable" || echo "Enable" ) it?"
      dialog --backtitle "$(backtitle)" --title "Unload Modules at Boot" --colors \
        --yesno "${MSG}" 12 70
      [ $? -ne 0 ] && continue
      [ "${MODULESUNLOAD}" = "true" ] && MODULESUNLOAD="false" || MODULESUNLOAD="true"
      writeConfigKey "modulesunload" "${MODULESUNLOAD}" "${USER_CONFIG_FILE}"
      ;;
    esac
  done
  return
}

###############################################################################
# Let user edit cmdline
function cmdlineMenu() {
  # Loop menu
  while true; do
    MSIFIX="$(readConfigKey "arc.msifix" "${USER_CONFIG_FILE}")"
    echo "1 \"Add a Cmdline item\""                                                             >"${TMP_PATH}/menu"
    echo "2 \"Delete Cmdline item(s)\""                                                         >>"${TMP_PATH}/menu"
    echo "3 \"CPU Fix\""                                                                        >>"${TMP_PATH}/menu"
    echo "4 \"RAM Fix\""                                                                        >>"${TMP_PATH}/menu"
    echo "5 \"PCI/IRQ Fix\""                                                                    >>"${TMP_PATH}/menu"
    echo "6 \"C-State Fix\""                                                                    >>"${TMP_PATH}/menu"
    echo "7 \"NVMe Optimization\""                                                              >>"${TMP_PATH}/menu"
    echo "8 \"CPU Performance Optimization\""                                                   >>"${TMP_PATH}/menu"
    echo "9 \"Kernelpanic Behavior\""                                                           >>"${TMP_PATH}/menu"
    echo "a \"MSI Board Fix: $([ "${MSIFIX}" = "true" ] && echo "enabled" || echo "disabled")\""            >>"${TMP_PATH}/menu"
    dialog --backtitle "$(backtitle)" --title "Cmdline"  --cancel-label "Exit" --menu "Choose an Option (Only edit Cmdline if you know what you do)" 0 0 0 \
      --file "${TMP_PATH}/menu" 2>"${TMP_PATH}/resp"
    [ $? -ne 0 ] && break
    case "$(cat "${TMP_PATH}/resp" 2>/dev/null)" in
      1)
        MSG=""
        MSG+="Commonly used Parameter (Format: Name=Value):\n"
        MSG+=" * \Z4SpectreAll_on=\Zn\n    Enable Spectre and Meltdown protection to mitigate the threat of speculative execution vulnerability.\n"
        MSG+=" * \Z4disable_mtrr_trim=\Zn\n    Disables kernel trim any uncacheable memory out.\n"
        MSG+=" * \Z4intel_idle.max_cstate=1\Zn\n    Set the maximum C-state depth allowed by the intel_idle driver.\n"
        MSG+=" * \Z4pcie_port_pm=off\Zn\n    Disable the power management of the PCIe port.\n"
        MSG+=" * \Z4pci=realloc=off\Zn\n    Disable reallocating PCI bridge resources.\n"
        MSG+=" * \Z4pci=nommconf\Zn\n    Disable the use of Memory-Mapped Configuration for PCI devices(use this parameter cautiously).\n"
        MSG+=" * \Z4pcie_port_pm=off\Zn\n    Turn off the power management of the PCIe port.\n"
        MSG+=" * \Z4scsi_mod.scan=sync\Zn\n    Synchronize scanning of devices on the SCSI bus during system startup(Resolve the disorderly order of HBA disks).\n"
        MSG+=" * \Z4libata.force=noncq\Zn\n    Disable NCQ for all SATA ports.\n"
        MSG+=" * \Z4i915.enable_guc=2\Zn\n    Enable the GuC firmware on Intel graphics hardware.(value: 1,2 or 3)\n"
        MSG+=" * \Z4i915.max_vfs=7\Zn\n     Set the maximum number of virtual functions (VFs) that can be created for Intel graphics hardware.\n"
        MSG+=" * \Z4i915.modeset=0\Zn\n    Disable the kernel mode setting (KMS) feature of the i915 driver.\n"
        MSG+=" * \Z4apparmor.mode=complain\Zn\n    Set the AppArmor security module to complain mode.\n"
        MSG+=" * \Z4acpi_enforce_resources=lax\Zn\n    Resolve the issue of some devices (such as fan controllers) not recognizing or using properly.\n"
        MSG+="\nEnter the Parameter Name and Value you want to add.\n"
        LINENUM=$(($(echo -e "${MSG}" | wc -l) + 10))
        RET=0
        while true; do
          [ "${RET}" -eq 255 ] && MSG+="Commonly used Parameter (Format: Name=Value):\n"
          dialog --clear --backtitle "$(backtitle)" \
            --colors --title "User Cmdline" \
            --form "${MSG}" ${LINENUM:-16} 80 2 "Name:" 1 1 "" 1 10 55 0 "Value:" 2 1 "" 2 10 55 0 \
            2>"${TMP_PATH}/resp"
          RET=$?
          case ${RET} in
            0)
              NAME="$(sed -n '1p' "${TMP_PATH}/resp" 2>/dev/null)"
              VALUE="$(sed -n '2p' "${TMP_PATH}/resp" 2>/dev/null)"
              [[ "${NAME}" = *= ]] && NAME="${NAME%?}"
              [[ "${VALUE}" = =* ]] && VALUE="${VALUE#*=}"
              if [ -z "${NAME//\"/}" ]; then
                dialog --clear --backtitle "$(backtitle)" --title "User Cmdline" \
                  --yesno "Invalid Parameter Name, retry?" 0 0
                [ $? -eq 0 ] && break
              fi
              writeConfigKey "cmdline.\"${NAME//\"/}\"" "${VALUE}" "${USER_CONFIG_FILE}"
              break
              ;;
            1)
              break
              ;;
            255)
              break
              ;;
          esac
        done
        resetBuildstatus
        ;;
      2)
        while true; do
          unset CMDLINE
          declare -A CMDLINE
          while IFS=': ' read -r KEY VALUE; do
            [ -n "${KEY}" ] && CMDLINE["${KEY}"]="${VALUE}"
          done <<<"$(readConfigMap "cmdline" "${USER_CONFIG_FILE}")"
          if [ "${#CMDLINE[@]}" -eq 0 ]; then
            dialog --backtitle "$(backtitle)" --msgbox "No user cmdline to remove" 0 0
            break
          fi
          ITEMS=""
          for I in "${!CMDLINE[@]}"; do
            [ -z "${CMDLINE[${I}]}" ] && ITEMS+="${I} \"\" off " || ITEMS+="${I} ${CMDLINE[${I}]} off "
          done
          dialog --backtitle "$(backtitle)" \
            --checklist "Select cmdline to remove" 0 0 0 ${ITEMS} \
            2>"${TMP_PATH}/resp"
          [ $? -ne 0 ] && break
          resp="$(cat "${TMP_PATH}/resp" 2>/dev/null)"
          [ -z "${resp}" ] && break
          for I in ${resp}; do
            unset 'CMDLINE[${I}]'
            deleteConfigKey "cmdline.\"${I}\"" "${USER_CONFIG_FILE}"
          done
          resetBuildstatus
        done
        ;;
      3)
        while true; do
          dialog --clear --backtitle "$(backtitle)" \
            --title "CPU Fix" --menu "Fix?" 0 0 0 \
            1 "Install" \
            2 "Uninstall" \
          2>"${TMP_PATH}/resp"
          resp="$(cat "${TMP_PATH}/resp" 2>/dev/null)"
          [ -z "${resp}" ] && break
          if [ "${resp}" -eq 1 ]; then
            writeConfigKey "cmdline.nmi_watchdog" "0" "${USER_CONFIG_FILE}"
            writeConfigKey "cmdline.tsc" "reliable" "${USER_CONFIG_FILE}"
            dialog --backtitle "$(backtitle)" --title "CPU Fix" \
              --aspect 18 --msgbox "Fix added to Cmdline" 0 0
          elif [ "${resp}" -eq 2 ]; then
            deleteConfigKey "cmdline.nmi_watchdog" "${USER_CONFIG_FILE}"
            deleteConfigKey "cmdline.tsc" "${USER_CONFIG_FILE}"
            dialog --backtitle "$(backtitle)" --title "CPU Fix" \
              --aspect 18 --msgbox "Fix removed from Cmdline" 0 0
          fi
        done
        resetBuildstatus
        ;;
      4)
        while true; do
          dialog --clear --backtitle "$(backtitle)" \
            --title "RAM Fix" --menu "Fix?" 0 0 0 \
            1 "Install" \
            2 "Uninstall" \
          2>"${TMP_PATH}/resp"
          resp="$(cat "${TMP_PATH}/resp" 2>/dev/null)"
          [ -z "${resp}" ] && break
          if [ "${resp}" -eq 1 ]; then
            writeConfigKey "cmdline.disable_mtrr_trim" "0" "${USER_CONFIG_FILE}"
            writeConfigKey "cmdline.crashkernel" "auto" "${USER_CONFIG_FILE}"
            dialog --backtitle "$(backtitle)" --title "RAM Fix" \
              --aspect 18 --msgbox "Fix added to Cmdline" 0 0
          elif [ "${resp}" -eq 2 ]; then
            deleteConfigKey "cmdline.disable_mtrr_trim" "${USER_CONFIG_FILE}"
            deleteConfigKey "cmdline.crashkernel" "${USER_CONFIG_FILE}"
            dialog --backtitle "$(backtitle)" --title "RAM Fix" \
              --aspect 18 --msgbox "Fix removed from Cmdline" 0 0
          fi
        done
        resetBuildstatus
        ;;
      5)
        while true; do
          dialog --clear --backtitle "$(backtitle)" \
            --title "PCI/IRQ Fix" --menu "Fix?" 0 0 0 \
            1 "Install" \
            2 "Uninstall" \
          2>"${TMP_PATH}/resp"
          resp="$(cat "${TMP_PATH}/resp" 2>/dev/null)"
          [ -z "${resp}" ] && break
          if [ "${resp}" -eq 1 ]; then
            writeConfigKey "cmdline.pci" "routeirq" "${USER_CONFIG_FILE}"
            dialog --backtitle "$(backtitle)" --title "PCI/IRQ Fix" \
              --aspect 18 --msgbox "Fix added to Cmdline" 0 0
          elif [ "${resp}" -eq 2 ]; then
            deleteConfigKey "cmdline.pci" "${USER_CONFIG_FILE}"
            dialog --backtitle "$(backtitle)" --title "PCI/IRQ Fix" \
              --aspect 18 --msgbox "Fix removed from Cmdline" 0 0
          fi
        done
        resetBuildstatus
        ;;
      6)
        while true; do
          dialog --clear --backtitle "$(backtitle)" \
            --title "C-State Fix" --menu "Fix?" 0 0 0 \
            1 "Install" \
            2 "Uninstall" \
          2>"${TMP_PATH}/resp"
          resp="$(cat "${TMP_PATH}/resp" 2>/dev/null)"
          [ -z "${resp}" ] && break
          if [ "${resp}" -eq 1 ]; then
            writeConfigKey "cmdline.intel_idle.max_cstate" "1" "${USER_CONFIG_FILE}"
            dialog --backtitle "$(backtitle)" --title "C-State Fix" \
              --aspect 18 --msgbox "Fix added to Cmdline" 0 0
          elif [ "${resp}" -eq 2 ]; then
            deleteConfigKey "cmdline.intel_idle.max_cstate" "${USER_CONFIG_FILE}"
            dialog --backtitle "$(backtitle)" --title "C-State Fix" \
              --aspect 18 --msgbox "Fix removed from Cmdline" 0 0
          fi
        done
        resetBuildstatus
        ;;
      7)
        while true; do
          dialog --clear --backtitle "$(backtitle)" \
            --title "NVMe Optimization" --menu "Optimize?" 0 0 0 \
            1 "Install" \
            2 "Uninstall" \
          2>"${TMP_PATH}/resp"
          resp="$(cat "${TMP_PATH}/resp" 2>/dev/null)"
          [ -z "${resp}" ] && break
          if [ "${resp}" -eq 1 ]; then
            writeConfigKey "cmdline.nvme.poll_queues" "24" "${USER_CONFIG_FILE}"
            writeConfigKey "cmdline.nvme.write_queues" "8" "${USER_CONFIG_FILE}"
            dialog --backtitle "$(backtitle)" --title "NVMe Optimization" \
              --aspect 18 --msgbox "Fix added to Cmdline" 0 0
          elif [ "${resp}" -eq 2 ]; then
            deleteConfigKey "cmdline.nvme.poll_queues" "${USER_CONFIG_FILE}"
            deleteConfigKey "cmdline.nvme.write_queues" "${USER_CONFIG_FILE}"
            dialog --backtitle "$(backtitle)" --title "NVMe Optimization" \
              --aspect 18 --msgbox "Fix removed from Cmdline" 0 0
          fi
        done
        resetBuildstatus
        ;;
      8)
        while true; do
          dialog --clear --backtitle "$(backtitle)" \
            --title "CPU Performance Optimization" --menu "Optimize?" 0 0 0 \
            1 "Install" \
            2 "Uninstall" \
          2>"${TMP_PATH}/resp"
          resp="$(cat "${TMP_PATH}/resp" 2>/dev/null)"
          [ -z "${resp}" ] && break
          if [ "${resp}" -eq 1 ]; then
            writeConfigKey "cmdline.mitigations" "off" "${USER_CONFIG_FILE}"
            dialog --backtitle "$(backtitle)" --title "CPU Performance Optimization" \
              --aspect 18 --msgbox "Fix added to Cmdline" 0 0
          elif [ "${resp}" -eq 2 ]; then
            deleteConfigKey "cmdline.mitigations" "${USER_CONFIG_FILE}"
            dialog --backtitle "$(backtitle)" --title "CPU Performance Optimization" \
              --aspect 18 --msgbox "Fix removed from Cmdline" 0 0
          fi
        done
        resetBuildstatus
        ;;
      9)
        while true; do
          rm -f "${TMP_PATH}/opts" >/dev/null
          echo "5 \"Reboot after 5 seconds\"" >>"${TMP_PATH}/opts"
          echo "0 \"No reboot\"" >>"${TMP_PATH}/opts"
          echo "-1 \"Restart immediately\"" >>"${TMP_PATH}/opts"
          dialog --backtitle "$(backtitle)" --colors --title "Kernelpanic" \
            --default-item "${KERNELPANIC}" --menu "Choose a time(seconds)" 0 0 0 --file "${TMP_PATH}/opts" \
            2>"${TMP_PATH}/resp"
          [ $? -ne 0 ] && break
          resp="$(cat "${TMP_PATH}/resp" 2>/dev/null)"
          [ -z "${resp}" ] && break
          KERNELPANIC=${resp}
          writeConfigKey "kernelpanic" "${KERNELPANIC}" "${USER_CONFIG_FILE}"
        done
        resetBuildstatus
        ;;
      a)
        [ "${MSIFIX}" = "true" ] && MSIFIX="false" || MSIFIX="true"
        writeConfigKey "arc.msifix" "${MSIFIX}" "${USER_CONFIG_FILE}"
        dialog --backtitle "$(backtitle)" --title "MSI Board Fix" \
          --aspect 18 --msgbox "MSI Board Fix is $([ "${MSIFIX}" = "true" ] && echo "enabled" || echo "disabled").\n\nSerial Console Port is set to $([ "${MSIFIX}" = "true" ] && echo "0x2e8" || echo "0x3f8")." 0 0
        resetBuildstatus
        ;;
      *)
        break
        ;;
    esac
  done
  return
}

###############################################################################
# let user configure synoinfo entries
function synoinfoMenu() {
  # menu loop
  while true; do
    echo "1 \"Add/edit Synoinfo item\""     >"${TMP_PATH}/menu"
    echo "2 \"Delete Synoinfo item(s)\""    >>"${TMP_PATH}/menu"
    dialog --backtitle "$(backtitle)" --title "Synoinfo" --cancel-label "Exit" --menu "Choose an Option (Only edit Synoinfo if you know what you do)" 0 0 0 \
      --file "${TMP_PATH}/menu" 2>"${TMP_PATH}/resp"
    [ $? -ne 0 ] && break
    case "$(cat "${TMP_PATH}/resp" 2>/dev/null)" in
      1)
        MSG=""
        MSG+="Commonly used Synoinfo (Format: Name=Value):\n"
        MSG+=" * \Z4maxdisks=??\Zn\n    Maximum number of disks supported.\n"
        MSG+=" * \Z4internalportcfg=0x????\Zn\n    Internal(sata) disks mask.\n"
        MSG+=" * \Z4esataportcfg=0x????\Zn\n    Esata disks mask.\n"
        MSG+=" * \Z4usbportcfg=0x????\Zn\n    USB disks mask.\n"
        MSG+=" * \Z4SasIdxMap=0\Zn\n    Remove SAS reserved Ports.\n"
        MSG+=" * \Z4max_sys_raid_disks=??\Zn\n    Maximum number of system partition(md0) raid disks.\n"
        MSG+=" * \Z4support_glusterfs=yes\Zn\n    GlusterFS in DSM.\n"
        MSG+=" * \Z4support_sriov=yes\Zn\n    SR-IOV Support in DSM.\n"
        MSG+=" * \Z4support_disk_performance_test=yes\Zn\n    Disk Performance Test in DSM.\n"
        if [ "${PLATFORM}" = "epyc7003ntb" ]; then
          MSG+=" * \Z4support_ssd_cache\Zn\n    \Z1Not supported on the PAS7700:\Zn the build always sets it to no.\n"
        else
          MSG+=" * \Z4support_ssd_cache=yes\Zn\n    Enable SSD Cache for unsupported Device.\n"
        fi
        #MSG+=" * \Z4support_diffraid=yes\Zn\n    TO-DO.\n"
        #MSG+=" * \Z4support_config_swap=yes\Zn\n    TO-DO.\n"
        MSG+="\nEnter the Parameter Name and Value you want to add.\n"
        LINENUM=$(($(echo -e "${MSG}" | wc -l) + 10))
        RET=0
        while true; do
          [ "${RET}" -eq 255 ] && MSG+="Commonly used Synoinfo (Format: Name=Value):\n"
          dialog --clear --backtitle "$(backtitle)" \
            --colors --title "Synoinfo Entries" \
            --form "${MSG}" ${LINENUM:-16} 80 2 "Name:" 1 1 "" 1 10 55 0 "Value:" 2 1 "" 2 10 55 0 \
            2>"${TMP_PATH}/resp"
          RET=$?
          case ${RET} in
            0)
              NAME="$(sed -n '1p' "${TMP_PATH}/resp" 2>/dev/null)"
              VALUE="$(sed -n '2p' "${TMP_PATH}/resp" 2>/dev/null)"
              [[ "${NAME}" = *= ]] && NAME="${NAME%?}"
              [[ "${VALUE}" = =* ]] && VALUE="${VALUE#*=}"
              if [ -z "${NAME//\"/}" ]; then
                dialog --clear --backtitle "$(backtitle)" --title "User Cmdline" \
                  --yesno "Invalid Parameter Name, retry?" 0 0
                [ $? -eq 0 ] && continue || break
              fi
              writeConfigKey "synoinfo.\"${NAME//\"/}\"" "${VALUE}" "${USER_CONFIG_FILE}"
              break
              ;;
            *)
              break
              ;;
          esac
        done
        resetBuildstatus
        ;;
      2)
        # Read synoinfo from user config
        unset SYNOINFO
        declare -A SYNOINFO
        while IFS=': ' read KEY VALUE; do
          [ -n "${KEY}" ] && SYNOINFO["${KEY}"]="${VALUE}"
        done <<<"$(readConfigMap "synoinfo" "${USER_CONFIG_FILE}")"
        if [ "${#SYNOINFO[@]}" -eq 0 ]; then
          dialog --backtitle "$(backtitle)" --title "Synoinfo" \
            --msgbox "No synoinfo entries to remove" 0 0
          continue
        fi
        rm -f "${TMP_PATH}/opts"
        for I in "${!SYNOINFO[@]}"; do
          echo "\"${I}\" \"${SYNOINFO[${I}]}\" \"off\"" >>"${TMP_PATH}/opts"
        done
        dialog --backtitle "$(backtitle)" --title "Synoinfo" \
          --checklist "Select synoinfo entry to remove" 0 0 0 --file "${TMP_PATH}/opts" \
          2>"${TMP_PATH}/resp"
        [ $? -ne 0 ] && continue
        resp="$(cat "${TMP_PATH}/resp" 2>/dev/null)"
        [ -z "${resp}" ] && continue
        for I in ${resp}; do
          unset "SYNOINFO[${I}]"
          deleteConfigKey "synoinfo.\"${I}\"" "${USER_CONFIG_FILE}"
        done
        resetBuildstatus
        ;;
      *)
        break
        ;;
    esac
  done
  return
}

###############################################################################
# Shows available keymaps to user choose one
function keymapMenu() {
  dialog --backtitle "$(backtitle)" --title "Keymap" --default-item "${LAYOUT}" --no-items \
    --cancel-label "Exit" --menu "Choose a Layout" 0 0 0 \
    "azerty" "bepo" "carpalx" "colemak" \
    "dvorak" "fgGIod" "neo" "olpc" "qwerty" "qwertz" \
    2>"${TMP_PATH}/resp"
  [ $? -ne 0 ] && return 1
  LAYOUT="$(cat "${TMP_PATH}/resp")"
  local KM
  local -a KEYMAPS=()
  for KM in "/usr/share/keymaps/i386/${LAYOUT}"/*.map.gz; do
    [ -e "${KM}" ] || continue
    KM="${KM##*/}"
    KEYMAPS+=("${KM%.map.gz}")
  done
  dialog --backtitle "$(backtitle)" --no-items --default-item "${KEYMAP}" \
    --menu "Choice a keymap" 0 0 0 "${KEYMAPS[@]}" \
    2>"${TMP_PATH}/resp"
  [ $? -ne 0 ] && return 1
  resp="$(cat "${TMP_PATH}/resp" 2>/dev/null)"
  [ -z "${resp}" ] && return 1
  KEYMAP=${resp}
  writeConfigKey "layout" "${LAYOUT}" "${USER_CONFIG_FILE}"
  writeConfigKey "keymap" "${KEYMAP}" "${USER_CONFIG_FILE}"
  loadkeys /usr/share/keymaps/i386/${LAYOUT}/${KEYMAP}.map.gz
  return
}

###############################################################################
# Shows backup menu to user
function backupMenu() {
  USERID="$(readConfigKey "arc.userid" "${USER_CONFIG_FILE}")"
  ARC_OFFLINE="$(readConfigKey "arc.offline" "${USER_CONFIG_FILE}")"
  CONFDONE="$(readConfigKey "arc.confdone" "${USER_CONFIG_FILE}")"
  while true; do
    if [ -n "${USERID}" ] && [ "${ARC_OFFLINE}" != "true" ] && [ "${CONFDONE}" = "true" ]; then
      dialog --backtitle "$(backtitle)" --title "Backup" --cancel-label "Exit" --menu "Choose an Option" 0 0 0 \
        1 "Restore Loader (from DSM Disk)" \
        2 "Restore Hardware Key (local)" \
        3 "Backup Hardware Key (local)" \
        4 "Restore Arc Config (from Online)" \
        5 "Backup Arc Config (to Online)" \
        2>"${TMP_PATH}/resp"
    elif [ -n "${USERID}" ] && [ "${ARC_OFFLINE}" != "true" ]; then
      dialog --backtitle "$(backtitle)" --title "Backup" --cancel-label "Exit" --menu "Choose an Option" 0 0 0 \
        1 "Restore Loader (from DSM Disk)" \
        2 "Restore Hardware Key (local)" \
        3 "Backup Hardware Key (local)" \
        4 "Restore Arc Config (from Online)" \
        2>"${TMP_PATH}/resp"
    else
      dialog --backtitle "$(backtitle)" --title "Backup" --cancel-label "Exit" --menu "Choose an Option" 0 0 0 \
        1 "Restore Loader (from DSM Disk)" \
        2 "Restore Hardware Key (local)" \
        3 "Backup Hardware Key (local)" \
        2>"${TMP_PATH}/resp"
    fi
    [ $? -ne 0 ] && break
    case "$(cat "${TMP_PATH}/resp" 2>/dev/null)" in
      1)
        DSMROOTS="$(findDSMRoot)"
        if [ -z "${DSMROOTS}" ]; then
          dialog --backtitle "$(backtitle)" --title "Restore Arc Config" \
            --msgbox "No DSM system found!\nPlease insert all disks before continuing." 0 0
          return 1
        fi
        recoverDSM
        ;;
      2)
        dialog --backtitle "$(backtitle)" --title "Restore Encryption Key" \
          --msgbox "Upload the machine.key or machine.key.tar.gz file to ${PART3_PATH}/users\nand press OK after the upload is done." 0 0
        [ $? -ne 0 ] && return 1
        if [ -f "${PART3_PATH}/users/machine.key.tar.gz" ]; then
          tar -xzf "${PART3_PATH}/users/machine.key.tar.gz" -C "${PART2_PATH}" machine.key 2>/dev/null
          if [ -f "${PART2_PATH}/machine.key" ]; then
            dialog --backtitle "$(backtitle)" --title "Restore Encryption Key" --aspect 18 \
              --msgbox "Encryption Key restore successful!" 0 0
            rm -f "${PART3_PATH}/users/machine.key.tar.gz"
          else
            dialog --backtitle "$(backtitle)" --title "Restore Encryption Key" \
              --msgbox "Extraction failed! machine.key not found in archive." 0 0
            return 1
          fi
        elif [ -f "${PART3_PATH}/users/machine.key" ]; then
          cp -f "${PART3_PATH}/users/machine.key" "${PART2_PATH}/machine.key"
          if [ -f "${PART2_PATH}/machine.key" ]; then
            dialog --backtitle "$(backtitle)" --title "Restore Encryption Key" --aspect 18 \
              --msgbox "Encryption Key restore successful!" 0 0
          else
            dialog --backtitle "$(backtitle)" --title "Restore Encryption Key" \
              --msgbox "File not found!" 0 0
            return 1
          fi
        else
          dialog --backtitle "$(backtitle)" --title "Restore Encryption Key" \
            --msgbox "File not found!" 0 0
          return 1
        fi
        return
        ;;
      3)
        dialog --backtitle "$(backtitle)" --title "Backup Encryption Key" \
          --msgbox "To backup the Encryption Key press OK." 0 0
        [ $? -ne 0 ] && return 1

        if [ -f "${PART2_PATH}/machine.key" ]; then
          mkdir -p /var/www/data
          tar -czf /var/www/data/machine.key.tar.gz -C "${PART2_PATH}" machine.key
          URL="http://${IPCON}:${HTTPPORT:-7080}/machine.key.tar.gz"
          MSG="Please use ${URL} to download the machine.key.tar.gz archive."
        else
          MSG="File not found!"
        fi
        dialog --backtitle "$(backtitle)" --colors --title "Backup Encryption Key" \
          --msgbox "${MSG}" 0 0
        if [ "${MSG}" = "File not found!" ]; then
          return 1
        fi
        return
        ;;
      4)
        [ -f "${USER_CONFIG_FILE}" ] && mv -f "${USER_CONFIG_FILE}" "${USER_CONFIG_FILE}.bak"
        ACCESS_TOKEN="$(genAccessToken)"
        if curl -sL --http1.1 "https://arc.auxxxilium.tech?cdown=${ACCESS_TOKEN}" -o "${USER_CONFIG_FILE}" 2>/dev/null; then
          dialog --backtitle "$(backtitle)" --title "Online Restore" --msgbox "Online Restore successful!" 5 40
        else
          dialog --backtitle "$(backtitle)" --title "Online Restore" --msgbox "Online Restore failed!" 5 40
          [ -f "${USER_CONFIG_FILE}.bak" ] && mv -f "${USER_CONFIG_FILE}.bak" "${USER_CONFIG_FILE}"
        fi
        MODEL="$(readConfigKey "model" "${USER_CONFIG_FILE}")"
        PRODUCTVER="$(readConfigKey "productver" "${USER_CONFIG_FILE}")"
        if [ -n "${MODEL}" ] && [ -n "${PRODUCTVER}" ]; then
          TEXT="Model: ${MODEL}\nVersion: ${PRODUCTVER}"
          SN="$(readConfigKey "sn" "${USER_CONFIG_FILE}")"
          TEXT+="\nSerial: ${SN}"
          ARC_PATCH="$(readConfigKey "arc.patch" "${USER_CONFIG_FILE}")"
          TEXT+="\nArc Patch: ${ARC_PATCH}"
          dialog --backtitle "$(backtitle)" --title "Config found" \
            --aspect 18 --msgbox "${TEXT}" 0 0
          PLATFORM="$(readConfigKey "platform" "${USER_CONFIG_FILE}")"
          DT="$(readConfigKey "platforms.${PLATFORM}.dt" "${P_FILE}")"
          CONFDONE="$(readConfigKey "arc.confdone" "${USER_CONFIG_FILE}")"
          resetBuild
        fi
        dialog --backtitle "$(backtitle)" --title "Online Restore" \
          --aspect 18 --infobox "Restore successful! -> Reload Arc Init now" 5 50
        sleep 2
        rm -f "${HOME}/.initialized" && exec init.sh
        ;;
      5)
        ACCESS_TOKEN="$(genAccessToken)"
        curl -s -X POST -F "file=@${USER_CONFIG_FILE}" "https://arc.auxxxilium.tech?cup=${ACCESS_TOKEN}&userid=${USERID}" 2>/dev/null
        if [ $? -eq 0 ]; then
          dialog --backtitle "$(backtitle)" --title "Online Backup" --msgbox "Config Online Backup successful!" 5 45
        else
          dialog --backtitle "$(backtitle)" --title "Online Backup" --msgbox "Config Online Backup failed!" 5 45
          return 1
        fi
        return 0
        ;;
      *)
        break
        ;;
    esac
  done
  return
}

###############################################################################
# Shows update menu to user
function updateMenu() {
  BETA="false"
  while true; do
    if [ "${ARC_OFFLINE}" = "false" ]; then
      dialog --backtitle "$(backtitle)" --title "Update" --colors --cancel-label "Exit" \
        --menu "Choose an Option" 0 0 0 \
        1 "Update Loader (incl. Dependencies) \Z1(no reflash)\Zn" \
        2 "Upgrade Loader (incl. Dependencies) \Z1(reflash!)\Zn" \
        3 "Update Dependencies \Z1(maybe not stable)\Zn" \
        2>"${TMP_PATH}/resp"
    else
      dialog --backtitle "$(backtitle)" --title "Update" --colors --cancel-label "Exit" \
        --menu "Choose an Option" 0 0 0 \
        1 "Update Loader (incl. Dependencies) \Z1(no reflash)\Zn" \
        2 "Upgrade Loader (incl. Dependencies) \Z1(reflash!)\Zn" \
        2>"${TMP_PATH}/resp"
    fi
    [ $? -ne 0 ] && break
    case "$(cat "${TMP_PATH}/resp" 2>/dev/null)" in
      1)
        # Ask for Tag
        if [ "${ARC_OFFLINE}" = "false" ]; then
          TAG="$(curl -m 10 -sL "${API_URL}" | jq -r 'if type=="array" then .[].tag_name // empty else empty end' 2>/dev/null | grep -v "dev" | sort -rV | sed -n 1p | sed 's/^[v|V]//g')"
          BETATAG="$(curl -m 10 -sL "${BETA_API_URL}" | jq -r 'if type=="array" then .[].tag_name // empty else empty end' 2>/dev/null | grep -v "dev" | sort -rV | sed -n 1p | sed 's/^[v|V]//g')"
          dialog --clear --backtitle "$(backtitle)" --title "Update Loader" \
            --menu "Current: ${ARC_VERSION}" 7 50 0 \
            1 "Latest ${TAG}" \
            2 "Beta ${BETATAG}" \
            3 "Select Version" \
            4 "Upload .zip File" \
            2>"${TMP_PATH}/opts"
        else
          dialog --clear --backtitle "$(backtitle)" --title "Update Loader" \
            --menu "Current: ${ARC_VERSION}" 7 50 0 \
            4 "Upload .zip File" \
            2>"${TMP_PATH}/opts"
        fi
        [ $? -ne 0 ] && break
        opts="$(cat "${TMP_PATH}/opts")"
        if [ "${opts}" -eq 1 ]; then
          [ -z "${TAG}" ] && return 1
          updateLoader "${BETA}" "${TAG}"
        elif [ "${opts}" -eq 2 ]; then
          [ -z "${BETATAG}" ] && return 1
          BETA="true"
          updateLoader "${BETA}" "${BETATAG}"
        elif [ "${opts}" -eq 3 ]; then
          dialog --backtitle "$(backtitle)" --title "Update Loader" \
          --inputbox "Which Version?" 0 0 \
          2>"${TMP_PATH}/input"
          TAG=$(cat "${TMP_PATH}/input")
          [ -z "${TAG}" ] && return 1
          updateLoader "${BETA}" "${TAG}"
        elif [ "${opts}" -eq 4 ]; then
          mkdir -p "${TMP_PATH}/update"
          dialog --backtitle "$(backtitle)" --title "Update Loader" \
            --msgbox "Upload the update-*.zip File to ${TMP_PATH}/update\nand press OK after upload is done." 0 0
          [ $? -ne 0 ] && return 1
          UPDATEFOUND="false"
          for UPDATEFILE in ${TMP_PATH}/update/update-*.zip; do
            if [ -f "${UPDATEFILE}" ]; then
              STABLE=0
              PREV_SIZE=0
              for _ in 1 2 3 4 5; do
                CUR_SIZE=$(stat -c%s "${UPDATEFILE}" 2>/dev/null || echo 0)
                if [ "${CUR_SIZE}" -gt 0 ] && [ "${CUR_SIZE}" -eq "${PREV_SIZE}" ]; then
                  STABLE=1
                  break
                fi
                PREV_SIZE="${CUR_SIZE}"
                sleep 1
              done
              if [ "${STABLE}" -ne 1 ]; then
                dialog --backtitle "$(backtitle)" --title "Update Loader" \
                  --msgbox "Upload seems incomplete. Please wait for upload to finish and try again." 0 0
                return 1
              fi
              mv -f "${UPDATEFILE}" "${TMP_PATH}/update.zip"
              TAG="zip"
              UPDATEFOUND="true"
              break
            fi
          done
          if [ "${UPDATEFOUND}" = "false" ]; then
            dialog --backtitle "$(backtitle)" --title "Update Loader" \
              --msgbox "File not found!" 0 0
            return 1
          fi
          updateLoader "false" "${TAG}"
        fi
        ;;
      2)
        # Ask for Tag
        if [ "${ARC_OFFLINE}" = "false" ]; then
          TAG="$(curl -m 10 -sL "${API_URL}" | jq -r 'if type=="array" then .[].tag_name // empty else empty end' 2>/dev/null | grep -v "dev" | sort -rV | sed -n 1p | sed 's/^[v|V]//g')"
          BETATAG="$(curl -m 10 -sL "${BETA_API_URL}" | jq -r 'if type=="array" then .[].tag_name // empty else empty end' 2>/dev/null | grep -v "dev" | sort -rV | sed -n 1p | sed 's/^[v|V]//g')"
          dialog --clear --backtitle "$(backtitle)" --title "Upgrade Loader" --colors \
            --menu "\Z1Loader will be reset to defaults after upgrade!\nIf you use Hardware encryption, your key will be deleted!\Zn\nCurrent: ${ARC_VERSION}" 11 65 0 \
            1 "Latest ${TAG}" \
            2 "Beta ${BETATAG}" \
            3 "Select Version" \
            4 "Upload .zip File" \
            2>"${TMP_PATH}/opts"
        else
          dialog --clear --backtitle "$(backtitle)" --title "Upgrade Loader" --colors \
            --menu "\Z1Loader will be reset to default after upgrade!\nIf you use Hardware encryption, your key will be deleted!\Zn\nCurrent: ${ARC_VERSION}" 10 65 0 \
            4 "Upload .zip File" \
            2>"${TMP_PATH}/opts"
        fi
        [ $? -ne 0 ] && break
        opts="$(cat "${TMP_PATH}/opts")"
        if [ "${opts}" -eq 1 ]; then
          [ -z "${TAG}" ] && return 1
          upgradeLoader "false" "${TAG}"
        elif [ "${opts}" -eq 2 ]; then
          [ -z "${BETATAG}" ] && return 1
          BETA="true"
          upgradeLoader "${BETA}" "${BETATAG}"
        elif [ "${opts}" -eq 3 ]; then
          dialog --backtitle "$(backtitle)" --title "Upgrade Loader" \
          --inputbox "Which Version?" 0 0 \
          2>"${TMP_PATH}/input"
          TAG=$(cat "${TMP_PATH}/input")
          [ -z "${TAG}" ] && return 1
          upgradeLoader "false" "${TAG}"
        elif [ "${opts}" -eq 4 ]; then
          mkdir -p "/${TMP_PATH}/update"
          dialog --backtitle "$(backtitle)" --title "Upgrade Loader" \
            --msgbox "Upload the arc-*.zip File to ${TMP_PATH}/update\nand press OK after upload is done." 0 0
          [ $? -ne 0 ] && return 1
          UPDATEFOUND="false"
          for UPDATEFILE in ${TMP_PATH}/update/arc-*.zip; do
            if [ -f "${UPDATEFILE}" ]; then
              mv -f "${UPDATEFILE}" "${TMP_PATH}/arc.img.zip"
              TAG="zip"
              UPDATEFOUND="true"
              break
            fi
          done
          if [ "${UPDATEFOUND}" = "false" ]; then
            dialog --backtitle "$(backtitle)" --title "Upgrade Loader" \
              --msgbox "File not found!" 0 0
            return 1
          fi
          upgradeLoader "false" "${TAG}"
        fi
        ;;
      3)
        dependenciesUpdate
        ;;
      *)
        break
        ;;
    esac
  done
  return
}

###############################################################################
# Show Storagemenu to user
function storageMenu() {
  MODEL="$(readConfigKey "model" "${USER_CONFIG_FILE}")"
  DT="$(readConfigKey "platforms.${PLATFORM}.dt" "${P_FILE}")"
  # Get Portmap for Loader
  getmap
  if [ "${DT}" = "false" ] && [ "${SATACONTROLLER}" -gt 0 ]; then
    getmapSelection
  fi
  resetBuildstatus
  return
}

###############################################################################
# Show Networkmenu to user
function networkMenu() {
  # Get Network Config for Loader
  getnet
  resetBuildstatus
  return
}

###############################################################################
# Shows Systeminfo to user
function sysinfo() {
  # Get System Informations
  [ -d /sys/firmware/efi ] && BOOTSYS="UEFI" || BOOTSYS="BIOS"
  USERID="$(readConfigKey "arc.userid" "${USER_CONFIG_FILE}")"
  CPU="$(cat /proc/cpuinfo 2>/dev/null | grep 'model name' | uniq | awk -F':' '{print $2}' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
  CPUCHT="$(grep -c ^processor /proc/cpuinfo 2>/dev/null)"
  CPUCNT="$(awk -F': ' '/^physical id/{p=$2} /^core id/{print p","$2}' /proc/cpuinfo 2>/dev/null | sort -u | wc -l)"
  [ -z "${CPUCNT}" ] || [ "${CPUCNT}" -eq 0 ] && CPUCNT="${CPUCHT}"
  BOARD="$(getBoardName)"
  RAMTOTAL="$(awk '/MemTotal:/ {printf "%.0f\n", $2 / 1024 / 1024 + 0.5}' /proc/meminfo 2>/dev/null)"
  [ -z "${RAMTOTAL}" ] && RAMTOTAL="N/A"
  GOVERNOR="$(readConfigKey "governor" "${USER_CONFIG_FILE}")"
  SECURE="$(dmesg 2>/dev/null | grep -i "Secure Boot" | awk -F'] ' '{print $2}')"
  if grep -q "^flags.*movbe.*" /proc/cpuinfo; then
    MOVBE="true"
  else
    MOVBE="false"
  fi
  if grep -q "^flags.*bmi2.*" /proc/cpuinfo; then
    BMI2="true"
  else
    BMI2="false"
  fi
  ETHX="$(find /sys/class/net/ -mindepth 1 -maxdepth 1 -name 'eth*' -exec basename {} \; | sort -V)"
  ETHN="$(echo ${ETHX} | wc -w)"
  ACCESS_TOKEN="$(genAccessToken)"
  ARC_BACKUP="$(readConfigKey "arc.backup" "${USER_CONFIG_FILE}")"
  CONFDONE="$(readConfigKey "arc.confdone" "${USER_CONFIG_FILE}")"
  BUILDDONE="$(readConfigKey "arc.builddone" "${USER_CONFIG_FILE}")"
  if [ "${CONFDONE}" = "true" ]; then
    MODEL="$(readConfigKey "model" "${USER_CONFIG_FILE}")"
    PRODUCTVER="$(readConfigKey "productver" "${USER_CONFIG_FILE}")"
    PLATFORM="$(readConfigKey "platform" "${USER_CONFIG_FILE}")"
    DT="$(readConfigKey "platforms.${PLATFORM}.dt" "${P_FILE}")"
    KVER="$(readConfigKey "platforms.${PLATFORM}.productvers.\"${PRODUCTVER}\".kver" "${P_FILE}")"
    ARC_PATCH="$(readConfigKey "arc.patch" "${USER_CONFIG_FILE}")"
    ADDONS_RAW="$(readConfigEntriesArray "addons" "${USER_CONFIG_FILE}")"
    if [ -n "${ADDONS_RAW}" ]; then
      ADDONSINFO="$(echo "${ADDONS_RAW}" | tr '\n' ',' | sed 's/,$//' | sed 's/,/, /g')"
    else
      ADDONSINFO=""
    fi
    REMAP="$(readConfigKey "arc.remap" "${USER_CONFIG_FILE}")"
    if [ "${REMAP}" = "acports" ] || [ "${REMAP}" = "maxports" ]; then
      PORTMAP="$(readConfigKey "cmdline.SataPortMap" "${USER_CONFIG_FILE}")"
      DISKMAP="$(readConfigKey "cmdline.DiskIdxMap" "${USER_CONFIG_FILE}")"
    elif [ "${REMAP}" = "remap" ]; then
      PORTMAP="$(readConfigKey "cmdline.sata_remap" "${USER_CONFIG_FILE}")"
    elif [ "${REMAP}" = "ahci" ]; then
      AHCIPORTMAP="$(readConfigKey "cmdline.ahci_remap" "${USER_CONFIG_FILE}")"
    fi
    USERCMDLINEINFO_RAW="$(readConfigMap "cmdline" "${USER_CONFIG_FILE}")"
    USERCMDLINEINFO="$(echo "${USERCMDLINEINFO_RAW}" | tr '\n' ' ' | sed 's/[[:space:]]\+/ /g' | sed 's/^ //;s/ $//')"
    USERSYNOINFO_RAW="$(readConfigMap "synoinfo" "${USER_CONFIG_FILE}")"
    USERSYNOINFO="$(echo "${USERSYNOINFO_RAW}" | tr '\n' ' ' | sed 's/[[:space:]]\+/ /g' | sed 's/^ //;s/ $//')"
    BUILDNUM="$(readConfigKey "buildnum" "${USER_CONFIG_FILE}")"
  fi
  KERNEL="$(readConfigKey "kernel" "${USER_CONFIG_FILE}")"
  DIRECTBOOT="$(readConfigKey "directboot" "${USER_CONFIG_FILE}")"
  LKM="$(readConfigKey "lkm" "${USER_CONFIG_FILE}")"
  KERNELLOAD="$(readConfigKey "kernelload" "${USER_CONFIG_FILE}")"
  CONFIGVER="$(readConfigKey "arc.version" "${USER_CONFIG_FILE}")"
  EMMCBOOT="$(readConfigKey "emmcboot" "${USER_CONFIG_FILE}")"
  FANCONTROL="$(readConfigKey "fancontrol" "${USER_CONFIG_FILE}")"
  USBMOUNT="$(readConfigKey "usbmount" "${USER_CONFIG_FILE}")"
  EXTERNALCONTROLLER="$(readConfigKey "device.externalcontroller" "${USER_CONFIG_FILE}")"
  HARDDRIVES="$(readConfigKey "device.harddrives" "${USER_CONFIG_FILE}")"
  DRIVES="$(readConfigKey "device.drives" "${USER_CONFIG_FILE}")"
  MODULESINFO="$(lsmod | awk -F' ' '{print $1}' | grep -v 'Module')"
  MODULESVERSION="$(cat "${MODULES_PATH}/VERSION")"
  ADDONSVERSION="$(cat "${ADDONS_PATH}/VERSION")"
  LKMVERSION="$(cat "${LKMS_PATH}/VERSION")"
  CONFIGSVERSION="$(cat "${CONFIGS_PATH}/VERSION")"
  PATCHESVERSION="$(cat "${PATCH_PATH}/VERSION")"
  TIMEOUT=5
  # Print System Informations
  TEXT="\n\Z4> System: ${MEV} | ${BOOTSYS} | ${BUS}\Zn"
  TEXT+="\n"
  TEXT+="\n  Board: \Zb${BOARD}\Zn"
  TEXT+="\n  CPU: \Zb${CPU} (Cores: ${CPUCNT} | Threads: ${CPUCHT})\Zn"
  FIRST_GPU=true
  for PCI in $(getPciClass 03); do
    GPUNAME="$(lspci -s ${PCI} | sed "s/\ .*://" | awk '{$1=""}1' | awk '{$1=$1};1')"
    if [ "${FIRST_GPU}" = "true" ]; then
      TEXT+="\n  GPU: \Zb${GPUNAME}\Zn"
      FIRST_GPU=false
    else
      TEXT+="\n       \Zb${GPUNAME}\Zn"
    fi
  done
  TEXT+="\n  Memory: \Zb$((${RAMTOTAL}))GB\Zn"
  TEXT+="\n  AES | MOVBE | BMI2: \Zb${AESSYS} | ${MOVBE} | ${BMI2}\Zn"
  TEXT+="\n  CPU Scaling | Governor: \Zb${CPUFREQ} | ${GOVERNOR}\Zn"
  TEXT+="\n  Secure Boot: \Zb${SECURE}\Zn"
  TEXT+="\n  Bootdisk: \Zb${LOADER_DISK}\Zn"
  TEXT+="\n"
  TEXT+="\n\Z4> Network: ${ETHN} NIC\Zn"
  for N in ${ETHX}; do
    COUNT=0
    DRIVER="$(ls -ld /sys/class/net/${N}/device/driver 2>/dev/null | awk -F '/' '{print $NF}')"
    NICID="$(getNicId "${N}")"
    [ -n "${NICID}" ] && DRIVER="${DRIVER} [${NICID}]"
    MAC="$(cat /sys/class/net/${N}/address 2>/dev/null | tr '[:upper:]' '[:lower:]')"
    while true; do
      if [ -z "$(cat /sys/class/net/${N}/carrier 2>/dev/null)" ]; then
        TEXT+="\n  ${DRIVER} (${MAC}): \ZbDOWN\Zn"
        break
      fi
      if [ "$(cat /sys/class/net/${N}/carrier 2>/dev/null)" -eq 0 ]; then
        TEXT+="\n  ${DRIVER} (${MAC}): \ZbNOT CONNECTED\Zn"
        break
      fi
      if [ "${COUNT}" -ge "${TIMEOUT}" ]; then
        TEXT+="\n  ${DRIVER} (${MAC}): \ZbTIMEOUT\Zn"
        break
      fi
      COUNT=$((${COUNT} + 1))
      IP="$(getIP "${N}")"
      if [ -n "${IP}" ]; then
        SPEED="$(/usr/sbin/ethtool ${N} 2>/dev/null | grep "Speed:" | awk '{print $2}')"
        if [[ "${IP}" =~ ^169\.254\..* ]]; then
          TEXT+="\n  ${DRIVER} (${SPEED} | ${MAC}): \ZbLINK LOCAL (No DHCP server found.)\Zn"
        else
          TEXT+="\n  ${DRIVER} (${SPEED} | ${MAC}): \Zb${IP}\Zn"
        fi
        break
      fi
      sleep 1
    done
  done
  # Print Config Informations
  TEXT+="\n\n\Z4> Arc: ${ARC_VERSION} (${ARC_BUILD})\Zn"
  TEXT+="\n"
  TEXT+="\n  Subversion: \ZbAddons ${ADDONSVERSION} | Configs ${CONFIGSVERSION} | LKM ${LKMVERSION} | Modules ${MODULESVERSION} | Patches ${PATCHESVERSION}\Zn"
  TEXT+="\n  Config | Build: \Zb${CONFDONE} | ${BUILDDONE}\Zn"
  TEXT+="\n  Config Version: \Zb${CONFIGVER}\Zn"
  TEXT+="\n  Access Token registered: \Zb$( [ -n "${USERID}" ] && echo "true" || echo "false" )\Zn"
  TEXT+="\n  Offline Mode: \Zb${ARC_OFFLINE}\Zn"
  TEXT+="\n"
  if [ "${CONFDONE}" = "true" ]; then
    TEXT+="\n\Z4> DSM ${PRODUCTVER} (${BUILDNUM}): ${MODEL}\Zn"
    TEXT+="\n"
    TEXT+="\n  Kernel | LKM: \Zb${KERNEL} (${KVER}) | ${LKM}\Zn"
    TEXT+="\n  Platform | DeviceTree: \Zb${PLATFORM} | ${DT}\Zn"
    TEXT+="\n  Arc Patch: \Zb${ARC_PATCH}\Zn"
    TEXT+="\n  Arc Backup: \Zb${ARC_BACKUP}\Zn"
    TEXT+="\n  Kernelload: \Zb${KERNELLOAD}\Zn"
    TEXT+="\n  Directboot: \Zb${DIRECTBOOT}\Zn"
    TEXT+="\n  eMMC Boot: \Zb${EMMCBOOT}\Zn"
    TEXT+="\n  Addons selected: \Zb${ADDONSINFO}\Zn"
  else
    TEXT+="\n  Config not completed!"
    TEXT+="\n"
  fi
  TEXT+="\n  Modules loaded: \Zb${MODULESINFO}\Zn"
  if [ "${CONFDONE}" = "true" ]; then
    [ -n "${USERCMDLINEINFO}" ] && TEXT+="\n  User Cmdline: \Zb${USERCMDLINEINFO}\Zn"
    TEXT+="\n  User Synoinfo: \Zb${USERSYNOINFO}\Zn"
  fi
  TEXT+="\n"
  TEXT+="\n\Z4> Settings\Zn"
  TEXT+="\n"
  if [[ "${REMAP}" = "acports" || "${REMAP}" = "maxports" ]]; then
    TEXT+="\n  SataPortMap | DiskIdxMap: \Zb${PORTMAP} | ${DISKMAP}\Zn"
  elif [ "${REMAP}" = "remap" ]; then
    TEXT+="\n  SataRemap: \Zb${PORTMAP}\Zn"
  elif [ "${REMAP}" = "ahci" ]; then
    TEXT+="\n  AhciRemap: \Zb${AHCIPORTMAP}\Zn"
  elif [ "${REMAP}" = "user" ]; then
    TEXT+="\n  PortMap: \ZbUser\Zn"
    [ -n "${PORTMAP}" ] && TEXT+="\n  SataPortmap: \Zb${PORTMAP}\Zn"
    [ -n "${DISKMAP}" ] && TEXT+="\n  DiskIdxMap: \Zb${DISKMAP}\Zn"
    [ -n "${PORTREMAP}" ] && TEXT+="\n  SataRemap: \Zb${PORTREMAP}\Zn"
    [ -n "${AHCIPORTREMAP}" ] && TEXT+="\n  AhciRemap: \Zb${AHCIPORTREMAP}\Zn"
  fi
  if [ "${DT}" = "false" ]; then
    TEXT+="\n  USB Mount: \Zb${USBMOUNT}\Zn"
  fi
  if [ "${PLATFORM}" = "epyc7003ntb" ]; then
    PASMODE="$(readConfigKey "pasmode" "${USER_CONFIG_FILE}")"
    TEXT+="\n  PAS Storage Mode: \Zb$( [ "${PASMODE}" = "nvme" ] && echo "NVMe only (dual pool)" || echo "classic (SATA/HBA)" )\Zn"
    TEXT+="\n  SSD Cache: \Zbnot supported\Zn"
  fi
  TEXT+="\n  Fan Control: \Zb${FANCONTROL}\Zn"
  TEXT+="\n"
  # Check for Controller // 104=RAID // 106=SATA // 107=SAS // 100=SCSI // c03=USB
  TEXT+="\n\Z4> Storage\Zn"
  TEXT+="\n"
  TEXT+="\n  Additional Controller: \Zb${EXTERNALCONTROLLER}\Zn"
  TEXT+="\n  Disks | Internal: \Zb${DRIVES} | ${HARDDRIVES}\Zn"
  TEXT+="\n"
  # Get Information for Sata Controller
  NUMPORTS=0
  if [ "$(lspci -d ::106 2>/dev/null | wc -l)" -gt 0 ]; then
    TEXT+="\n  SATA Controller:\n"
    for PCI in $(lspci -d ::106 | awk '{print $1}'); do
      NAME=$(lspci -s "${PCI}" | sed "s/\ .*://" | awk '{$1=""}1' | awk '{$1=$1};1')
      PCIID="$(getPciId "${PCI}")"
      [ -n "${PCIID}" ] && NAME="${NAME} [${PCIID}]"
      TEXT+="\Zb  ${NAME}\Zn\n  Ports: "
      PORTS=$(readlink -f /sys/class/scsi_host/* 2>/dev/null | grep "${PCI}" | awk -F'/' '{print $NF}' | sed 's/host//' | sort -n)
      for P in ${PORTS}; do
        if lsscsi -bS 2>/dev/null | awk '$3 != "0"' | grep -v - | grep -q "\[${P}:"; then
          if [ "$(cat /sys/class/scsi_host/host${P}/ahci_port_cmd)" = "0" ]; then
            TEXT+="\Z1\Zb$(printf "%02d" ${P})\Zn "
          else
            TEXT+="\Z2\Zb$(printf "%02d" ${P})\Zn "
            NUMPORTS="$((${NUMPORTS} + 1))"
          fi
        else
          TEXT+="\Zb$(printf "%02d" ${P})\Zn "
        fi
      done
      TEXT+="\n  Ports with color \Z1\Zbred\Zn as DUMMY, color \Z2\Zbgreen\Zn has a Disk connected.\n"
    done
  fi
  [ "$(lspci -d ::104 2>/dev/null | wc -l)" -gt 0 ] && TEXT+="\n  RAID Controller:\n"
  for PCI in $(lspci -d ::104 2>/dev/null | awk '{print $1}'); do
    NAME=$(lspci -s "${PCI}" 2>/dev/null | sed "s/\ .*://")
    PCIID="$(getPciId "${PCI}")"
    [ -n "${PCIID}" ] && NAME="${NAME} [${PCIID}]"
    PORT=$(readlink -f /sys/class/scsi_host/* 2>/dev/null | grep "${PCI}" | awk -F'/' '{print $NF}' | sed 's/host//' | sort -n)
    PORTNUM=$(lsscsi -bS 2>/dev/null | awk '$3 != "0"' | grep -v - | grep "\[${PORT}:" | wc -l)
    TEXT+="\Zb   ${NAME}\Zn\n   Disks: ${PORTNUM}\n"
    NUMPORTS=$((${NUMPORTS} + ${PORTNUM}))
  done
  [ "$(lspci -d ::107 2>/dev/null | wc -l)" -gt 0 ] && TEXT+="\n  HBA Controller:\n"
  for PCI in $(lspci -d ::107 2>/dev/null | awk '{print $1}'); do
    NAME=$(lspci -s "${PCI}" 2>/dev/null | sed "s/\ .*://")
    PCIID="$(getPciId "${PCI}")"
    [ -n "${PCIID}" ] && NAME="${NAME} [${PCIID}]"
    PORT=$(readlink -f /sys/class/scsi_host/* 2>/dev/null | grep "${PCI}" | awk -F'/' '{print $NF}' | sed 's/host//' | sort -n)
    PORTNUM=$(lsscsi -bS 2>/dev/null | awk '$3 != "0"' | grep -v - | grep "\[${PORT}:" | wc -l)
    TEXT+="\Zb   ${NAME}\Zn\n   Disks: ${PORTNUM}\n"
    NUMPORTS=$((${NUMPORTS} + ${PORTNUM}))
  done
  [ "$(lspci -d ::100 2>/dev/null | wc -l)" -gt 0 ] && TEXT+="\n  SCSI Controller:\n"
  for PCI in $(lspci -d ::100 2>/dev/null | awk '{print $1}'); do
    NAME=$(lspci -s "${PCI}" 2>/dev/null | sed "s/\ .*://")
    PCIID="$(getPciId "${PCI}")"
    [ -n "${PCIID}" ] && NAME="${NAME} [${PCIID}]"
    PORTNUM=$(readlink -f /sys/block/* 2>/dev/null | grep "${PCI}" | wc -l)
    [ "${PORTNUM}" -eq 0 ] && continue
    TEXT+="\Zb   ${NAME}\Zn\n   Disks: ${PORTNUM}\n"
    NUMPORTS=$((${NUMPORTS} + ${PORTNUM}))
  done
  [ "$(readlink -f /sys/class/scsi_host/* 2>/dev/null | grep usb | wc -l)" -gt 0 ] && TEXT+="\n  USB Controller:\n"
  for PCI in $(lspci -d ::c03 2>/dev/null | awk '{print $1}'); do
    NAME=$(lspci -s "${PCI}" 2>/dev/null | sed "s/\ .*://")
    PCIID="$(getPciId "${PCI}")"
    [ -n "${PCIID}" ] && NAME="${NAME} [${PCIID}]"
    PORT=$(readlink -f /sys/class/scsi_host/* 2>/dev/null | grep "${PCI}" | awk -F'/' '{print $NF}' | sed 's/host//' | sort -n)
    PORTNUM=$(lsscsi -bS 2>/dev/null | awk '$3 != "0"' | grep -v - | grep "\[${PORT}:" | wc -l)
    [ "${PORTNUM}" -eq 0 ] && continue
    TEXT+="\Zb   ${NAME}\Zn\n   Disks: ${PORTNUM}\n"
    NUMPORTS=$((${NUMPORTS} + ${PORTNUM}))
  done
  [ -n "$(find /sys/block -maxdepth 1 -name 'mmc*' 2>/dev/null)" ] && TEXT+="\n  MMC Controller:\n"
  for PCI in $(lspci -d ::805 2>/dev/null | awk '{print $1}'); do
    NAME=$(lspci -s "${PCI}" 2>/dev/null | sed "s/\ .*://")
    PCIID="$(getPciId "${PCI}")"
    [ -n "${PCIID}" ] && NAME="${NAME} [${PCIID}]"
    PORTNUM=$(readlink -f /sys/block/mmc* 2>/dev/null | grep "${PCI}" | wc -l)
    [ "${PORTNUM}" -eq 0 ] && continue
    TEXT+="\Zb   ${NAME}\Zn\n   Disks: ${PORTNUM}\n"
    NUMPORTS=$((${NUMPORTS} + ${PORTNUM}))
  done
  [ "$(lspci -d ::108 2>/dev/null | wc -l)" -gt 0 ] && TEXT+="\n  NVME Controller:\n"
  for PCI in $(lspci -d ::108 2>/dev/null | awk '{print $1}'); do
    NAME=$(lspci -s "${PCI}" 2>/dev/null | sed "s/\ .*://")
    PCIID="$(getPciId "${PCI}")"
    [ -n "${PCIID}" ] && NAME="${NAME} [${PCIID}]"
    PORT=$(readlink -f /sys/class/nvme/* 2>/dev/null | grep "${PCI}" | awk -F'/' '{print $NF}' | sed 's/nvme//' | sort -n)
    PORTNUM=$(lsscsi -bS 2>/dev/null | awk '$3 != "0"' | grep -v - | grep "\[N:${PORT}:" | wc -l)
    TEXT+="\Zb   ${NAME}\Zn\n   Disks: ${PORTNUM}\n"
    NUMPORTS=$((${NUMPORTS} + ${PORTNUM}))
  done
  if [ "$(lsblk -dpno KNAME,SUBSYSTEMS 2>/dev/null | grep 'vmbus:acpi' | wc -l)" -gt 0 ]; then
    TEXT+="\n  VMBUS Controller:\n"
    NAME="vmbus:acpi"
    PORTNUM="$(lsblk -dpno KNAME,SUBSYSTEMS 2>/dev/null | grep 'vmbus:acpi' | wc -l)"
    TEXT+="\Zb   ${NAME}\Zn\n   Disks: ${PORTNUM}\n"
    NUMPORTS=$((${NUMPORTS} + ${PORTNUM}))
  fi
  TEXT+="\n  Total Disks: \Zb${NUMPORTS}\Zn"
  if [ -n "${USERID}" ] && [ "${CONFDONE}" = "true" ]; then
    echo -e "${TEXT}" >"${TMP_PATH}/sysinfo.yml"
    while true; do
      dialog --backtitle "$(backtitle)" --colors --ok-label "Exit" --help-button --help-label "Show Cmdline" \
        --extra-button --extra-label "Upload" --title "Sysinfo" --msgbox "${TEXT}" 0 0
      RET=$?
      case ${RET} in
        2)
          getCMDline
          ;;
        3)
          uploadDiag
          ;;
        *)
          return 0
          break
          ;;
      esac
    done
  else
    while true; do
      dialog --backtitle "$(backtitle)" --colors --ok-label "Exit" --help-button --help-label "Show Cmdline" \
        --title "Sysinfo" --msgbox "${TEXT}" 0 0
      RET=$?
      case ${RET} in
        2)
          getCMDline
          ;;
        *)
          return 0
          break
          ;;
      esac
    done
  fi
  return
}

function getCMDline () {
  if [ -f "${PART1_PATH}/cmdline.yml" ]; then
    GETCMDLINE=$(cat "${PART1_PATH}/cmdline.yml")
    dialog --backtitle "$(backtitle)" --title "Sysinfo Cmdline" --msgbox "${GETCMDLINE}" 10 100
  else
    dialog --backtitle "$(backtitle)" --title "Sysinfo Cmdline" --msgbox "Cmdline File found!" 0 0
  fi
  return
}

function uploadDiag () {
  if [ -f "${TMP_PATH}/sysinfo.yml" ]; then
    ACCESS_TOKEN="$(genAccessToken)"
    curl -s -m 20 -X POST -F "file=@${TMP_PATH}/sysinfo.yml" "https://arc.auxxxilium.tech?sysinfo=${ACCESS_TOKEN}&userid=${USERID}" 2>/dev/null
    if [ $? -eq 0 ]; then
      dialog --backtitle "$(backtitle)" --title "Sysinfo Upload" --msgbox "Your Code: ${ACCESS_TOKEN}" 5 40
    else
      dialog --backtitle "$(backtitle)" --title "Sysinfo Upload" --msgbox "Failed to upload diag file!" 0 0
    fi
  else
    dialog --backtitle "$(backtitle)" --title "Sysinfo Upload" --msgbox "No Diag File found!" 0 0
  fi
  return
}

###############################################################################
# Shows Networkdiag to user
function networkdiag() {
  (
  ETHX="$(find /sys/class/net/ -mindepth 1 -maxdepth 1 -name 'eth*' -exec basename {} \; | sort -V)"
  for N in ${ETHX}; do
    echo
    DRIVER="$(basename "$(realpath "/sys/class/net/${N}/device/driver" 2>/dev/null)" 2>/dev/null)"
    echo -e "Interface: ${N} (${DRIVER})"
    if [ "$(cat "/sys/class/net/${N}/carrier" 2>/dev/null)" -eq 0 ]; then
      echo -e "Link: NOT CONNECTED"
      continue
    fi
    if [ -z "$(cat "/sys/class/net/${N}/carrier" 2>/dev/null)" ]; then
      echo -e "Link: DOWN"
      continue
    fi
    echo -e "Link: CONNECTED"
    addr="$(getIP "${N}")"
    netmask=$(ifconfig "${N}" | grep inet | grep 255 | awk '{print $4}' | cut -f2 -d':')
    echo -e "IP Address: ${addr}"
    echo -e "Netmask: ${netmask}"
    echo
    gateway=$(route -n | grep 'UG[ \t]' | awk '{print $2}' | head -n 1)
    echo -e "Gateway: ${gateway}"
    dnsserver=$(cat /etc/resolv.conf | grep nameserver | awk '{print $2}')
    echo -e "DNS Server:\n${dnsserver}"
    echo
    if [ "${ARC_OFFLINE}" = "true" ]; then
      echo -e "Offline Mode: ${ARC_OFFLINE}"
    else
      websites=("github.com" "auxxxilium.tech")
      for website in "${websites[@]}"; do
        if ping -I "${N}" -c 1 "${website}" &> /dev/null; then
          echo -e "Connection to ${website} is successful."
        else
          echo -e "Connection to ${website} failed."
        fi
      done
      echo
      ACCESS_TOKEN="$(genAccessToken)"
      USERIDAPI="$(curl --interface "${N}" -sL -m 10 "https://arc.auxxxilium.tech?hwid=${ACCESS_TOKEN}" 2>/dev/null)"
      if [[ $? -ne 0 || -z "${USERIDAPI}" ]]; then
        echo -e "Arc UserID API not reachable!"
      else
        echo -e "Arc UserID API reachable!"
      fi
      GITHUBAPI=$(curl --interface "${N}" -sL -m 10 "${API_URL}" | jq -r 'if type=="array" then .[].tag_name // empty else empty end' 2>/dev/null | grep -v "dev" | sort -rV | sed -n 1p 2>/dev/null)
      if [[ $? -ne 0 || -z "${GITHUBAPI}" ]]; then
        echo -e "Github API not reachable!"
      else
        echo -e "Github API reachable!"
      fi
      if [ "${CONFDONE}" = "true" ]; then
        SYNOAPI=$(curl --interface "${N}" -sL -m 10 "https://www.synology.com/api/support/findDownloadInfo?lang=en-us&product=${MODEL/+/%2B}&major=${PRODUCTVER%%.*}&minor=${PRODUCTVER##*.}" | jq -r '.info.system.detail[0].items[0].files[0].url' 2>/dev/null)
        if [[ $? -ne 0 || -z "${SYNOAPI}" ]]; then
          echo -e "Syno API not reachable!"
        else
          echo -e "Syno API reachable!"
        fi
      else
        echo -e "For Syno API Checks you need to configure Loader first!"
      fi
    fi
  done
  ) 2>&1 | dialog --backtitle "$(backtitle)" --colors --title "Networkdiag" \
    --programbox "Doing the some Diagnostics..." 50 120
  return
}

###############################################################################
# Shows Credits to user
function credits() {
  TEXT=""
  TEXT+="\n\Z4> Arc Loader:\Zn"
  TEXT+="\n  Github: \Zbhttps://github.com/AuxXxilium\Zn"
  TEXT+="\n  Web: \Zbhttps://auxxxilium.tech | https://xpenology.tech\Zn"
  TEXT+="\n  Wiki: \Zbhttps://xpenology.tech/wiki\Zn"
  TEXT+="\n  FAQ: \Zbhttps://xpenology.tech/faq\Zn"
  TEXT+="\n"
  TEXT+="\n\Z4>> Developer:\Zn"
  TEXT+="\n   Arc Loader: \ZbAuxXxilium / Fulcrum\Zn"
  TEXT+="\n   Arc Basesystem: \ZbVisionZ / AuxXxilium\Zn"
  TEXT+="\n"
  TEXT+="\n\Z4>> Based on:\Zn"
  TEXT+="\n   Redpill: \ZbTTG / Pocopico\Zn"
  TEXT+="\n   ARPL/RR: \Zbfbelavenuto / wjz304\Zn"
  TEXT+="\n   Others: \Zb007revad / PeterSuh-Q3 / more...\Zn"
  TEXT+="\n   DSM: \ZbSynology Inc.\Zn"
  TEXT+="\n"
  TEXT+="\n\Z4>> Note:\Zn"
  TEXT+="\n   DSM are licensed to Synology Inc."
  TEXT+="\n"
  TEXT+="\n   This Loader is FREE and it is forbidden"
  TEXT+="\n   to sell Arc or Parts of it."
  TEXT+="\n"
  TEXT+="\n   Commercial use is not permitted!"
  TEXT+="\n"
  dialog --backtitle "$(backtitle)" --colors --title "Credits" \
    --msgbox "${TEXT}" 0 0
  return
}

###############################################################################
# Static IP for Loader/DSM: per NIC, DHCP (the default) or a static address,
# kept by the NIC's MAC as network.<mac>. The loader takes it from dhcpcd, now
# or at its next start; DSM at its next start, from boot.sh's cmdline.
function staticIPMenu() {
  local N MACR IPR IP MASK GW DNS MODE NOW
  while true; do
    rm -f "${TMP_PATH}/opts"
    touch "${TMP_PATH}/opts"
    for N in $(find /sys/class/net/ -mindepth 1 -maxdepth 1 -name 'eth*' -exec basename {} \; 2>/dev/null | sort -V); do
      MACR="$(_netif_mac "${N}")"
      IPR="$(readConfigKey "network.${MACR}" "${USER_CONFIG_FILE}")"
      if [ -n "${IPR}" ]; then
        IFS='/' read -r IP MASK GW DNS <<<"${IPR}"
        MODE="static ${IP}/$(_mask_bits "${MASK:-24}")"
      else
        MODE="DHCP"
      fi
      NOW="$(getIP "${N}")"
      [ "$(cat "/sys/class/net/${N}/carrier" 2>/dev/null)" = "1" ] || NOW="no link"
      printf '"%s" "%s  %-22s now: %s"\n' "${N}" "${MACR}" "${MODE}" "${NOW:-no address}" >>"${TMP_PATH}/opts"
    done
    dialog --backtitle "$(backtitle)" --title "StaticIP for Loader/DSM" --colors \
      --menu "Each NIC asks for its address by DHCP unless it is given a static one,\nwhich the loader and DSM both use. Choose a NIC:" 0 0 0 \
      --file "${TMP_PATH}/opts" 2>"${TMP_PATH}/resp"
    [ $? -ne 0 ] && break
    N="$(cat "${TMP_PATH}/resp" 2>/dev/null)"
    [ -n "${N}" ] && staticIPNic "${N}"
  done
  IPCON="$(getIP)"
  return
}

# One NIC of staticIPMenu: DHCP or Static, the address, and when to apply it.
# 1 - ethN
function staticIPNic() {
  local N="${1}" MACR IPR IP MASK GW DNS MODE VALUE RET
  MACR="$(_netif_mac "${N}")"
  IPR="$(readConfigKey "network.${MACR}" "${USER_CONFIG_FILE}")"
  IFS='/' read -r IP MASK GW DNS <<<"${IPR}"
  [ -n "${IPR}" ] && MODE="static" || MODE="dhcp"

  dialog --backtitle "$(backtitle)" --title "${N} (${MACR})" --default-item "${MODE}" \
    --menu "Address of ${N}:" 0 0 0 \
    "dhcp" "DHCP: from the network" \
    "static" "Static: a fixed address" \
    2>"${TMP_PATH}/resp"
  [ $? -ne 0 ] && return
  MODE="$(cat "${TMP_PATH}/resp" 2>/dev/null)"

  VALUE=""
  if [ "${MODE}" = "static" ]; then
    MASK="${MASK:-255.255.255.0}"
    while true; do
      dialog --backtitle "$(backtitle)" --title "${N} (${MACR})" \
        --form "Static address. No DNS server: the gateway is asked." 11 60 4 \
        "Address" 1 1 "${IP}" 1 13 40 18 \
        "Netmask" 2 1 "${MASK}" 2 13 40 18 \
        "Gateway" 3 1 "${GW}" 3 13 40 18 \
        "DNS" 4 1 "${DNS}" 4 13 40 18 \
        2>"${TMP_PATH}/resp"
      [ $? -ne 0 ] && return
      IP="$(sed -n '1p' "${TMP_PATH}/resp" 2>/dev/null | tr -d ' ')"
      MASK="$(sed -n '2p' "${TMP_PATH}/resp" 2>/dev/null | tr -d ' ')"
      GW="$(sed -n '3p' "${TMP_PATH}/resp" 2>/dev/null | tr -d ' ')"
      DNS="$(sed -n '4p' "${TMP_PATH}/resp" 2>/dev/null | tr -d ' ')"
      VALUE="$(_static_value "${IP}" "${MASK}" "${GW}" "${DNS}")" && break
      dialog --backtitle "$(backtitle)" --title "${N} (${MACR})" --msgbox "${VALUE}" 0 0
    done
  elif [ -z "${IPR}" ]; then
    # DHCP already: nothing to change.
    return
  fi

  dialog --backtitle "$(backtitle)" --title "${N} (${MACR})" \
    --menu "$([ -n "${VALUE}" ] && echo "${N} to ${VALUE%%/*}" || echo "${N} back to DHCP"):" 0 0 0 \
    "now" "Apply now: the loader at once, DSM at its next start" \
    "reboot" "Apply after reboot: the loader and DSM at their next start" \
    2>"${TMP_PATH}/resp"
  [ $? -ne 0 ] && return
  RET="$(cat "${TMP_PATH}/resp" 2>/dev/null)"

  if [ -n "${VALUE}" ]; then
    writeConfigKey "network.${MACR}" "${VALUE}" "${USER_CONFIG_FILE}"
  else
    deleteConfigKey "network.${MACR}" "${USER_CONFIG_FILE}"
  fi
  # No resetBuildstatus: boot.sh writes the addresses to the cmdline on every
  # boot, so DSM takes a new one at its next start without a rebuild.

  if [ "${RET}" = "now" ]; then
    dialog --backtitle "$(backtitle)" --title "${N} (${MACR})" \
      --infobox "Applying..." 3 30
    _static_dhcpcd >/dev/null
    _dhcpcd_reload "${N}"
    sleep 3
    dialog --backtitle "$(backtitle)" --title "${N} (${MACR})" \
      --msgbox "${N} now: $(getIP "${N}" | grep . || echo "no address yet")\nDSM uses it from its next start." 0 0
  else
    dialog --backtitle "$(backtitle)" --title "${N} (${MACR})" \
      --msgbox "Saved. The loader and DSM use it from their next start." 0 0
  fi
}

###############################################################################
# allow downgrade dsm version
function downgradeMenu() {
  TEXT=""
  TEXT+="This feature will allow you to downgrade the installation by removing the VERSION file from the first partition of all disks.\n"
  TEXT+="Please insert all disks before continuing.\n"
  TEXT+="Warning:\nThis operation is irreversible. Please backup important data. Do you want to continue?"
  dialog --backtitle "$(backtitle)" --title "Allow Downgrade" \
      --yesno "${TEXT}" 0 0
  [ $? -ne 0 ] && return 1
  DSMROOTS="$(findDSMRoot)"
  if [ -z "${DSMROOTS}" ]; then
    dialog --backtitle "$(backtitle)" --title "Allow Downgrade" \
      --msgbox "No DSM system partition(md0) found!\nPlease insert all disks before continuing." 0 0
    return
  fi
  (
    mkdir -p "${TMP_PATH}/mdX"
    for I in ${DSMROOTS}; do
      T="$(blkid -o value -s TYPE "${I}" 2>/dev/null | sed 's/linux_raid_member/ext4/')"
      mount -t "${T:-ext4}" "${I}" "${TMP_PATH}/mdX"
      [ $? -ne 0 ] && continue
      [ -f "${TMP_PATH}/mdX/etc/VERSION" ] && rm -f "${TMP_PATH}/mdX/etc/VERSION" >/dev/null
      [ -f "${TMP_PATH}/mdX/etc.defaults/VERSION" ] && rm -f "${TMP_PATH}/mdX/etc.defaults/VERSION" >/dev/null
      sync
      umount "${TMP_PATH}/mdX"
    done
    rmdir "${TMP_PATH}/mdX" 2>/dev/null
  ) 2>&1 | dialog --backtitle "$(backtitle)" --title "Allow Downgrade" \
    --progressbox "Removing Version lock..." 20 70
  dialog --backtitle "$(backtitle)" --title "Allow Downgrade"  \
    --msgbox "Allow Downgrade Settings completed." 0 0
  resetBuild
  return
}

###############################################################################
# Reset DSM password
function resetPassword() {
  DSMROOTS="$(findDSMRoot)"
  if [ -z "${DSMROOTS}" ]; then
    dialog --backtitle "$(backtitle)" --title "Reset Password" \
      --msgbox "No DSM system partition(md0) found!\nPlease insert all disks before continuing." 0 0
    return
  fi
  rm -f "${TMP_PATH}/menu" >/dev/null
  mkdir -p "${TMP_PATH}/mdX"
  for I in ${DSMROOTS}; do
    T="$(blkid -o value -s TYPE "${I}" 2>/dev/null | sed 's/linux_raid_member/ext4/')"
    mount -t "${T:-ext4}" "${I}" "${TMP_PATH}/mdX"
    [ $? -ne 0 ] && continue
    if [ -f "${TMP_PATH}/mdX/etc/shadow" ]; then
      # Field 8 (expire) is 1 for a user DSM has disabled.
      while IFS=':' read -r U P _ _ _ _ _ X _; do
        [ -z "${U}" ] && continue
        [ "${P}" = "*" ] || [ "${P}" = "!!" ] && continue
        [ "${X}" = "1" ] && E="disabled" || E="        "
        grep -q "status=on" "${TMP_PATH}/mdX/usr/syno/etc/packages/SecureSignIn/preference/${U}/method.config" 2>/dev/null
        [ $? -eq 0 ] && S="SecureSignIn" || S="            "
        printf "\"%-36s %-10s %-14s\"\n" "${U}" "${E}" "${S}" >>"${TMP_PATH}/menu"
      done <"${TMP_PATH}/mdX/etc/shadow"
    fi
    # Unmounted before the loop can end: the rm -rf below would otherwise
    # delete the DSM system partition through the mount point.
    umount "${TMP_PATH}/mdX"
    [ -f "${TMP_PATH}/menu" ] && break
  done
  rmdir "${TMP_PATH}/mdX" 2>/dev/null
  if [ ! -f "${TMP_PATH}/menu" ]; then
    dialog --backtitle "$(backtitle)" --title "Reset Password" \
      --msgbox "All existing users have been disabled. Please try adding new user." 0 0
    return 1
  fi
  dialog --backtitle "$(backtitle)" --title "Reset Password" \
    --no-items --menu  "Choose a User" 0 0 0 --file "${TMP_PATH}/menu" \
    2>"${TMP_PATH}/resp"
  [ $? -ne 0 ] && return 1
  M_USER="$(cat "${TMP_PATH}/resp" 2>/dev/null | awk '{print $1}')"
  [ -z "${M_USER}" ] && return 1
  while true; do
    dialog --backtitle "$(backtitle)" --title "Reset Password" \
      --inputbox "Type a new password for user ${M_USER}" 0 70 \
    2>"${TMP_PATH}/resp"
    [ $? -ne 0 ] && return 1
    STRPASSWD="$(cat "${TMP_PATH}/resp")"
    [ -n "${STRPASSWD}" ] && break
    dialog --backtitle "$(backtitle)" --title "Reset Password" \
      --msgbox "Invalid password" 0 0
  done
  # On stdin, not as an argument: a password starting with "-" would be
  # read as an option, and /proc would show it. openssl salts it itself.
  NEWPASSWD="$(printf '%s\n' "${STRPASSWD}" | openssl passwd -6 -stdin 2>/dev/null)"
  case "${NEWPASSWD}" in
  '$6$'*) ;;
  *)
    dialog --backtitle "$(backtitle)" --title "Reset Password" \
      --msgbox "Could not hash the new password." 0 0
    return 1
    ;;
  esac
  rm -f "${TMP_PATH}/isOk"
  (
    mkdir -p "${TMP_PATH}/mdX"
    for I in ${DSMROOTS}; do
      T="$(blkid -o value -s TYPE "${I}" 2>/dev/null | sed 's/linux_raid_member/ext4/')"
      mount -t "${T:-ext4}" "${I}" "${TMP_PATH}/mdX"
      [ $? -ne 0 ] && continue
      # The user's password, and field 8 (expire) cleared to enable it. awk
      # compares the name as a string, which sed would read as a regex.
      # cat > keeps the file's owner and mode.
      if [ -f "${TMP_PATH}/mdX/etc/shadow" ] &&
        awk -F ':' -v OFS=':' -v u="${M_USER}" -v p="${NEWPASSWD}" \
          '$1 == u { $2 = p; $8 = ""; n++ } { print } END { exit n ? 0 : 1 }' \
          "${TMP_PATH}/mdX/etc/shadow" >"${TMP_PATH}/shadow.new" &&
        cat "${TMP_PATH}/shadow.new" >"${TMP_PATH}/mdX/etc/shadow"; then
        sed -i "s|status=on|status=off|g" "${TMP_PATH}/mdX/usr/syno/etc/packages/SecureSignIn/preference/${M_USER}/method.config" 2>/dev/null
        sed -i "s|^list=.*$|list=|; s|^type=.*$|type=none|" "${TMP_PATH}/mdX/usr/syno/etc/packages/SecureSignIn/secure_signin.conf" 2>/dev/null

        mkdir -p "${TMP_PATH}/mdX/usr/arc/once.d"
        {
          echo "#!/usr/bin/env bash"
          echo "synowebapi -s --exec api=SYNO.Core.OTP.EnforcePolicy method=set version=1 enable_otp_enforcement=false otp_enforce_option='\"none\"'"
          echo "synowebapi -s --exec api=SYNO.SecureSignIn.AMFA.Policy method=set version=1 type='\"none\"'"
          echo "synowebapi -s --exec api=SYNO.Core.SmartBlock method=set version=1 enabled=false untrust_try=5 untrust_minute=1 untrust_lock=30 trust_try=10 trust_minute=1 trust_lock=30"
          echo "synowebapi -s --exec api=SYNO.SecureSignIn.Method.Admin method=reset version=1 account='\"${M_USER}\"' keep_amfa_settings=true"
        } >"${TMP_PATH}/mdX/usr/arc/once.d/resetPassword.sh"
        sync
        echo "true" >"${TMP_PATH}/isOk"
      else
        echo "${I}: user ${M_USER} not updated"
      fi
      rm -f "${TMP_PATH}/shadow.new"
      umount "${TMP_PATH}/mdX"
    done
    rmdir "${TMP_PATH}/mdX" 2>/dev/null
  ) 2>&1 | dialog --backtitle "$(backtitle)" --title "Reset Password" \
    --progressbox "Resetting ..." 20 100
  if [ -f "${TMP_PATH}/isOk" ]; then
    MSG="Reset password for user ${M_USER} completed."
  else
    MSG="Reset password for user ${M_USER} failed."
  fi
  rm -f "${TMP_PATH}/isOk"
  dialog --title "Reset Password" \
    --msgbox "${MSG}" 0 0
  resetBuildstatus
  return
}

###############################################################################
# Add new DSM user
function addNewDSMUser() {
  DSMROOTS="$(findDSMRoot)"
  if [ -z "${DSMROOTS}" ]; then
    dialog --backtitle "$(backtitle)" --title "Add DSM User" \
      --msgbox "No DSM system partition(md0) found!\nPlease insert all disks before continuing." 0 0
    return
  fi
  # Empty fields: prefilled, OK alone made an administrator "user" with
  # the password "passwd".
  MSG="Add to administrators group by default"
  dialog --backtitle "$(backtitle)" --title "Add DSM User" \
    --form "${MSG}" 8 60 3 "username:" 1 1 "" 1 10 50 0 "password:" 2 1 "" 2 10 50 0 \
    2>"${TMP_PATH}/resp"
  [ $? -ne 0 ] && return 1
  M_USER="$(sed -n '1p' "${TMP_PATH}/resp" 2>/dev/null)"
  M_PASSWD="$(sed -n '2p' "${TMP_PATH}/resp" 2>/dev/null)"
  # A name synouser would take as an option, or one with a space or a ":"
  # (the shadow file's separator), is no DSM user name.
  case "${M_USER}" in
  "" | -* | *[[:space:]:]*)
    dialog --backtitle "$(backtitle)" --title "Add DSM User" \
      --msgbox "Invalid user name" 0 0
    return 1
    ;;
  esac
  if [ -z "${M_PASSWD}" ]; then
    dialog --backtitle "$(backtitle)" --title "Add DSM User" \
      --msgbox "Invalid password" 0 0
    return 1
  fi
  # Quoted for the bash that runs the script in DSM, so a space, a quote
  # or a $ in either reaches synouser as typed.
  Q_USER="$(printf '%q' "${M_USER}")"
  Q_PASSWD="$(printf '%q' "${M_PASSWD}")"
  rm -f "${TMP_PATH}/isOk"
  (
    mkdir -p "${TMP_PATH}/mdX"
    for I in ${DSMROOTS}; do
      T="$(blkid -o value -s TYPE "${I}" 2>/dev/null | sed 's/linux_raid_member/ext4/')"
      mount -t "${T:-ext4}" "${I}" "${TMP_PATH}/mdX"
      [ $? -ne 0 ] && continue
      mkdir -p "${TMP_PATH}/mdX/usr/arc/once.d"
      # It holds the password until DSM has run it, so root's alone. Full
      # name and mail are left empty, for DSM's user settings.
      (
        umask 077
        {
          echo "#!/usr/bin/env bash"
          echo "if synouser --enum local | grep -Fqx -- ${Q_USER}; then"
          echo "  synouser --setpw ${Q_USER} ${Q_PASSWD}"
          echo "else"
          echo "  synouser --add ${Q_USER} ${Q_PASSWD} '' 0 '' 1"
          echo "fi"
          echo "synogroup --memberadd administrators ${Q_USER}"
        } >"${TMP_PATH}/mdX/usr/arc/once.d/addNewDSMUser.sh"
      )
      chmod 700 "${TMP_PATH}/mdX/usr/arc/once.d/addNewDSMUser.sh"
      sync
      echo "true" >"${TMP_PATH}/isOk"
      umount "${TMP_PATH}/mdX"
    done
    # rmdir, not rm -rf: a mount that did not come off is left alone.
    rmdir "${TMP_PATH}/mdX" 2>/dev/null
  ) 2>&1 | dialog --backtitle "$(backtitle)" --title "Add DSM User" \
    --progressbox "Adding ..." 20 100
  [ "$(cat "${TMP_PATH}/isOk" 2>/dev/null)" = "true" ] && MSG="Add DSM User successful." || MSG="Add DSM User failed."
  rm -f "${TMP_PATH}/isOk"
  dialog --backtitle "$(backtitle)" --title "Add DSM User" \
    --msgbox "${MSG}" 0 0
  resetBuildstatus
  return
}

###############################################################################
# Change Arc Loader Password
function loaderPassword() {
  local USERNAME="${1:-root}"
  local STRPASSWD="${2}"
  local SHOW_DIALOG="${3:-true}"

  # Interactive mode: ask via dialog if no password provided
  if [ "${SHOW_DIALOG}" = "true" ] && [ -z "${STRPASSWD}" ]; then
    dialog --backtitle "$(backtitle)" --title "Loader Password" \
      --inputbox "New password: (Empty value 'arc')" 0 70 \
      2>"${TMP_PATH}/resp"
    [ $? -ne 0 ] && return 1
    STRPASSWD="$(cat "${TMP_PATH}/resp")"
  fi

  # Generate encrypted password
  local NEWPASSWD
  NEWPASSWD="$(openssl passwd -6 -salt "$(openssl rand -hex 8)" "${STRPASSWD:-arc}")"

  # Update /etc/shadow
  cp -p /etc/shadow /etc/shadow- 2>/dev/null || return 1
  sed -i "s|^${USERNAME}:[^:]*|${USERNAME}:${NEWPASSWD}|" /etc/shadow || return 1

  # Update initrd
  local RDXZ_PATH="${TMP_PATH}/rdxz_tmp"
  rm -rf "${RDXZ_PATH}"
  mkdir -p "${RDXZ_PATH}"

  if [ -f "${ARC_RAMDISK_USER_FILE}" ]; then
    local INITRD_FORMAT
    INITRD_FORMAT="$(ramdiskFormat "${ARC_RAMDISK_USER_FILE}")"
    (
      cd "${RDXZ_PATH}" || exit 1
      case "${INITRD_FORMAT}" in
      *'x-cpio'*) cpio -idm <"${ARC_RAMDISK_USER_FILE}" ;;
      *'x-xz'*) xz -dc "${ARC_RAMDISK_USER_FILE}" | cpio -idm ;;
      *'x-lz4'*) lz4 -dc "${ARC_RAMDISK_USER_FILE}" | cpio -idm ;;
      *'x-lzma'*) lzma -dc "${ARC_RAMDISK_USER_FILE}" | cpio -idm ;;
      *'x-bzip2'*) bzip2 -dc "${ARC_RAMDISK_USER_FILE}" | cpio -idm ;;
      *'gzip'*) gzip -dc "${ARC_RAMDISK_USER_FILE}" | cpio -idm ;;
      *'zstd'*) zstd -dc "${ARC_RAMDISK_USER_FILE}" | cpio -idm ;;
      *) ;;
      esac
    ) >/dev/null 2>&1 || true
  else
    local INITRD_FORMAT="application/zstd"
  fi

  if [ "${STRPASSWD:-arc}" = "arc" ]; then
    rm -f ${RDXZ_PATH}/etc/shadow* 2>/dev/null
  else
    mkdir -p "${RDXZ_PATH}/etc"
    cp -p /etc/shadow* ${RDXZ_PATH}/etc && chown root:root ${RDXZ_PATH}/etc/shadow* && chmod 600 ${RDXZ_PATH}/etc/shadow*
  fi

  if [ -n "$(ls -A "${RDXZ_PATH}" 2>/dev/null)" ] && [ -n "$(ls -A "${RDXZ_PATH}/etc" 2>/dev/null)" ]; then
    if [ "${SHOW_DIALOG}" = "true" ]; then
      (
        cd "${RDXZ_PATH}" || exit 1
        case "${INITRD_FORMAT}" in
        *'x-cpio'*) find . 2>/dev/null | cpio -o -H newc -R root:root >"${ARC_RAMDISK_USER_FILE}" ;;
        *'x-xz'*) find . 2>/dev/null | cpio -o -H newc -R root:root | xz -9 -C crc32 -c - >"${ARC_RAMDISK_USER_FILE}" ;;
        *'x-lz4'*) find . 2>/dev/null | cpio -o -H newc -R root:root | lz4 -9 -l -c - >"${ARC_RAMDISK_USER_FILE}" ;;
        *'x-lzma'*) find . 2>/dev/null | cpio -o -H newc -R root:root | lzma -9 -c - >"${ARC_RAMDISK_USER_FILE}" ;;
        *'x-bzip2'*) find . 2>/dev/null | cpio -o -H newc -R root:root | bzip2 -9 -c - >"${ARC_RAMDISK_USER_FILE}" ;;
        *'gzip'*) find . 2>/dev/null | cpio -o -H newc -R root:root | gzip -9 -c - >"${ARC_RAMDISK_USER_FILE}" ;;
        *'zstd'*) find . 2>/dev/null | cpio -o -H newc -R root:root | zstd -19 -T0 -f -c - >"${ARC_RAMDISK_USER_FILE}" ;;
        *) ;;
        esac
      ) 2>&1 | dialog --backtitle "$(backtitle)" --title "Loader Password" \
        --progressbox "Changing Loader password..." 30 100
    else
      (
        cd "${RDXZ_PATH}" || exit 1
        case "${INITRD_FORMAT}" in
        *'x-cpio'*) find . 2>/dev/null | cpio -o -H newc -R root:root >"${ARC_RAMDISK_USER_FILE}" ;;
        *'x-xz'*) find . 2>/dev/null | cpio -o -H newc -R root:root | xz -9 -C crc32 -c - >"${ARC_RAMDISK_USER_FILE}" ;;
        *'x-lz4'*) find . 2>/dev/null | cpio -o -H newc -R root:root | lz4 -9 -l -c - >"${ARC_RAMDISK_USER_FILE}" ;;
        *'x-lzma'*) find . 2>/dev/null | cpio -o -H newc -R root:root | lzma -9 -c - >"${ARC_RAMDISK_USER_FILE}" ;;
        *'x-bzip2'*) find . 2>/dev/null | cpio -o -H newc -R root:root | bzip2 -9 -c - >"${ARC_RAMDISK_USER_FILE}" ;;
        *'gzip'*) find . 2>/dev/null | cpio -o -H newc -R root:root | gzip -9 -c - >"${ARC_RAMDISK_USER_FILE}" ;;
        *'zstd'*) find . 2>/dev/null | cpio -o -H newc -R root:root | zstd -19 -T0 -f -c - >"${ARC_RAMDISK_USER_FILE}" ;;
        *) ;;
        esac
      ) >/dev/null 2>&1
    fi
  else
    rm -f "${ARC_RAMDISK_USER_FILE}"
  fi

  rm -rf "${RDXZ_PATH}"

  # Show completion message
  if [ "${SHOW_DIALOG}" = "true" ]; then
    [ "${STRPASSWD:-arc}" = "arc" ] && MSG="Loader Password for ${USERNAME} restored." || MSG="Loader Password for ${USERNAME} changed."
    dialog --backtitle "$(backtitle)" --title "Loader Password" \
      --msgbox "${MSG}" 0 0
  else
    [ "${STRPASSWD:-arc}" = "arc" ] && echo "Password for ${USERNAME} restored." || echo "Password for ${USERNAME} changed successfully."
  fi

  return 0
}

###############################################################################
# Change Arc Loader Ports
function loaderPorts() {
  MSG="Modify Ports (0-65535) (Leave empty for default):"
  # arc.conf stores the port as HTTP_PORT, so sourcing the file and reading
  # HTTPPORT always missed it and both values fell back to 7080: the form
  # offered 7080 whatever was configured, and a change back to 7080 from
  # another port compared equal and skipped the restart. Read the key the
  # same way consts.sh and the init script do, and do not source a file the
  # user can edit.
  local HTTPOLD
  HTTPOLD="$(grep -i '^HTTP_PORT=' /etc/arc.conf 2>/dev/null | cut -d'=' -f2)"
  HTTPOLD="${HTTPOLD:-7080}"
  # Remember the running port, arc.conf gets rewritten below
  local HTTP="${HTTPOLD}"
  while true; do
    dialog --backtitle "$(backtitle)" --title "Loader Ports" \
      --form "${MSG}" 9 70 1 "HTTP" 1 1 "${HTTP}" 1 10 55 0 \
      2>"${TMP_PATH}/resp"
    RET=$?
    case ${RET} in
    0)
      HTTP="$(sed -n '1p' "${TMP_PATH}/resp" 2>/dev/null)"
      EP=""
      check_port "${HTTP}" || EP="${EP} ${HTTP}"
      if [ -n "${EP}" ]; then
        dialog --backtitle "$(backtitle)" --title "Loader Ports" \
          --yesno "Invalid ${EP} Port, retry?" 0 0
        [ $? -eq 0 ] && continue || break
      fi
      rm -f "/etc/arc.conf"
      [ "${HTTP:-7080}" != "7080" ] && echo "HTTP_PORT=${HTTP}" >>"/etc/arc.conf"
      RDXZ_PATH="${TMP_PATH}/rdxz_tmp"
      rm -rf "${RDXZ_PATH}"
      mkdir -p "${RDXZ_PATH}"
      if [ -f "${ARC_RAMDISK_USER_FILE}" ]; then
        INITRD_FORMAT=$(ramdiskFormat "${ARC_RAMDISK_USER_FILE}")
        (
          cd "${RDXZ_PATH}"
          case "${INITRD_FORMAT}" in
          *'x-cpio'*) cpio -idm <"${ARC_RAMDISK_USER_FILE}" ;;
          *'x-xz'*) xz -dc "${ARC_RAMDISK_USER_FILE}" | cpio -idm ;;
          *'x-lz4'*) lz4 -dc "${ARC_RAMDISK_USER_FILE}" | cpio -idm ;;
          *'x-lzma'*) lzma -dc "${ARC_RAMDISK_USER_FILE}" | cpio -idm ;;
          *'x-bzip2'*) bzip2 -dc "${ARC_RAMDISK_USER_FILE}" | cpio -idm ;;
          *'gzip'*) gzip -dc "${ARC_RAMDISK_USER_FILE}" | cpio -idm ;;
          *'zstd'*) zstd -dc "${ARC_RAMDISK_USER_FILE}" | cpio -idm ;;
          *) ;;
          esac
        ) >/dev/null 2>&1 || true
      else
        INITRD_FORMAT="application/zstd"
      fi
      if [ ! -f "/etc/arc.conf" ]; then
        rm -f "${RDXZ_PATH}/etc/arc.conf" 2>/dev/null
      else
        mkdir -p "${RDXZ_PATH}/etc"
        cp -p /etc/arc.conf ${RDXZ_PATH}/etc
      fi
      if [ -n "$(ls -A "${RDXZ_PATH}" 2>/dev/null)" ] && [ -n "$(ls -A "${RDXZ_PATH}/etc" 2>/dev/null)" ]; then
        (
          cd "${RDXZ_PATH}" || exit 1
          case "${INITRD_FORMAT}" in
          *'x-cpio'*) find . 2>/dev/null | cpio -o -H newc -R root:root >"${ARC_RAMDISK_USER_FILE}" ;;
          *'x-xz'*) find . 2>/dev/null | cpio -o -H newc -R root:root | xz -9 -C crc32 -c - >"${ARC_RAMDISK_USER_FILE}" ;;
          *'x-lz4'*) find . 2>/dev/null | cpio -o -H newc -R root:root | lz4 -9 -l -c - >"${ARC_RAMDISK_USER_FILE}" ;;
          *'x-lzma'*) find . 2>/dev/null | cpio -o -H newc -R root:root | lzma -9 -c - >"${ARC_RAMDISK_USER_FILE}" ;;
          *'x-bzip2'*) find . 2>/dev/null | cpio -o -H newc -R root:root | bzip2 -9 -c - >"${ARC_RAMDISK_USER_FILE}" ;;
          *'gzip'*) find . 2>/dev/null | cpio -o -H newc -R root:root | gzip -9 -c - >"${ARC_RAMDISK_USER_FILE}" ;;
          *'zstd'*) find . 2>/dev/null | cpio -o -H newc -R root:root | zstd -19 -T0 -f -c - >"${ARC_RAMDISK_USER_FILE}" ;;
          *) ;;
          esac
        ) 2>&1 | dialog --backtitle "$(backtitle)" --title "Loader Ports" \
          --progressbox "Changing Ports..." 30 100
      else
        rm -f "${ARC_RAMDISK_USER_FILE}"
      fi
      rm -rf "${RDXZ_PATH}"
      [ ! -f "/etc/arc.conf" ] && MSG="HTTP Port restored." || MSG="HTTP Port changed."
      dialog --backtitle "$(backtitle)" --title "Loader Ports" \
        --msgbox "${MSG}" 0 0
      if [ ! "${HTTP:-7080}" = "${HTTPOLD}" ]; then
        /etc/init.d/S90lighttpd restart
      fi
      break
      ;;
    *)
      break
      ;;
    esac
  done
  return
}

###############################################################################
# Force enable Telnet&SSH of DSM system
function forceEnableDSMTelnetSSH() {
  DSMROOTS="$(findDSMRoot)"
  if [ -z "${DSMROOTS}" ]; then
    dialog --backtitle "$(backtitle)" --title "Force DSM SSH" \
      --msgbox "No DSM system partition(md0) found!\nPlease insert all disks before continuing." 0 0
    return
  fi
  rm -f "${TMP_PATH}/isOk"
  (
    mkdir -p "${TMP_PATH}/mdX"
    for I in ${DSMROOTS}; do
      T="$(blkid -o value -s TYPE "${I}" 2>/dev/null | sed 's/linux_raid_member/ext4/')"
      mount -t "${T:-ext4}" "${I}" "${TMP_PATH}/mdX"
      [ $? -ne 0 ] && continue
      mkdir -p "${TMP_PATH}/mdX/usr/arc/once.d"
      {
        echo "#!/usr/bin/env bash"
        echo "systemctl restart inetd"
        echo "synowebapi -s --exec api=SYNO.Core.Terminal method=set version=3 enable_telnet=true enable_ssh=true ssh_port=22 forbid_console=false"
      } >"${TMP_PATH}/mdX/usr/arc/once.d/enableTelnetSSH.sh"
      sync
      echo "true" >"${TMP_PATH}/isOk"
      umount "${TMP_PATH}/mdX"
    done
    rmdir "${TMP_PATH}/mdX" 2>/dev/null
  ) 2>&1 | dialog --backtitle "$(backtitle)" --title "Force DSM SSH" \
    --progressbox "Enabling ..." 20 100
  [ -f "${TMP_PATH}/isOk" ] &&
    MSG="Force enable Telnet&SSH of DSM system completed." ||
    MSG="Force enable Telnet&SSH of DSM system failed."
  dialog --backtitle "$(backtitle)" --title "Force DSM SSH" \
    --msgbox "${MSG}" 0 0
  return
}

###############################################################################
# Removing the blocked ip database
function removeBlockIPDB {
  MSG=""
  MSG+="This feature will removing the blocked ip database from the first partition of all disks.\n"
  MSG+="Warning:\nThis operation is irreversible. Please backup important data. Do you want to continue?"
  dialog --backtitle "$(backtitle)" --title "Remove Blocked IP Database" \
    --yesno "${MSG}" 0 0
  [ $? -ne 0 ] && return 1
  DSMROOTS="$(findDSMRoot)"
  if [ -z "${DSMROOTS}" ]; then
    dialog --backtitle "$(backtitle)" --title "Remove Blocked IP Database" \
      --msgbox "No DSM system partition(md0) found!\nPlease insert all disks before continuing." 0 0
    return
  fi
  rm -f "${TMP_PATH}/isOk"
  (
    mkdir -p "${TMP_PATH}/mdX"
    for I in ${DSMROOTS}; do
      T="$(blkid -o value -s TYPE "${I}" 2>/dev/null | sed 's/linux_raid_member/ext4/')"
      mount -t "${T:-ext4}" "${I}" "${TMP_PATH}/mdX"
      [ $? -ne 0 ] && continue
      rm -f "${TMP_PATH}/mdX/etc/synoautoblock.db"
      sync
      echo "true" >"${TMP_PATH}/isOk"
      umount "${TMP_PATH}/mdX"
    done
    rmdir "${TMP_PATH}/mdX" 2>/dev/null
  ) 2>&1 | dialog --backtitle "$(backtitle)" --title "Remove Blocked IP Database" \
    --progressbox "Removing ..." 20 100
  [ -f "${TMP_PATH}/isOk" ] &&
    MSG="Removing the blocked ip database completed." ||
    MSG="Removing the blocked ip database failed."
  dialog --backtitle "$(backtitle)" --title "Remove Blocked IP Database" \
    --msgbox "${MSG}" 0 0
  return
}

###############################################################################
# Disable all scheduled tasks of DSM
function disablescheduledTasks {
  DSMROOTS="$(findDSMRoot)"
  if [ -z "${DSMROOTS}" ]; then
    dialog --backtitle "$(backtitle)" --title "Scheduled Tasks" \
      --msgbox "No DSM system partition(md0) found!\nPlease insert all disks before continuing." 0 0
    return
  fi
  (
    mkdir -p "${TMP_PATH}/mdX"
    for I in ${DSMROOTS}; do
      T="$(blkid -o value -s TYPE "${I}" 2>/dev/null | sed 's/linux_raid_member/ext4/')"
      mount -t "${T:-ext4}" "${I}" "${TMP_PATH}/mdX"
      [ $? -ne 0 ] && continue
      if [ -f "${TMP_PATH}/mdX/usr/syno/etc/esynoscheduler/esynoscheduler.db" ]; then
        echo "UPDATE task SET enable = 0;" | sqlite3 "${TMP_PATH}/mdX/usr/syno/etc/esynoscheduler/esynoscheduler.db"
        sync
        echo "true" > "${TMP_PATH}/isOk"
      fi
      umount "${TMP_PATH}/mdX"
    done
    rmdir "${TMP_PATH}/mdX" 2>/dev/null
  ) 2>&1 | dialog --backtitle "$(backtitle)" --title "Scheduled Tasks" \
    --progressbox "Modifying..." 20 100
  if [ "$(cat ${TMP_PATH}/isOk 2>/dev/null)" = "true" ]; then
    MSG="Disable all scheduled tasks successful."
  else
    MSG="Disable all scheduled tasks failed."
  fi
  dialog --backtitle "$(backtitle)" --title "Scheduled Tasks" \
    --msgbox "${MSG}" 0 0
  resetBuildstatus
  return
}

###############################################################################
# modify bootipwaittime
function bootipwaittime() {
  ITEMS="$(echo -e "0 \n5 \n10 \n20 \n30 \n60 \n")"
  dialog --backtitle "$(backtitle)" --colors --title "Boot IP Waittime" \
    --default-item "${BOOTIPWAIT}" --no-items --menu "Choose Waittime(seconds)\nto get an IP" 0 0 0 ${ITEMS} \
    2>"${TMP_PATH}/resp"
  resp="$(cat "${TMP_PATH}/resp" 2>/dev/null)"
  [ -z "${resp}" ] && return 1
  BOOTIPWAIT=${resp}
  writeConfigKey "bootipwait" "${BOOTIPWAIT}" "${USER_CONFIG_FILE}"
  return
}


###############################################################################
# is an MBR extended partition, e.g. DSM's p3 holding its data in p5?
# Read from the disk's own MBR, not lsblk's PARTTYPE, which is empty
# without udev data: partition numbers 1-4 are the primary entries, and
# types 05, 0f and 85 are extended.
function isExtendedPart() {
  local NAME="${1##*/}" DISK N SIG TYPE
  [ -f "/sys/class/block/${NAME}/partition" ] || return 1
  N="$(cat "/sys/class/block/${NAME}/partition" 2>/dev/null)"
  [[ "${N}" =~ ^[1-4]$ ]] || return 1
  DISK="$(basename "$(readlink -f "/sys/class/block/${NAME}/..")")"
  SIG="$(dd if="/dev/${DISK}" bs=1 skip=510 count=2 2>/dev/null | od -An -tx1 | tr -d '[:space:]')"
  [ "${SIG}" = "55aa" ] || return 1
  TYPE="$(dd if="/dev/${DISK}" bs=1 skip=$((446 + 16 * (N - 1) + 4)) count=1 2>/dev/null | od -An -tx1 | tr -d '[:space:]')"
  [[ "${TYPE}" =~ ^(05|0f|85)$ ]]
}

###############################################################################
# let user format disks from inside arc
function formatDisks() {
  rm -f "${TMP_PATH}/opts" "${TMP_PATH}/format-disk-list"
  while read -r KNAME SIZE TYPE PKNAME DMODEL; do
    [[ "${KNAME}" = "null" || "${SIZE:0:1}" -eq 0 ]] && continue
    [ "${KNAME:0:7}" = "/dev/md" ] && continue
    [ "${KNAME}" = "${LOADER_DISK}" ] || [ "${PKNAME}" = "${LOADER_DISK}" ] && continue
    # An MBR extended partition (DSM's p3, its data in p5 inside it) is only
    # the container for the logical ones: mkfs fails on it, and wiping it
    # erases the EBR that chains to p5, so the data would go although p5 was
    # not chosen. On GPT p3 is DSM's data and stays.
    [ "${TYPE}" = "part" ] && isExtendedPart "${KNAME}" && continue
    printf "%s\t%s\t%-6s %-4s %s\n" "${KNAME}" "${TYPE}" "${SIZE}" "${TYPE}" "${DMODEL/null/}" >>"${TMP_PATH}/format-disk-list"
  done <<<"$(lsblk -Jpno KNAME,SIZE,TYPE,PKNAME,MODEL 2>/dev/null | jq -r '.blockdevices[] | "\(.kname) \(.size) \(.type) \(.pkname) \(.model)"' 2>/dev/null)"
  if [ ! -f "${TMP_PATH}/format-disk-list" ]; then
    dialog --backtitle "$(backtitle)" --title "Format Disks" \
      --msgbox "No disk found!" 0 0
    return
  fi

  SELECTED_DISKS=""
  while true; do
    rm -f "${TMP_PATH}/opts"
    while IFS=$'\t' read -r KNAME TYPE DESC; do
      [[ " ${SELECTED_DISKS} " == *" ${KNAME} "* ]] && ACT="on" || ACT="off"
      printf '"%s" "%s" "%s"\n' "${KNAME}" "${DESC}" "${ACT}" >>"${TMP_PATH}/opts"
    done <"${TMP_PATH}/format-disk-list"
    [ -n "${SELECTED_DISKS}" ] && TOGGLE_LABEL="Deselect all" || TOGGLE_LABEL="Select all"

    dialog --backtitle "$(backtitle)" --title "Format Disks" \
      --cancel-label "Exit" \
      --extra-button --extra-label "${TOGGLE_LABEL}" \
      --checklist "Select Disks" 0 60 0 --file "${TMP_PATH}/opts" \
      2>"${TMP_PATH}/resp"
    RET=$?
    case ${RET} in
      0)
        resp="$(cat "${TMP_PATH}/resp" 2>/dev/null)"
        break
        ;;
      3)
        if [ -n "${SELECTED_DISKS}" ]; then
          SELECTED_DISKS=""
        else
          SELECTED_DISKS="$(awk -F '\t' '$2 == "disk" {print $1}' "${TMP_PATH}/format-disk-list" | tr '\n' ' ' | sed 's/[[:space:]]*$//')"
        fi
        ;;
      *)
        return 1
        ;;
    esac
  done

  [ -z "${resp}" ] && return
  dialog --backtitle "$(backtitle)" --title "Format Disks" \
    --yesno "Warning:\nThis operation is irreversible. Please backup important data. Do you want to continue?" 0 0
  [ $? -ne 0 ] && return 1
  if [ "$(ls /dev/md[0-9]* 2>/dev/null | wc -l)" -gt 0 ]; then
    dialog --backtitle "$(backtitle)" --title "Format Disks" \
      --yesno "Warning:\nThe current disks are in raid, do you still want to format them?" 0 0
    [ $? -ne 0 ] && return 1
    for I in /dev/md[0-9]*; do
      [ -e "${I}" ] || continue
      mdadm -S "${I}" >/dev/null 2>&1
    done
  fi
  for I in ${resp}; do
    # Never the extended partition alone: wiping it takes p5, the data,
    # with it. A partition whose disk is chosen too goes with the disk.
    isExtendedPart "${I}" && continue
    PK="$(lsblk -dnpo PKNAME "${I}" 2>/dev/null)"
    [ -n "${PK}" ] && [[ " ${resp} " == *" ${PK} "* ]] && continue
    umount -l "${I}" 2>/dev/null
    # mkfs alone leaves the partition table (MBR in sector 0, backup GPT at
    # the end) and the md superblocks inside DSM's partitions. The installer
    # then finds the old system partition and keeps its settings, and DSM
    # takes the upgrade path without installing the builtin packages -
    # Storage Manager included. wipefs clears both: libblkid knows every md
    # superblock version. Erasing the table, wipefs has the kernel re-read
    # it; partx -d only for the partitions a busy one kept it from dropping.
    # The kernel's own list decides: lsblk can still show partitions wipefs
    # has already dropped, and partx -d then finds none ("specified range
    # <1:0> does not make sense").
    PARTS="$(lsblk -lnpo KNAME,PKNAME,TYPE 2>/dev/null | awk -v d="${I}" '$2 == d && $3 == "part" {print $1}' | sort)"
    for P in ${PARTS}; do
      wipefs -af "${P}"
    done
    wipefs -af "${I}"
    for N in $(cat /sys/class/block/"${I##*/}"/*/partition 2>/dev/null | sort -rn); do
      partx -d --nr "${N}" "${I}"
    done
    if [[ "${I}" = /dev/mmc* ]]; then
      echo y | mkfs.ext4 -T largefile4 -E nodiscard "${I}"
    else
      echo y | mkfs.ext4 -T largefile4 "${I}"
    fi
  done 2>&1 | dialog --backtitle "$(backtitle)" --title "Format Disks" \
    --progressbox "Formatting ..." 20 100
  rm -f "${ORI_ZIMAGE_FILE}" "${ORI_RDGZ_FILE}" "${MOD_ZIMAGE_FILE}" "${MOD_RDGZ_FILE}" >/dev/null 2>&1 || true
  resetBuild
  dialog --backtitle "$(backtitle)" --title "Format Disks" \
    --msgbox "Formatting is complete." 0 0
  return
}

###############################################################################
# Clone bootloader disk, as arx clones it: the loader disk itself, up to
# the end of its last partition -- the boot code before p1, the partition
# table and p1 to p3, labels and UUIDs included -- so the copy boots as
# this one does. No image of its own to keep in step with the build.
function cloneLoader() {
  local NAME P START PSIZE END=0 COUNT KNAME SIZE TYPE DMODEL PKNAME BYTES
  NAME="$(basename "${LOADER_DISK}")"
  for P in /sys/block/"${NAME}"/"${NAME}"*; do
    [ -f "${P}/start" ] && [ -f "${P}/size" ] || continue
    START="$(cat "${P}/start")"
    PSIZE="$(cat "${P}/size")"
    [ "$((START + PSIZE))" -gt "${END}" ] && END=$((START + PSIZE))
  done
  if [ "${END}" -eq 0 ]; then
    dialog --backtitle "$(backtitle)" --colors --title "Clone Loader" \
      --msgbox "No partitions found on ${LOADER_DISK}!" 0 0
    return
  fi
  # In MiB, rounded up: a partition ends on a sector, dd counts blocks.
  COUNT=$(((END + 2047) / 2048))

  # Whole disks only, the copy brings its own partition table, and only
  # those that hold the loader whole.
  rm -f "${TMP_PATH}/opts" 2>/dev/null
  while read -r KNAME SIZE TYPE DMODEL PKNAME; do
    [ "${KNAME}" = "N/A" ] || [ "${SIZE:0:1}" -eq 0 ] && continue
    [ "${TYPE}" = "disk" ] || continue
    [ "${KNAME}" = "${LOADER_DISK}" ] && continue
    BYTES="$(cat "/sys/block/$(basename "${KNAME}")/size" 2>/dev/null)"
    [ $((${BYTES:-0} / 2048)) -ge "${COUNT}" ] || continue
    printf "\"%s\" \"%-6s %-4s %s\" \"off\"\n" "${KNAME}" "${SIZE}" "${TYPE}" "${DMODEL}" >>"${TMP_PATH}/opts"
  done <<<"$(lsblk -Jpno KNAME,SIZE,TYPE,MODEL,PKNAME 2>/dev/null | sed 's|null|"N/A"|g' | jq -r '.blockdevices[] | "\(.kname) \(.size) \(.type) \(.model) \(.pkname)"' 2>/dev/null)"

  if [ ! -f "${TMP_PATH}/opts" ]; then
    dialog --backtitle "$(backtitle)" --colors --title "Clone Loader" \
      --msgbox "No disk found that can hold the loader (${COUNT} MB)!" 0 0
    return
  fi
  dialog --backtitle "$(backtitle)" --colors --title "Clone Loader" \
    --radiolist "Choose a Destination" 0 0 0 --file "${TMP_PATH}/opts" \
    2>"${TMP_PATH}/resp"
  [ $? -ne 0 ] && return 1
  resp="$(cat "${TMP_PATH}/resp" 2>/dev/null)"
  if [ -z "${resp}" ]; then
    dialog --backtitle "$(backtitle)" --colors --title "Clone Loader" \
      --msgbox "No disk selected!" 0 0
    return
  fi
  MSG=""
  MSG+="Warning:\nDisk ${resp} will be formatted and written to the bootloader. Please confirm that important data has been backed up. \nDo you want to continue?"
  dialog --backtitle "$(backtitle)" --colors --title "Clone Loader" \
    --yesno "${MSG}" 0 0
  [ $? -ne 0 ] && return 1

  rm -f "${TMP_PATH}/cloned"
  (
    # Read-only while it is copied, so the copy is of one moment; put back
    # afterwards.
    sync
    RO=""
    for P in "${PART1_PATH}" "${PART2_PATH}" "${PART3_PATH}"; do
      mount -o remount,ro "${P}" 2>/dev/null && RO="${RO} ${P}"
    done
    # Old signatures on the target, a backup GPT at its end most of all,
    # would outlive the copy.
    wipefs -af "${resp}"
    dd if="${LOADER_DISK}" of="${resp}" bs=1M count="${COUNT}" conv=fsync status=progress && touch "${TMP_PATH}/cloned"
    for P in ${RO}; do
      mount -o remount,rw "${P}"
    done
    # The kernel still holds the target's old table otherwise.
    partx -d "${resp}" 2>/dev/null
    partx -a "${resp}" 2>/dev/null
    fdisk -l "${resp}"
    sleep 3
  ) 2>&1 | dialog --backtitle "$(backtitle)" --colors --title "Clone Loader" \
    --progressbox "Cloning ..." 20 100
  if [ ! -f "${TMP_PATH}/cloned" ]; then
    dialog --backtitle "$(backtitle)" --colors --title "Clone Loader" \
      --msgbox "Cloning to Disk ${resp} failed!" 0 0
    return 1
  fi
  dialog --backtitle "$(backtitle)" --colors --title "Clone Loader" \
    --msgbox "Bootloader has been cloned to Disk ${resp}.\nReboot to boot from the internal disk or keep the USB connected to boot from it." 0 0
  rebootTo config
  return
}

###############################################################################
# let user delete Loader Boot Files
function resetLoader() {
  if [ -f "${ORI_ZIMAGE_FILE}" ] || [ -f "${ORI_RDGZ_FILE}" ] || [ -f "${MOD_ZIMAGE_FILE}" ] || [ -f "${MOD_RDGZ_FILE}" ]; then
    # Clean old files
    rm -f "${ORI_ZIMAGE_FILE}" "${ORI_RDGZ_FILE}" "${MOD_ZIMAGE_FILE}" "${MOD_RDGZ_FILE}" >/dev/null 2>&1
  fi
  [ -d "${UNTAR_PAT_PATH}" ] && rm -rf "${UNTAR_PAT_PATH}" >/dev/null 2>&1
  [ -f "${USER_CONFIG_FILE}" ] && rm -f "${USER_CONFIG_FILE}" >/dev/null 2>&1
  [ -f "${ARC_RAMDISK_USER_FILE}" ] && rm -f "${ARC_RAMDISK_USER_FILE}" >/dev/null 2>&1
  [ -f "${HOME}/.initialized" ] && rm -f "${HOME}/.initialized" >/dev/null 2>&1
  dialog --backtitle "$(backtitle)" --title "Reset Loader" --aspect 18 \
    --yesno "Reset successful.\nReloading...!" 0 0
  [ $? -ne 0 ] && return 1
  exec init.sh
}

###############################################################################
# let user edit the grub.cfg
function editGrubCfg() {
  while true; do
    dialog --backtitle "$(backtitle)" --title "Edit with caution" \
      --ok-label "Save" --editbox "${USER_GRUB_CONFIG}" 0 0 2>"${TMP_PATH}/usergrub.cfg"
    [ $? -ne 0 ] && return 1
    mv -f "${TMP_PATH}/usergrub.cfg" "${USER_GRUB_CONFIG}"
    dos2unix "${USER_GRUB_CONFIG}" 2>/dev/null || true
    break
  done
  return
}

###############################################################################
# Grep Logs from dbgutils
function greplogs() {
  rm -rf "${TMP_PATH}/logs" "${TMP_PATH}/logs.tar.gz"
  MSG=""
  SYSLOG=0
  DSMROOTS="$(findDSMRoot)"
  if [ -n "${DSMROOTS}" ]; then
    mkdir -p "${TMP_PATH}/mdX"
    for I in ${DSMROOTS}; do
      T="$(blkid -o value -s TYPE "${I}" 2>/dev/null | sed 's/linux_raid_member/ext4/')"
      mount -t "${T:-ext4}" "${I}" "${TMP_PATH}/mdX"
      [ $? -ne 0 ] && continue
      mkdir -p "${TMP_PATH}/logs/md0/log"
      cp -rf ${TMP_PATH}/mdX/.log.junior "${TMP_PATH}/logs/md0"
      cp -rf ${TMP_PATH}/mdX/var/log/messages ${TMP_PATH}/mdX/var/log/*.log "${TMP_PATH}/logs/md0/log"
      SYSLOG=1
      umount "${TMP_PATH}/mdX"
      break
    done
    rmdir "${TMP_PATH}/mdX" 2>/dev/null
  fi
  if [ "${SYSLOG}" -eq 1 ]; then
    MSG+="System logs found!\n"
  else
    MSG+="Can't find system logs!\n"
  fi

  ADDONLOGS=0
  if [ -d "${PART1_PATH}/logs" ]; then
    mkdir -p "${TMP_PATH}/logs/addons"
    cp -rf "${PART1_PATH}/logs"/* "${TMP_PATH}/logs/addons" 2>/dev/null || true
    ADDONLOGS=1
  fi
  if [ "${ADDONLOGS}" -eq 1 ]; then
    MSG+="Addons logs found!\n"
  else
    MSG+="Can't find Addon logs!\n"
    MSG+="Please do as follows:\n"
    MSG+="1. Add dbgutils in addons and rebuild.\n"
    MSG+="2. Wait 10 minutes after booting.\n"
    MSG+="3. Reboot into Arc and go to this option.\n"
  fi

  if [ -n "$(ls -A ${TMP_PATH}/logs 2>/dev/null)" ]; then
    tar -czf "${TMP_PATH}/logs.tar.gz" -C "${TMP_PATH}" logs
    mv -f "${TMP_PATH}/logs.tar.gz" "/var/www/data/logs.tar.gz"
    if [ -f "/var/www/data/logs.tar.gz" ]; then
      chmod 644 "/var/www/data/logs.tar.gz"
      URL="http://${IPCON}:${HTTPPORT:-7080}/logs.tar.gz"
      MSG+="Please via ${URL} to download the logs,\nand go to Community Discord to create an issue and upload the logs and your Sysinfo."
    else
      MSG+="Can't find logs!\n"
    fi
  fi
  dialog --backtitle "$(backtitle)" --colors --title "Grep Logs" \
    --msgbox "${MSG}" 0 0
  return
}

###############################################################################
# Get DSM Config File from dsmbackup
function getbackup() {
  # dsmconfigbackup writes to p3/backup; p1/dsmbackup is where older versions
  # of the addon left theirs.
  local BKP_ROOT="" BKP_DIR=""
  if [ -d "${PART3_PATH}/backup" ]; then
    BKP_ROOT="${PART3_PATH}"
    BKP_DIR="backup"
  elif [ -d "${PART1_PATH}/dsmbackup" ]; then
    BKP_ROOT="${PART1_PATH}"
    BKP_DIR="dsmbackup"
  fi
  if [ -n "${BKP_DIR}" ]; then
    rm -f "${TMP_PATH}/dsmconfig.tar.gz" >/dev/null
    tar -czf "${TMP_PATH}/dsmconfig.tar.gz" -C "${BKP_ROOT}" "${BKP_DIR}"
    cp -f "${TMP_PATH}/dsmconfig.tar.gz" "/var/www/data/dsmconfig.tar.gz"
    chmod 644 "/var/www/data/dsmconfig.tar.gz"
    URL="http://${IPCON}:${HTTPPORT:-7080}/dsmconfig.tar.gz"
    dialog --backtitle "$(backtitle)" --colors --title "DSM Config" \
      --msgbox "Please via ${URL}\nto download the dsmconfig and unzip it and back it up in order by file name." 0 0
  else
    MSG=""
    MSG+="\Z1No dsmbackup found!\Zn\n\n"
    MSG+="Please do as follows:\n"
    MSG+=" 1. Add dsmconfigbackup in Addons and rebuild.\n"
    MSG+=" 2. Boot to DSM.\n"
    MSG+=" 3. Reboot to Config Mode and use this Option.\n"
    dialog --backtitle "$(backtitle)" --colors --title "DSM Config" \
      --msgbox "${MSG}" 0 0
  fi
  return
}

###############################################################################
# SataDOM Menu
function satadomMenu() {
  rm -f "${TMP_PATH}/opts" 2>/dev/null
  echo "0 \"Create SATA node (ARC)\"" >>"${TMP_PATH}/opts"
  echo "1 \"Native SATA Disk (SYNO)\"" >>"${TMP_PATH}/opts"
  echo "2 \"Fake SATA DOM (Redpill)\"" >>"${TMP_PATH}/opts"
  dialog --backtitle "$(backtitle)" --title "Switch SATA DOM" \
    --default-item "${SATADOM}" --menu  "Choose an Option" 0 0 0 --file "${TMP_PATH}/opts" \
    2>"${TMP_PATH}/resp"
  [ $? -ne 0 ] && return 1
  resp="$(cat "${TMP_PATH}/resp" 2>/dev/null)"
  [ -z "${resp}" ] && return
  SATADOM=${resp}
  writeConfigKey "satadom" "${SATADOM}" "${USER_CONFIG_FILE}"
  return
}

###############################################################################
# Reboot Menu
function rebootMenu() {
  BUILDDONE="$(readConfigKey "arc.builddone" "${USER_CONFIG_FILE}")"
  rm -f "${TMP_PATH}/opts" >/dev/null
  touch "${TMP_PATH}/opts"
  # Only show descriptions in the menu
  echo -e "\"Arc: Config Mode\" \"\"" >>"${TMP_PATH}/opts"
  echo -e "\"Arc: Automated Update Mode\" \"\"" >>"${TMP_PATH}/opts"
  echo -e "\"Arc: Restart Network Service\" \"\"" >>"${TMP_PATH}/opts"
  if [ "${BUILDDONE}" = "true" ]; then
    echo -e "\"DSM: Recovery Mode\" \"\"" >>"${TMP_PATH}/opts"
    echo -e "\"DSM: Reinstall Mode\" \"\"" >>"${TMP_PATH}/opts"
  fi
  echo -e "\"System: UEFI\" \"\"" >>"${TMP_PATH}/opts"
  echo -e "\"System: Shutdown\" \"\"" >>"${TMP_PATH}/opts"
  echo -e "\"System: Shell Cmdline\" \"\"" >>"${TMP_PATH}/opts"
  dialog --backtitle "$(backtitle)" --title "Power Menu" \
    --menu  "Choose a Destination" 0 0 0 --file "${TMP_PATH}/opts" \
    2>"${TMP_PATH}/resp"
  [ $? -ne 0 ] && return 1
  resp="$(cat "${TMP_PATH}/resp" 2>/dev/null)"
  [ -z "${resp}" ] && return

  # Map the description back to the action
  case "${resp}" in
    "Arc: Config Mode") REDEST="config" ;;
    "Arc: Automated Update Mode") REDEST="update" ;;
    "Arc: Restart Network Service") REDEST="network" ;;
    "DSM: Recovery Mode") REDEST="recovery" ;;
    "DSM: Reinstall Mode") REDEST="junior" ;;
    "System: UEFI") REDEST="uefi" ;;
    "System: Shutdown") REDEST="poweroff" ;;
    "System: Shell Cmdline") REDEST="shell" ;;
    *) return ;;
  esac

  dialog --backtitle "$(backtitle)" --title "Power Menu" \
    --infobox "${resp} selected ...!" 3 50
  if [ "${REDEST}" = "poweroff" ]; then
    poweroff
    exit 0
  elif [ "${REDEST}" = "shell" ]; then
    clear
    exit 0
  elif [ "${REDEST}" = "network" ]; then
    clear
    /etc/init.d/S40network restart
    /etc/init.d/S41dhcpcd restart
    rm -f "${HOME}/.initialized" && exec init.sh
  else
    rebootTo ${REDEST}
    exit 0
  fi
  return
}

###############################################################################
# Reset DSM Network
function resetDSMNetwork {
  MSG=""
  MSG+="This option will clear all customized settings of the network card and restore them to the default state.\n"
  MSG+="Warning:\nThis operation is irreversible. Please backup important data. Do you want to continue?"
  dialog --backtitle "$(backtitle)" --title "Reset DSM Network" \
    --yesno "${MSG}" 0 0
  [ $? -ne 0 ] && return 1
  DSMROOTS="$(findDSMRoot)"
  if [ -z "${DSMROOTS}" ]; then
    dialog --backtitle "$(backtitle)" --title "Reset DSM Network" \
      --msgbox "No DSM system partition(md0) found!\nPlease insert all disks before continuing." 0 0
    return
  fi
  rm -f "${TMP_PATH}/isOk"
  (
    mkdir -p "${TMP_PATH}/mdX"
    for I in ${DSMROOTS}; do
      T="$(blkid -o value -s TYPE "${I}" 2>/dev/null | sed 's/linux_raid_member/ext4/')"
      mount -t "${T:-ext4}" "${I}" "${TMP_PATH}/mdX"
      [ $? -ne 0 ] && continue
      for F in $(LC_ALL=C printf '%s\n' ${TMP_PATH}/mdX/etc/sysconfig/network-scripts/ifcfg-* ${TMP_PATH}/mdX/etc.defaults/sysconfig/network-scripts/ifcfg-* | sort -V); do
        [ ! -e "${F}" ] && continue
        ETHX=$(echo "${F}" | sed -E 's/.*ifcfg-(.*)$/\1/')
        case "${ETHX}" in
        ovs_bond*)
          rm -f "${F}"
          ;;
        ovs_eth*)
          ovs-vsctl del-br ${ETHX}
          sed -i "/${ETHX##ovs_}/"d ${TMP_PATH}/mdX/usr/syno/etc/synoovs/ovs_interface.conf
          rm -f "${F}"
          ;;
        eth*)
          echo -e "DEVICE=${ETHX}\nONBOOT=yes\nBOOTPROTO=dhcp\nIPV6INIT=no\nIPV6_ACCEPT_RA=0" >"${F}"
          ;;
        *) ;;
        esac
      done
      sed -i 's/_mtu=".*"$/_mtu="1500"/g' ${TMP_PATH}/mdX/etc/synoinfo.conf ${TMP_PATH}/mdX/etc.defaults/synoinfo.conf
      # systemctl restart rc-network.service
      sync
      echo "true" >"${TMP_PATH}/isOk"
      umount "${TMP_PATH}/mdX"
    done
    rmdir "${TMP_PATH}/mdX" 2>/dev/null
  ) 2>&1 | dialog --backtitle "$(backtitle)" --title "Reset DSM Network" \
    --progressbox "Resetting ..." 20 100
  if [ -f "${TMP_PATH}/isOk" ]; then
    MSG="Reset DSM network settings completed."
  else
    MSG="Reset DSM network settings failed."
  fi
  dialog --backtitle "$(backtitle)" --title "Reset DSM Network" \
    --msgbox "${MSG}" 0 0
  return
}

###############################################################################
# CPU Governor Menu
function governorSelection () {
  rm -f "${TMP_PATH}/opts" >/dev/null
  touch "${TMP_PATH}/opts"
  # Selectable CPU governors
  [ "${KVER:0:1}" -eq 5 ] && echo -e "schedutil \"use efficient frequency scaling *\"" >>"${TMP_PATH}/opts"
  [ "${KVER:0:1}" -eq 4 ] && echo -e "conservative \"use dynamic frequency scaling *\"" >>"${TMP_PATH}/opts"
  [ "${KVER:0:1}" -eq 4 ] && echo -e "ondemand \"use dynamic frequency boost\"" >>"${TMP_PATH}/opts"
  echo -e "performance \"always run at max frequency\"" >>"${TMP_PATH}/opts"
  echo -e "powersave \"always run at lowest frequency\"" >>"${TMP_PATH}/opts"
  dialog --backtitle "$(backtitle)" --title "CPU Frequency Scaling" \
    --menu  "Choose a Governor\n* Recommended Option" 0 0 0 --file "${TMP_PATH}/opts" \
    2>"${TMP_PATH}/resp"
  [ $? -ne 0 ] && return 1
  resp="$(cat "${TMP_PATH}/resp" 2>/dev/null)"
  [ -z "${resp}" ] && return
  GOVERNOR=${resp}
  writeConfigKey "governor" "${GOVERNOR}" "${USER_CONFIG_FILE}"
  return
}

###############################################################################
# Fan Control Menu
function fancontrolSelection () {
  dialog --backtitle "$(backtitle)" --title "Fan Control" \
    --yesno "A compatible PWM fan controller was detected.\nDo you want to enable the Fan Control addon?" 6 60
  if [ $? -eq 0 ]; then
    writeConfigKey "fancontrol" "true" "${USER_CONFIG_FILE}"
  else
    writeConfigKey "fancontrol" "false" "${USER_CONFIG_FILE}"
  fi
}

###############################################################################
# GPU Passthrough (IOMMU) Menu
function iommuptSelection() {
  IOMMUPT="$(readConfigKey "iommupt" "${USER_CONFIG_FILE}")"
  [ "${IOMMUPT}" = "true" ] && DEFITEM="vm" || DEFITEM="dsm"

  dialog --backtitle "$(backtitle)" --title "GPU Passthrough (IOMMU)" \
    --default-item "${DEFITEM}" \
    --menu "Where should the GPU be used?\n\nTranscoding and DSM's own rendering work either way - this only decides whether a virtual machine can take the card." 12 74 2 \
    "dsm" "Use in DSM  - default" \
    "vm"  "Use in VM   - allows GPU passthrough" \
    2>"${TMP_PATH}/resp"

  resp="$(cat "${TMP_PATH}/resp" 2>/dev/null)"
  [ -z "${resp}" ] && return

  case "${resp}" in
    vm)
      [ "${IOMMUPT}" = "true" ] && return
      dialog --backtitle "$(backtitle)" --title "GPU Passthrough (IOMMU)" \
        --defaultno \
        --yesno "Arc sets intel_iommu=igfx_off (or amd_iommu=off) on this platform. Removing it gives the GPU an IOMMU group, which is what a virtual machine needs in order to use it.\n\nIf the NAS stops booting, set this back to \"Use in DSM\".\n\nContinue?" 12 72
      [ $? -ne 0 ] && return
      writeConfigKey "iommupt" "true" "${USER_CONFIG_FILE}"
      resetBuild
      ;;
    dsm)
      [ "${IOMMUPT}" = "false" ] && return
      writeConfigKey "iommupt" "false" "${USER_CONFIG_FILE}"
      resetBuild
      ;;
  esac
}

###############################################################################
# Where the magic happens!
function dtsMenu() {
  # Own cursor, not the main menu's NEXT. This used to read NEXT, which no
  # code path here ever sets, so the default item was whatever tag the caller
  # left behind ("o", for this menu's own row up there) -- never one of the
  # rows below, so dialog fell back to the first every time.
  local DTSNEXT="%"
  # Loop menu
  while true; do
    [ -f "${USER_UP_PATH}/${MODEL}.dts" ] && mv -f "${USER_UP_PATH}/${MODEL}.dts" "${USER_UP_PATH}/model.dts"
    [ -f "${USER_UP_PATH}/model.dts" ] && CUSTOMDTS="Yes" || CUSTOMDTS="No"
    dialog --backtitle "$(backtitle)" --title "Custom DTS" \
      --default-item "${DTSNEXT}" --menu "Choose an option" 0 0 0 \
      % "Custom dts: ${CUSTOMDTS}" \
      1 "Upload dts file" \
      2 "Delete dts file" \
      3 "Edit dts file" \
      2>"${TMP_PATH}/resp"
    [ $? -ne 0 ] && break
    DTSRESP="$(cat "${TMP_PATH}/resp" 2>/dev/null)"
    # Keep the cursor on the row that was just used, so returning from an
    # action does not send it back to the top.
    [ -n "${DTSRESP}" ] && DTSNEXT="${DTSRESP}"
    case "${DTSRESP}" in
    1)
      if ! tty 2>/dev/null | grep -q "/dev/pts"; then
        MSG=""
        MSG+="This feature is only available when accessed via ssh (Requires a terminal that supports ZModem protocol)\n"
        MSG+="or upload the dts file to ${USER_UP_PATH}/model.dts via Webfilemananger, will be automatically imported at building."
        dialog --backtitle "$(backtitle)" --title "Custom DTS" \
          --msgbox "${MSG}" 0 0
        return
      fi
      dialog --backtitle "$(backtitle)" --title "Custom DTS" \
        --msgbox "Currently, only dts format files are supported. Please prepare and click to confirm uploading.\n(located in /mnt/p3/users/)" 0 0
      TMP_UP_PATH="${TMP_PATH}/users"
      DTC_ERRLOG="/tmp/dtc.log"
      rm -rf "${TMP_UP_PATH}"
      mkdir -p "${TMP_UP_PATH}"
      pushd "${TMP_UP_PATH}" >/dev/null || return 1
      RET=1
      rz -be
      for F in * .[!.]*; do
        [ -e "${F}" ] || continue
        USER_FILE="${TMP_UP_PATH}/${F}"
        dtc -q -I dts -O dtb "${F}" >"test.dtb" 2>"${DTC_ERRLOG}"
        RET=$?
        break
      done
      popd >/dev/null || return 1
      if [ "${RET}" -ne 0 ] || [ -z "${USER_FILE}" ]; then
        dialog --backtitle "$(backtitle)" --title "Custom DTS" \
          --msgbox "Not a valid dts file, please try again!\n\n$(cat "${DTC_ERRLOG}")" 0 0
      else
        [ -d "${USER_UP_PATH}" ] || mkdir -p "${USER_UP_PATH}"
        cp -f "${USER_FILE}" "${USER_UP_PATH}/model.dts"
        dialog --backtitle "$(backtitle)" --title "Custom DTS" \
          --msgbox "A valid dts file, Automatically import at compile time." 0 0
      fi
      rm -rf "${DTC_ERRLOG}"
      resetBuild
      ;;
    2)
      rm -f "${USER_UP_PATH}/model.dts"
      resetBuild
      ;;
    3)
      rm -rf "${TMP_PATH}/model.dts"
      if [ -f "${USER_UP_PATH}/model.dts" ]; then
        cp -f "${USER_UP_PATH}/model.dts" "${TMP_PATH}/model.dts"
      else
        ODTB="$(ls ${PART2_PATH}/*.dtb 2>/dev/null | head -1)"
        if [ -f "${ODTB}" ]; then
          dtc -q -I dtb -O dts "${ODTB}" >"${TMP_PATH}/model.dts"
        else
          dialog --backtitle "$(backtitle)" --title "Custom DTS" \
            --msgbox "No dts file to edit. Please upload first!" 0 0
          continue
        fi
      fi
      DTC_ERRLOG="/tmp/dtc.log"
      while true; do
        dialog --backtitle "$(backtitle)" --title "Edit with caution" \
          --editbox "${TMP_PATH}/model.dts" 0 0 2>"${TMP_PATH}/modelEdit.dts"
        [ $? -ne 0 ] && rm -f "${TMP_PATH}/model.dts" "${TMP_PATH}/modelEdit.dts" && return
        # Into TMP_PATH, not the current directory: unlike the upload branch
        # above there is no pushd here, so this dropped a stray test.dtb
        # wherever the loader happened to be running from.
        dtc -q -I dts -O dtb "${TMP_PATH}/modelEdit.dts" >"${TMP_PATH}/test.dtb" 2>"${DTC_ERRLOG}"
        if [ $? -ne 0 ]; then
          dialog --backtitle "$(backtitle)" --title "Custom DTS" \
            --msgbox "Not a valid dts file, please try again!\n\n$(cat "${DTC_ERRLOG}")" 0 0
        else
          mkdir -p "${USER_UP_PATH}"
          cp -f "${TMP_PATH}/modelEdit.dts" "${USER_UP_PATH}/model.dts"
          rm -f "${TMP_PATH}/model.dts" "${TMP_PATH}/modelEdit.dts" "${TMP_PATH}/test.dtb"
          resetBuild
          break
        fi
      done
      ;;
    %)
      # The `%` row is a status display, not an action, but dialog has no
      # unselectable row so OK on it lands here. It used to fall into the
      # catch-all below and leave the menu, which is not what pressing OK on
      # a label should do.
      continue
      ;;
    *)
      break
      ;;
    esac
  done
  return
}

###############################################################################
# Get PAT Files
function getpatfiles() {
  ARC_OFFLINE="$(readConfigKey "arc.offline" "${USER_CONFIG_FILE}")"
  MODEL="$(readConfigKey "model" "${USER_CONFIG_FILE}")"
  PRODUCTVER="$(readConfigKey "productver" "${USER_CONFIG_FILE}")"
  DSMFULLVER="$(readConfigKey "dsmfullver" "${USER_CONFIG_FILE}")"
  [ -z "${DSMFULLVER}" ] && DSMFULLVER="${PRODUCTVER}"
  PAT_HASH="$(readConfigKey "pathash" "${USER_CONFIG_FILE}")"
  mkdir -p "${USER_UP_PATH}"
  if [ ! -f "${USER_UP_PATH}/${PAT_HASH}.tar" ] && [ "${ARC_OFFLINE}" = "true" ]; then
    rm -f ${USER_UP_PATH}/*.tar
    if [ "${ARC_MODE}" = "automated" ]; then
      # Nobody is watching an automated build, so do not wait for an upload that
      # can only be made by hand. Report it and let the caller fail the build;
      # the loader drops to a shell where the file can be uploaded, after which
      # a rebuild picks it up.
      dialog --backtitle "$(backtitle)" --colors --title "DSM Boot Files" --aspect 18 \
        --infobox "Offline Mode: DSM Boot File is missing.\nUpload it to ${USER_UP_PATH} and build again." 5 60
      sleep 3
      return 1
    fi
    # dialog folds real newlines into spaces and wraps only at spaces, so the
    # link gets a line of its own, wide enough that it is not cut at the edge
    dialog --backtitle "$(backtitle)" --colors --title "DSM Boot Files" \
      --msgbox "Please upload the DSM Boot File to ${USER_UP_PATH}.\nUse ${IPCON}:7304 to upload the file below and press OK.\nLink:\nhttps://raw.githubusercontent.com/AuxXxilium/arc-dsm/new/files/${MODEL}/${DSMFULLVER}/${PAT_HASH}.tar" 9 124
  fi
  if [ -f "${USER_UP_PATH}/${PAT_HASH}.tar" ]; then
    dialog --backtitle "$(backtitle)" --title "DSM Boot Files" --aspect 18       --infobox "Copying DSM Boot Files..." 3 40
  else
    dialog --backtitle "$(backtitle)" --colors --title "DSM Boot Files"       --infobox "Downloading DSM Boot Files..." 3 40
  fi
  # The same fetch as livepatch's; its last line says why it failed
  if ! MSG="$(fetchDSMFiles 2>/dev/null)"; then
    dialog --backtitle "$(backtitle)" --title "DSM Boot Files" --aspect 18       --infobox "$(echo "${MSG}" | tail -1)
Exit!" 4 55
    sleep 3
    return 1
  fi
  return 0
}

###############################################################################
# Register Access Token
function registerAccessToken() {
  ACCESS_TOKEN="$(genAccessToken)"
  while true; do
    USERID="$(curl -sL --http1.1 -m 10 "https://arc.auxxxilium.tech?hwid=${ACCESS_TOKEN}" 2>/dev/null)"
    if echo "${USERID}" | grep -qE '^[0-9]+$'; then
      writeConfigKey "arc.accesstoken" "${ACCESS_TOKEN}" "${USER_CONFIG_FILE}"
      writeConfigKey "arc.userid" "${USERID}" "${USER_CONFIG_FILE}"
      writeConfigKey "bootscreen.accesstokeninfo" "true" "${USER_CONFIG_FILE}"
      dialog --backtitle "$(backtitle)" --title "Access Token" \
        --msgbox "Access Token: ${ACCESS_TOKEN}\nYour Access Token is registered to UserID: ${USERID}!\nYou can use the Online Options now." 7 70
      break
    else
      USERID=""
      writeConfigKey "arc.accesstoken" "" "${USER_CONFIG_FILE}"
      writeConfigKey "arc.userid" "" "${USER_CONFIG_FILE}"
      writeConfigKey "bootscreen.accesstokeninfo" "false" "${USER_CONFIG_FILE}"
      dialog --backtitle "$(backtitle)" --title "Access Token" \
        --yes-label "Retry" --no-label "Cancel" --yesno "Access Token: ${ACCESS_TOKEN}\nRegister your Access Token at\nhttps://arc.auxxxilium.tech (Discord Account needed).\nPress Retry after you registered it." 8 60
      [ $? -ne 0 ] && break
      continue
    fi
  done
  resetBuildstatus
  return
}

###############################################################################
# Check Access Token
function checkAccessToken() {
  ACCESS_TOKEN="$(genAccessToken)"
  USERID="$(curl -sL --http1.1 -m 10 "https://arc.auxxxilium.tech?hwid=${ACCESS_TOKEN}" 2>/dev/null)"
  if echo "${USERID}" | grep -qE '^[0-9]+$'; then
    writeConfigKey "arc.accesstoken" "${ACCESS_TOKEN}" "${USER_CONFIG_FILE}"
    writeConfigKey "arc.userid" "${USERID}" "${USER_CONFIG_FILE}"
    writeConfigKey "bootscreen.accesstokeninfo" "true" "${USER_CONFIG_FILE}"
  else
    USERID=""
    writeConfigKey "arc.accesstoken" "" "${USER_CONFIG_FILE}"
    writeConfigKey "arc.userid" "" "${USER_CONFIG_FILE}"
    writeConfigKey "bootscreen.accesstokeninfo" "false" "${USER_CONFIG_FILE}"
  fi
  return
}

###############################################################################
# Bootsreen Menu
function bootScreen () {
  rm -f "${TMP_PATH}/bootscreen" "${TMP_PATH}/opts" "${TMP_PATH}/resp" >/dev/null
  unset BOOTSCREENS
  declare -A BOOTSCREENS
  while IFS=': ' read -r KEY VALUE; do
    [ -n "${KEY}" ] && BOOTSCREENS["${KEY}"]="${VALUE}"
  done <<<"$(readConfigMap "bootscreen" "${USER_CONFIG_FILE}")"
  cat <<EOL >"${TMP_PATH}/bootscreen"
dsminfo: DSM Information
systeminfo: System Information
diskinfo: Disk Information
accesstokeninfo: Access Token Information
EOL
  while IFS=': ' read -r BOOTSCREEN BOOTDESCRIPTION; do
    if [ "${BOOTSCREENS[${BOOTSCREEN}]}" = "true" ]; then
      ACT="on"
    else
      ACT="off"
    fi
    echo -e "${BOOTSCREEN} \"${BOOTDESCRIPTION}\" ${ACT}" >>"${TMP_PATH}/opts"
  done < "${TMP_PATH}/bootscreen"
  dialog --backtitle "$(backtitle)" --title "Bootscreen" --colors --aspect 18 \
    --checklist "Select Bootscreen Informations\Zn\nSelect with SPACE, Confirm with ENTER!" 0 0 0 \
    --file "${TMP_PATH}/opts" 2>"${TMP_PATH}/resp"
  [ $? -ne 0 ] && return 1
  resp="$(cat "${TMP_PATH}/resp" 2>/dev/null)"
  for BOOTSCREEN in dsminfo systeminfo diskinfo accesstokeninfo; do
    if echo "${resp}" | grep -q "${BOOTSCREEN}"; then
      writeConfigKey "bootscreen.${BOOTSCREEN}" "true" "${USER_CONFIG_FILE}"
    else
      writeConfigKey "bootscreen.${BOOTSCREEN}" "false" "${USER_CONFIG_FILE}"
    fi
  done
  return
}

###############################################################################
# Get Network Config for Loader
function getnet() {
  ETHX=$(find /sys/class/net/ -mindepth 1 -maxdepth 1 -name 'eth*' -exec basename {} \; | sort -V)
  ETHN=$(echo "${ETHX}" | wc -w)
  MODEL="$(readConfigKey "model" "${USER_CONFIG_FILE}")"
  ARC_PATCH="$(readConfigKey "arc.patch" "${USER_CONFIG_FILE}")"

  if [ "${ARC_PATCH}" = "user" ] && [ "${ARC_MODE}" != "config" ]; then
    # An automated build (after an update, say) has nobody to type MACs: keep
    # the ones set while configuring, and a NIC added since keeps its own.
    for N in ${ETHX}; do
      MAC="$(readConfigKey "${N}" "${USER_CONFIG_FILE}")"
      [ "${#MAC}" -ne 12 ] && MAC="$(cat "/sys/class/net/${N}/address" 2>/dev/null | sed 's/://g')"
      writeConfigKey "${N}" "$(echo "${MAC}" | tr '[:upper:]' '[:lower:]')" "${USER_CONFIG_FILE}"
    done
  elif [ "${ARC_PATCH}" = "user" ]; then
    for N in ${ETHX}; do
      while true; do
        dialog --backtitle "$(backtitle)" --title "Mac Setting" \
          --inputbox "Type a custom Mac for ${N} (Eq. 001132a1b2c3).\nThe Mac will not be applied to NIC!" 8 50 \
          2>"${TMP_PATH}/resp"
        [ $? -ne 0 ] && break
        MAC="$(cat "${TMP_PATH}/resp")"
        [ -z "${MAC}" ] && MAC=$(cat "/sys/class/net/${N}/address" 2>/dev/null | sed 's/://g')
        MAC="$(echo "${MAC}" | tr '[:upper:]' '[:lower:]')"
        if [ "${#MAC}" -eq 12 ]; then
          dialog --backtitle "$(backtitle)" --title "Mac Setting" --msgbox "Set Mac for ${N} to ${MAC}!" 5 50
          writeConfigKey "${N}" "${MAC}" "${USER_CONFIG_FILE}"
          break
        else
          dialog --backtitle "$(backtitle)" --title "Mac Setting" --msgbox "Invalid MAC - Try again!" 5 50
        fi
      done
    done
  else
    # sort -V, as everywhere else: plain sort puts eth10 before eth2, and the
    # Arc Patch MACs go out by position.
    readarray -t ETHX_ARRAY <<<"$(find /sys/class/net/ -mindepth 1 -maxdepth 1 -name 'eth*' -exec basename {} \; | sort -V)"
    ETHN=${#ETHX_ARRAY[@]}

    if [ "${ARC_PATCH}" = "true" ]; then
      MACS_OUTPUT=$(genArc "true" "${MODEL}" mac "${ETHN}" 2>/dev/null)
    else
      MACS_OUTPUT=$(genArc "false" "${MODEL}" mac "${ETHN}" 2>/dev/null)
    fi
    MACS_OUTPUT=${MACS_OUTPUT//$'\r'/}
    MACS_OUTPUT=$(printf '%s' "$MACS_OUTPUT" | tr -s '[:space:]' $'\n' | sed '/^$/d')
    readarray -t MACS_ARRAY <<< "$MACS_OUTPUT"

    for i in "${!ETHX_ARRAY[@]}"; do
      N="${ETHX_ARRAY[$i]}"
      MAC="${MACS_ARRAY[$i]}"
      writeConfigKey "${N}" "${MAC}" "${USER_CONFIG_FILE}"
    done
  fi
  return
}

###############################################################################
# Generate PortMap
function getmap() {
  SATADRIVES=0

  # Clean old files
  for file in drivesmax drivescon ports remap; do
    : >"${TMP_PATH}/${file}"
  done

  # Process SATA Disks
  if [ "$(lspci -d ::106 | wc -l)" -gt 0 ]; then
    let DISKIDXMAPIDX=0
    DISKIDXMAP=""
    let DISKIDXMAPIDXMAX=0
    DISKIDXMAPMAX=""
    for PCI in $(lspci -d ::106 | awk '{print $1}'); do
      NUMPORTS=0
      CONPORTS=0
      unset HOSTPORTS
      declare -A HOSTPORTS
      while read -r LINE; do
        ATAPORT="$(echo "${LINE}" | grep -o 'ata[0-9]*')"
        PORT=$(echo "${ATAPORT}" | sed 's/ata//')
        HOSTPORTS["${PORT}"]=$(echo "${LINE}" | grep -o 'host[0-9]*$')
      done <<<"$(readlink -f /sys/class/scsi_host/* 2>/dev/null | grep -F "${PCI}")"
      while read -r PORT; do
        readlink -f /sys/block/* 2>/dev/null | grep -F -q "${PCI}/ata${PORT}" && ATTACH=1 || ATTACH=0
        PCMD=$(cat /sys/class/scsi_host/${HOSTPORTS[${PORT}]}/ahci_port_cmd)
        [ "${PCMD}" = "0" ] && DUMMY=1 || DUMMY=0
        [[ "${ATTACH}" -eq 1 && "${DUMMY}" -eq 0 ]] && CONPORTS="$((${CONPORTS} + 1))" && echo "$((${PORT} - 1))" >>"${TMP_PATH}/ports"
        NUMPORTS="$((${NUMPORTS} + 1))"
      done <<<"$(printf '%s\n' "${!HOSTPORTS[@]}" | sort -n)"
      [ "${NUMPORTS}" -gt 8 ] && NUMPORTS=8
      [ "${CONPORTS}" -gt 8 ] && CONPORTS=8
      echo -n "${NUMPORTS}" >>"${TMP_PATH}/drivesmax"
      echo -n "${CONPORTS}" >>"${TMP_PATH}/drivescon"
      DISKIDXMAP=$DISKIDXMAP$(printf "%02x" $DISKIDXMAPIDX)
      let DISKIDXMAPIDX=$DISKIDXMAPIDX+$CONPORTS
      DISKIDXMAPMAX=$DISKIDXMAPMAX$(printf "%02x" $DISKIDXMAPIDXMAX)
      let DISKIDXMAPIDXMAX=$DISKIDXMAPIDXMAX+$NUMPORTS
      SATADRIVES=$((${SATADRIVES} + ${CONPORTS}))
    done
    writeConfigKey "device.satadrives" "${SATADRIVES:-0}" "${USER_CONFIG_FILE}"
  fi

  # Process NVMe Disks
  NVMEDRIVES=0
  if [ "$(lspci -d ::108 2>/dev/null | wc -l)" -gt 0 ]; then
    for PCI in $(lspci -d ::108 2>/dev/null | awk '{print $1}'); do
      NAME=$(lspci -s "${PCI}" 2>/dev/null | sed "s/\ .*://")
      PORT=$(readlink -f /sys/class/nvme/* 2>/dev/null | grep "${PCI}" | awk -F'/' '{print $NF}' | sed 's/nvme//' | sort -n)
      PORTNUM=$(lsscsi -bS 2>/dev/null | awk '$3 != "0"' | grep -v - | grep "\[N:${PORT}:" | wc -l)
      NVMEDRIVES=$((NVMEDRIVES + PORTNUM))
    done
    writeConfigKey "device.nvmedrives" "${NVMEDRIVES:-0}" "${USER_CONFIG_FILE}"
  fi

  # Process MMC Disks
  MMCDRIVES=0
  if [ "$(lspci -d ::805 2>/dev/null | wc -l)" -gt 0 ]; then
    for PCI in $(lspci -d ::805 2>/dev/null | awk '{print $1}'); do
      NAME=$(lspci -s "${PCI}" 2>/dev/null | sed "s/\ .*://")
      PORT=$(readlink -f /sys/block/mmc* 2>/dev/null | grep "${PCI}" | awk -F'/' '{print $NF}' | sed 's/mmcblk//' | sort -n)
      PORTNUM=$(lsscsi -bS 2>/dev/null | awk '$3 != "0"' | grep -v - | grep "\[M:${PORT}:" | wc -l)
      MMCDRIVES=$((MMCDRIVES + PORTNUM))
    done
    writeConfigKey "device.mmcdrives" "${MMCDRIVES:-0}" "${USER_CONFIG_FILE}"
  fi

  # Process SAS Disks
  SASDRIVES=0
  if [ "$(lspci -d ::107 2>/dev/null | wc -l)" -gt 0 ]; then
    for PCI in $(lspci -d ::107 2>/dev/null | awk '{print $1}'); do
      NAME=$(lspci -s "${PCI}" 2>/dev/null | sed "s/\ .*://")
      PORT=$(readlink -f /sys/class/scsi_host/* 2>/dev/null | grep "${PCI}" | awk -F'/' '{print $NF}' | sed 's/host//' | sort -n)
      PORTNUM=$(lsscsi -bS 2>/dev/null | awk '$3 != "0"' | grep -v - | grep "\[${PORT}:" | wc -l)
      SASDRIVES=$((SASDRIVES + PORTNUM))
    done
    writeConfigKey "device.sasdrives" "${SASDRIVES:-0}" "${USER_CONFIG_FILE}"
  fi

  # Process SCSI Disks
  SCSIDRIVES=0
  if [ "$(lspci -d ::100 2>/dev/null | wc -l)" -gt 0 ]; then
    for PCI in $(lspci -d ::100 2>/dev/null | awk '{print $1}'); do
      NAME=$(lspci -s "${PCI}" 2>/dev/null | sed "s/\ .*://")
      PORT=$(readlink -f /sys/class/scsi_host/* 2>/dev/null | grep "${PCI}" | awk -F'/' '{print $NF}' | sed 's/host//' | sort -n)
      PORTNUM=$(lsscsi -bS 2>/dev/null | awk '$3 != "0"' | grep -v - | grep "\[${PORT}:" | wc -l)
      SCSIDRIVES=$((SCSIDRIVES + PORTNUM))
    done
    writeConfigKey "device.scsidrives" "${SCSIDRIVES:-0}" "${USER_CONFIG_FILE}"
  fi

  # Process RAID Disks
  RAIDDRIVES=0
  if [ "$(lspci -d ::104 2>/dev/null | wc -l)" -gt 0 ]; then
    for PCI in $(lspci -d ::104 2>/dev/null | awk '{print $1}'); do
      NAME=$(lspci -s "${PCI}" 2>/dev/null | sed "s/\ .*://")
      PORT=$(readlink -f /sys/class/scsi_host/* 2>/dev/null | grep "${PCI}" | awk -F'/' '{print $NF}' | sed 's/host//' | sort -n)
      PORTNUM=$(lsscsi -bS 2>/dev/null | awk '$3 != "0"' | grep -v - | grep "\[${PORT}:" | wc -l)
      RAIDDRIVES=$((RAIDDRIVES + PORTNUM))
    done
    writeConfigKey "device.raiddrives" "${RAIDDRIVES:-0}" "${USER_CONFIG_FILE}"
  fi

  # Process USB Disks
  USBDRIVES=0
  if [ "$(lspci -d ::c03 2>/dev/null | wc -l)" -gt 0 ]; then
    for PCI in $(lspci -d ::c03 2>/dev/null | awk '{print $1}'); do
      NAME=$(lspci -s "${PCI}" 2>/dev/null | sed "s/\ .*://")
      PORT=$(readlink -f /sys/class/scsi_host/* 2>/dev/null | grep "${PCI}" | awk -F'/' '{print $NF}' | sed 's/host//' | sort -n)
      PORTNUM=$(lsscsi -bS 2>/dev/null | awk '$3 != "0"' | grep -v - | grep "\[${PORT}:" | wc -l)
      USBDRIVES=$((USBDRIVES + PORTNUM))
    done
    writeConfigKey "device.usbdrives" "${USBDRIVES:-0}" "${USER_CONFIG_FILE}"
  fi

  # Write Disk Counts to Config
  DRIVES=$((SATADRIVES + SASDRIVES + SCSIDRIVES + RAIDDRIVES + USBDRIVES + MMCDRIVES + NVMEDRIVES))
  HARDDRIVES=$((SATADRIVES + SASDRIVES + SCSIDRIVES + RAIDDRIVES + NVMEDRIVES))
  writeConfigKey "device.satadrives" "${SATADRIVES}" "${USER_CONFIG_FILE}"
  writeConfigKey "device.scsidrives" "${SCSIDRIVES}" "${USER_CONFIG_FILE}"
  writeConfigKey "device.raiddrives" "${RAIDDRIVES}" "${USER_CONFIG_FILE}"
  writeConfigKey "device.usbdrives" "${USBDRIVES}" "${USER_CONFIG_FILE}"
  writeConfigKey "device.mmcdrives" "${MMCDRIVES}" "${USER_CONFIG_FILE}"
  writeConfigKey "device.nvmedrives" "${NVMEDRIVES}" "${USER_CONFIG_FILE}"
  writeConfigKey "device.drives" "${DRIVES}" "${USER_CONFIG_FILE}"
  writeConfigKey "device.harddrives" "${HARDDRIVES}" "${USER_CONFIG_FILE}"

  # Check for SATA Boot
  if [ "$(lspci -d ::106 2>/dev/null | wc -l)" -gt 0 ]; then
    LASTDRIVE=0
    while read -r D; do
      if [ "${BUS}" = "sata" ] && [ "${MEV}" != "physical" ] && [ "${D}" -eq 0 ]; then
        MAXDISKS=${DRIVES}
        echo -n "${D}>${MAXDISKS}:" >>"${TMP_PATH}/remap"
      elif [ "${D}" -ne "${LASTDRIVE}" ]; then
        echo -n "${D}>${LASTDRIVE}:" >>"${TMP_PATH}/remap"
        LASTDRIVE=$((LASTDRIVE + 1))
      else
        LASTDRIVE=$((D + 1))
      fi
    done < "${TMP_PATH}/ports"
  fi
  return
}

###############################################################################
# Select PortMap
function getmapSelection() {
  show_and_set_remap() {
    dialog --backtitle "$(backtitle)" --title "Sata Portmap" \
      --menu "Choose a Portmap for Sata!?\n* Recommended Option" 8 60 0 \
      1 "DiskIdxMap: Active Ports ${REMAP1}" \
      2 "DiskIdxMap: Max Ports ${REMAP2}" \
      3 "SataRemap: Remove empty Ports ${REMAP3}" \
      4 "AhciRemap: Remove empty Ports (new) ${REMAP4}" \
      5 "Set my own Portmap in Config" \
    2>"${TMP_PATH}/resp"
    [ $? -ne 0 ] && return 1
    resp="$(cat "${TMP_PATH}/resp" 2>/dev/null)"
    [ -z "${resp}" ] && return 1

    case ${resp} in
      1) writeConfigKey "arc.remap" "acports" "${USER_CONFIG_FILE}" ;;
      2) writeConfigKey "arc.remap" "maxports" "${USER_CONFIG_FILE}" ;;
      3) writeConfigKey "arc.remap" "remap" "${USER_CONFIG_FILE}" ;;
      4) writeConfigKey "arc.remap" "ahci" "${USER_CONFIG_FILE}" ;;
      5) writeConfigKey "arc.remap" "user" "${USER_CONFIG_FILE}" ;;
    esac
  }
  # Compute PortMap Options
  SATAPORTMAPMAX="$(awk '{print $1}' "${TMP_PATH}/drivesmax")"
  SATAPORTMAP="$(awk '{print $1}' "${TMP_PATH}/drivescon")"
  SATAREMAP="$(awk '{print $1}' "${TMP_PATH}/remap" | sed 's/.$//')"
  EXTERNALCONTROLLER="$(readConfigKey "device.externalcontroller" "${USER_CONFIG_FILE}")"

  if [ "${ARC_MODE}" = "config" ]; then
    # Show recommended Option to user
    if [ -n "${SATAREMAP}" ] && [ "${EXTERNALCONTROLLER}" = "true" ]; then
      REMAP2="*"
    elif [ -n "${SATAREMAP}" ] && [ "${EXTERNALCONTROLLER}" = "false" ]; then
      REMAP3="*"
    else
      REMAP1="*"
    fi
    show_and_set_remap
  else
    # Show recommended Option to user
    if [ -n "${SATAREMAP}" ] && [ "${EXTERNALCONTROLLER}" = "true" ]; then
      writeConfigKey "arc.remap" "maxports" "${USER_CONFIG_FILE}"
    elif [ -n "${SATAREMAP}" ] && [ "${EXTERNALCONTROLLER}" = "false" ]; then
      writeConfigKey "arc.remap" "remap" "${USER_CONFIG_FILE}"
    else
      writeConfigKey "arc.remap" "acports" "${USER_CONFIG_FILE}"
    fi
  fi
  # Check Remap for correct config
  REMAP="$(readConfigKey "arc.remap" "${USER_CONFIG_FILE}")"
  deleteConfigKey "cmdline.SataPortMap" "${USER_CONFIG_FILE}"
  deleteConfigKey "cmdline.DiskIdxMap" "${USER_CONFIG_FILE}"
  deleteConfigKey "cmdline.sata_remap" "${USER_CONFIG_FILE}"
  deleteConfigKey "cmdline.ahci_remap" "${USER_CONFIG_FILE}"

  case "${REMAP}" in
    "acports")
      writeConfigKey "cmdline.SataPortMap" "${SATAPORTMAP}" "${USER_CONFIG_FILE}"
      writeConfigKey "cmdline.DiskIdxMap" "${DISKIDXMAP}" "${USER_CONFIG_FILE}"
      ;;
    "maxports")
      writeConfigKey "cmdline.SataPortMap" "${SATAPORTMAPMAX}" "${USER_CONFIG_FILE}"
      writeConfigKey "cmdline.DiskIdxMap" "${DISKIDXMAPMAX}" "${USER_CONFIG_FILE}"
      ;;
    "remap")
      writeConfigKey "cmdline.sata_remap" "${SATAREMAP}" "${USER_CONFIG_FILE}"
      ;;
    "ahci")
      writeConfigKey "cmdline.ahci_remap" "${SATAREMAP}" "${USER_CONFIG_FILE}"
      ;;
  esac
  return
}

###############################################################################
# Get initial Disk Controller Info
function getdiskinfo() {
  # Check for Controller // 104=RAID // 106=SATA // 107=SAS // 100=SCSI // c03=USB // 108=NVMe // 805=MMC
  declare -A controllers=(
    [satacontroller]=106
    [sascontroller]=107
    [scsicontroller]=100
    [raidcontroller]=104
    [nvmecontroller]=108
    [mmccontroller]=805
    [usbcontroller]=c03
  )
  external_controller="false"
  for controller in "${!controllers[@]}"; do
    count=$(lspci -d ::${controllers[$controller]} 2>/dev/null | wc -l)
    writeConfigKey "device.${controller}" "${count:-0}" "${USER_CONFIG_FILE}"
    # Only mark specific controllers as external
    if [[ "${controller}" == "sascontroller" || "${controller}" == "scsicontroller" || "${controller}" == "raidcontroller" ]] && [ "${count}" -gt 0 ]; then
      for PCI in $(lspci -d ::${controllers[$controller]} 2>/dev/null | awk '{print $1}'); do
        PORT=$(readlink -f /sys/class/scsi_host/* 2>/dev/null | grep "${PCI}" | awk -F'/' '{print $NF}' | sed 's/host//' | sort -n)
        [ -z "${PORT}" ] && continue
        PORTNUM=$(lsscsi -bS 2>/dev/null | awk '$3 != "0"' | grep -v - | grep "\[${PORT}:" | wc -l)
        if [ "${PORTNUM:-0}" -gt 0 ]; then
          external_controller="true"
          break
        fi
      done
    fi
  done
  writeConfigKey "device.externalcontroller" "${external_controller}" "${USER_CONFIG_FILE}"
  return
}

###############################################################################
# PAS7700 (epyc7003ntb) storage mode, chosen before DSM is installed:
#   nvme    - DSM Enterprise's own layout (support_dual_pool from DSM): five
#             namespaces per NVMe drive, the system on them, dual pools. Needs
#             NVMe drives with namespace management (misc's nvme wrapper).
#   classic - support_dual_pool "no" and partition_curr_version "9": the DSM 7
#             system partition on every disk and ordinary storage pools, for
#             SATA, SAS/HBA, consumer NVMe or a mix (misc's canjoin library and
#             storagepanel's wizard fix take effect only in this mode).
# The two keys live in the user's synoinfo, so they reach DSM like any other.
function applyPasMode() {
  local MODE
  [ "$(readConfigKey "platform" "${USER_CONFIG_FILE}")" = "epyc7003ntb" ] || return 0
  MODE="$(readConfigKey "pasmode" "${USER_CONFIG_FILE}")"
  if [ "${MODE}" = "nvme" ]; then
    deleteConfigKey "synoinfo.\"support_dual_pool\"" "${USER_CONFIG_FILE}"
    deleteConfigKey "synoinfo.\"partition_curr_version\"" "${USER_CONFIG_FILE}"
  else
    # Classic is the default: most PAS7700 builds run on SATA/HBA or
    # consumer NVMe without namespace management.
    writeConfigKey "pasmode" "classic" "${USER_CONFIG_FILE}"
    writeConfigKey "synoinfo.\"support_dual_pool\"" "no" "${USER_CONFIG_FILE}"
    writeConfigKey "synoinfo.\"partition_curr_version\"" "9" "${USER_CONFIG_FILE}"
  fi
}

function pasModeMenu() {
  local MODE
  MODE="$(readConfigKey "pasmode" "${USER_CONFIG_FILE}")"
  [ "${MODE}" = "nvme" ] || MODE="classic"
  dialog --backtitle "$(backtitle)" --title "PAS Storage Mode" --colors \
    --default-item "${MODE}" \
    --menu "How DSM Enterprise lays out the disks.\n\Z1Choose before installing DSM:\Zn switching an installed\nPAS7700 is not supported and can stop DSM from booting.\nAn SSD cache is not supported in either mode." 0 0 0 \
    classic "Classic - SATA, SAS/HBA, consumer NVMe or mixed (default)" \
    nvme "NVMe only - DSM's dual pool on NVMe namespaces" \
    2>"${TMP_PATH}/resp"
  [ $? -ne 0 ] && return 1
  resp="$(cat "${TMP_PATH}/resp" 2>/dev/null)"
  [ -z "${resp}" ] && return 1
  [ "${resp}" = "${MODE}" ] && return 0
  writeConfigKey "pasmode" "${resp}" "${USER_CONFIG_FILE}"
  applyPasMode
  resetBuild
}

###############################################################################
# Get Network Info
function getnetinfo() {
  # Its own wait, not BOOTIPWAIT: that is the user's "Boot IP Waittime"
  # (bootipwait, up to 60 s), which this used to overwrite with 3, so the
  # menu and the next boot showed 3 afterwards.
  local NETWAIT=3
  IPCON=""
  ETHX="$(find /sys/class/net/ -mindepth 1 -maxdepth 1 -name 'eth*' -exec basename {} \; | sort -V)"
  for N in ${ETHX}; do
    COUNT=0
    while true; do
      # No carrier (or no such file): this NIC has no link, next one.
      CARRIER=$(cat "/sys/class/net/${N}/carrier" 2>/dev/null)
      if [ -z "${CARRIER}" ] || [ "${CARRIER}" -eq 0 ]; then
        break
      fi
      IP="$(getIP "${N}")"
      if [ -n "${IP}" ]; then
        if ! echo "${IP}" | grep -q "^169\.254\."; then
          IPCON="${IP}"
        fi
        break
      fi
      # A link but no address (a second port nobody configured, a DHCP
      # server that does not answer): wait NETWAIT seconds for one, then
      # go on. The counter was never checked and there was no pause, so
      # such a NIC spun this loop forever and the boot or automated build
      # hung right here.
      COUNT=$((COUNT + 1))
      [ "${COUNT}" -ge "${NETWAIT}" ] && break
      sleep 1
    done
  done
  IPCON="${IPCON:-noip}"
  return
}

###############################################################################
# Bootloader notifications: the loader's own messages, before DSM runs - Arc's
# config mode and DSM booting. Read at boot, so no rebuild is needed. DSM's
# notifications, from the notification system addon, are set in Arc Control.
function notificationMenu() {
  WEBHOOKNOTIFY="$(readConfigKey "arc.webhooknotify" "${USER_CONFIG_FILE}")"
  DISCORDNOTIFY="$(readConfigKey "arc.discordnotify" "${USER_CONFIG_FILE}")"
  # Submenu for notification type
  dialog --backtitle "$(backtitle)" --title "Notification Type" \
    --menu "Choose notification type:" 10 60 2 \
    1 "Webhook Notification (${WEBHOOKNOTIFY})" \
    2 "Discord Notification (${DISCORDNOTIFY})" \
    2>"${TMP_PATH}/resp"
  [ $? -ne 0 ] && return 1
  resp="$(cat "${TMP_PATH}/resp" 2>/dev/null)"
  [ -z "${resp}" ] && return

  MSG=""
  if [ "${resp}" -eq 1 ]; then
    MSG+="Please enter the webhook url.\n"
    MSG+="The webhook url must be a valid URL (Reference https://webhook-test.com/).\n"
    WEBHOOKURL="$(readConfigKey "arc.webhookurl" "${USER_CONFIG_FILE}")"
    while true; do
      dialog --backtitle "$(backtitle)" --title "WebhookNotification Settings" \
        --extra-button --extra-label "Test" \
        --form "${MSG}" 10 110 2 "webhookurl" 1 1 "${WEBHOOKURL}" 1 12 93 0 \
        2>"${TMP_PATH}/resp"
      RET=$?
      WEBHOOKURL="$(sed -n '1p' "${TMP_PATH}/resp" 2>/dev/null)"
      case ${RET} in
      0)
        # ok-button
        writeConfigKey "arc.webhooknotify" "true" "${USER_CONFIG_FILE}"
        writeConfigKey "arc.webhookurl" "${WEBHOOKURL}" "${USER_CONFIG_FILE}"
        break
        ;;
      3)
        # extra-button
        sendWebhook "${WEBHOOKURL}"
        ;;
      1)
        # cancel-button
        writeConfigKey "arc.webhooknotify" "false" "${USER_CONFIG_FILE}"
        writeConfigKey "arc.webhookurl" "" "${USER_CONFIG_FILE}"
        break
        ;;
      *)
        # no-button
        break
        ;;
      esac
      WEBHOOKNOTIFY="$(readConfigKey "arc.webhooknotify" "${USER_CONFIG_FILE}")"
    done
  elif [ "${resp}" -eq 2 ]; then
    while true; do
      DISCORDUSER="$(readConfigKey "arc.userid" "${USER_CONFIG_FILE}")"
      if [ -z "${DISCORDUSER}" ]; then
        dialog --backtitle "$(backtitle)" --title "Discord Notification" \
          --msgbox "Please register Access Token first!\n" 6 60
        break
      fi
      dialog --backtitle "$(backtitle)" --title "Discord Notification Settings" \
        --yes-label "Enable" --no-label "Disable" --extra-button --extra-label "Test" \
        --yesno "If you enable this, it will send you a notification to your Discord account after Arc or DSM is booted.\nDiscord ID: ${DISCORDUSER}\nYou can disable this at any time." 8 60 \
        2>"${TMP_PATH}/resp"
      RET=$?
      case ${RET} in
      0)
        # ok-button
        writeConfigKey "arc.discordnotify" "true" "${USER_CONFIG_FILE}"
        break
        ;;
      3)
        # extra-button (Test)
        sendDiscord "${DISCORDUSER}"
        ;;
      1)
        # cancel-button
        writeConfigKey "arc.discordnotify" "false" "${USER_CONFIG_FILE}"
        break
        ;;
      *)
        # no-button
        break
        ;;
      esac
      DISCORDNOTIFY="$(readConfigKey "arc.discordnotify" "${USER_CONFIG_FILE}")"
    done
  fi
  return
}

###############################################################################
# Remote Assistance Menu
function remoteAssistance() {
  # lock
  exec 911>"${TMP_PATH}/remote.lock"
  flock -n 911 || {
    MSG="Another instance is already running."
    dialog --colors --aspect 50 --title "Arc Assistance" --msgbox "${MSG}" 0 0
    exit 1
  }
  trap 'flock -u 911; rm -f "${TMP_PATH}/remote.lock"; clear; echo "Reinitializing..."; exec "${ARC_PATH}/init.sh"' EXIT INT TERM HUP

  # Start the remote assistance mode
  {
    printf "Press 'ctrl + c' to exit the assistance mode.\n"
    printf "Please give the following link to the assistant. (Click to open and copy)\n\n"
    sshx -q --name "Arc Assistance" 2>&1 &
    SSHX_PID=$!

    # Wait for the sshx process to finish or handle Ctrl+C
    wait ${SSHX_PID}
    if [ $? -ne 0 ]; then
      echo "Failed to generate the remote assistance link."
      while true; do sleep 1; done
    fi
  } | dialog --backtitle "$(backtitle)" --colors --aspect 50 --title "Arc Assistance" \
    --progressbox "Notice: Please keep this window open." 20 100 2>&1

  clear
  echo -e "Reinitializing..."
  rm -f "${TMP_PATH}/remote.lock"
  exec "${ARC_PATH}/init.sh"
}

###############################################################################
# Remote Assistance Boot Menu
function remoteAssistanceBootMenu() {
  while true; do
    dialog --backtitle "$(backtitle)" --title "Arc Assistance" \
      --yesno "Do you want to enable remote assistance at boot?" 5 60
    case $? in
      0)
        writeConfigKey "arc.remoteassistance" "true" "${USER_CONFIG_FILE}"
        break
        ;;
      1)
        writeConfigKey "arc.remoteassistance" "false" "${USER_CONFIG_FILE}"
        break
        ;;
      *)
        break
        ;;
    esac
  done
  return
}

###############################################################################
# Online Menu
function onlineMenu() {
  checkAccessToken
  while true; do
    ARC_UID="$(readConfigKey "arc.userid" "${USER_CONFIG_FILE}")"
    ARC_BACKUP="$(readConfigKey "arc.backup" "${USER_CONFIG_FILE}")"
    WEBHOOKNOTIFY="$(readConfigKey "arc.webhooknotify" "${USER_CONFIG_FILE}")"
    DISCORDNOTIFY="$(readConfigKey "arc.discordnotify" "${USER_CONFIG_FILE}")"

    # Check if the remote session is running
    if pgrep -f "sshx -q" 2>/dev/null; then
      REMOTE_SESSION_RUNNING=true
      REMOTE_SESSION_OPTION="Stop Remote Assistance Session"
    else
      REMOTE_SESSION_RUNNING=false
      REMOTE_SESSION_OPTION="Start Remote Assistance Session"
    fi

    rm -f "${TMP_PATH}/menu"
    write_menu_value 1 "Access Token" "$( [ -n "${ARC_UID}" ] && echo "registered" || echo "register" )"
    write_menu_value 2 "Config Online Backup" "$( [ "${ARC_BACKUP}" = "true" ] && echo "enabled" || echo "disabled" )"
    write_menu_value 3 "Notify Webhook / Discord" "$( [ "${WEBHOOKNOTIFY}" = "true" ] && echo "enabled" || echo "disabled" ) / $( [ "${DISCORDNOTIFY}" = "true" ] && echo "enabled" || echo "disabled" )"
    write_menu 4 "${REMOTE_SESSION_OPTION}"
    write_menu_value 5 "Start Remote Assistance at Boot" "$( [ "${REMOTEASSISTANCE}" = "true" ] && echo "enabled" || echo "disabled" )"

    dialog --backtitle "$(backtitle)" --title "Online Settings" --colors \
      --menu "Online Settings require Access Token registration" 20 55 2 \
      --file "${TMP_PATH}/menu" 2>"${TMP_PATH}/resp"
    [ $? -ne 0 ] && break
    resp="$(cat "${TMP_PATH}/resp" 2>/dev/null)"
    [ -z "${resp}" ] && break
    case ${resp} in
      1)
        if [ -n "${ARC_UID}" ]; then
          dialog --msgbox "Access Token is already registered." 5 40
        else
          registerAccessToken
        fi
        ;;
      2)
        [ "${ARC_BACKUP}" = "true" ] && ARC_BACKUP='false' || ARC_BACKUP='true'
        writeConfigKey "arc.backup" "${ARC_BACKUP}" "${USER_CONFIG_FILE}"
        ;;
      3)
        notificationMenu
        ;;
      4)
        if [ "${REMOTE_SESSION_RUNNING}" = true ]; then
          # Stop the remote session
          pkill -f "sshx -q"
          dialog --msgbox "Remote Assistance Session stopped." 5 40
        else
          # Start the remote session
          remoteAssistance
        fi
        ;;
      5)
        remoteAssistanceBootMenu
        ;;
    esac
  done
  return
}

###############################################################################
# Recover DSM files
function recoverDSM() {
  DSMROOTS="$(findDSMRoot)"
  [ -z "${DSMROOTS}" ] && return
  # Every way out of the loop unmounts md0 first: one left mounted was
  # mounted over by the next DSM function, and stayed mounted until the
  # loader shut down.
  RESTORED="false"
  mkdir -p "${TMP_PATH}/mdX"
  for I in ${DSMROOTS}; do
    T="$(blkid -o value -s TYPE "${I}" 2>/dev/null | sed 's/linux_raid_member/ext4/')"
    mount -t "${T:-ext4}" "${I}" "${TMP_PATH}/mdX"
    if [ $? -ne 0 ]; then
      dialog --backtitle "$(backtitle)" --title "Mount Error" \
        --msgbox "Failed to mount ${I} to ${TMP_PATH}/mdX. Recovery is not possible." 0 0
      rmdir "${TMP_PATH}/mdX" 2>/dev/null
      return
    fi
    MODEL=""
    PRODUCTVER=""
    BACKUP_CONFIG="${TMP_PATH}/mdX/usr/arc/backup/p1/user-config.yml"

    # No backup here: the next DSM system partition may have one.
    if [ ! -f "${BACKUP_CONFIG}" ]; then
      umount "${TMP_PATH}/mdX"
      continue
    fi

    MODEL="$(readConfigKey "model" "${BACKUP_CONFIG}")"
    PRODUCTVER="$(readConfigKey "productver" "${BACKUP_CONFIG}")"
    if [ -n "${MODEL}" ] && [ -n "${PRODUCTVER}" ]; then
      TEXT="Model: ${MODEL}\nVersion: ${PRODUCTVER}"
      PLATFORM="$(readConfigKey "platform" "${BACKUP_CONFIG}")"
      TEXT+="\nPlatform: ${PLATFORM}"
      SN="$(readConfigKey "sn" "${BACKUP_CONFIG}")"
      TEXT+="\nSerial: ${SN}"
      ARC_PATCH="$(readConfigKey "arc.patch" "${BACKUP_CONFIG}")"
      TEXT+="\nArc Patch: ${ARC_PATCH}"
      KERNEL="$(readConfigKey "kernel" "${BACKUP_CONFIG}")"
      TEXT+="\nKernel: ${KERNEL}"
      CONFDONE="$(readConfigKey "arc.confdone" "${BACKUP_CONFIG}")"
      dialog --backtitle "$(backtitle)" --title "Config found" \
        --aspect 18 --msgbox "${TEXT}" 0 0
      if [ $? -ne 0 ]; then
        umount "${TMP_PATH}/mdX"
        rmdir "${TMP_PATH}/mdX" 2>/dev/null
        return
      fi
      cp -raf "${TMP_PATH}/mdX/usr/arc/backup/p1/"* "${PART1_PATH}" 2>/dev/null
      cp -raf "${TMP_PATH}/mdX/usr/arc/backup/p2/"* "${PART2_PATH}" 2>/dev/null
      umount "${TMP_PATH}/mdX"
      RESTORED="true"
      resetBuild
      break
    fi
    umount "${TMP_PATH}/mdX"
  done
  rmdir "${TMP_PATH}/mdX" 2>/dev/null
  # Without a backup restored there is nothing to reload: it said
  # "Restore successful!" and restarted init whenever the loader had a
  # config of its own.
  if [ "${RESTORED}" != "true" ]; then
    dialog --backtitle "$(backtitle)" --title "Restore Arc" \
      --msgbox "No Arc backup found on the DSM system partition." 0 0
    return 1
  fi
  if [ -f "${USER_CONFIG_FILE}" ]; then
    PRODUCTVER="$(readConfigKey "productver" "${USER_CONFIG_FILE}")"
    if [ -n "${PRODUCTVER}" ]; then
      PLATFORM="$(readConfigKey "platform" "${USER_CONFIG_FILE}")"
      KVER="$(readConfigKey "platforms.${PLATFORM}.productvers.\"${PRODUCTVER}\".kver" "${P_FILE}")"
      KPRE="$(readConfigKey "platforms.${PLATFORM}.productvers.\"${PRODUCTVER}\".kpre" "${P_FILE}")"
      if [ "${KERNEL}" != "official" ]; then
        dialog --backtitle "$(backtitle)" --title "Kernel" \
          --infobox "Switching Kernel to ${KERNEL}! Stay patient..." 3 60
        if [ "${ODP}" = "true" ]; then
          ODP="false"
          writeConfigKey "odp" "${ODP}" "${USER_CONFIG_FILE}"
        fi
      fi
      if [ -n "${PLATFORM}" ] && [ -n "${KPRE:+${KPRE}-}${KVER}" ]; then
        writeConfigKey "modules" "{}" "${USER_CONFIG_FILE}"
        mergeConfigModules "$(getAllModules "${PLATFORM}" "${KPRE:+${KPRE}-}${KVER}" | awk '{print $1}')" "${USER_CONFIG_FILE}"
      fi
    fi
    dialog --backtitle "$(backtitle)" --title "Restore Arc" \
      --aspect 18 --infobox "Restore successful! -> Reload Arc Init now" 3 50
    sleep 3
    rm -f "${HOME}/.initialized" && exec init.sh
  fi
}

###############################################################################
# Clean DSM Root
function cleanDSMRoot() {
  DSMROOTS="$(findDSMRoot)"
  if [ -z "${DSMROOTS}" ]; then
    dialog --backtitle "$(backtitle)" --title "Clean Cache" \
    --aspect 18 --infobox "No DSM root found." 3 50
    return
  fi
  mkdir -p "${TMP_PATH}/mdX"
  CLEAN=0
  for I in ${DSMROOTS}; do
    T="$(blkid -o value -s TYPE "${I}" 2>/dev/null | sed 's/linux_raid_member/ext4/')"
    mount -t "${T:-ext4}" "${I}" "${TMP_PATH}/mdX"
    if [ $? -ne 0 ]; then
      dialog --backtitle "$(backtitle)" --title "Clean Cache" \
        --msgbox "Failed to mount ${I}. Cleanup is not possible." 0 0
      rmdir "${TMP_PATH}/mdX" 2>/dev/null
      return
    fi
    if [ -d "${TMP_PATH}/mdX/etc" ]; then
      for CDIR in "@autoupdate" "upd@te" ".log.junior"; do
        # ls -A on the directory: the quoted "dir/*" this tested never
        # expanded, so ls always failed and nothing was ever cleaned. find
        # takes the dot files too, which dir/* left behind.
        if [ -n "$(ls -A "${TMP_PATH}/mdX/${CDIR}" 2>/dev/null)" ]; then
          find "${TMP_PATH}/mdX/${CDIR:?}" -mindepth 1 -maxdepth 1 -exec rm -rf {} + 2>/dev/null
          CLEAN=1
        fi
      done
      sync
      sleep 2
    fi
    # Unmounted whether or not it was DSM's: one with no etc stayed
    # mounted under the next.
    umount -f "${TMP_PATH}/mdX" 2>/dev/null
  done
  rmdir "${TMP_PATH}/mdX" 2>/dev/null
  if [ "${CLEAN}" -eq 0 ]; then
    dialog --backtitle "$(backtitle)" --title "Clean Cache" \
    --infobox "Nothing to clean." 0 0
  else
    dialog --backtitle "$(backtitle)" --title "Clean Cache" \
    --infobox "Cleanup completed successfully." 0 0
  fi
}

###############################################################################
# Screen Timeout
function setScreenTimeout() {
  CONSOLEBLANK="$(readConfigKey "arc.consoleblank" "${USER_CONFIG_FILE}")"
  dialog --backtitle "$(backtitle)" --title "Screen Timeout" \
    --inputbox "Set screen timeout in seconds (0 = never turn off):" 8 60 "${CONSOLEBLANK:-0}" 2>"${TMP_PATH}/resp"
  [ $? -ne 0 ] && return
  resp="$(cat "${TMP_PATH}/resp" 2>/dev/null)"
  [ -z "${resp}" ] && return
  CONSOLEBLANK="${resp}"
  writeConfigKey "arc.consoleblank" "${CONSOLEBLANK}" "${USER_CONFIG_FILE}"
}

###############################################################################
# Command-line interface handler
# Allows calling functions directly: arc-functions.sh functionName [args...]
if [ "${BASH_SOURCE[0]}" = "${0}" ]; then
  # Script is being executed directly, not sourced
  FUNCTION_NAME="${1}"
  shift

  # Try to call the function if it exists
  if type "${FUNCTION_NAME}" >/dev/null 2>&1; then
    "${FUNCTION_NAME}" "$@"
  else
    echo "Error: Function '${FUNCTION_NAME}' not found."
    echo "Usage: $0 <function_name> [arguments...]"
    exit 1
  fi
fi
