#!/bin/bash
#
# arcvm: runs the Arc or Arx DSM loader in QEMU/KVM inside a container.
#
# The image carries no loader. The first start fetches the latest release
# of ${LOADER} from GitHub, checks it against the SHA-256 the release
# lists, and unpacks it to ${STORAGE}/loader.img. Every later start boots
# that same file: it holds the loader's config, its build and DSM's own
# kernel and ramdisk (synoboot), so it is never replaced from here. The
# loader updates itself; AUTO_UPDATE=1 only asks it to (see autoUpdate).
#
set -Eeuo pipefail

LOADER="${LOADER:-arc}"
LOADER_VERSION="${LOADER_VERSION:-latest}"
STORAGE="${STORAGE:-/storage}"
RAM_SIZE="${RAM_SIZE:-4G}"
CPU_CORES="${CPU_CORES:-2}"
DISK_SIZE="${DISK_SIZE:-32G}"
DISK_FMT="${DISK_FMT:-qcow2}"
BOOT_MODE="${BOOT_MODE:-legacy}"
NETWORK="${NETWORK:-user}"
NET_IFACE="${NET_IFACE:-eth0}"
case "${LOADER}" in
arc) LOADER_PORTS="7080,7304,7681" ;;
*) LOADER_PORTS="7080" ;;
esac
# DSM: SSH, HTTP(S), SMB, DSM, Synology Drive; plus the loader's own.
USER_PORTS="${USER_PORTS:-22,80,139,443,445,5000,5001,6690,${LOADER_PORTS}}${USER_PORTS_EXTRA:+,${USER_PORTS_EXTRA}}"
KVM="${KVM:-auto}"
VNC="${VNC:-0}"
AUTO_UPDATE="${AUTO_UPDATE:-0}"
SHUTDOWN_TIMEOUT="${SHUTDOWN_TIMEOUT:-110}"
ARX_PASSWORD="${ARX_PASSWORD:-arx}"
REPO="${REPO:-AuxXxilium/${LOADER}}"

RUN=/run/arcvm
IMG="${STORAGE}/loader.img"
INFO="${STORAGE}/loader.info"
export MTOOLS_SKIP_CHECK=1

# While the VM runs, its serial console shares the output and may stop
# mid-line (a login prompt): start on a line of our own.
log() {
  if [ -n "${QPID:-}" ]; then
    printf '\n[%s] %s\n' "${LOADER}" "$*"
  else
    printf '[%s] %s\n' "${LOADER}" "$*"
  fi
}
die() {
  printf '[%s] error: %s\n' "${LOADER}" "$*" >&2
  exit 1
}

case "${LOADER}" in
arc) LABEL=ARC ;;
arx) LABEL=ARX ;;
*) die "LOADER must be arc or arx, not '${LOADER}'." ;;
esac

mkdir -p "${STORAGE}" "${RUN}"
[ -w "${STORAGE}" ] || die "${STORAGE} is not writable: mount a volume there."

############################################################################
# GitHub

ghApi() {
  local auth=()
  [ -n "${GITHUB_TOKEN:-}" ] && auth=(-H "Authorization: Bearer ${GITHUB_TOKEN}")
  curl -fsSL --proto '=https' --retry 3 --retry-delay 3 -m 60 \
    -H 'Accept: application/vnd.github+json' "${auth[@]}" "https://api.github.com/repos/${REPO}/${1}"
}

