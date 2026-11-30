#!/usr/bin/env bash
#
# Copyright (C) 2026 AuxXxilium <https://github.com/AuxXxilium>
#
# This is free software, licensed under the MIT License.
# See /LICENSE for more information.
#

###############################################################################
# Overlay Init Section
[[ -z "${ARC_PATH}" || ! -d "${ARC_PATH}/include" ]] && ARC_PATH="$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd)"

. "${ARC_PATH}/arc-functions.sh"

# Check System
updateCheck
systemCheck
readData

###############################################################################
# Mounts backtitle dynamically
function backtitle() {
  BACKTITLE="${ARC_TITLE}"
  if [ -n "${NEWTAG}" ] && [ "${ARC_VERSION}" != "${NEWTAG}" ]; then
    BACKTITLE+=" > ${NEWTAG}"
  fi
  BACKTITLE+=" | "
  if [ "${ARC_OFFLINE}" = "true" ]; then
    BACKTITLE+="${IPCON} (offline) | "
  else
    BACKTITLE+="${IPCON:-(no IP)} | "
  fi
  BACKTITLE+="${MODEL:-(Model)} | "
  [ -n "${BUILDNUM}" ] && BACKTITLE+="${PRODUCTVER:-(Version)} (${BUILDNUM}$([ "${SMALLNUM:-0}" = "0" ] || echo "u${SMALLNUM:-0}")) | " || BACKTITLE+="${PRODUCTVER:-(Version)} | "

  if [ "${ARC_PATCH}" = "true" ]; then
    PATCH_STATUS="Arc"
  elif [ "${ARC_PATCH}" = "user" ]; then
    PATCH_STATUS="User"
  else
    PATCH_STATUS="Random"
  fi
  BACKTITLE+="SN/MAC: ${PATCH_STATUS} | "

  BACKTITLE+="Config: $( [ "${CONFDONE}" = "true" ] && echo "yes" || echo "no" ) | "
  BACKTITLE+="Build: $( [ "${BUILDDONE}" = "true" ] && echo "yes" || echo "no" ) | "
  BACKTITLE+="Boot: ${MEV} (${BUS}) | "
  BACKTITLE+="KB: ${KEYMAP}"
  arc_mode
  echo "${BACKTITLE}"
}

###############################################################################
# Main loop
if [ "${ARC_MODE}" = "update" ] || [ "${ARC_MODE}" = "automated" ]; then
  LOCKFILE="/tmp/arc_menu.lock"
  exec 200>"$LOCKFILE"
  flock -n 200 || {
    echo "Another Arc instance is running in ${ARC_MODE} mode."
    exit 1
  }
fi

if [ "${ARC_MODE}" = "update" ]; then
  if [ "${ARC_OFFLINE}" != "true" ]; then
    updateLoader "false"
  else
    dialog --backtitle "$(backtitle)" --title "Arc Update" \
      --infobox "Update is not possible in Offline Mode!" 5 40
    sleep 3
    exec reboot
  fi
elif [ "${ARC_MODE}" = "automated" ]; then
  if [ "${BUILDDONE}" = "false" ]; then
    arcModel
  else
    makearc
  fi
