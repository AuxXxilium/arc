# Network boot (PXE)

Arc can start over the network, with no loader disk in the machine. The loader image is
downloaded into RAM at every start, Arc builds and starts DSM from it, and DSM gets its
boot disk (`/dev/synoboot`) as a RAM disk. DSM itself stays on its own disks as usual.

**Draft: not in a release yet.**

## What you need

- A model with a **5.10 kernel**: epyc7002, epyc7003, epyc7003ntb, geminilakenk,
  icelaked, r1000nk or v1000nk platforms. Arc hides the 4.4 models when it was started
  over the network and will not build one.
- RAM: the loader image and the build are held in memory while Arc runs. 8 GB worked in
  testing.
- A network with DHCP and a PXE boot server. iPXE over HTTP is the easiest; plain
  PXELINUX or GRUB over TFTP work too, as long as they can pass a kernel command line.
- Internet access for the machine: Arc downloads the DSM `.pat` at every start.
- From an Arc release image: `bzImage-apex` and `initrd-apex` (partition 3 of the image),
  and the image itself, raw or compressed (`.zst`, `.xz`, `.gz`).
- The loader config: `user-config.yml` from an Arc that was set up from a disk (partition
  1), with a model chosen and the build done.

## Server

Put the files on an HTTP server, for example `http://192.168.1.10/arc/`:

```
arc/bzImage-apex
arc/initrd-apex
arc/arc.img.zst
arc/user-config.yml
```

An iPXE script (`boot.ipxe`):

```
#!ipxe
set base http://192.168.1.10/arc
kernel ${base}/bzImage-apex earlyprintk earlycon=uart8250,io,0x3f8,115200n8 console=ttyS0,115200n8 root=/dev/ram rootwait intremap=off amd_iommu_intr=legacy net.ifnames=0 panic=5 split_lock_detect=off pcie_aspm=off intel_pstate=disable amd_pstate=disable nox2apic nowatchdog automated_arc pxe_img=${base}/arc.img.zst pxe_sha256=<sha256 of arc.img.zst> pxe_cfg=${base}/user-config.yml
initrd ${base}/initrd-apex
boot
```

dnsmasq as the DHCP server, for clients that already run iPXE and for those that still
need it (`undionly.kpxe` and `ipxe.efi` from ipxe.org, served by its TFTP server):

```
dhcp-match=set:ipxe,175
dhcp-match=set:efi64,option:client-arch,7
dhcp-boot=tag:ipxe,http://192.168.1.10/arc/boot.ipxe
dhcp-boot=tag:!ipxe,tag:efi64,ipxe.efi
dhcp-boot=tag:!ipxe,tag:!efi64,undionly.kpxe
enable-tftp
tftp-root=/srv/tftp
```

The kernel parameters:

- `pxe_img=<url>`: the loader image. Only used when no disk with an Arc loader is present.
- `pxe_sha256=<hex>`: checked before the image is used; leave it out to skip the check.
- `pxe_cfg=<url>`: the `user-config.yml` put on the image before Arc starts.
- `automated_arc`: build and start DSM with nobody at the console.

## Good to know

- Everything Arc changes while it runs is lost at the next start: change the config or the
  image on the server instead.
- DSM writes to its boot disk at installs and updates. A service in DSM
  (`arc-ramboot.service`) keeps a copy on DSM's system partition at every shutdown, and Arc
  puts it back at the next network start, so a DSM update survives a reboot. Shut DSM down
  cleanly after an update: after a power cut the copy is the one from before it.
- Every start builds the loader again, so it takes a few minutes longer than a start from
  a disk.