# The release to install: REL_TAG, REL_URL, REL_SHA (sha256 of the zip).
# A SHA256SUMS asset, when the release has one, wins over GitHub's own
# digest. Without either, nothing is installed: fail closed.
resolveRelease() {
  local json name sums
  if [ "${LOADER_VERSION}" = "latest" ]; then
    json="$(ghApi releases/latest)" || die "cannot read the latest ${REPO} release from GitHub."
  else
    json="$(ghApi "releases/tags/${LOADER_VERSION}")" || die "${REPO} has no release ${LOADER_VERSION}."
  fi
  REL_TAG="$(jq -r '.tag_name' <<<"${json}")"
  name="${LOADER}-${REL_TAG}.img.zip"
  REL_URL="$(jq -r --arg n "${name}" '.assets[] | select(.name == $n) | .browser_download_url' <<<"${json}")"
  [ -n "${REL_URL}" ] || die "release ${REL_TAG} has no ${name}."
  REL_SHA=""
  sums="$(jq -r '.assets[] | select(.name == "SHA256SUMS") | .browser_download_url' <<<"${json}")"
  if [ -n "${sums}" ]; then
    REL_SHA="$(curl -fsSL --proto '=https' --retry 3 -m 60 "${sums}" | awk -v n="${name}" '$2 == n || $2 == "*"n {print tolower($1)}' | head -1)"
  fi
  if [ -z "${REL_SHA}" ]; then
    REL_SHA="$(jq -r --arg n "${name}" '.assets[] | select(.name == $n) | .digest // empty' <<<"${json}" | sed -n 's/^sha256:\([0-9a-f]\{64\}\)$/\1/p')"
  fi
  [ "${#REL_SHA}" -eq 64 ] || die "release ${REL_TAG} lists no SHA-256 for ${name}: not installing it."
  REL_NAME="${name}"
}

latestTag() { ghApi releases/latest | jq -r '.tag_name'; }

############################################################################
# The loader disk, read and written without mounting it (no privileges):
# p1 is FAT, reached with mtools at its byte offset.

p1Offset() {
  sfdisk -J "${1:-${IMG}}" 2>/dev/null |
    jq -r '.partitiontable as $t | ($t.sectorsize // 512) * $t.partitions[0].start'
}

p1() { echo "${1:-${IMG}}@@$(p1Offset "${1:-${IMG}}")"; }

p1Read() { mtype -i "$(p1 "${2:-}")" "::/${1}" 2>/dev/null; }

# GRUB's environment block: "# GRUB Environment Block", key=value lines,
# '#' up to 1024 bytes. grub.cfg reads next_entry once and clears it.
setNextEntry() {
  local env tmp="${RUN}/grubenv"
  env="$(p1Read boot/grub/grubenv | grep -v '^#' | grep -v '^next_entry=' || true)"
  {
    echo "# GRUB Environment Block"
    [ -n "${env}" ] && echo "${env}"
    echo "next_entry=${1}"
  } >"${tmp}.body"
  local n
  n=$(wc -c <"${tmp}.body")
  [ "${n}" -le 1024 ] || die "grubenv too large."
  { cat "${tmp}.body"; head -c $((1024 - n)) /dev/zero | tr '\0' '#'; } >"${tmp}"
  mcopy -o -i "$(p1)" "${tmp}" ::/boot/grub/grubenv || die "cannot write the loader's grubenv."
  rm -f "${tmp}" "${tmp}.body"
  log "next boot: ${1}"
}

installedVersion() {
  case "${LOADER}" in
  arc) p1Read ARC-VERSION | head -1 | tr -d '[:space:]' ;;
  arx) p1Read ARX-VERSION | head -1 | tr -d '[:space:]' ;;
  esac
}

############################################################################
# First start: download, verify, unpack.