elif [ "${ARC_MODE}" = "config" ]; then
  [ "${CONFDONE}" = "true" ] && NEXT="2" || NEXT="1"
  [ "${BUILDDONE}" = "true" ] && NEXT="3" || NEXT="1"
  while true; do
    rm -f "${TMP_PATH}/menu" "${TMP_PATH}/resp" >/dev/null 2>&1 || true

    write_menu "=1" "\Z4===== Main =====\Zn"
    write_menu "1" "Choose Model"

    if [ "${CONFDONE}" = "true" ]; then
      write_menu "2" "Build Loader"
    fi

    if [ "${BUILDDONE}" = "true" ] && [ -f "${MOD_ZIMAGE_FILE}" ] && [ -f "${MOD_RDGZ_FILE}" ]; then
      write_menu "3" "Boot Loader"
    fi

    write_menu "=2" "\Z4===== Info =====\Zn"
    write_menu "a" "Sysinfo"
    write_menu "A" "Networkdiag"
    
    if [ "${CONFDONE}" = "true" ]; then
      if [ "${ARCOPTS}" = "true" ]; then
        write_menu "5" "\Z1Hide Arc Options\Zn"
        write_menu "b" "Addons"
        write_menu "d" "Modules"
        write_menu_value "e" "Version" "${PRODUCTVER:-unknown}"
        write_menu_value "p" "SN/Mac" "$( [ "${ARC_PATCH}" = "true" ] && echo "Arc" || [ "${ARC_PATCH}" = "user" ] && echo "User" || echo "Random" )"

        if [ "${DT}" = "false" ] && [ "${SATACONTROLLER}" -gt 0 ]; then
          write_menu "S" "PortMap (Sata Controller)"
        fi

        addons_list="$(readConfigMap "addons" "${USER_CONFIG_FILE}")"
        if echo "${addons_list}" | grep -q "cpufreqscaling"; then
          GOVERNOR="$(readConfigKey "governor" "${USER_CONFIG_FILE}")"
          write_menu_value "g" "Scaling Governor" "${GOVERNOR:-performance}"
        fi

        # sortnetif is a system addon: the order is always kept, and this picks
        # which ports come first. One NIC has no order to pick.
        if [ "$(find /sys/class/net/ -mindepth 1 -maxdepth 1 -name 'eth*' 2>/dev/null | wc -l)" -gt 1 ]; then
          SORTNETIF="$(readConfigKey "sortnetif" "${USER_CONFIG_FILE}")"
          # A count here says nothing useful - the picker never asks about the
          # last NIC, so a complete order always falls short of the total and
          # looks half done. The order itself is shown in the picker.
          write_menu_value "H" "NIC Order" "$( [ -n "${SORTNETIF}" ] && echo "custom" || echo "automatic" )"
        fi

        if echo "${addons_list}" | grep -q "sensors" && checkPWMSignal; then
          FANCONTROL="$(readConfigKey "fancontrol" "${USER_CONFIG_FILE}")"
          write_menu_value "P" "Fan Control" "$( [ "${FANCONTROL}" = "true" ] && echo "enabled" || echo "disabled" )"
        fi

        if is_in_array "${PLATFORM}" "${IGFXRL[@]}" && { [ -n "$(getIgpuId)" ] || [ -n "$(getAmdGpuId)" ]; }; then
          IOMMUPT="$(readConfigKey "iommupt" "${USER_CONFIG_FILE}")"
          write_menu_value "v" "GPU Passthrough (IOMMU)" "$( [ "${IOMMUPT}" = "true" ] && echo "use in VM" || echo "use in DSM" )"
        fi

        if isCustomKernelPlatform "${PLATFORM}"; then
          KERNEL="$(readConfigKey "kernel" "${USER_CONFIG_FILE}")"
          write_menu_value "K" "Kernel" "${KERNEL}"
        fi

        if [ "${PLATFORM}" = "epyc7003ntb" ]; then
          PASMODE="$(readConfigKey "pasmode" "${USER_CONFIG_FILE}")"
          write_menu_value "9" "PAS Storage Mode" "$( [ "${PASMODE}" = "nvme" ] && echo "NVMe only" || echo "classic (SATA/HBA)" )"
        fi

        # Every platform: non-DT through disks.sh (usbportcfg=0), DT through redpill, which retypes the USB
        # hosts to SATA - on 5.x, and on 4.4 where its libata guard is in (otherwise it logs why and USB
        # disks stay USB).
        write_menu_value "h" "USB Disks internal" "$( [ "${USBMOUNT}" = "true" ] && echo "enabled" || echo "disabled" )"

        if [ "${DT}" = "true" ]; then
          write_menu "o" "DTS Map Options"
        fi
      else
        write_menu "5" "\Z1Show Arc Options\Zn"
      fi

      if [ "${BOOTOPTS}" = "true" ]; then
        write_menu "6" "\Z1Hide Boot Options\Zn"
        write_menu "f" "Bootscreen Options"
        write_menu_value "Y" "Screen Timeout" "${CONSOLEBLANK}"
        write_menu_value "m" "Boot Kernelload" "${KERNELLOAD}"
        write_menu_value "W" "Ramdisk Compression" "$( [ "${RD_COMPRESSED}" = "true" ] && echo "enabled" || echo "disabled" )"
        write_menu_value "X" "Sata DOM" "${SATADOM}"
        write_menu_value "u" "LKM" "${LKM}"
        write_menu_value "E" "eMMC Boot Support" "$( [ "${EMMCBOOT}" = "true" ] && echo "enabled" || echo "disabled" )"
        if [ "${DIRECTBOOT}" = "false" ]; then
          write_menu_value "i" "Boot IP Waittime" "${BOOTIPWAIT}"
        fi
        write_menu_value "q" "Directboot" "$( [ "${DIRECTBOOT}" = "true" ] && echo "enabled" || echo "disabled" )"
      else
        write_menu "6" "\Z1Show Boot Options\Zn"
      fi

      if [ "${DSMOPTS}" = "true" ]; then
        write_menu "7" "\Z1Hide DSM Options\Zn"
        write_menu "j" "Cmdline"
        write_menu "k" "Synoinfo"
        write_menu "N" "Add new User"
        write_menu "t" "Change User Password"
        write_menu "s" "Allow Downgrade DSM"
        write_menu "J" "Reset Network Config"
        write_menu "T" "Delete Scheduled Tasks"
        write_menu "r" "Delete Blocked IP Database"
        write_menu "G" "Clean DSM Update Cache"
        write_menu "R" "Force enable SSH"
        write_menu_value "O" "Official Drivers" "$( [ "${ODP}" = "true" ] && echo "enabled" || echo "disabled" )"
        write_menu "l" "Edit User Config"
      else
        write_menu "7" "\Z1Show DSM Options\Zn"
      fi
    fi

    if [ "${LOADEROPTS}" = "true" ]; then
      write_menu "8" "\Z1Hide Loader Options\Zn"
      write_menu_value "c" "Offline Mode" "$( [ "${ARC_OFFLINE}" = "true" ] && echo "enabled" || echo "disabled" )"
      write_menu "D" "StaticIP for Loader/DSM"
      write_menu "U" "Change Loader Password"
      write_menu "Z" "Change Loader Ports"
      write_menu "w" "Reset Loader to Defaults"
      write_menu "L" "Grep Logs from dbgutils"
      write_menu "B" "Grep DSM Config from Backup"
      write_menu "=3" "\Z1== Edit with caution! ==\Zn"
      write_menu "C" "Clone Loader to another Disk"
      write_menu "n" "Grub Bootloader Config"
      write_menu "y" "Choose a Keymap for Loader"
      write_menu "F" "\Z1Format Disks\Zn"
      write_menu_value "M" "\Z1Development Mode\Zn" "$( [ "${DEVELOPMENT_MODE}" = "true" ] && echo "enabled" || echo "disabled" )"
    else
      write_menu "8" "\Z1Show Loader Options\Zn"
    fi

    write_menu "=4" "\Z4===== Misc =====\Zn"
    if [ "${ARC_OFFLINE}" != "true" ]; then
      write_menu "Q" "Online Options"
    fi
    write_menu "x" "Backup/Restore/Recovery"
    write_menu "z" "Update"
    write_menu "I" "Power & Service"
    write_menu "V" "Credits"
    [ "$TERM" != "xterm-256color" ] && WEBCONFIG="Webconfig: http://${IPCON}:${HTTPPORT:-7080}" || WEBCONFIG=""
    dialog --clear --default-item ${NEXT} --backtitle "$(backtitle)" --title "Advanced UI" --colors \
      --help-button --help-label "Exit" \
      --menu "${WEBCONFIG}" 0 0 0 --file "${TMP_PATH}/menu" \
      2>"${TMP_PATH}/resp"
    RET=$?
    case ${RET} in
      0)
        resp="$(cat "${TMP_PATH}/resp" 2>/dev/null)"
        # `continue`, not `return`: this loop is at script top level, not in a
        # function, so `return` printed an error and fell through to the redraw
        # instead of leaving -- which read as the UI hanging.
        [ -z "${resp}" ] && continue
        # dialog has no unselectable row, so the `===== Main =====` headings
        # are ordinary items and OK on one returns its tag. Treat that as a
        # no-op: redraw without touching NEXT, so the cursor stays on the
        # heading the user is sitting on. The tags are numbered (=1, =2, ...)
        # because --default-item matches the first row with a given tag, and
        # with all four sharing `=` the cursor jumped to the topmost one.
        case "${resp}" in
          =*) continue ;;
        esac
        # Remember where the cursor was before dispatching, so a tag that no
        # branch below matches still leaves the cursor where it was.
        NEXT="${resp}"
        case ${resp} in
          # Main Section
          1) arcModel; NEXT="2" ;;
          2)
            if [ -f "${ORI_ZIMAGE_FILE}" ] || [ -f "${ORI_RDGZ_FILE}" ] || [ -f "${MOD_ZIMAGE_FILE}" ] || [ -f "${MOD_RDGZ_FILE}" ]; then
              rm -f "${ORI_ZIMAGE_FILE}" "${ORI_RDGZ_FILE}" "${MOD_ZIMAGE_FILE}" "${MOD_RDGZ_FILE}" >/dev/null 2>&1 || true
            fi
            makearc
            NEXT="3"
            ;;
          3) bootcheck; NEXT="3" ;;
          # Info Section
          a) sysinfo; NEXT="a" ;;
          A) networkdiag; NEXT="A" ;;
          # System Section
          5)
            [ "${ARCOPTS}" = "true" ] && ARCOPTS='false' || ARCOPTS='true'
            NEXT="5"
            ;;
          b) addonMenu; NEXT="b" ;;
          d) modulesMenu; NEXT="d" ;;
          e)
            # shellcheck disable=SC2034 # read by arcVersion
            ONLYVERSION="true"
            writeConfigKey "productver" "" "${USER_CONFIG_FILE}"
            arcVersion
            NEXT="e"
            ;;
          p)
            # shellcheck disable=SC2034 # read by arcPatch
            ONLYPATCH="true"
            arcPatch
            NEXT="p"
            ;;
          S) storageMenu; NEXT="S" ;;
          g) governorSelection; NEXT="g" ;;
          H) sortnetifMenu; NEXT="H" ;;
          K)
            PLATFORM="$(readConfigKey "platform" "${USER_CONFIG_FILE}")"
            PRODUCTVER="$(readConfigKey "productver" "${USER_CONFIG_FILE}")"
            KERNEL="$(readConfigKey "kernel" "${USER_CONFIG_FILE}")"
            KVER="$(readConfigKey "platforms.${PLATFORM}.productvers.\"${PRODUCTVER}\".kver" "${P_FILE}")"
            KPRE="$(readConfigKey "platforms.${PLATFORM}.productvers.\"${PRODUCTVER}\".kpre" "${P_FILE}")"
            KOPTS=("official" "Synology stock kernel (${KVER})")
            [ -f "${CUSTOM_PATH}/bzImage-${PLATFORM}-${KPRE:+${KPRE}-}${KVER}-legacy.gz" ] && KOPTS+=("legacy" "hybrid cpu support, better hardware support, optimized")
            KMSG="Choose a kernel:"
            [ "${PLATFORM}" = "epyc7003ntb" ] && KMSG="${PASKERNELNOTE}\n\n${KMSG}"
            dialog --backtitle "$(backtitle)" --title "Kernel" --colors \
              --default-item "${KERNEL}" --menu "${KMSG}" 0 0 0 \
              "${KOPTS[@]}" \
              2>"${TMP_PATH}/resp"
            resp="$(cat "${TMP_PATH}/resp" 2>/dev/null)"
            if [ -n "${resp}" ] && [ "${resp}" != "${KERNEL}" ] && confirmPasKernelSwitch; then
              KERNEL="${resp}"
              writeConfigKey "kernel" "${KERNEL}" "${USER_CONFIG_FILE}"
              applyPasKernelSynoinfo
              dialog --backtitle "$(backtitle)" --title "Kernel" \
                --infobox "Switching Kernel to ${KERNEL}! Stay patient..." 3 60
              if [ "${ODP}" = "true" ]; then
                ODP="false"
                writeConfigKey "odp" "${ODP}" "${USER_CONFIG_FILE}"
              fi
              if [ -n "${PLATFORM}" ] && [ -n "${KPRE:+${KPRE}-}${KVER}" ]; then
                writeConfigKey "modules" "{}" "${USER_CONFIG_FILE}"
                mergeConfigModules "$(getAllModules "${PLATFORM}" "${KPRE:+${KPRE}-}${KVER}" | awk '{print $1}')" "${USER_CONFIG_FILE}"
              fi
              resetBuild
            fi
            NEXT="K"
            ;;
          h)
            [ "${USBMOUNT}" = "true" ] && USBMOUNT='false' || USBMOUNT='true'
            writeConfigKey "usbmount" "${USBMOUNT}" "${USER_CONFIG_FILE}"
            resetBuild
            NEXT="h"
            ;;
          P) fancontrolSelection; NEXT="P" ;;
          9) pasModeMenu; NEXT="9" ;;
          v) iommuptSelection; NEXT="v" ;;
          o) dtsMenu; NEXT="o" ;;
          # Boot Section
          6)
            [ "${BOOTOPTS}" = "true" ] && BOOTOPTS='false' || BOOTOPTS='true'
            NEXT="6"
            ;;
          f) bootScreen; NEXT="f" ;;
          Y) setScreenTimeout; NEXT="Y" ;;
          m)
            [ "${KERNELLOAD}" = "kexec" ] && KERNELLOAD='power' || KERNELLOAD='kexec'
            writeConfigKey "kernelload" "${KERNELLOAD}" "${USER_CONFIG_FILE}"
            NEXT="m"
            ;;
          W)
            RD_COMPRESSED=$([ "${RD_COMPRESSED}" = "true" ] && echo 'false' || echo 'true')
            writeConfigKey "rd-compressed" "${RD_COMPRESSED}" "${USER_CONFIG_FILE}"
            resetBuild
            NEXT="W"
            ;;
          X) satadomMenu; NEXT="X" ;;
          u)
            [ "${LKM}" = "prod" ] && LKM='dev' || LKM='prod'
            writeConfigKey "lkm" "${LKM}" "${USER_CONFIG_FILE}"
            resetBuildstatus
            NEXT="u"
            ;;
          E)
            [ "${EMMCBOOT}" = "true" ] && EMMCBOOT='false' || EMMCBOOT='true'
            if [ "${EMMCBOOT}" = "false" ]; then
              writeConfigKey "emmcboot" "false" "${USER_CONFIG_FILE}"
              deleteConfigKey "synoinfo.disk_swap" "${USER_CONFIG_FILE}"
              deleteConfigKey "synoinfo.supportraid" "${USER_CONFIG_FILE}"
              deleteConfigKey "synoinfo.support_emmc_boot" "${USER_CONFIG_FILE}"
              deleteConfigKey "synoinfo.support_install_only_dev" "${USER_CONFIG_FILE}"
            elif [ "${EMMCBOOT}" = "true" ]; then
              writeConfigKey "emmcboot" "true" "${USER_CONFIG_FILE}"
              writeConfigKey "synoinfo.disk_swap" "no" "${USER_CONFIG_FILE}"
              writeConfigKey "synoinfo.supportraid" "no" "${USER_CONFIG_FILE}"
              writeConfigKey "synoinfo.support_emmc_boot" "yes" "${USER_CONFIG_FILE}"
              writeConfigKey "synoinfo.support_install_only_dev" "yes" "${USER_CONFIG_FILE}"
            fi
            resetBuild
            NEXT="E"
            ;;
          i) bootipwaittime; NEXT="i" ;;
          q)
            [ "${DIRECTBOOT}" = "false" ] && DIRECTBOOT='true' || DIRECTBOOT='false'
            grub-editenv "${USER_GRUBENVFILE}" create
            writeConfigKey "directboot" "${DIRECTBOOT}" "${USER_CONFIG_FILE}"
            NEXT="q"
            ;;
          # DSM Section
          7)
            [ "${DSMOPTS}" = "true" ] && DSMOPTS='false' || DSMOPTS='true'
            NEXT="7"
            ;;
          j) cmdlineMenu; NEXT="j" ;;
          k) synoinfoMenu; NEXT="k" ;;
          N) addNewDSMUser; NEXT="N" ;;
          t) resetPassword; NEXT="t" ;;
          s) downgradeMenu; NEXT="s" ;;
          J) resetDSMNetwork; NEXT="J" ;;
          T) disablescheduledTasks; NEXT="T" ;;
          r) removeBlockIPDB; NEXT="r" ;;
          G) cleanDSMRoot; NEXT="G" ;;
          R) forceEnableDSMTelnetSSH; NEXT="R" ;;
          O)
            [ "${ODP}" = "false" ] && ODP='true' || ODP='false'
            writeConfigKey "odp" "${ODP}" "${USER_CONFIG_FILE}"
            resetBuild
            NEXT="O"
            ;;
          l) editUserConfig; NEXT="l" ;;
          # Loader Section
          8)
            [ "${LOADEROPTS}" = "true" ] && LOADEROPTS='false' || LOADEROPTS='true'
            NEXT="8"
            ;;
          c)
            ARC_OFFLINE=$([ "${ARC_OFFLINE}" = "true" ] && echo 'false' || echo 'true')
            writeConfigKey "arc.offline" "${ARC_OFFLINE}" "${USER_CONFIG_FILE}"
            [ "${ARC_OFFLINE}" = "false" ] && exec arc.sh
            NEXT="c"
            ;;
          D) staticIPMenu; NEXT="D" ;;
          U) loaderPassword; NEXT="U" ;;
          Z) loaderPorts; NEXT="Z" ;;
          w) resetLoader; NEXT="w" ;;
          L) greplogs; NEXT="L" ;;
          B) getbackup; NEXT="B" ;;
          C) cloneLoader; NEXT="C" ;;
          n) editGrubCfg; NEXT="n" ;;
          y) keymapMenu; NEXT="y" ;;
          F) formatDisks; NEXT="F" ;;
          M)
            [ "${DEVELOPMENT_MODE}" = "true" ] && DEVELOPMENT_MODE='false' || DEVELOPMENT_MODE='true'
            writeConfigKey "arc.dev" "${DEVELOPMENT_MODE}" "${USER_CONFIG_FILE}"
            dialog --backtitle "$(backtitle)" --title "Development Mode" \
              --infobox "Rebooting to Development Mode! Stay patient..." 3 50
            sleep 2
            rebootTo config
            ;;
          # Misc Settings
          Q) onlineMenu; NEXT="Q" ;;
          x) backupMenu; NEXT="x" ;;
          z) updateMenu; NEXT="z" ;;
          I) rebootMenu; NEXT="I" ;;
          V) credits; NEXT="V" ;;
        esac
        ;;
      *)
        break
        ;;
    esac
  done
  clear
else
  echo "Unknown Mode: ${ARCMODE} - Rebooting to Config Mode"
  sleep 3
  rebootTo config
fi

# Inform user
echo -e "Call \033[1;34marc.sh\033[0m to configure Loader"
echo
echo -e "Web Config: \033[1;34mhttp://${IPCON}:${HTTPPORT:-7080}\033[0m"
echo
echo -e "SSH Access:"
echo -e "IP: \033[1;34m${IPCON}\033[0m"
echo -e "User: \033[1;34mroot\033[0m"
echo -e "Password: \033[1;34marc\033[0m"
echo
