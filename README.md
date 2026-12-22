<div align="center">

<img width="160" alt="arc" src="files/initrd/var/www/data/arc_loader.png">

### Arc — Redpill loader for DSM 7.x

A DSM 7.x loader for x86-64 with guided setup, wide hardware support and addons.<br>
Set it up from your browser.

<a href="https://github.com/AuxXxilium/arc/releases/latest"><img alt="Download" src="https://img.shields.io/badge/download-red?style=for-the-badge&label=latest&color=%23FF0000"></a>
<a href="https://xpenology.tech/documentation"><img alt="Wiki" src="https://img.shields.io/badge/read_first-blue?style=for-the-badge&label=wiki&color=%230066CC"></a>
<a href="https://ndesk.xpenology.tech"><img alt="nDesk" src="https://img.shields.io/badge/ndesk-0D9488?style=for-the-badge&label=chat&color=%230D9488"></a>

</div>

---

> [!IMPORTANT]
> * Arc and DSM are **independent** from each other — Arc is a boot helper for DSM.
> * **Commercial use is not permitted and strictly forbidden.**
> * DSM and all parts of it are under copyright / ownership by Synology Inc.
> * Arc is based on full DSM, not vDSM.
> * The loader is free and will stay free forever. If you paid a suspicious person for it, I can't help you — I'm not connected to them.

> [!WARNING]
> Any user-specific modification of the tested and prebuilt loader images can cause irreversible data loss. Back up anything on the machine's disks first. The project is released for educational and learning purposes only, and I'm not liable for damage or loss of any kind.

---

## ✨ What Arc does

Arc turns an x86-64 PC, server or VM into a DSM 7.x machine. You write it to a disk, boot from it, and do the rest in a browser at `http://<loader-ip>:7080`. The machine's screen shows that address.