fetchLoader() {
  resolveRelease
  local dl="${STORAGE}/.download"
  mkdir -p "${dl}"
  log "installing ${REL_NAME} (${REL_TAG}) from ${REPO}, downloading..."
  curl -fsSL --proto '=https' --retry 5 --retry-delay 5 -C - -o "${dl}/${REL_NAME}" "${REL_URL}" ||
    die "download of ${REL_NAME} failed."
  local have
  have="$(sha256sum "${dl}/${REL_NAME}" | awk '{print $1}')"
  if [ "${have}" != "${REL_SHA}" ]; then
    rm -f "${dl}/${REL_NAME}"
    die "${REL_NAME}: sha256 ${have} does not match the release's ${REL_SHA}; removed."
  fi
  log "sha256 ok: ${have}"
  local inner
  inner="$(unzip -Z1 "${dl}/${REL_NAME}" | grep -E '\.img$' | head -1)"
  [ "${inner}" = "${LOADER}.img" ] || die "${REL_NAME} holds '${inner}', not ${LOADER}.img."
  unzip -p "${dl}/${REL_NAME}" "${inner}" | cp --sparse=always /dev/stdin "${IMG}.tmp" || die "unzip failed."
  # The image must be the loader it claims: p1 is FAT labelled <LABEL>1.
  local lbl
  lbl="$(mlabel -s -i "$(p1 "${IMG}.tmp")" :: 2>/dev/null | sed -n 's/^ *Volume label is \([^ ]*\).*$/\1/p')"
  if [ "${lbl}" != "${LABEL}1" ]; then
    rm -f "${IMG}.tmp"
    die "unpacked image has no ${LABEL}1 partition (found '${lbl}')."
  fi
  mv -f "${IMG}.tmp" "${IMG}"
  printf 'LOADER=%s\nTAG=%s\nSHA256=%s\nINSTALLED=%s\n' "${LOADER}" "${REL_TAG}" "${REL_SHA}" "$(date -u +%FT%TZ)" >"${INFO}"
  rm -rf "${dl}"
  FRESH=1
  log "loader ready: ${IMG}"
}

# A config to start from, given in the volume: user-config.yml for Arc
# (with its automated build), loader.json for Arx. Copied once, onto a
# freshly installed loader only.
seedConfig() {
  local f
  case "${LOADER}" in
  arc) f=user-config.yml ;;
  arx) f=loader.json ;;
  esac
  [ -s "${STORAGE}/${f}" ] || return 0
  mcopy -o -i "$(p1)" "${STORAGE}/${f}" "::/${f}" || die "cannot seed ${f}."
  if [ "${LOADER}" = "arc" ]; then
    echo "arc-docker-seed" >"${RUN}/automated"
    mcopy -o -i "$(p1)" "${RUN}/automated" ::/automated
  fi
  setNextEntry automated
  mv -f "${STORAGE}/${f}" "${STORAGE}/${f}.seeded"
  log "seeded ${f}: the first boot builds the loader and starts DSM"
}

############################################################################
# AUTO_UPDATE=1: only the loader's own update path, never a new image.
#   arc: GRUB's "Arc Update Mode" (next_entry=update) downloads the update
#        zip, checks it, keeps user-config.yml, rebuilds, boots DSM.
#   arx: its "Arx update" entry where the loader has one (as arc); older
#        ones have none: the loader comes up in config mode and its web
#        API runs update -> reboot to rebuild -> DSM (arxUpdate below).

autoUpdate() {
  [ "${AUTO_UPDATE}" = "1" ] || return 0
  [ "${FRESH:-0}" = "1" ] && return 0
  local cur latest
  cur="$(installedVersion)"
  latest="$(latestTag 2>/dev/null || true)"
  if [ -z "${latest}" ] || [ -z "${cur}" ]; then
    log "AUTO_UPDATE: versions unknown (installed '${cur}', latest '${latest}'): no update"
    return 0
  fi
  if [ "${latest}" = "${cur}" ] || [ "$(printf '%s\n%s\n' "${cur}" "${latest}" | sort -V | tail -1)" = "${cur}" ]; then
    log "AUTO_UPDATE: ${cur} is current"
    return 0
  fi
  log "AUTO_UPDATE: ${cur} -> ${latest}"
  case "${LOADER}" in
  arc) setNextEntry update ;;
  arx)
    # An Arx with its own update entry (GRUB's "Arx update", arx_mode=update)
    # updates, rebuilds and starts DSM by itself, as Arc's Update Mode does:
    # no password, no API. Older ones only through the web API below.
    if p1Read boot/grub/grub.cfg | grep -q -- '--id update'; then
      setNextEntry update
      return 0
    fi
    [ "${NETWORK}" = "user" ] || {
      log "AUTO_UPDATE for arx needs NETWORK=user (the API is reached on loopback)"
      return 0
    }
    setNextEntry config
    ARX_UPDATE_TO="${latest}"
    ;;
  esac
}

