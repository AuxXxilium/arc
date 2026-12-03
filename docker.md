# Arc and Arx in Docker

The images [`auxxxilium/arc`](https://hub.docker.com/r/auxxxilium/arc) and
[`auxxxilium/arx`](https://hub.docker.com/r/auxxxilium/arx) run the loader and DSM in a
QEMU/KVM virtual machine inside a container.

The image itself contains no loader. On the first start it downloads the latest Arc or
Arx release from GitHub and checks the download against the release's SHA-256. It then
unpacks the loader into your volume as `/storage/loader.img`. From then on that file is
the loader's "USB stick": it holds the loader's config, its build and DSM's own boot
files. The container never replaces it, so you can remove and recreate the container
(for example to get a newer image) and DSM comes back exactly as it was.

## What you need

- A Linux host with KVM: `/dev/kvm` must exist (`ls -l /dev/kvm`). Without it the CPU is
  emulated, which is far too slow for DSM.
- Docker and a directory for the volume, with room for the data disks.
- Docker Desktop on Windows or macOS is not supported.

## Quick start

Arc:

```sh
docker run -d --name arc \
  --device /dev/kvm --stop-timeout 130 \
  -v /srv/arc:/storage \
  -p 5000:5000 -p 5001:5001 \
  -p 7080:7080 -p 7304:7304 -p 7681:7681 \
  -e RAM_SIZE=6G -e CPU_CORES=4 -e DISK_SIZE=64G \
  auxxxilium/arc
```

Arx works the same way with `auxxxilium/arx`. Its loader only needs port `7080`:

```sh
docker run -d --name arx \
  --device /dev/kvm --stop-timeout 130 \
  -v /srv/arx:/storage \
  -p 5000:5000 -p 5001:5001 -p 7080:7080 \
  -e RAM_SIZE=6G -e CPU_CORES=4 -e DISK_SIZE=64G \
  auxxxilium/arx
```

Then:

1. Open the loader at `http://<host>:7080` and configure and build it as on real
   hardware.
2. Install DSM at `http://<host>:5000`.

With Docker Compose:

```yaml
services:
  arc:
    image: auxxxilium/arc
    container_name: arc
    devices:
      - /dev/kvm
    volumes:
      - /srv/arc:/storage
    ports:
      - 5000:5000
      - 5001:5001
      - 7080:7080
      - 7304:7304
      - 7681:7681
    environment:
      RAM_SIZE: 6G
      CPU_CORES: 4
      DISK_SIZE: 64G
    stop_grace_period: 130s
    restart: unless-stopped
```

`--stop-timeout 130` (`stop_grace_period` in Compose) gives DSM time to shut down
cleanly on `docker stop`. The container presses the VM's power button and waits up to
`SHUTDOWN_TIMEOUT` seconds.

## Tags

| Tag | |
|---|---|
| `latest` | the current image |
| `YY.MM.DD` (e.g. `26.12.03`) | a fixed image build |

The tag pins the container image, not the loader. Which loader release gets installed
is set by `LOADER_VERSION`. After the first start, the loader is updated only through
its own update (see [Updates](#updates)).

## Settings

| Variable | Default | |
|---|---|---|
| `LOADER_VERSION` | `latest` | the release installed on the first start, e.g. `4.2.17` (Arc) or `1.1.17` (Arx) |
| `RAM_SIZE` | `4G` | memory of the DSM VM |
| `CPU_CORES` | `2` | CPU cores of the DSM VM |
| `DISK_SIZE` | `32G` | first data disk, `data1.qcow2` in the volume |
| `DISK2_SIZE` … `DISK6_SIZE` | | more data disks, `data2.qcow2` … `data6.qcow2` |
| `DISK_FMT` | `qcow2` | `qcow2` or `raw` for new data disks |
| `DEVICE`, `DEVICE2` … `DEVICE6` | | whole host disks, also given with `--device /dev/sdX` |
| `NETWORK` | `user` | `user`: behind the container, ports forwarded; `macvtap`: own address on the LAN (see [Network](#network)) |
| `USER_PORTS` | DSM and loader ports | TCP ports forwarded to the VM in `user` mode |
| `USER_PORTS_EXTRA` | | ports added to `USER_PORTS`, e.g. `873,3260` |
| `MAC` | random, kept in the volume | the VM's network card |
| `BOOT_MODE` | `legacy` | `uefi` boots with OVMF; its variables are kept in the volume |
| `AUTO_UPDATE` | `0` | `1`: update the loader at this start when a newer release exists |
| `ARX_PASSWORD` | `arx` | Arx only: the loader's password, for `AUTO_UPDATE` on an Arx without its update entry |
| `VNC` | `0` | `1`: the VM's screen on port 5900 (publish it with `-p 5900:5900`) |
| `SHUTDOWN_TIMEOUT` | `110` | seconds DSM gets to shut down on `docker stop` |
| `GITHUB_TOKEN` | | optional, against GitHub's API rate limit |
| `ARGUMENTS` | | extra QEMU arguments |

At most six disks fit, data disks and `DEVICE`s together.

`USER_PORTS` holds 22, 80, 139, 443, 445, 5000, 5001 and 6690, plus the loader's ports
(Arc: 7080, 7304, 7681; Arx: 7080). Forwarding a port inside the container does not
publish it: add a `-p` for every port you want to reach from outside, for example
`-p 445:445` for SMB or `-p 2222:22` for SSH.

## Start with a ready config

To skip the loader's web UI, put a config into the volume before the first start:

- Arc: `user-config.yml`
- Arx: `loader.json`

The container copies it onto the newly installed loader, and the first boot builds the
loader and starts DSM on its own. The file is renamed to `*.seeded` afterwards.

## Updates

- **The container image:** `docker pull`, then recreate the container with the same
  volume. That changes neither the loader nor DSM.
- **The loader:** only through the loader's own update, never by swapping
  `loader.img`:
  - Arc: with `AUTO_UPDATE=1`, a start that finds a newer release boots Arc's Update
    Mode. It downloads the update, checks it, keeps `user-config.yml`, rebuilds and
    starts DSM.
  - Arx: with `AUTO_UPDATE=1`, a start that finds a newer release boots Arx's update
    entry, which updates the loader, rebuilds and starts DSM, as Arc does. An Arx
    from before that entry is updated through its web API instead (update, restart,
    build, start DSM), which needs `ARX_PASSWORD` and `NETWORK=user`.
  - Without `AUTO_UPDATE`, update from the loader's web UI, as on real hardware.
- **DSM:** as usual, inside DSM.

## Network

- **`user` (default):** needs no extra rights. The VM is `10.0.2.15` behind the
  container, and the ports in `USER_PORTS` are forwarded to it. Other ports, and
  broadcasts such as Synology Assistant or SMB discovery, do not reach it. Connect to
  `http://<host>:5000` instead of searching for the DiskStation.
- **`user` on a Docker macvlan network:** the forwarded ports are on the container's
  own LAN address.
- **`macvtap`:** DSM gets its own MAC address, its own DHCP lease and every port on the
  LAN, like a real DiskStation. Needs a Docker macvlan network, `--cap-add NET_ADMIN`,
  `--device-cgroup-rule='c *:* rwm'` and the `macvtap` module on the host. As with any
  macvlan, the Docker host itself cannot reach the VM.

  ```sh
  docker network create -d macvlan --subnet 192.168.1.0/24 --gateway 192.168.1.1 \
    -o parent=eth0 lan
  docker run -d --name arc --network lan \
    --device /dev/kvm --device /dev/vhost-net --stop-timeout 130 \
    --cap-add NET_ADMIN --device-cgroup-rule='c *:* rwm' \
    -v /srv/arc:/storage -e NETWORK=macvtap \
    auxxxilium/arc
  ```

## The volume

| File | |
|---|---|
| `loader.img` | the loader disk: config, build, DSM's boot files |
| `loader.info` | which loader and release it was installed from, with its SHA-256 |
| `data<n>.qcow2` | the data disks |
| `mac`, `uuid`, `id` | the VM's MAC, UUID and disk serials, so DSM stays the same machine |
| `uefi-vars.fd` | UEFI variables (`BOOT_MODE=uefi` only) |

Back up the whole volume, with the container stopped. An Arc volume only works with the
Arc image and an Arx volume only with the Arx image: the container refuses a mix-up.

## Logs and console

`docker logs -f arc` shows the container's messages and the VM's serial console: the
download, the loader's boot and DSM's kernel. With `VNC=1` the screen is on port 5900.

## Build the image yourself

```sh
docker build --build-arg LOADER=arc -t auxxxilium/arc docker/
docker build --build-arg LOADER=arx --build-arg PORTS="5000 5001 7080" -t auxxxilium/arx docker/
```

The image is Alpine with QEMU. The start script is [`docker/arcvm.sh`](docker/arcvm.sh).