* **Guided setup** — a wizard with Back and Next: Model, Extras, Network, Build. The Model step goes through model, DSM version, serial number & MACs and kernel one at a time, and everything can be changed before the build
* **Recommended for your computer** — the models that fit your hardware best, each with why; a hardware check compares every device with DSM's drivers
* **Wide hardware support** — Linux 4.x and 5.x platforms, drivers for many controllers and NICs, SATA PortMap and DTS map options for the disk layout
* **Custom kernels** — on the Linux 5.x platforms, choose between [arc-custom](https://github.com/AuxXxilium/arc-custom)'s kernel with the newest graphics and network drivers, which is recommended, and Synology's official one
* **Arc Patch** — a serial and MACs for the chosen model, with AME, QuickConnect and more; or bring your own, or use random ones
* **Addons and modules** — addons grouped by category (stable and beta); every driver module goes into the build, with one switch to leave the GPU drivers out
* **Hardware options** — command line and synoinfo, network card order, fan control, CPU scaling governor, GPU passthrough (IOMMU), USB disks as internal, eMMC and SATA DOM boot
* **DSM tools** — for an installed DSM: reset a password or add a user, reset the network, allow a DSM downgrade, force-enable SSH, clear blocked addresses and the update cache, back up the hardware key, Format Disks *(advanced mode)*
* **Web tools** — a terminal and a file manager in the browser *(expert options)*, and remote assistance for support
* **Loader tools** — restore settings, optional online backup, static address, loader port, network diagnosis, clone the loader to another disk, offline mode
* **Updates itself** — from the GitHub release or from an update file, and goes back to the previous version in one step

---

## 🧭 How it works

```
GRUB → Arc (Buildroot) → web interface on :7080, address on the screen
                       └─ Build Loader: DSM boot files → kernel (custom or official)
                          → ramdisk patched → addons and modules added
        Start DSM:    Arc → kexec → DSM 7.x → DSM's own installer
```

Two systems, two jobs: **Arc prepares DSM**, and **DSM runs your NAS**. Arc builds a loader for the model you chose, then starts DSM on it — so DSM sees the Synology it expects, on your own hardware.

Sign in as **root** with the password **arc**, and change it in the account menu at the top right. **Advanced mode** in the same menu adds more pages and settings.

---

## 🖥️ Supported

| Platform | Kernel | DSM | Custom kernel |
| :-- | :-- | :-- | :-- |
| `apollolake`, `broadwell`, `broadwellnk`, `broadwellnkv2`, `broadwellntbap`, `denverton`, `geminilake`, `purley`, `r1000`, `v1000` | 4.x | 7.2, 7.3, 7.4 | — |
| `epyc7002` | 5.x | 7.2, 7.3, 7.4 | 7.2, 7.3, 7.4 |
| `geminilakenk`, `r1000nk`, `v1000nk` | 5.x | 7.2, 7.3, 7.4 | 7.3, 7.4 |
| `epyc7003`, `icelaked` *(beta)* | 5.x | 7.4 | 7.4 |
| `epyc7003ntb` | 5.x | 7.4 | 7.4 |

`epyc7003ntb` *(beta)* is the PAS7700 on DSM Enterprise, in Arc only. An SSD cache is not supported on it. The models of `epyc7003` and `icelaked` have no Synology online services.

The platforms and models come from [arc-configs](https://github.com/AuxXxilium/arc-configs); the Model step shows which models fit the machine.

A custom kernel replaces Synology's own: it adds hybrid CPU support, the newest graphics (Intel up to Core Ultra 300 and Arc B, AMD up to RX 9000) and wider hardware support, runs on processors without BMI2 or MOVBE, and runs under Hyper-V. New setups start with it where it is available; you can change it under **Kernel** on the Model step.

---

## 📋 What you need

* An x86-64 machine or VM you own
* A disk for the loader, 4 GB or more — a USB stick, or a SATA disk in a VM
* At least one disk for DSM
* A wired network
* Internet while building, to fetch DSM's boot files

Arc also runs in Docker, through a QEMU VM — see [docker.md](docker.md).

---

## ⬆️ Updates

Arc updates itself. Under **Update**:

* **Loader** — **Update** replaces the loader's files in place and keeps your configuration; **Restart now** then builds the loader with the new version and starts DSM. **Upgrade** *(advanced mode)* writes the whole image again, and the settings start over
* **Dependencies** *(expert options)* — fetches only newer addons, modules, configs, patches and kernels
* **Previous version** — an update keeps what it replaces, so you can go back in one step, here or in the boot menu. **Go back by itself** does it for you when DSM does not come up after an update
* **From a file** — no internet on the machine? Take `update-<version>.zip` from the [releases](https://github.com/AuxXxilium/arc/releases/latest)

Coming from Arc 4.x? Write the new boot image instead of updating, then set up the loader once more. Your DSM and your data stay as they are.

---

## 📚 Documentation

* [Documentation](https://xpenology.tech/documentation) — **read this first**

---

## 🧰 More from the Arc Project

| Project | Description |
| :-- | :-- |
| [Arc Loader Beta](https://github.com/AuxXxilium/arc-beta) | Beta releases of Arc |
| [Arc Docs](https://ndesk.xpenology.tech/#/docs) | Documentation in nDesk |
| [arx](https://github.com/AuxXxilium/arx) | The evolution of Arc — set up entirely from your browser |
| [Arc Control](https://github.com/AuxXxilium/arc-control) | DSM app for loader settings, monitoring and hardware tuning |
| [Arc Utilities](https://github.com/AuxXxilium/arc-utils) | Tools to install, patch and activate DSM apps on Xpenology |
| [AuxXxilium](https://github.com/AuxXxilium) | Everything else from the Arc Project |

---

### Developer

- <a href="https://github.com/AuxXxilium">AuxXxilium</a>
- <a href="https://github.com/FulcrumCode">Fulcrum</a>

### Thanks

* **TTG** and everyone who continued the original redpill-load project, which the `redpill` module is based on
* **pocopico, jumkey, fbelavenuto, wjz304, PeterSuh-Q3** and others, whose code and work are part of Arc and its addons

<div align="center">

[![Stars](https://img.shields.io/github/stars/AuxXxilium/arc?style=for-the-badge&logo=github)](https://github.com/AuxXxilium/arc)
[![nDesk](https://img.shields.io/badge/help_%26_community-nDesk-0D9488?style=for-the-badge)](https://ndesk.xpenology.tech)

</div>