arxApi() {
  local m="$1" p="$2" b="${3:-}"
  curl -fsS -m 30 -X "${m}" -H 'Content-Type: application/json' \
    ${ARX_TOKEN:+-H "Authorization: Bearer ${ARX_TOKEN}"} ${b:+--data "${b}"} "http://127.0.0.1:7080${p}"
}

arxLogin() {
  local i
  ARX_TOKEN=""
  for i in $(seq 1 120); do
    ARX_TOKEN="$(arxApi POST /api/login "{\"username\":\"root\",\"password\":\"${ARX_PASSWORD}\"}" 2>/dev/null | jq -r '.token // empty')" || true
    [ -n "${ARX_TOKEN}" ] && return 0
    sleep 5
  done
  log "arx update: cannot sign in to the loader (ARX_PASSWORD?)"
  return 1
}

# Wait while GET <path> answers .state == running; prints the last state.
arxWait() {
  local i st=""
  for i in $(seq 1 "${2:-360}"); do
    st="$(arxApi GET "$1" 2>/dev/null | jq -r '.state // empty')" || true
    [ "${st}" = "running" ] || break
    sleep 5
  done
  echo "${st}"
}

# The web UI's own steps: Update, restart, Build Loader, boot DSM.
arxUpdate() {
  arxLogin || return 1
  arxApi POST /api/update >/dev/null || { log "arx update: POST /api/update refused"; return 1; }
  local st
  st="$(arxWait /api/update/status)"
  [ "${st}" = "done" ] || { log "arx update: ${st}: $(arxApi GET /api/update/status)"; return 1; }
  log "arx update: ${ARX_UPDATE_TO} installed, restarting the loader"
  arxApi POST /api/power '{"action":"reboot"}' >/dev/null 2>&1 || true
  sleep 30
  arxLogin || return 1
  log "arx update: loader $(arxApi GET /api/update | jq -r .current), building"
  arxApi POST /api/build >/dev/null || { log "arx update: POST /api/build refused"; return 1; }
  sleep 5
  st="$(arxWait /api/build 720)"
  log "arx update: build ${st}"
  arxApi POST /api/boot '{}' >/dev/null 2>&1 || true
}

############################################################################
# Disks

dataDisks() {
  DISK_ARGS=()
  local i size var file n=0 id
  id="$(cat "${STORAGE}/id")"
  for i in 1 2 3 4 5 6; do
    var="DISK${i}_SIZE"
    [ "${i}" = "1" ] && var=DISK_SIZE
    size="${!var:-}"
    file="${STORAGE}/data${i}.${DISK_FMT}"
    if [ -z "${size}" ] && [ ! -f "${file}" ]; then continue; fi
    if [ ! -f "${file}" ]; then
      qemu-img create -q -f "${DISK_FMT}" "${file}" "${size}" || die "cannot create ${file}."
      log "created ${file} (${size})"
    fi
    DISK_ARGS+=(-drive "file=${file},if=none,id=d${i},format=${DISK_FMT},cache=none,aio=threads,discard=unmap,detect-zeroes=unmap"
      -device "ide-hd,bus=ide.${n},drive=d${i},serial=${id}D${i},rotation_rate=1")
    n=$((n + 1))
  done
  # Whole disks given with --device /dev/sdX: DEVICE, DEVICE2 ...
  for i in "" 2 3 4 5 6; do
    var="DEVICE${i}"
    [ -n "${!var:-}" ] || continue
    [ "${n}" -lt 6 ] || die "more than six disks: AHCI has six ports."
    [ -b "${!var}" ] || die "${var}=${!var} is not a block device in the container."
    DISK_ARGS+=(-drive "file=${!var},if=none,id=p${n},format=raw,cache=none,aio=native"
      -device "ide-hd,bus=ide.${n},drive=p${n},serial=${id}P${n}")
    n=$((n + 1))
  done
  [ "${n}" -gt 0 ] || die "no data disk: set DISK_SIZE or DEVICE."
}

