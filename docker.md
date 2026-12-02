# Arc and Arx in Docker

`auxxxilium/arc` and `auxxxilium/arx` run the loader and DSM in QEMU/KVM inside a
container. The image holds no loader: the first start downloads the latest release
from GitHub, checks it against the SHA-256 the release lists, and unpacks it into the
volume as `/storage/loader.img`. From then on that file is the loader stick: its
config, its build and DSM's own boot files (synoboot) live there, so the container
never replaces it. Recreate the container with the same volume and DSM comes back as
it was.

```sh
docker run -d --name arc --device /dev/kvm --stop-timeout 130 \
  -v /srv/arc:/storage \
  -p 5000:5000 -p 5001:5001 -p 7080:7080 -p 7304:7304 -p 7681:7681 \
  -e RAM_SIZE=6G -e CPU_CORES=4 -e DISK_SIZE=64G \
  auxxxilium/arc
```

Arx is the same with `auxxxilium/arx` and only `7080` for the loader.
Configure the loader at `http://<host>:7080`, install DSM at `http://<host>:5000`.

## Settings

| Variable | Default | |
|---|---|---|
| `LOADER_VERSION` | `latest` | release to install on the first start (e.g. `4.2.16`) |
| `RAM_SIZE` / `CPU_CORES` | `4G` / `2` | |
| `DISK_SIZE`, `DISK2_SIZE` .. `DISK6_SIZE` | `32G` | data disks `data<n>.qcow2` in the volume (SATA) |
| `DEVICE`, `DEVICE2` .. | | whole disks given with `--device /dev/sdX` |
| `NETWORK` | `user` | `user`: NAT, ports forwarded; `macvtap`: own LAN address (below) |
| `USER_PORTS` / `USER_PORTS_EXTRA` | DSM + loader ports | TCP ports forwarded in `user` mode |
| `MAC` | random, kept in `/storage/mac` | the VM's NIC |
| `BOOT_MODE` | `legacy` | `uefi` uses OVMF, its variables in `/storage/uefi-vars.fd` |
| `AUTO_UPDATE` | `0` | `1`: when a newer release exists, the loader updates itself at this start |
| `ARX_PASSWORD` | `arx` | Arx only, for `AUTO_UPDATE` |
| `VNC` | `0` | `1`: the VM screen on port 5900 |
| `SHUTDOWN_TIMEOUT` | `110` | seconds DSM gets after the ACPI power button on `docker stop` |

A config to start from: put `user-config.yml` (Arc) or `loader.json` (Arx) into the
volume before the first start; it is copied onto the new loader and the first boot
builds and starts DSM without the web UI.

## Updates

The loader is updated only through its own update path, never by swapping the image:

- Arc: `AUTO_UPDATE=1` boots GRUB's Arc Update Mode, which downloads the update zip,
  checks its hash, keeps `user-config.yml`, rebuilds and starts DSM.
- Arx: `AUTO_UPDATE=1` boots the loader in config mode and drives its web API:
  update, restart, build, boot DSM.
- Without `AUTO_UPDATE`, update from the loader's web UI as on real hardware.

## Network

- `user` (default): no privileges. The VM is `10.0.2.15` behind the container; the
  ports in `USER_PORTS` reach it, `-p` publishes them. Ports not in the list and
  broadcast/multicast (Synology Assistant, SMB discovery) do not.
- On a docker macvlan network, `user` mode puts those ports on the container's own
  LAN address.
- `macvtap`: on a docker macvlan network, with `--cap-add NET_ADMIN` and
  `--device-cgroup-rule='c *:* rwm'`, the VM gets its own MAC and DHCP lease on the
  LAN, every port. As with any macvlan, the Docker host itself cannot reach it. Needs
  the host kernel's macvtap module.

## Volume

`loader.img`, `loader.info` (which loader, release, sha256), `data<n>.qcow2`, `mac`,
`uuid`, `id` (disk serials). Back up the whole volume; never mix an arc and an arx
volume (the container refuses).