############################################################################
# Network

network() {
  NET_ARGS=()
  local mac
  mac="${MAC:-$(cat "${STORAGE}/mac")}"
  case "${NETWORK}" in
  user)
    # QEMU's own user-mode network (libslirp): no capabilities, no device.
    # The guest is 10.0.2.15 behind the container; each port in USER_PORTS
    # is forwarded to it, and docker -p publishes them. passt would be
    # faster but sandboxes itself in a user namespace, which Docker's
    # default seccomp profile refuses.
    local fwd="" p
    for p in ${USER_PORTS//,/ }; do
      fwd+=",hostfwd=tcp::${p}-:${p}"
    done
    NET_ARGS=(-netdev "user,id=n0,net=10.0.2.0/24,host=10.0.2.2,dhcpstart=10.0.2.15,hostname=${LOADER}${fwd}"
      -device "virtio-net-pci,netdev=n0,mac=${mac}")
    ;;
  macvtap)
    # The guest on the LAN with its own MAC and DHCP lease: a macvtap on the
    # container's interface (a docker macvlan network). Needs NET_ADMIN and
    # --device-cgroup-rule='c *:* rwm'.
    ip link del arcvtap0 2>/dev/null || true
    ip link add link "${NET_IFACE}" name arcvtap0 address "${mac}" type macvtap mode bridge ||
      die "cannot create a macvtap on ${NET_IFACE} (NET_ADMIN? a macvlan network?)"
    ip link set arcvtap0 up
    local idx dev
    idx="$(cat /sys/class/net/arcvtap0/ifindex)"
    dev="$(cat "/sys/class/net/arcvtap0/macvtap/tap${idx}/dev")"
    [ -c "/dev/tap${idx}" ] || mknod "/dev/tap${idx}" c "${dev%%:*}" "${dev##*:}" || die "mknod /dev/tap${idx} failed."
    exec 30<>"/dev/tap${idx}" || die "cannot open /dev/tap${idx} (--device-cgroup-rule='c *:* rwm')."
    local vhost=""
    [ -c /dev/vhost-net ] && exec 31<>/dev/vhost-net && vhost=",vhost=on,vhostfd=31"
    NET_ARGS=(-netdev "tap,id=n0,fd=30${vhost}" -device "virtio-net-pci,netdev=n0,mac=${mac}")
    ;;
  *) die "NETWORK must be user or macvtap." ;;
  esac
}

############################################################################
# Start

[ -f "${STORAGE}/id" ] || head -c 4 /dev/urandom | od -An -tx1 | tr -d ' \n' | tr a-f A-F >"${STORAGE}/id"
[ -f "${STORAGE}/mac" ] || printf '02:11:32:%s\n' "$(head -c 3 /dev/urandom | od -An -tx1 | tr -d '\n' | sed 's/^ //; s/ /:/g')" >"${STORAGE}/mac"
[ -f "${STORAGE}/uuid" ] || cat /proc/sys/kernel/random/uuid >"${STORAGE}/uuid"

if [ -f "${INFO}" ]; then
  # shellcheck disable=SC1090
  was="$(awk -F= '$1 == "LOADER" {print $2}' "${INFO}")"
  [ "${was}" = "${LOADER}" ] || die "this volume holds ${was}, not ${LOADER}: use the ${was} image or another volume."
fi

FRESH=0
if [ ! -s "${IMG}" ]; then
  fetchLoader
  seedConfig
else
  log "loader: ${IMG} ($(installedVersion)); kept as it is"
fi
autoUpdate

ACCEL=(-machine q35,accel=tcg -cpu max)
if [ "${KVM}" != "0" ] && [ -c /dev/kvm ] && [ -w /dev/kvm ]; then
  ACCEL=(-machine q35,accel=kvm -cpu host)
elif [ "${KVM}" = "1" ]; then
  die "KVM=1 but /dev/kvm is not usable: run with --device /dev/kvm."
else
  log "warning: no /dev/kvm, emulating the CPU (very slow; DSM is not usable like this)"
fi

FW=()
if [ "${BOOT_MODE}" = "uefi" ]; then
  [ -f "${STORAGE}/uefi-vars.fd" ] || cp /usr/share/OVMF/OVMF_VARS.fd "${STORAGE}/uefi-vars.fd"
  FW=(-drive if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE.fd
    -drive "if=pflash,format=raw,file=${STORAGE}/uefi-vars.fd")
fi

dataDisks
network

DISPLAY_ARGS=(-display none -vga std)
[ "${VNC}" = "1" ] && DISPLAY_ARGS=(-display none -vga std -vnc 0.0.0.0:0)

rm -f "${RUN}/qmp.sock"
QEMU=(qemu-system-x86_64 -name "${LOADER}" -nodefaults "${ACCEL[@]}" "${FW[@]}"
  -smp "${CPU_CORES}" -m "${RAM_SIZE}" -uuid "$(cat "${STORAGE}/uuid")"
  -rtc base=utc -device virtio-rng-pci
  -device qemu-xhci,id=xhci
  -drive "file=${IMG},if=none,id=loader,format=raw,cache=writeback"
  -device usb-storage,bus=xhci.0,drive=loader,bootindex=1
  "${DISK_ARGS[@]}" "${NET_ARGS[@]}" "${DISPLAY_ARGS[@]}"
  -chardev stdio,id=ser0,signal=off -serial chardev:ser0
  -qmp "unix:${RUN}/qmp.sock,server=on,wait=off"
  ${ARGUMENTS:-})

qmp() { printf '{"execute":"qmp_capabilities"}{"execute":"%s"}\n' "$1" | socat -t 2 - "UNIX-CONNECT:${RUN}/qmp.sock" >/dev/null 2>&1; }

stopVM() {
  log "stopping: ACPI power button, up to ${SHUTDOWN_TIMEOUT}s for DSM to shut down"
  qmp system_powerdown || true
  local i
  for i in $(seq 1 "${SHUTDOWN_TIMEOUT}"); do
    kill -0 "${QPID}" 2>/dev/null || break
    sleep 1
  done
  if kill -0 "${QPID}" 2>/dev/null; then
    log "still running after ${SHUTDOWN_TIMEOUT}s: stopping QEMU"
    qmp quit || kill "${QPID}" 2>/dev/null || true
  fi
}
trap 'stopVM' TERM INT

log "QEMU $(qemu-system-x86_64 --version | awk 'NR==1 {print $4}'), ${CPU_CORES} CPU, ${RAM_SIZE}, network ${NETWORK}, mac $(cat "${STORAGE}/mac")"
"${QEMU[@]}" &
QPID=$!
[ -n "${ARX_UPDATE_TO:-}" ] && arxUpdate &
rc=0
while kill -0 "${QPID}" 2>/dev/null; do
  wait "${QPID}" && rc=0 || rc=$?
done
# A wait cut short by the stop signal returns 128+n: QEMU's own status is
# still to be had.
if [ "${rc}" -ge 128 ]; then
  wait "${QPID}" 2>/dev/null && rc=0 || { r=$?; [ "${r}" = 127 ] || rc=${r}; }
fi
log "QEMU exited (${rc})"
exit "${rc}"
