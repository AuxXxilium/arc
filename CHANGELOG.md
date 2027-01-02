# Release notes

What each Arc release brings, the newest first. Arx releases have their own list in the arx repository.

## Next

## 5.0.25

*2027-01-02*

**If you use the custom kernel, build DSM again in the loader after this update.** Only then does DSM get the corrected kernel. Your data and settings stay.

- **Important for ext4: a fault of the custom kernel could lose data.** It concerns the custom kernels for the 5.x platforms (for example SA6400, DS425+, DS1825+) since October 2026. When a program wrote to ext4 directly to the drive, past the memory (`O_DIRECT`), one block after the other, every block landed in the same place, without an error. Btrfs volumes, ordinary copies and network shares are not affected, and neither is DSM's own kernel. If you made copies or images onto an ext4 volume with such a program, for example `dd` with `oflag=direct`, please check them and make them again. Thank you, Jay187, for the excellent report.
- **Your own DNS server in the loader is now the only one it asks.** Until now Arc asked Google's servers first, even when you had set one. Without your own it asks the one from your router, and Google's only as a reserve. DSM is not affected.
- **USB devices are seen on every port again when the board has a USB hub.** One hub, on the board or plugged in, hid the other ports of the same USB controller from DSM, for example for a Zigbee or Bluetooth stick used in a virtual machine. Thank you, ta611966, for finding it.

## 5.0.24

*2027-01-01*

**If you use the custom kernel, build DSM again in the loader after this update.** Only then does DSM get the new kernel. Your data and settings stay.

- **The custom kernel is faster.** Compared with DSM's own kernel on an Intel Core i5-14400:
  - Storage operations per second (4K, measured in memory): 57% more when reading, 43% more when writing
  - Web server: 6% more requests, and the slowest 1% are answered 12% sooner
  - Web server with little load: about 45% less energy for each request
  - Databases and many small tasks are about as fast as before
- **Processors with performance and efficiency cores:** a task now goes to a free performance core first, then to an efficiency core, and only then to the second thread of a busy core. A single task on an efficiency core needs more power than with DSM's own kernel.
- **The Performance mode works again on newer Intel processors.** With the custom kernel the processor ignored it and kept choosing its own clock. The other modes work as before.
- **A shorter boot menu.** The first page has only what you need, everything else is under "Extras": verbose config mode, recovery, reinstall, UEFI settings, RAM test, waiting time and video mode. Restarts into one of these from DSM work as before.
- The loader's page shows problems more calmly: a gentle tint and a dot instead of coloured corners.

## 5.0.23

*2026-12-31*

**Build DSM again in the loader after this update.** Only then does DSM get the drive fix and the new kernel. Your data and settings stay.

- **Drives added later no longer stay "Unverified".** A drive that was not there at the first start, or that showed up a little later than the others, was never entered in DSM's drive list: it was shown as unverified after every restart, and its storage pool as "At risk". Now every drive is taken up, also one plugged in while DSM is running, and drives that are already affected are put right.
- Security: the custom kernel closes a gap that could be reached over the network (CVE-2026-157840) and one in the connection tracking for VPN (CVE-2026-31414). With DSM's own kernel the first one stays open until Synology closes it.
- With the dark look on, the page is dark from the first moment.

## 5.0.22

*2026-12-30*

- **Security: many known holes in the network and file parts of the DSM kernels are closed**, among them the IPv6, firewall and NFS server code. The custom kernels have the most of it.
- With the official kernel the same fixes come through our modules, as far as a module can reach. Three known holes (CVE-2026-43198, CVE-2026-72421, CVE-2026-98549) sit in the fixed part of Synology's kernel, so we recommend the custom kernel.
- Security: the kernel of the loader, the terminal and the files page of the recovery mode, and the fan control are up to date.
- The update is about 25 MB smaller.
- **The loader speaks Turkish.** The page follows your browser's language, or pick Türkçe in the account menu. English fills in whatever is missing. Corrections are welcome.
- On a phone, a long press on a file or folder opens its menu.
- Hardware Check no longer warns about missing firmware files for Marvell AQtion network cards.

## 5.0.21

*2026-12-30*

- **The loader's page is on HTTPS only.** Old addresses lead there by themselves. Your browser warns once, because the loader makes its own certificate. The screen of the loader shows the fingerprint to compare, all of it is under System, Encryption.
- **Recovery mode asks for a sign-in.** Terminal and files are on one HTTPS page, with your loader password. The system partition is mounted there. The boot log and the clean-up of the system partition are there too, no longer open to everybody in your network.
- After "Start DSM" a page tells you when DSM is ready.
- Remote Assistance through sshx is gone.
- sshx is no longer in the DSM installer either.
- **Encrypted volumes without a TPM.** On models such as DS925+, DS1525+, DS1825+, DS225+, DS425+ and DS725+, DSM only made an encrypted volume if the PC had a TPM. Now it works without one. Volumes your PC's TPM already protects keep working as before.
- **More DSM versions to choose from**, among them DSM 7.4.1 with Update 2 for DS725neo+, DS925neo+, DS1525neo+, DS1825neo+, FS6420, HD6500 and RS11626xs+. Also newer updates of DSM 7.3.2, 7.2.2 and 7.2.1 for many models.
- Restarting right after DSM was rebuilt, from Arc Control or DSM, is safe: the restart waits until the loader has finished writing to its disk.
- **System Info is easier to read:** colours for processor, memory, network and disks, the network card shows with one corner how all ports are, and only a faulty one is marked. Buttons such as Refresh, Copy and Download are symbols. The menu on the left ends after its last entry.

## 5.0.20

*2026-12-29*

**If you use the custom kernel, build DSM again in the loader after this update.** Only then does DSM get the new kernel with the security fixes. Your data and settings stay.

- With the custom kernel, a security gap is closed: specially prepared, fragmented IPv6 packets could pass the DSM firewall's rules (CVE-2026-139281). It affects only computers reachable over IPv6. The official DSM kernel still has the gap until Synology fixes it.
- **With the custom kernel, AMD Ryzen and EPYC are much faster out of idle.** Sleeping cores no longer slow down the busy ones. The gain is largest where the BIOS offers deep sleep states, above all on mobile processors.
  - Waking a core: up to 83 % faster (13.4 → 2.3 µs)
  - One core waking another: up to 54 % faster (172 → 79 µs)
  - Memory access while other cores sleep briefly: up to 91 % faster (113.7 → 9.9 ns)
  - Data rate meanwhile: up to 90 % more (60 → 114 GB/s)
- With the custom kernel, Intel's Celeron N4500, N5105, N6005 and related processors (Jasper Lake and Elkhart Lake) wake up faster from idle, which can make the network faster.
- With the custom kernel, fragmented IPv6 packets with further extension headers arrive complete again; before, some of them were lost when the firewall or Docker was in use (CVE-2026-157642).
- **With the custom kernel, encrypted volumes are faster and need less computing power.** On processors with VAES (such as Intel Core of the 12th generation, AMD Ryzen 5000 and newer ones) the encryption reads up to 39 % and writes up to 31 % faster, with up to 28 % less load. Others with AVX gain less. Where the drives are the limit, the load drops above all. Existing volumes need no change. Encrypted shared folders use another method and stay as they are.
- With the custom kernel, RAID 6 and SHR-2 write small changes faster on computers where DSM had chosen a slow way of calculating the parity.

## 5.0.19

*2026-12-28*

- Graphics of 12th and 13th generation Intel mobile processors (Alder Lake-P and Raptor Lake-P, such as the i9-12900H) start without switching on GPU Passthrough. Before, their firmware could fail to load and the GPU stayed unusable in DSM.
- Intel graphics whose memory protection (VT-d) was already on before DSM started, as on some computers with Thunderbolt or USB4, could stay blocked without GPU Passthrough. The loader no longer switches it on itself, and where the BIOS did, it lets DSM take it over.
- Hardware Check: a network or storage card that has a driver but does not respond to it is now shown as "Does not answer" instead of "Supported", with a note on what to check in the BIOS.
- Newer drivers for network cards: Realtek (1, 2.5, 5 and 10 Gbit and USB adapters), Intel (1 to 100 Gbit) and QLogic FastLinQ, and for Thunderbolt networking. A few more cards are recognized, with the official kernel Intel's E835, with the custom kernel more QLogic FastLinQ cards and a USB adapter of ASUS.

## 5.0.18

*2026-12-28*

- The Model step has an overview of all platforms: which models it has, how many CPU threads it can use, what works with HBA, RAID, NVMe, USB and GPU, and whether it fits this computer. Every platform takes up to 26 drives. You can switch between pictures and the list; phones start with the list.
- Beside the platforms a card shows what the chosen platform supports, and its models: with Arc Patch, without Arc Patch, not tested, and those that do not fit this computer. Models without an Arc Patch are also marked by color in the overview.
- System Info draws the storage and the network as Arc Control does: every drive hangs on its controller, the loader's own drive too, and network cards have the name of their chip.
- The recommendation no longer calls platforms "Intel" or "AMD Ryzen" platforms: they run on computers of both makers.
- On AMD computers with a Marvell 88SE9230 SATA controller, such as the HPE MicroServer Gen10, the controller could hang while Arc was starting, and its disks were missing in Arc and in DSM. The loader now lets the controller reach the memory directly.
- The Model step says correctly which SAS controllers work. With an LSI/Broadcom SAS controller in the computer, geminilake, r1000 and v1000 are shown as not fitting and are no longer recommended: these platforms do not support it. You can still choose them. SAS controllers of other makers are experimental there, and all of them on purley and broadwellnkv2.
- The Model step no longer says that NVMe volumes need a 5.x platform. They work on the 4.x platforms too, with the add-on nvmevolume. On apollolake, broadwell, broadwellnk, broadwellntbap and denverton you choose it yourself under Extras. What Arc recommends and chooses is unchanged.
- System Info: copied, downloaded and backed up, MAC addresses and serial numbers show only their last four characters, and so does the console. On the page a button shows them whole.
- The logs you download on the System Info page no longer contain secrets: root's password hash from the setrootpw addon, the access token, webhook addresses, passwords and keys are taken out. Serial numbers and MAC addresses show only their last four characters. If you posted such an archive in public with setrootpw in use, choose a new root password.
- With an Intel GPU of the 11th generation or newer, DSM with the custom kernel could freeze after some hours when the GPU was in use, for example by Plex or an AI model, and memory ran low. The graphics driver now gives its memory back correctly.
- Intel I226 network cards: a power saving mode of the card that can lose packets is switched off before DSM starts, if the BIOS has it on.

## 5.0.17

*2026-12-25*

- With the custom kernel, DSM in a virtual machine can use a shared Intel graphics unit (SR-IOV) again, to encode and decode videos. The host shares the graphics unit, on Proxmox for example, and passes one share into the machine; DSM finds it by itself. This works with Tiger Lake (11th generation in laptops and mini PCs), with the 12th to 14th generation and with Alder Lake-N, on the platforms epyc7002, epyc7003, geminilakenk, icelaked, r1000nk and v1000nk. The 10th generation and older and Rocket Lake (11th generation desktop) cannot share their graphics. Since the custom kernels of 13 December the driver did not start on such a share. A graphics unit passed through as a whole works as before. Synology's official kernel cannot use a share: choose the custom kernel in the Model step.
- When two or more machines convert videos on the same shared graphics unit at the same time, the host has to give each of them a longer time slice. Without it, conversions stop with an error or the pictures come out damaged. The documentation says how to set it on Proxmox.
- With the custom kernel, converting HDR videos to normal colors on the graphics unit (tone mapping through OpenCL or Vulkan, as ffmpeg and Jellyfin do it) works again.
- Arc's page opens faster, above all over a slow connection: it is sent compressed, the browser keeps it, and only the language in use is loaded.
- In the menu looks One UI and Corner, the open page lies on a light tint of its group's color instead of grey.
- Arc starts on a computer without any graphics in BIOS mode, such as a virtual machine without a display. The boot menu was very slow there, and the start ended in a restart, over and over. The menu then appears on the serial console only.
- DSM 7.4.1 Update 1 for the FS6420, HD6500 and RS11626xs+ is in the list as 7.4.1-90080-1. Synology put it in place of the first 7.4.1 file on its server. A loader set to the first 7.4.1 still builds, and an installed DSM is not touched.
- The Model step gets the list of DSM versions from the internet and shows new versions without an update of Arc. Without a network, or when the list from the internet is damaged or incomplete, Arc uses the list it came with. Only versions this Arc can build are offered, and an existing setup keeps its version.
- curl and OpenSSL in the loader were updated, which closes known security issues.

## 5.0.16

*2026-12-23*

- The loader's SSH server was updated to the current version, which closes a known security issue. Only root can sign in there; how you reach the loader stays the same.
- A start of DSM that worked could still be counted as failed, because DSM kept the loader from noting it at that moment. After a few such starts Arc could offer or start the previous version without cause. A working start is now always noted.
- A rare failed DSM start, where DSM's kernel found its ramdisk damaged and then waited silently for ever, now restarts the computer after 5 seconds, and the loader starts DSM again.
- A power cut during an update of Arc no longer leaves a loader that does not start. The new version is written beside the installed one and takes its place in one step, so the computer starts with the complete old version or the complete new one. If the power goes after that step, the next start finishes the update by itself and then builds and starts DSM. The page says what happened, and offers the update again where nothing had changed yet. The same goes for the update of the dependencies and for going back to the previous version. The update to this version is still installed by the Arc you have now: do not switch the computer off while it runs.
- On a loader disk that is nearly full, an update or a build no longer ends with a DSM that does not start. An update that does not fit, or would leave no room for building DSM again, is refused before anything changes; the page says how much room is missing and what can be deleted. A build that fails or does not fit leaves the DSM build that is there. On a small loader disk the update gives up the version kept for going back first, then the DSM build, which is made again afterwards.
- With more than one loader disk connected, the one on USB is used, by the loader, by DSM and by Arc Control alike. If the computer starts the Arc on a disk inside although a stick with a loader is plugged in, that Arc restarts into the stick by itself; if the computer does not let it, the page says so and the disk inside is used. A stick whose loader is incomplete or damaged, and a USB disk with only data on it, are never used for this. This works from this version on: an older Arc inside does not know it, so with one of those choose the stick in the computer's boot menu.
- Without a stick, Arc always uses the disk the computer started from: a copy, an old image on another internal disk or an old loader disk is left alone. Settings, builds and updates could end up on the other one. If the disk it started from shows up late, Arc waits for it for up to a minute. If it cannot tell two copies apart or the disk does not show up at all, it names the disks it found and writes to none of them.
- DSM no longer sees the other loader disks. It took them for data disks: the installer partitioned them, and settings, updates and rebuilds from Arc Control could go to the wrong one. They are taken away from DSM before it starts, so they do not show up in Storage Manager. For a loader disk on SATA, SCSI, SAS or NVMe, DSM now finds its loader by the port it is on, on every platform; so far the platforms with kernel 4.4 went by the disk's size.
- A complete update without taking the loader disk out: Arc can copy itself from a USB stick onto the loader disk inside, and keeps the settings of the Arc there (model, serial number, MACs, passwords, DSM's hardware key). How to:
  1. Write the new Arc image to a USB stick and plug it in. The old loader disk stays where it is.
  2. Start the computer from the stick; choose it in the computer's boot menu. The older Arc on the disk inside does not hand over to the stick by itself: if it starts instead, switch the computer off and choose the stick.
  3. The page names the loader disk inside, with its model, size, port and version. Choose Copy.
  4. When the page says that the copy is finished and checked, pull out the stick and restart. The loader inside then builds DSM with your settings by itself and starts it. DSM and your data stay as they are.

  A disk that is too small is named and cannot be chosen, a disk of DSM only with a clear warning. If the power goes while it copies, the stick still starts and offers the copy again, with your settings. The same page is Clone loader under System (advanced mode).
- A build of the loader that was cut off, by a power cut for example, is made again by itself at the next start, and DSM starts from the finished build. After three builds in a row that were cut off, the loader stays up and says so.
- The same holds for updates and rebuilds started from Arc Control in DSM: if the power goes, Arc starts with the complete old version or the complete new one, finishes the update at the next start, and puts the DSM build from before a cut off rebuild back. Needs Arc Control 5.1.33.
- On a computer with little memory, building and starting DSM needs several hundred MB less. A computer with clearly less than 2 GB is told so at the start of the build. If the memory still runs out, the page comes back by itself and says why the build stopped; until now the page was gone and the screen stayed at "Writing the ramdisk to the loader disk".
- On a network with IPv6 only, the loader now shows its IPv6 address (in brackets, for example http://[2001:db8::5]:7080) on the screen, in the notifications and on the screen shown while DSM starts. Before, it showed no address at all. With IPv4 and IPv6 the IPv4 address stays first.
- An automated build or an update no longer stops with "No NIC found!" when the only network card shows up a little later, for example one in a USB dock: Arc waits up to a minute for it.
- The serial console now also names a network address that arrives after the loader has started, for example an IPv4 address that comes later than the IPv6 one. The screen already did.
- An automated build whose DSM version needs CPU features the processor lacks (DSM 7.3 needs MOVBE, 7.4 also BMI2 with the official kernel) now says so and suggests the custom kernel or an older DSM version, instead of "Choose a DSM version first".
- A USB data disk with the same vendor and product id as the loader stick (two identical USB-SATA adapters or two identical sticks) is no longer taken for the loader disk. DSM could take the data disk as its boot disk, and the DSM installation then wrote its boot files into that disk's second partition. The loader now tells DSM which of the devices is its own, by the serial number or, without one, by the USB port. With a redpill module (LKM) older than 26.12.22 the loader refuses to start DSM while such a second device is connected and names the devices: unplug the other one, or connect that disk inside the computer.
- Disks on controllers that send their interrupts under another device number, such as the Marvell 88SE9230 and other 88SE91xx/92xx SATA controllers (for example the onboard controller of the HPE MicroServer Gen10), show up again. The loader found no disk on them ("Disks: 0" in the System Info), and DSM then could not start the controller either ("controller reset failed"). The loader now lets these interrupts through, on every computer and for every model: on Intel it keeps interrupt remapping on and only skips the check of the sender, on AMD it starts without interrupt remapping, as Arc 4.x did.
- On some boards with a Marvell SATA controller (such as the 88SE9230), DSM was missing the disks on it: the controller did not come back from its reset when DSM started from the loader. The custom kernels now restart its connection and try once more. Synology's official kernel cannot do this: for such a board the Model step names the controller and points to the custom kernel.
- SATA disks on SAS ports whose driver left them out show up in DSM: the SCU ports of Intel C600 boards (such as the Intel S2600CP) and controllers with the mvsas or aic94xx driver.
- The SA6400 and the other models with kernel 5.10 no longer hang before the installer with Synology's official kernel when a disk is on VMware's PVSCSI controller.
- The sensors addon can let each fan follow its own temperature: the processor, another sensor of the board or the hottest of the disks you choose. Set it in Arc Control 5.1.22 or newer.
- A new look for the loader's pages. The setup is a wizard: Back and Next sit at the top of each step, and the sidebar marks each step done or to build again. The Model step goes through its parts one at a time: Model, DSM version, SN & MAC and, where the platform has a custom kernel for the chosen DSM version, Kernel. A part that is done shows only its name, with Change; the model and DSM version are in the header. Extras has tabs: the addons grouped by category (Hardware, Storage, System, Network, Tools) with a filter, Addon settings, Hardware fixes, Command line & synoinfo (advanced mode), Order (network cards and disk slots) and Boot screen & device tree. Update, DSM Tools (advanced mode) and System list their pages beside the page shown: Update has Loader, Dependencies, Previous version (with Go back by itself) and From a file; System has System Info, Logs, Files and Terminal (expert options) and the loader's options. Build, or Start DSM once the loader is built, is always at the top right, with Rebuild needed beside it when the settings changed, and the header shows the mode (Standard, Advanced, Expert), a click switches advanced mode. On a phone the steps are marks with "Step n of 6", Back and Next stay at the bottom of the screen, and Update, DSM Tools and System open one level at a time. A search at the top of the sidebar finds the pages.
- The menu has three looks to choose from, under Appearance: One UI (the new default, with a color for each group of the menu), Corner, and Simple, where the open page is a grey step with its icon on a filled tile. The choice applies at once and is kept in this browser. The rows have the same size in all three, with the same space on every side.
- The tabs in Extras are a bar over the box, each with its glyph, and the open one has the mark of the menu's look. The arrow keys go between them.
- When information arrives from the loader while you use a page, the field or button you are in, what you typed, how far you scrolled and an open menu stay as they are, and a click at that moment counts. Before, the page could jump to its top and lose them.
- Serial number and MACs are never listed on the page: SN & MAC offers Arc Patch (the default), Random or Own, and Own has masked fields, each with its own Show.
- A new setup starts with the platform's custom kernel where it has one for the chosen DSM version, and the Kernel step recommends it; Synology's official kernel can still be chosen there. Settings you already have keep their kernel. Recommended for this machine weighs the custom kernel's support where the model has one.
- The model list opens at once: the loader works it out in the background as soon as it is up, reading its driver packs side by side. The first time after a start it took about 20 seconds, with the Model step showing Loading.
- DSM had no valid MAC address after a rebuild from Arc Control on a computer with VLAN interfaces in DSM (for example eth0.10): Arc counted the VLANs as network cards and wrote a broken MAC into its settings, so DSM started with mac1="10": and QuickConnect failed with "invalid MAC address". Arc now counts only real network cards, repairs such a MAC when it reads its settings (the next build gives that card its MAC again), and never puts anything on DSM's command line that is not a MAC address.
- Looking for a newer Arc no longer runs into GitHub's limit for requests without sign-in, which every device behind the same internet connection shares: the Update page and the list of dependencies, the update and Upgrade read the release pages and the release's own checksum files instead, and ask GitHub's API only when those do not answer as expected.
- When the update check or an update does not work, the Update page says why, in your language: no network connection, no DNS, the loader's clock is wrong (with the time it shows), GitHub's limit, GitHub not reachable, a release not complete yet, or a download damaged on the way. An update from a file says why it was refused: an update for Arx, a loader image instead of update-<version>.zip, an older version made differently, a file that is no Arc update, one that is incomplete or damaged, or not enough room. A damaged file is found before anything is changed.
- On a phone, a row of buttons wraps onto the next line instead of running past the edge of the screen (the Update page in Russian cut off Check again).
- The update entry of the boot menu (also loader-reboot.sh update from DSM, and Reboot to the loader: Update in Arc Control) installs a release only when it is newer than the Arc on the stick. It put the newest release over a newer build, and downloaded the current release again over itself; now Arc says it is up to date and starts DSM, as Arx does.
- Starts into DSM's Reinstall Mode (Junior) or Recovery Mode no longer count as DSM starts that did not come up after an update, so they never lead Go back by itself to the previous version. Only a start of the installed DSM counts.
- On a phone, the Network page shows each network card as a block of its own with its values one per line, instead of a table that scrolled sideways.
- Choosing the recommended model no longer asks "Use it anyway?" because of its notes, for example the SA6400 on a computer with a SAS or SCSI controller: the recommendation already shows them. Other models with notes are still asked about.
- New hardware in the loader: the onboard Intel network card of Panther Lake boards, the Realtek network chips RTL8125K, RTL8125CP and RTL9151A, the USB network adapter TRENDnet TUC-ET2G v2.0, the NVMe SSD Memblaze PBlaze5 (it showed no disk) and the wireless receivers of EWEADN mice and Keychron keyboards. Which of them DSM can use as well depends on its own drivers.
- USB network adapters with the RTL8156B chip could show no link in the loader; they connect again. The NVMe SSDs Micron 2200 and UMIS AM6B0, and Samsung SATA SSDs on AMD controllers, are read without errors in the loader.
- The PAS7700 and PAS7700C are no longer supported. If you use one of them, stay on the version you have, and do not update only the dependencies either. If you do update, Arc says so instead of building: choose another model, or go "Back to the previous version" on the Update page or in the boot menu. The previous version is there when you come from Arc 5.0.15 or newer and the loader disk had room for it.
- An automated build no longer stops with "Offline Mode: DSM Boot File is missing" when the location service ip-api.com is blocked (by a DNS filter, for example), slow or refuses the request. Only the servers Arc downloads from decide whether it is online, and they are asked twice. The time zone and the keyboard are looked up in the background, and only as long as none is set; the page and a build never wait for it.
- A computer without internet builds with what is on the loader. Only DSM's boot file for the chosen model and DSM version may be missing: the page names the file with its link, takes it as an upload (download it on another device) and checks it. An automatic build no longer stops there; it waits, also for the internet to come back, then goes on by itself and starts DSM.

## 5.0.15

*2026-12-20*

- A loader on a portable SSD behind a USB-to-SATA bridge (for example a Kodak X200, Realtek RTL9201 inside) starts again instead of stopping with "The loader disk does not support the current USB Portable Hard Disk". Arc reads the USB ids the same way as Arx now.
- With Intel GPU sharing (SR-IOV), Info Center lists the graphics card once instead of once per virtual function (cpuinfo addon, with the next addons release).
- The boot menu shows all its entries at once at 1024x768 and above. The lower ones, such as the RAM test and the GRUB timeout and video mode switches, no longer have to be scrolled to.
- Back to the previous version: an update of Arc or of its dependencies (addons, modules, custom kernel, LKMs, configs, patches) now keeps what it replaces on the loader disk, with your settings and the DSM build made with them. The Update page and the console menu show what going back restores and do it in one step, and the boot menu has a Back to the previous version entry. If DSM did not come up after an update, the boot menu says so and waits 30 seconds, the loader says how many starts failed, and under Update, Go back by itself can do it on its own after 2, 3 or 5 failed starts (off by default: the loader only offers it). Where the loader disk is short of room, the modules and the custom kernel are left out first, and the update and the Update page say what was not kept. Only the newest previous version is kept, and your DSM disks are never touched. It works from the first update made with this version on, in the loader; an update made from Arc Control in DSM does not keep a previous version yet.
- Recommended for this machine: the model step shows the models that fit this computer best, each with why, the drivers this computer needs (network cards, disk controllers, graphics) and what to know before choosing it. It weighs the platform's kernel and thread limit, the graphics, controllers and NVMe drives this computer has, and, where arc.auxxxilium.tech answers, the platforms others ran this CPU on in published benchmarks (only the CPU's name is sent). Any model can still be chosen.
- Upgrade (the whole image written over the loader disk) checks first that the image fits and says so on a disk that is too small, instead of writing part of it; use Update there.

## 5.0.14

*2026-12-20*

- In a virtual machine whose SATA disks are QEMU's (Proxmox, QEMU, Ignis), DSM on the official kernel no longer resets these disks again and again after its start, with SATA errors in its log and NCQ switched off. Arc now starts DSM with NCQ off for them. A SATA controller passed through to the VM, bare metal and the legacy kernel are unchanged.
- Intel graphics: DSM drives the screen again as it did before 26.12.18, on every Intel GPU (integrated graphics of every generation and dedicated cards), with the official and the custom kernel. Once DSM loads the Intel graphics driver, the screen goes black instead of keeping the loader's picture. Keeping that picture caused coloured lines, and on some computers, such as one with a Core i3-4130, DSM did not start. If you added `i915.probe_display=1` to the command line, you can remove it; it is no longer needed.

## 5.0.13

*2026-12-20*

- After an update of the loader, by file or online, Arc builds the loader again by itself and starts DSM, as Arx does. Until now the loader restarted into its config mode after an update and you had to build it and start DSM by hand. This also works for the update from Arc 5.0.12 and older: the first start of the new version in config mode builds the loader once if the update left it unbuilt. A loader whose setup is not finished still restarts into the config mode, and if the build fails the loader stays in its config mode and shows why.
- A check of the Access Token that got no answer from arc.auxxxilium.tech, for example while the service was busy or could not be reached, no longer removes the registration and switches nDesk notifications off; only an Access Token the service does not know does that. Where nDesk notifications were switched off this way, switch them on again in the Arc options.
- Sending your config and System Info to arc.auxxxilium.tech is a choice again: the Online backup switch under Loader options, off by default and shown once your Access Token is registered. With it on, the loader sends them after a build and when DSM starts. Until now they were sent whenever an Access Token was registered.
- Computers with Intel graphics of the 4th or 5th generation (Haswell and Broadwell, such as a Core i3-4130) or older start DSM again. With the modules and custom kernels of 26.12.18, the screen filled with coloured lines once DSM loaded the Intel graphics driver, and DSM could hang before it came up on the network. The driver now leaves the screen alone only on Intel graphics of the 6th generation (Skylake) and newer. On older Intel graphics and on dedicated Intel graphics cards such as the Arc A310, it drives the display as it did before 26.12.18. Until the update arrives, adding `i915.probe_display=1` to the command line works around it.
- An Intel iGPU passed through to a virtual machine gets its full video BIOS table (VBT). On Intel graphics of Ice Lake and newer, such as the UHD Graphics 730 of a Core i5-14400, the VBT lies outside the 8 KB OpRegion, and DSM handed only those 8 KB to the virtual machine: Windows stopped the Intel driver with Code 43 or crashed with a blue screen (0x50). The custom kernels and the modules now hand over the OpRegion together with the VBT, and the Intel driver starts in Windows, with or without an option ROM. Keep the emulated graphics of the virtual machine on: with the iGPU as its only graphics card Windows still hangs at start.

## 5.0.12

*2026-12-19*

- The network cards keep the numbers they had at the first setup (eth0, eth1 and so on, LAN 1, LAN 2 and so on in DSM), in the loader and in DSM. Until now the loader numbered them anew at every start, in the order they sit in the computer, so a USB adapter moved to another port could take the first place from the other card. The loader now stores the order at the first build or start: a card added later goes to the end, and a card that is missing gets its old place back when it returns. An existing installation keeps the order it uses now. On the Network page you can change the order or set it to the order of the slots.
- USB network adapters, such as the ones in a dock, get the place in DSM's network order (LAN 1, LAN 2 and so on) that the loader gives them again. An adapter that came up a few seconds late, after DSM had already named its network adapters, kept the next free name: the dock's adapter could become LAN 2 instead of LAN 1, and a fixed address set for LAN 1 landed on the other adapter. DSM now waits up to 20 seconds for every adapter in the order before it names them, and checks the order once more just before it starts its network. What it did on each start is in /var/log/arc-sortnetif.log in DSM.
- Models whose DSM runs on Linux 4.4 (DS918+, DS920+, DS923+ and the other apollolake, broadwell, denverton, geminilake, purley, r1000 and v1000 models) now carry a warning when chosen and on the Build step: Linux 4.4 has been out of support since February 2022 and no longer gets security fixes. The note suggests models with Kernel 5.x that fit your computer instead.
- Fans and temperatures of mainboards with an ITE sensor chip show up on more boards without extra boot options. The sensor driver now also finds chips such as the IT8628E that only answer once they are woken up, and on boards whose firmware claims the sensor ports for itself the fans are shown while fan control stays with the board.
- Intel graphics: the screen keeps showing what the loader left on it once DSM loads the Intel GPU driver, as it already did with AMD graphics. The driver now leaves the display alone and uses the GPU only for transcoding and AI, with the official and the custom kernel (i915, and xe on newer Intel GPUs). If you need DSM to drive the display, add `i915.probe_display=1` to the command line.
- The loader starts with `intremap=off` and `amd_iommu_intr=legacy` only for models whose DSM runs on Linux 4.4 (DS918+, DS920+ and the other apollolake, broadwell, denverton, geminilake, purley, r1000 and v1000 models). Only their DSM kernel cannot switch off the interrupt remapping the loader leaves on. Models with Linux 5.10, such as SA6400, start the loader without these options again, as DSM switches interrupt remapping off by itself there, so the BIOS settings for VT-d and x2APIC no longer get in the way. After a model change or the update the loader restarts once by itself where needed.
- A loader disk moved to another computer no longer restarts over and over there with a Linux 4.4 model. The loader remembered whether the processor keeps x2APIC switched on for good on the disk, not per computer, so a disk set up on one computer started with `intremap=off` on a computer such as an Intel Core 3 N-series, where the loader cannot start with it. The setting now only applies on the computer the loader checked it on; on any other computer the loader starts without it, checks again and restarts once if needed. A loader that is already stuck can be started with the new Arc Config Mode (verbose) entry in the boot menu, which never uses the setting.
- The loader no longer hangs on a black screen on computers whose BIOS hands over with interrupt remapping switched on, such as a Dell PowerEdge with "x2APIC Mode" on in the BIOS. On these computers `intremap=off` kept the BIOS setting in place and the loader got no interrupts from its disks and network adapters. The loader now detects this and starts without these options there, and with Linux 5.10 models it never uses them. A loader that already hangs can be started once with the options removed in the boot menu (press `e` on the entry), and starts normally after the update.
- The RAM test in the boot menu is now called "RAM test (Memtest86+)" and runs Memtest86+ 9.20 instead of 7.00, which knows newer processors and memory, with BIOS and with UEFI. A loader update brings it too.
- With a registered Access Token, the loader sends your config and System Info to arc.auxxxilium.tech after a build and when DSM starts, so they show behind the Config and SysInfo buttons of your device. The webhook address and the DSM root password are left out. Without a token or in Offline Mode nothing is sent.

## 5.0.11

*2026-12-18*

- A power cut or a hard reset right after the loader has saved its boot settings no longer leaves them broken. The loader now writes its boot settings, its configuration and the other files it starts from so that they are complete on the loader disk before it goes on, and at the next start it writes boot settings it finds empty or damaged anew, so GRUB and the loader start normally again.

## 5.0.10

*2026-12-18*

- DS918+, DS920+ and the other apollolake and geminilake models start DSM again on computers with VT-d switched on in the BIOS. Since 5.0.3 the loader left interrupt remapping on when it handed over to DSM. The DSM kernel of these platforms cannot switch it off, so DSM got no interrupts from its disks and network adapters and never came up, while the screen still showed the address. The loader starts with `intremap=off` and `amd_iommu_intr=legacy` again on every platform, as the shell version did, and after the update it restarts once by itself so the setting takes effect. On processors whose BIOS keeps x2APIC switched on for good, such as the Intel Core 3 N-series, the loader detects this beforehand and starts without these two options.

## 5.0.9

*2026-12-17*

- Notifications:
  - Notifications now arrive in nDesk, and the notification addon in DSM sends there too. If your access token is still registered with Discord, Arc Options tells you so: Discord notifications will be removed soon, so link that Discord account in nDesk (Settings, Account) and check the registration again; from then on your messages arrive in nDesk.
  - nDesk notifications keep arriving after a hardware change, such as a new network card or mainboard: the loader sends them with the access token you registered instead of one worked out from the current hardware, which nDesk refused.
- Models:
  - DS3622xs+ and the other broadwellnk models can be built again on processors whose BIOS keeps x2APIC switched on for good, for example an Intel Core 3 304. Their DSM kernel can use x2APIC, so the loader no longer refuses them there.
  - The models FS3420, FS6420, RS1626xs+, RS3626xs, RS4826xs+, RS6426xs+ and RS11626xs+ (epyc7003 and icelaked) are now in the model list without "Show all".
  - DSM versions are marked "not for this CPU" (7.3 and later without MOVBE, 7.4 also without BMI2) only with the official kernel. With the platform's custom kernel every version is offered, and the list is checked again when you change the kernel.
- Serial number and MAC addresses:
  - With a random serial and MACs, the MAC addresses now stay the same from build to build. Before, every build drew new ones, including the automatic rebuild after a DSM update, which broke DHCP reservations. A network adapter added later gets a new MAC of its own; choosing random again or another model draws new ones. Clicking the model you already have no longer replaces a random identity with the Arc Patch one.
  - Your own serial number must be 13 letters and digits; before, any 13 characters were taken, spaces and = included, which broke DSM's command line. A MAC address that another network adapter already has is refused, and a build stops with a clear message if the configuration has either problem.
  - Switching to your own serial no longer keeps the Arc Patch or random MAC addresses from before. Each network adapter starts with its own MAC until you enter another.
  - The web interface no longer receives the MAC addresses the loader generates, the Arc Patch ones included. Only MACs you entered yourself, with your own serial, are shown so you can change them.
  - The command-line editor no longer takes sn, macN, macs, netif_num, syno_hw_version, vid or pid: they are part of the machine's identity, which Arc sets itself, and an entry there could replace the serial or the MACs or lose DSM its loader disk. Entries you already have stay.
- Build and start:
  - A build, a change of settings and the start of DSM now wait their turn while a loader update, an upgrade, a dependency update or a clone is running, instead of writing to the loader disk while it is being rewritten.
  - The loader unmounts its partitions before it starts DSM and before a restart or power off from the web interface. DSM no longer reports "FAT-fs (synoboot1): Volume was not properly unmounted" at every start.
  - Fan Control: a build no longer switches it off again. It used to set it to off in a virtual machine and where no fan was found, even after you switched it on; now the build only fills in an answer you have not given yet, and DSM gets fan control on bare metal only.
  - A build no longer saves a CPU frequency scaling governor of its own into the configuration when you have not chosen one. The loader picks it for the machine at every start, as before, and a later change of the machine or the kernel is no longer stuck with the old choice.
- Web interface:
  - The back and forward buttons of the setup steps (with the hardware check on the model step) now sit above the page instead of below it, in the same place on every step, so you no longer have to scroll to them. Both have the same width. In Chrome and Edge they stay at the top while the page scrolls.
  - The sidebar sections have their own colours (Loader in red), and the page you are on keeps the normal colour of its name, with a bar in its section's colour at the left edge.
  - nDesk Support is the first entry under External.
  - In the model list, a platform's M.2 mark is orange when only some of its models can use NVMe drives as an SSD cache (DS220+, DS224+ and DVA1622 cannot), instead of red; red means none of them can.
  - The model card shows the kernel as 5.x or 4.x instead of the full version.
  - Serial number and MAC addresses on the model step are shown only in advanced mode; by default Arc takes care of them.
  - The Tweaks on the Extras step now list all tweaks with a description each, also in normal mode: CPU Fix, RAM Fix, PCI/IRQ Fix, C-State Fix, NVMe Optimization, CPU Performance Optimization, MSI Board Fix, Unload Modules at Boot and the new ACPI Resource Fix (bare metal), next to the ones already there. Before, most of them were only names under Fixes in advanced mode. The kernel panic choice stays with the command line in advanced mode.
  - USB Disks as Internal moved from the advanced Arc Options to the Tweaks on the Extras step and asks before it is switched on: a USB enclosure that disconnects for a moment can degrade or break a storage pool, and a pool that uses USB disks loses them when the tweak is switched off again. The platform cards say "With a tweak".
  - Fan Control is offered on every bare-metal machine and says which fan chips were found. Where none was found, you can force it, after a warning, for a fan only DSM finds; it then also works in a virtual machine. Switching it on also selects the sensors addon.
  - The addons nvmesystem and nvmevolume can no longer be ticked together: ticking one unticks the other. Before, both stayed ticked and the build then quietly dropped nvmevolume, even when it was the one you had just chosen.
  - The PAS7700's kernel choice shows its warning as plain text in your language, instead of with raw codes such as `\Z1` and `\Zn` around it.

## 5.0.8

*2026-12-17*

- The DS425+ (geminilakenk) with the custom kernel: DSM can use x2APIC there now, and the loader no longer puts `nox2apic` on DSM's command line for it. On processors whose BIOS keeps x2APIC switched on for good, it can be built again with the custom kernel. With the official kernel nothing changes.

## 5.0.7

*2026-12-17*

- On processors whose BIOS keeps x2APIC switched on for good, for example an Intel Core 3 N-series or Core 3 304, the loader no longer builds DS3622xs+ and the other broadwellnk models. DSM's kernel for them does not start on such a processor; the build now stops and says to choose a model of another platform, such as SA6400. On every other processor nothing changes, and x2APIC stays on for these models.
- A build now recognises an update DSM installed itself (an Update or a later build of the same DSM version) by the DSM boot files on the loader disk, and keeps and uses them, also when the loader has not been started since the update. Before, it could only tell when a start of the loader had seen the update first. When DSM has updated itself to a newer DSM version than the one chosen in the loader, for example 7.3 instead of 7.2, the build stops and says to choose a DSM version of that line.

## 5.0.6

*2026-12-17*

- A build now checks that the DSM boot files already on the loader disk are those of the chosen model and DSM version, and fetches the right ones when they are not. A configuration put back over another model's build, for example a DS3622xs+ backup on a loader last built for SA6400, kept the other model's files: the loader then started SA6400's kernel with the DS3622xs+ drivers, and DSM came up without a network and could not be reached. Seen in a VMware ESXi virtual machine.
- The loader's screen no longer says "No network address yet" and to check the cable while the network card is still getting its address, as in the first seconds after the start: it says it is waiting for a network address and shows the address the moment it is there. An address the screen showed once stays on it, also while the loader stops the network to start DSM or when the address is away for a moment. Only when the loader got no address at all within its minute of waiting does the screen say to check the cable.

## 5.0.5

*2026-12-16*

- The web interface no longer stops answering on computers without a serial port (COM port), or with it switched off in the BIOS, as on many desktop boards. The loader also wrote its log to that port, which takes about 4 KB and then holds every further line, so after a while every request of the page waited and the page stood still, for example on step 3 of a build. The loader now writes to that port only what it takes at once. Step 3 of the build also says what it is doing (unpacking, addons, drivers and firmware, the backup, and writing the ramdisk of about 300 MB to the loader disk, which takes longest on a slow USB stick), and the build's lines and any crash of the loader are kept in `/tmp/arc-boot.log`.
- On processors whose BIOS keeps x2APIC switched on for good, for example an Intel Core 3 N-series, the loader no longer builds models whose DSM kernel cannot use x2APIC (DS918+, DS920+, DS1520+, DS425+ and the other apollolake, geminilake, geminilakenk, purley and icelaked models; icelaked only with the official kernel). DSM would not start there; the build now stops and says to choose a model of another platform, such as SA6400.
- Ice Lake-D models (icelaked) with the custom kernel: DSM can use x2APIC there now, and the loader no longer puts `nox2apic` on DSM's command line for it. With the official kernel nothing changes. Needs custom kernel `26.12.16`.
- Graphics Card Power Saving (Extras, Tweaks) now takes effect. The loader starts with `pcie_aspm=off`, so that DSM keeps the link settings of your BIOS, but that also left the loader no control over ASPM, and the switch did nothing. With the switch on, the loader now starts without that option: at the first start of DSM after you switch it on, the loader restarts once by itself.
- The loader's own kernel options are those of Arc 4 again, and the same as Arx's: they keep the loader from switching on processor features that DSM cannot switch off again, such as split-lock detection or the processor choosing its own speed. Only `intremap=off` and `amd_iommu_intr=legacy` stay off: on computers whose BIOS locks x2APIC on, for example with an Intel Core 3 N-series processor, the loader cannot start with them and restarts in a loop. None of this changes DSM's command line.
- CPU frequency scaling: on Intel CPUs with Speed Shift (HWP, 6th generation and newer), the custom kernel lets the processor choose its own speed again, as before custom kernel `26.12.14`. That uses clearly less power under load, and Energy Performance Preference in Arc Control steers it. Extras, CPU frequency scaling now offers HWP as a choice and as the default there. Choosing schedutil, performance or powersave switches HWP off, and the chosen governor sets the speed again. Arc Control can switch HWP off and on as well. A change applies at the next start of DSM, without a new build. With the official kernel the processor never chooses its own speed, so the choice is not shown there. DSM also no longer logs "Write to unrecognized MSR 0x774 ... Please report to x86@kernel.org" when Arc Control sets the energy preference. Needs custom kernel `26.12.16`.
- CPU frequency scaling on AMD: on AMD processors with CPPC built into the processor (Ryzen 5000 and newer, Ryzen 4000 laptop processors, EPYC 7003 and newer), the custom kernel lets the processor pick its own clock, as it does on Intel processors with Speed Shift. Extras, CPU frequency scaling calls this Dynamic on both, next to schedutil, performance and powersave, and it is the default where the processor has it. On AMD the governor keeps its effect: the processor picks its clock within the range schedutil allows, and Energy Performance Preference in Arc Control steers it. Choosing schedutil, performance or powersave switches Dynamic off. The list shows only what works on your computer: Dynamic only with the custom kernel and a processor that has it, the classic governors everywhere, and a line under the list says whether the governor sets the clock. A change applies at the next start of DSM, without a new build. Needs custom kernel `26.12.16`.
- On VMware ESXi, models with a 5.x kernel, such as the SA6400, use all processor cores again: with Arc 5.0.3 and 5.0.4 DSM could run on a single core there. The loader left the processor in x2APIC mode, and Synology's kernels handle switching it back off badly wherever they cannot use it. The loader now starts without x2APIC again on every computer, as it did before 5.0.3. DSM still turns x2APIC on by itself wherever it can use it (on a physical machine this needs VT-d enabled in the BIOS), so DSM is just as fast as before. The update brings the new `grub.cfg` along.
- The loader decides the way Arx does whether it has to be built again: it compares what the last build was made from (model, DSM version, serial and MACs, kernel, addons and their values, synoinfo, your own command line entries and the other settings that end up in DSM) with your settings when it starts DSM. Changing something that only acts at boot no longer asks for a build: the CPU governor (also when Arc Control sets or resets it in DSM), unloading modules at boot, or registering the access token for notifications; nor does choosing the same model or addons again. If a setting that is part of the build changed, the loader stays in Config Mode and says the settings changed since the loader was built. A loader updated from 5.0.4 or earlier keeps starting DSM with its build until you build it again; from that build on, changes are checked.
- Notifications arrive in nDesk now: the Discord notification option is called nDesk, and its messages go to the nDesk account the access token is registered to. An access token registered with nDesk counts as registered again; before, the loader said it was not registered yet. A token registered with Discord keeps working, and once that Discord account is linked to an nDesk account, its messages go to nDesk too. Your settings stay as they are.
- Network cards are now stopped completely before DSM starts: the loader takes each one from its driver, as Arx's loader now does, so none can still be receiving into memory that DSM is already using. In Arx, an Intel card with the e1000e driver (for example the 82574L found on many Supermicro boards) could make DSM crash at its start that way when there was traffic on the network. The Arc loader already took the network down before it started DSM, which stops that card, but not every driver stops its card's receiving that way.
- The screen that says DSM is starting now always names the address the loader could be reached on. When the network address was away at the very moment the loader handed over to DSM, for example because the link dropped for a moment, that screen said the loader got no network address, right after the menu had shown the address. It now names the address the menu showed last, which DSM normally gets again (same network port, same MAC address); it says the loader got no address only when it never had one. Starting DSM also waits for the network the way Arx's loader does: the wait for an address counts from the loader's start, so the loader no longer waits up to another minute at the start of DSM for an address it lost meanwhile, and it no longer restarts the network client while that is running.
- CPU frequency scaling: DSM's command line carries `governor=` only when the cpufreqscaling addon is selected. With the addon, it alone sets the governor, and DSM no longer changes it back afterwards (needs lkm `26.12.16`). Without the addon, DSM sets its governor itself, as it always did.

## 5.0.4

*2026-12-15*

- Onboard Realtek network ports with DASH remote management (found in business PCs such as the HP EliteDesk 705 G4) now get a link in DSM. The Arc loader had a link on them, DSM had none: the loader's driver left the chip in a state DSM's driver did not recover from. The loader no longer turns on Wake-on-LAN for these ports and resets them before it starts DSM, and addons `26.12.15` reset them once more in DSM before the driver starts. If a port offers no reset, that step is skipped and the boot log says so. Every other network card, other Realtek cards included, works as before.
- AMD graphics with the official kernel: DSM loads the AMD graphics driver again on computers without Intel graphics, for example an AMD Ryzen with Radeon graphics. A module the driver needs was removed at boot, and the driver stopped with "Unknown symbol". The same stopped the NVIDIA driver package on computers whose only graphics card is from NVIDIA. Needs addons `26.12.15`.
- CPU frequency scaling: where the processor chooses its own speed (HWP), the addon no longer sets a processor speed setting that would have no effect, and the log says why. Needs addons `26.12.15`.

## 5.0.3

*2026-12-15*

- The loader starts the way Arx does: it no longer switches x2APIC and interrupt remapping off on every machine, so DSM can keep the x2APIC mode the loader turns on (on a physical machine this needs VT-d enabled in the BIOS). Only the platforms whose DSM kernel cannot use x2APIC (apollolake, geminilake, geminilakenk, purley, icelaked) start the loader without it, and a loader that was started before such a build restarts once by itself. Without a governor of your own, DSM now runs schedutil on a physical machine with a 5.x kernel, conservative with a 4.4 kernel and performance in a VM; until now every new Arc 5 configuration saved performance as if you had chosen it. Intel graphics on Ice Lake-D and EPYC 7003 models get the same IOMMU setting as on the other platforms, and Core Ultra 100/200 graphics on the legacy kernel keep the IOMMU on as intended.
- The processor speed setting goes back to automatic once after this update: Arc 5.0.0 to 5.0.2 saved performance in every configuration, even if you never chose it. DSM then runs schedutil on a physical machine with a 5.x kernel, conservative with a 4.4 kernel and performance in a VM. If you want performance, choose it again under Extras, CPU frequency scaling; your choice then stays.
- Extras now shows the iGPU Fix switch for Intel Core Ultra 200 graphics under Tweaks only where it helps, with the official kernel. With the custom kernel the xe driver runs Core Ultra 100/200 and newer graphics and the fix does nothing, so the switch is hidden there; if you had it on, it stays in your settings (the loader leaves it out of DSM's command line) and Extras says so in one line.

- System Info: the text you copy or download now says the same as the page. It said "Config | Build: false | false" and "Config not completed!" even on a configured and built loader, and left out the DSM section; now it has whether the loader is configured and built, and the model, DSM version, platform, kernel (legacy is the custom kernel), addons, tweaks, command line and synoinfo. The page also reads System Info again each time you open it, so it shows the loader as it is after a build or a changed setting.
- System Info: a new Loader disk line at the top of Storage, in the page and in the text you copy or download, says which disk the loader started from: its name, how it is attached (SATA, SAS, SCSI, NVMe, USB, virtio or MMC) and to which controller, its size and model, and for a USB stick its USB ID. The disk is still left out of the controller list and the disk count, which show what DSM gets. It says "not found" when the loader cannot tell, for example when it runs from memory.
- The loader's screen during a DSM start no longer ends on "No network address yet", which stayed there while DSM ran fine. The menu drew itself again when the loader stopped its network just before handing over to DSM, and DSM does not use the screen, so that picture stayed. Now the screen says DSM is starting, and once DSM's kernel is loaded it shows where to open DSM (http://<address>:5000, or find.synology.com) and that it stays as it is while DSM runs. If DSM is not started, it says why.
- AMD graphics: Southern and Sea Islands cards (GCN 1 and 2, for example the Radeon HD 7000 and R9 200 series and the FirePro D700 of the Mac Pro 2013) now count as supported with the custom kernel whose drivers include them from custom kernel `26.12.14` on; the official kernel's drivers stay without them. Where a model's AMD graphics only work with the custom kernel, its graphics tag now says so.
- CPU frequency scaling: on computers whose CPUs share one scaling policy (for example the Mac Pro 2013), DSM's start no longer logs a series of kernel warnings (freq_qos_remove_request, "Failed to add freq constraint"), and the CPU's thermal limits work again after the start. Needs addons `26.12.14`; the custom kernel's own fix is in custom kernel `26.12.14`.
- Model page: each platform row now also marks this computer's graphics, one tag per maker (iGPU, or Intel GPU for an Arc B card alone, AMD GPU, NVIDIA), and a hybrid CPU, only for hardware the computer has. Green where it works with the platform and the kernel you chose, orange where it needs the custom kernel, a community package or works only in part, red where it does not; point at a tag to see why. A hybrid CPU (12th gen Intel and newer) is green only with the custom kernel, which tells performance and efficiency cores apart; Synology's kernels use every core but treat them alike. An NVIDIA card is green with a + for the NVIDIA driver package (GTX 600 to RTX 50) on the 5.x platforms, orange where only a community package exists and red on epyc7003ntb.
- Custom kernel `26.12.14`: the processor speed setting works again on Intel CPUs from the 6th generation (Skylake) on that are not hybrid. The custom kernel let the processor choose its speed itself (HWP) on every Intel CPU that can, and then powersave, schedutil and performance all ran at the same speed. Now the processor chooses itself only on hybrid CPUs (performance and efficiency cores), on Alder Lake-N, where the base clock is below a third of the maximum, and where the BIOS lists no speed steps (for example with SpeedStep switched off); everywhere else DSM's acpi-cpufreq sets the speed.

## 5.0.2

*2026-12-13*

- Setting a static address on the loader's screen (2) works, and a static address that does not come up no longer leaves the loader unreachable. In 5.0.0 and 5.0.1 the console could not reach the loader to set the address at all ("could not reach arc-boot" after 15 s), and an address set in the web interface that another device already used was dropped without a word: the network card was left without any address, and the screen still showed the old link. Now the console lists the network cards with their link and address and offers the one with a link, takes an address with or without its prefix (without one it says it uses /24), refuses anything that is not an address and asks again, and waits to say whether the address came up. One that does not come up on a card with a link is taken back, and the card asks for its address by DHCP again; one on a card without a cable stays set and comes up once a cable is in. The screen only shows addresses the loader really has, and says when a static address is set but not up. The web interface's Network page follows the change the same way and tells you where to reconnect. Leave the address blank to go back to DHCP. A saved static address that does not come up when the loader starts is used again at the next start; until then that card uses DHCP.
- The Model page looks like Arx's: the platform card on the right says what the platform supports, and each row names the models and marks what this computer has, in green where it works with the model and in red where it will not (graphics, a hybrid CPU, a SAS, SCSI or RAID controller checked against the drivers of the kernel you chose, NVMe drives; point at one to see why). The newer platforms carry a Beta mark.

## 5.0.1

*2026-12-13*

- Custom kernel `26.12.13`, updated: Intel graphics on the xe driver (Core Ultra 200V, Core Ultra 300, the Arc B-series, and now Core Ultra 100/200) no longer fill the screen with colourful noise once DSM loads xe. The picture the BIOS left on screen kept reading from memory that xe then used for itself; xe now switches it off. If your loader already has `26.12.13`, choose Custom Kernel under Update dependencies even though it shows the same version, then build the loader again.
- Intel Core Ultra 100/200 graphics (Meteor Lake, Arrow Lake) now use the xe driver on the custom kernel, which makes hardware transcoding work there: with i915 the GPU did not start ("iHD_drv_video.so init failed"). The loader also leaves the IOMMU on for these GPUs, as GPU Passthrough does and as for Lunar, Panther and Wildcat Lake, because their firmware cannot load without it. On the official kernel they stay on i915 as before. Needs the custom kernel release that comes with this loader.
- A build is now on the loader disk before it says it is done, and the loader writes everything out before it starts DSM or restarts. Switching a VM off hard right after a build could lose it, and the next start said "DSM Boot Files are corrupt or incomplete".
- An empty or damaged `loader.json` no longer leaves the web interface dead. Switching a VM off hard (or a power cut) shortly after the loader saved its settings could leave the file empty, and the page then showed only "Not everything could be loaded ... unexpected end of JSON input". The loader now saves the file so that a power cut leaves the old or the new settings, never an empty file, and keeps a copy of the last good one, `loader.json.good`. If the file is damaged anyway, the loader puts it aside as `loader.json.broken-<date>`, takes your settings from the copy (or from the `user-config.yml.bak` of an Arc before 5.0) and tells you once in the web interface. Without either, it starts with new settings and you choose your model again; DSM and your data stay as they are.

## 5.0.0

*2026-12-13*

> **Please write the new boot image instead of updating.** Arc 5.0.0 is a new loader, rebuilt from the ground up. Replace the boot image (VM) or flash your USB stick again with `arc-5.0.0.img.zip`, then set up the loader once more. Save your configuration first: a backup in Arc Control, or `user-config.yml` from the first partition of the old stick. Your DSM, its settings and your data stay as they are. Changing between Arc and Arx also needs the other loader's boot image: an update of one cannot turn it into the other.

**Loader**
- New Tweak "Graphics Card Power Saving (ASPM)" (Extras, Tweaks), as Arx has it, on bare metal and off by default. Right before DSM starts, the loader lets the link of a graphics card in a slot, such as an Intel Arc A310, sleep when the card is idle (ASPM L1); on most cards that saves several watts. Disks, NVMe drives, network cards and USB keep what the BIOS set, so they cannot drop out because of it. It applies from the next start of DSM, no rebuild needed. If video conversion or the card stops working in DSM, switch it off again. Does nothing for integrated graphics, and nothing with Directboot.
- New Tweak "CPU protection for DSM" (Extras, Tweaks), off by default. It keeps the processor's Spectre v2 protection (IBRS) switched on when DSM starts, which DSM itself cannot do: its kernel ignores `spectre_v2=`. Safer if you run Docker, VMs or apps you do not trust in DSM; it costs some speed (system calls about 30% slower). Changing it needs a rebuild of the loader, which writes both the loader's own start line and DSM's (`mitigations=auto`); right before DSM starts the loader also sets the processor's IBRS to match, so the first start after a change is already right without a restart. The loader kernel has its CPU mitigations compiled in again and runs with `mitigations=off` unless the Tweak is on, so by default DSM stays as fast as before.

**Addons**
- Addons `26.12.09`, misc: the imnks package source is gone. It closed on 2026-10-31, so Package Center could no longer reach it; the addon no longer adds it and takes it out of your package sources where it is still listed. Sources you added yourself stay.
- Addons `26.12.09`, ledcontrol: the LEDs of more UGREEN models work. The addon now talks to the LED controllers the way UGREEN's own drivers do, so the models whose controller takes the other command format (DXP2800 V1.2, DXP6800, DXP6800S, DXP4800 GT, iDX6011, iDX6012, iDX6011 Pro) get their LEDs, as do the DXP2800 GT, the DH2600 and the power LED of the DXP480T Plus. On the iDX6011 Pro the second network LED shows the network too. Yellow is now UGREEN's orange.
- Addons `26.12.09`, vmtools: on Proxmox with the QEMU guest agent turned on, Shutdown and Reboot of the VM work again. DSM ended the agent's shutdown with an error although it shut down, so Proxmox stopped with "VM quit/powerdown failed" and a Reboot left the VM switched off. The agent now hands the shutdown or reboot to DSM and answers at once.
- Addons `26.12.09`, acpid: the power button (and Shutdown in Proxmox or another hypervisor) also works while DSM is not installed yet. Before, the installer ignored it and the VM had to be switched off by force.
- Addons `26.12.12`, eudev: Intel graphics that only the newer xe driver runs (Core Ultra 200V "Lunar Lake", Core Ultra 300 "Panther Lake" and "Wildcat Lake", the Arc B-series) work through the loader. eudev removed xe together with the graphics core and MEI modules it needs, so these GPUs had no driver in DSM even with the custom kernel.
- Addons `26.12.10`, beep: the loader beeps once at boot again. A BeepOnBoot task left by older versions beeped a second time; the addon removes it.

**Modules**
- Modules `26.12.12`:
  - Official kernels: graphics as in `26.12.08` (Intel up to Arrow Lake and the Arc A-series with i915, AMD up to RDNA 3 with amdgpu). On geminilakenk, amdgpu now loads beside i915; before, it was built against DSM's older graphics core and could not load.
  - bochs-drm, virtio-gpu, virtio_dma_buf, udl, arcpgu and drm_vram_helper are no longer in any module pack.
  - Firmware: 93 amdgpu files (RDNA 3, 3.5 and 4), the display firmware of Wildcat Lake and the GuC, HuC and GSC files of xe.

**Custom kernels**
- Custom kernel `26.12.13`:
  - Graphics: i915, xe and amdgpu now run on one graphics core from Linux 6.18. New are Intel Core Ultra 200V (Lunar Lake), Core Ultra 300 (Panther Lake, Wildcat Lake) and the Arc B-series on xe, and AMD's RDNA 4 (Radeon RX 9000) and RDNA 3.5 (Radeon 800M of the Ryzen AI 300) on amdgpu, for video and compute without display output. On AMD's Phoenix (for example the Z1), video encoding works; with the older graphics core it reset the GPU. These GPUs need the custom kernel; the official kernel keeps the graphics of the modules above.

**Arc**
- Model list: models the loader has not been tested with (no entry in Arc's serial tables) are hidden until you turn on Show all models, where their names are red. A platform that does not fit says why under its models, in your language, and where a platform with a custom kernel would work it says so. The Device tree section on Extras is only shown in advanced mode.
- Model page: the platform card on the right no longer cuts off long values (Intel and AMD graphics) at its edge, and Extras sets Fixes, Command line and Synoinfo apart from the sections above them.
- Build: the GRUB theme is now part of the source (buildroot/board/arc/grub, laid out as in Arx) instead of a download from arc-theme. The menu looks the same.
- DSM needs less CPU again, as with 4.2.1. Since 4.2.2 the loader's own kernel turned on CPU protections (against Spectre-type attacks) that stayed on in DSM after the handover, although DSM's kernel is built to run without them: every program in DSM ran slower. How much depends on the CPU. Older Intel CPUs and VMs suffer most: a Surveillance Station with five cameras in an ESXi VM needed two to three times the CPU it did with 4.2.1. The loader no longer turns them on, so DSM starts with the CPU as 4.2.1 handed it over and runs with the settings of its own kernel.
- A loader set up without the web interface (by arc-flash, or a config seeded into the Docker image) gets a serial and MACs again; for Docker the model alone is enough. Its first automated build fills in what the config leaves out, as choosing the model and the DSM version in the web interface does: the serial and MACs (Arc Patch where the model has one), the DSM download (the newest version for the model when the config names none), the default addons and the platform's settings. Nothing the config already sets is replaced. Before, such a build gave DSM an empty serial, random MACs and none of the platform's settings.
- The loader runs on a new engine. Everything it did before it still does, from the model list to the build and the DSM start. You set it up in the web interface as before.
- Your settings move to a new file, `loader.json` on the first partition. The loader converts your `user-config.yml` at its first start and keeps the old file as `user-config.yml.bak`, so nothing is lost and you do not have to set anything again. Arc Control and the online backup read the new file. The file editor in the web interface now opens `loader.json`.
- The menu on the loader's screen is replaced by a short screen that shows the web interface's address. From there you can also retry the network, give a network card a fixed address and read the start log. Everything the old menu did is in the web interface.
- The "Development mode" option is gone. It loaded the newest development scripts at every start, and with the new engine there are none to load. A setting that still has it on is ignored.
- The "Compressed ramdisk" option is gone. A build with it on kept DSM from starting (it stopped with a kernel panic right after the loader), so every build now writes the ramdisk uncompressed. If you had it switched on, the next build is fixed without you doing anything.
- Intel graphics on the xe driver: Core Ultra 200V (Lunar Lake), Core Ultra 300 (Panther Lake, Wildcat Lake) and the Arc B-series, with the custom kernel `26.12.13`. The model list marks a GPU as working only on platforms whose modules have a driver for it, and the platform card names the graphics each kernel supports. System Info shows each graphics device's driver (i915, xe or amdgpu) in green, or in red when there is none. With "Unload modules at boot" on, xe is unloaded too, and "Deselect GPU Modules" leaves out xe with its own helper modules.
- Needs Arc Control 5.1.0.

## 4.2.24

*2026-12-09*

**Addons**
- Addons `26.12.09`, misc: package sources you add in Package Center stay after a reboot. The addon wrote its own list of sources at every boot and so removed the ones you added; it now only adds its three sources (xpenology, SynoCommunity, imnks) when they are missing. Thanks to the user who reported it.

## 4.2.23

*2026-12-08*

**Custom kernels**
- Custom kernel `26.12.08`:
  - Intel Meteor Lake and Arrow Lake graphics: the graphics driver now applies the same three firmware (GuC) and render workarounds for these chips as newer Linux kernels do.
- Custom kernel `26.12.07`:
  - All platforms: the kernel log no longer fills with "BUG: sleeping function called from invalid context" from IPv6 (igmp6_send). With IPv6 on, for example Docker with IPv6 or AdGuard Home, the kernel sends multicast reports from a timer, and since custom kernel `26.11.28` it asked for memory there in a way that may wait. Under memory pressure that could also stall the system. Thanks to the user who found and reported it.

**Modules**
- Modules `26.12.08`, firmware: 85 files updated to current linux-firmware, among them the GuC of Intel Tiger Lake to Meteor/Arrow Lake graphics, AMD Radeon firmware (video, security and power management parts), the Intel E800 network card package (1.3.43), and QLogic and Realtek USB network adapter firmware. Every file the loader carried before is still there; a file is only replaced by a newer version the drivers can use, and Chelsio card firmware stays as it was, so that no card's flash gets rewritten.

## 4.2.22

*2026-12-06*

**Custom kernels**
- Custom kernel `26.12.06`:
  - All platforms: Intel 82599 LS network cards (ixgbe) now get a network port. Before, the card was found but stayed without one.
  - All platforms: the kernel's count of processes and user namespaces per user is now fixed completely, with its follow-up fixes. Process limits for users and containers stay correct, and counts are no longer left behind when namespaces go away.
  - r1000nk and v1000nk now match epyc7002 of the same DSM version: they get Synology's SSD cache module (flashcache), the security fixes for the screen console, user namespaces, file change notifications (fanotify), multicast routing and transparent huge pages. Their AMD graphics drivers stay as before.
  - epyc7002 on DSM 7.2: disk controller drivers loaded as modules can use Synology's SATA hooks, as on DSM 7.3 and 7.4.
  - r1000nk and v1000nk on DSM 7.3: Emulex network cards (be2net) hide their virtual functions, as Synology's own kernel does.
  - All platforms: the power button now works on Intel laptops, mini PCs and tablets that report it through the chipset (Modern Standby), through Intel's button devices or through a tablet's button array, and shuts DSM down. On Intel 12th generation and newer only the button devices work: this kernel has no driver for their chipset's GPIO.
  - All platforms: Marvell AQC113 network cards (atlantic) use Marvell's driver 2.5.12, so they can wake the computer by magic packet (Wake-on-LAN).

**Addons**
- Wake-on-LAN (misc): the loader now turns on wake by magic packet only when a network card offers it and has it off. Before, it set it again on every boot, and Intel I210 cards with the vendor igb driver rewrote their settings memory (NVM) each time.
- CPU frequency scaling (cpufreqscaling): the addon now sets the governor, keeps it for the first two minutes after boot (when DSM switches it on its own) and then stops. Before, it checked every 30 seconds for as long as DSM ran, and on a computer without a frequency driver for its CPU it wrote to the log each time.
- USB network adapters behind a slow hub or dock (eudev): an adapter that shows up only after the loader has loaded its drivers now gets its driver too. Before, a Realtek adapter on a Legion Go's dock was left without one and DSM had no network.
- Realtek USB network adapters (eudev): DSM no longer resets them while it starts. Before, every start switched the adapter's mode again; with two adapters their names swapped and one lost its address about a minute after boot.
- Debug logs (dbgutils): a computer that stays in DSM's installer mode (junior) now leaves logs on the loader disk after one, two and four minutes, and after five minutes without a network it restarts into the loader's configuration, where the logs can be read.

**Modules**
- The power button now also works on Intel laptops, mini PCs and tablets with Synology's own kernels: Intel's button devices on the platforms with kernel 5.10, and the chipset's GPIO on every platform whose kernel has GPIO support (all except the broadwell family).
- exFAT: DSM's own exFAT driver is used again on every platform. Since 26.11.28 the modules replaced it with one without Synology's additions, and on the platforms with kernel 4.4 exFAT disks could not be mounted at all.
- VMware (vmxnet3), kernel 5.10: the driver's fixes up to Linux 5.10.275. On every platform the receive ring for large packets is bigger (1024): on ESXi with LRO on, "Receive dropped" counted real losses under heavy incoming traffic.
- Kernel 5.10, from the custom kernels: more USB network adapters (Realtek adapters from D-Link, Trendnet and Dell; more CDC Ethernet, RNDIS, SR9700 and LAN78xx adapters), the Intel 82599 LS network card, the ATTO ExpressSAS H12xx GT, Google's Coral (gasket/apex) instead of the old staging driver, newer PCI IDs for sky2, mvsas, arcmsr and mlx5, and the SMBus, LPSS and power controllers of newer Intel chipsets (Alder Lake to Panther Lake).
- Kernel 5.10, sensors: the fans of UGREEN and Minisforum boxes with the ITE IT5571 controller, NCT6686D/NCT6687D chips (MSI, ASRock and AMD boards), the Fintek F71858AD, F81966 and F81968, and the TI TMP461.

**Loader image**
- The loader's kernel and ramdisk are now always at the same place near the start of the loader disk, each in one piece. Before, where they landed changed from build to build, and since 4.2.14 some mainboards (an ASUS TUF Gaming with an AMD processor) stopped at "failure reading sector 0xcc680 from hd0" instead of starting the loader, with any USB stick.
- **Write the loader image to your USB stick or loader disk again** (reflash) with this release, rather than updating through the loader. An update copies the new files onto the existing loader disk, where they land wherever there is room, so only a freshly written image puts the kernel and ramdisk in their fixed place. A reflash replaces everything on the loader disk, including the loader's configuration: choose the model and build the loader again afterwards. DSM and your data disks are not touched.

## 4.2.21

*2026-12-05*

- No changes in Arc itself. Released together with Arx 1.1.21, whose update from the loader page now asks before it restarts and then builds the loader and starts DSM by itself.

## 4.2.20

*2026-12-04*

**SMART**
- With the smartctl addon, an empty smartctl backup left by an older loader no longer stands in for DSM's smartctl. smartctl now says it is missing instead of silently returning nothing, and DSM's next update backs up DSM's own smartctl again, so SMART readings work once more (addons `26.12.04`).

**Custom kernels**
- Fixed a crash in the sound core: a program that mapped a sound buffer while it was being changed could crash the system. Custom kernel `26.12.04`, on all platforms.

## 4.2.19

*2026-12-04*

**Update**
- Updating the loader no longer fails at GRUB when the loader's first partition is nearly full: GRUB is then replaced in place. The debug logs there stay, so they can still be read in config mode; only booting DSM clears them.

**Debug logs**
- With dbgutils, the debug logs on the loader disk hold only the last DSM boot, however DSM was started, and each log is at most 2 MB, so they no longer take the room an update needs.
- dbgutils no longer risks emptying the loader's first partition when it cannot unmount it.

## 4.2.18

*2026-12-03*

**Disk hibernation**
- On UGREEN boxes, LED control keeps its program and its LED tool in memory, so its hourly LED and disk checks no longer wake sleeping disks.
- With Reduce logs, the two LED messages DSM writes while the disks sleep on models without an LED description (for example SA6400) are no longer logged, so they no longer wake the disks.

**Downloads**
- Every release also carries SHA256SUMS, the checksums of its downloads, to check them against.

**Docker**
- An Arx container with AUTO_UPDATE=1 updates through Arx's own update boot entry where the loader has one, so it needs no ARX_PASSWORD for that.

## 4.2.17

*2026-12-02*

**Sound and beep**
- The HD-audio modules now carry beep support, on the stock and the custom kernel, for boards whose speaker hangs off the onboard sound chip (for example Fujitsu CELSIUS) instead of a buzzer of its own.

**NVIDIA**
- With only an NVIDIA card in the box, the DRM core stays in DSM, so an NVIDIA driver package no longer logs "Unknown symbol drm_gem_object_free" at boot.
- Modules a package puts into DSM (an NVIDIA package's nvidia*.ko) survive every boot and their updates, and are gone for good once the package removes them.

**CPU governor**
- The governor chosen in the loader (or on Arc Control's Tuning page) stays set: DSM could switch it to performance after boot until the next reboot.

**Boot drive**
- The loader disk is mounted read-only whenever something only reads it, and read-write only to write (updates, addon changes, settings, backups). Arc Control keeps what its pages read in memory, and the loader disk stays mounted for five idle minutes instead of being mounted for every request: an hour with Arc Control open went from about thirty mounts to one. Its log and state live in memory, so mounting it no longer writes to DSM's system partition and wakes the disks.

**Notifications**
- DSM notifications from Arc check that their template is registered and repair it.

**Included**
- addons 26.12.02, modules 26.12.02, custom 26.12.02, lkm 26.12.02, configs 26.11.30

## 4.2.16

*2026-12-02*

**Thunderbolt / USB4**
- New Thunderbolt/USB4 driver (Linux 6.18) on all 5.10 platforms, stock and custom kernel: Alder Lake to Panther Lake, Maple Ridge, Barlow Ridge (TB5), AMD USB4
- PCI hotplug on r1000nk/v1000nk custom kernels: Thunderbolt disks plugged in later show up

**Modules**
- All modules of the loader now go to DSM on the official kernel too, the same way as on the custom kernel, over a clean backup of DSM's own modules on every boot
- After a DSM update a new backup is taken, so DSM's updated modules are never replaced by old ones
- The modulelist is gone
- Intel X710/E810 (i40e, ice, iavf) load again in the installer on the official 5.10 kernel

**Custom kernels**
- 53 more security follow-up fixes on all platforms

**Notifications**
- DSM notifications from Arc check their template and repair it, so they no longer show raw text when it went missing

**Included**
- addons 26.12.02, modules 26.12.02, custom 26.12.02, lkm 26.12.02, configs 26.11.30

## 4.2.15

*2026-12-01*

**Fixes**
- **Scheduled power-on works again with the custom kernel**
  Since Arc 4.2.13 / Arx 1.1.13, DSM's Power Schedule could no longer set the wake alarm, so the box stayed off at the scheduled time. Fixed in custom kernel `26.12.02`.
- **Thunderbolt / USB4 disks**
  Enclosures and docks connected after boot are now accepted automatically. Before, only devices the BIOS had already connected showed up.
- **Beep**
  Switching between the plain beep and the melody now takes effect.

**Changes**
- **Modules (Arc)**
  Arc now includes every driver of the module package, like Arx. The only choice left is the **GPU Modules** switch in the main menu. This also fixes missing dependencies, such as the one that silenced the beep.
  *Unload Modules at Boot* moved to the **Cmdline** menu.
- **PAS7700 (Arc)**
  SSD cache is not supported, and Arc now says so.

**Included**
- Custom kernel `26.12.02`
- Addons `26.12.01`
- Modules `26.12.01`

## 4.2.14

*2026-12-01*

**Fixes**
- **Wake-on-LAN on Realtek NICs**
  `r8125`, `r8126`, `r8127` and `r8168` wake the box on the NIC's own MAC again, with the stock and the custom kernel (modules `26.12.01`, custom kernel `26.12.01`).
- **PAS7700 classic mode (Arc)**
  - A new or replacement drive joins the system again.
  - Expanding a pool works.
  - A pool comes back after a crash during a reshape.

## 4.2.13

*2026-11-30*

**PAS7700 (beta)**
- PAS7700 now boots and creates storage. Choose its **storage mode** before you install DSM:
  - **Classic** (default): SATA, SAS/HBA, plain NVMe or mixed drives, normal storage pools (RAID/SHR).
  - **NVMe only**: DSM's dual pool, needs NVMe drives with namespace management.
- Arc asks for the mode right after the DSM version and shows it in System Info (menu and web UI). Arx has it on the Model step.
- The custom kernel runs on the PAS7700 too. Choose the kernel before installing DSM: switching kernels on an installed PAS7700 is not supported, and Arc warns you if you try.
- Single controller only.

**Drivers**
- Intel I226 (igc) works again on the 5.10 platforms.
- Drivers load in a fixed order, in the loader and in DSM: the vendor Realtek drivers come before r8169, r8152 before cdc_ether, so the right driver takes the NIC.

**DSM**
- File Station / CIFS mounts work again with the custom kernel ("Bad MID state").
- DVA models (DVA1622, DVA3219, DVA3221, DVA7400) finish the setup wizard again; DS/DVA get DSM's own SHR setting back.

**Arc**
- Boot no longer hangs on a NIC that has a link but no address, and your Boot IP wait time stays as you set it.
- Loader update and Build Mode start the automated build again.
- A loader built on an older GRUB disk is rebuilt, which fixes a crash right after "Booting ..." on some UEFI firmware.

**Arx**
- **Hardware check** next to the Model step's Next button: every device of your computer against DSM's drivers for the selected platform.
- New look, matching Ignis and the Arc apps, light and dark.
- The header shows your IP and the DSM version beside the model. Restart and Shut down are in the user menu.
- On/off settings are switches.

**Components**
- Modules 26.11.30 · Custom kernel 26.11.30 · Addons 26.11.29 · Configs 26.11.29 · LKM 26.11.28

## 4.2.12

*2026-11-28*

**Root password**
- Set DSM's root password for setrootpw: in Arc's addon menu, in Arx under Extras → Addon settings. Only its hash is stored, and DSM gets it on the next boot after it changes. Turning the addon on no longer signs you out with a forgotten password.
- The i915, UPS and beep addons take their settings from your config too.

**Network**
- A static IP set in the loader now also reaches DSM when you use Open vSwitch or a bond.
- Arc: a DSM VM no longer waits for more addresses once it has its first one.

**Boot**
- Long command lines work: the redpill module reads up to 2,047 characters (was 1,023). Before, several NICs with static IPs could end in a kernel panic.
- Arc: Directboot passes DSM's full line and tells you when it is too long.
- Arx: the limit (2,016 characters) is checked when you build and again at boot. The rebuild entry shows which boot disk it uses before it builds.

**Security (Arc)**
- Every download checks the server's certificate.
- Loader updates, addons, modules, kernels and configs are checked against their published checksums, and zip files are checked before they're unpacked.
- DSM boot files (zImage, rd.gz) are checked against the checksums in the configs.

**Also**
- PAS7700: serial numbers in Arc, in the model list of Arx.
- Arc: "USB Disks internal" on every platform, VT-d/AMD-Vi check fixed, Format Disks no longer shows "partx: range does not make sense".

**Components**
- Modules 26.11.28: built from new source.
- Custom kernel 26.11.28: 608 security fixes for the kernels.
- Addons, LKM and Configs 26.11.28.

## 4.2.11

*2026-11-22*

Bug fixes and updated dependencies; no separate notes for this release.

## 4.2.10

*2026-11-22*

Bug fixes and updated dependencies; no separate notes for this release.

## 4.2.9

*2026-11-18*

Bug fixes and updated dependencies; no separate notes for this release.

## 4.2.7

*2026-11-16*

Bug fixes and updated dependencies; no separate notes for this release.

## 4.2.5

*2026-11-15*

Bug fixes and updated dependencies; no separate notes for this release.

## 4.2.3

*2026-11-01*

Bug fixes and updated dependencies; no separate notes for this release.

## 4.2.2

*2026-10-28*

Bug fixes and updated dependencies; no separate notes for this release.

## 4.2.1

*2026-10-27*

*Four weeks of making things just work: a static IP for every network card, disks that finally go to sleep, a "Format Disks" that really starts fresh, notifications rebuilt from the ground up, a custom kernel choice that sticks, and an end to the "Welcome back" loop. Arc Control becomes a health monitor for your NAS, Arx gets its first numbered releases, and there is a new tool to flash and update your loader stick.*

**Arc: Network**
- **A static IP for every network card — for the loader and for DSM.** Each card can stay on DHCP or get a fixed address. Arc checks address, netmask and gateway before saving, and you can apply it right away or with the next reboot
- **A static address in the loader now really sticks.** Before, the loader's DHCP client quietly put its own address back
- **Network card order is always on.** Every port keeps the same name (eth0, eth1 …) in the loader and in DSM. Cards are sorted by where they sit in the machine, USB adapters last. The NIC Order menu shows up whenever there is more than one card, and configuring no longer asks about it
- **Netfix is gone** — it is not needed anymore, since all of the above is now the default. Existing configs are cleaned up automatically
- Cards in higher slots (0a, 0b …) are no longer sorted in front of slot 09
- **Faster start with several network cards.** The loader now waits for all cards at the same time instead of one after the other, 60 seconds at most. A connected card that gets no address no longer holds up the start. If your network is slow to hand out addresses, the wait can be set to 90 or 120 seconds in the menu
- **Every card in DSM gets its own MAC address.** Two cards could end up with each other's MAC in DSM. Machines with more than four network cards now get all their MAC addresses in DSM, not just the first four

**Arc: Updates**
- **Update Loader now also updates the boot manager (GRUB)**, not just its menu
- **Updates run unattended from start to finish.** Two places could still stop and wait for someone at the screen — asking for MAC addresses, or after a failed download. If a download or check fails, Arc now says why and simply starts DSM with the build it already has. Failed downloads are retried
- **After a loader update, all modules of the new release are selected.** Before, the next build asked for modules that no longer existed and missed new ones
- **Offline Mode no longer switches itself on.** It was decided by a GitHub check that only allows 60 requests per hour, so a loader with internet could come up "offline" — and switching it off in the menu turned it right back on. Arc now checks once per boot, and your choice sticks
- Timezones with two slashes (like America/Argentina/Buenos_Aires) are set correctly

**Arc: Install & Disks**
- **"Format Disks" now really wipes the disks.** Old partition tables and RAID information were left behind, so the DSM installer found the old system, kept its settings and skipped installing the built-in packages — Storage Manager included. Disks are now wiped completely, the same way Arx does it
- DSM's extended partition (the one that holds your data partition) is no longer offered for formatting on its own — wiping it would have destroyed the data inside
- **No more "Welcome back" loop.** If DSM was installed from its own online download (no .pat uploaded), it failed a version check on every boot and showed "Welcome back" with Restore — and Restore did not help. Fixed (found on Arx, fixed in both)
- DSM config backups are read from their new location; backups made by older versions can still be downloaded
- **Clone Loader works like Arx now.** It copies the whole loader disk as it is, only offers disks that can take it, and tells you when a copy fails instead of reporting success
- **Rebuilding from Arc Control no longer ends in "Disk not installed".** A rebuild started from inside DSM could leave every addon unable to start. Fixed in Arc and Arc Control

**Arc: Custom Kernel & Models**
- **Your custom kernel choice is kept when you change the DSM version.** Before, it quietly went back to Synology's kernel. It now only does that if the new version has no custom kernel
- The menu always shows the kernel that will really be used
- epyc7003 and icelaked can choose the custom kernel on DSM 7.4, and epyc7002 now on DSM 7.2 as well
- **There is one custom kernel now: legacy.** "full" and "upstreamed" are gone; configs that used them switch to legacy automatically
- **Random serial numbers and MAC addresses look like real ones.** For models without Arc Patch, they now follow Synology's own pattern for that model
- RAID and SCSI controllers are shown as experimental on all Linux 5.x models, and HBAs no longer show a warning there

**Arc: Boot**
- **Machines no longer get stuck at the boot menu.** On boards with a serial port and nothing connected to it, electrical noise could stop the countdown. The menu is still shown on serial, but only the keyboard can interrupt it
- **New "DSM (Arc <version>) is booting" message** right before DSM starts. Webhook and Discord messages give up after 15 seconds, so an unreachable server can never hold up the boot
- Fixed a build step that could fail while preparing the kernel (thanks to **Sven Dreier**)

**Arc: Notifications**
- **Webhooks from DSM work again.** The setting was read from the wrong place, so DSM never sent one. Discord webhooks are fixed as well
- **Notifications are now built in** and replace the old notify and updatenotify addons. They are always installed; old configs are cleaned up automatically
- **The loader's webhook/Discord settings are only for the loader's own messages** (before DSM is running) and no longer need a rebuild. Where DSM sends its notifications is now set in Arc Control

**Arc: Web UI**
- **A new look**, shared with Arx and Arc Control: a cleaner sidebar with line icons, rounder cards and dialogs, and a new sign-in page
- The file manager matches the new look and follows the light/dark switch
- Dark mode no longer flashes white while the page loads

**Arc: Cleanup**
- An addon that is not available for your platform is now really removed from the config, instead of being looked for again on every build
- diskcompat is no longer a default addon — it is part of hdddb now
- The .vhd download is gone. For Hyper-V use the .vhdx, or one of the other images

**Arx**

*Arx — the evolution of Arc, set up entirely in the browser — got its first numbered release and is at 1.1.0 now.*

- **Arx 1.0.0.** Arx moved from date versions (26.10.xx) to numbered releases. DSM systems built with a date-versioned Arx are told about the new releases too
- **Your own serial number and MAC addresses.** In advanced mode you choose: Arc Patch, a random serial and MACs, or your own. Your own MACs are set per connection on the Network page
- **More models:** epyc7003 and icelaked (marked beta), and the remaining geminilakenk, r1000nk and v1000nk models — all without Arc Patch
- Arx only offers DSM versions it can really start: 7.4.0 and newer, on epyc7003 and icelaked 7.4.1 and newer
- **Back up and restore the hardware key** (DSM Options, advanced mode). A new loader stick needs it to unlock DSM's encrypted shared folders
- **DSM Recovery Mode**, as in Arc — in the boot menu and in the power menu. Reinstall and Recovery are only offered when there is a current build
- **Older CPUs start again**, like the Intel Atom D2550 or the AMD CPU in the HP N54L
- **The power button works again**
- Some network cards had no link in Arx on UEFI machines (for example Intel 10GbE on a Dell R340). Fixed
- Arx waits up to 60 seconds for an address instead of 20, and a connected card without an address no longer holds up the start. More than four network cards all get their MAC addresses in DSM
- Downloads check the connection first and name the server if it cannot be reached, stop when they stall, and show their speed
- If the rebuild after a DSM update fails, the page now says why
- Paste into the web terminal from the menu or with Shift+Insert
- A new glass look, shared with Arc Control
- **DSM updates are handled on the next start.** If DSM updates itself, Arx notices, patches the update's boot files and starts DSM — no rebuild and no network needed
- **Network at a glance.** Every connection with the address, gateway and DNS it has right now. In advanced mode each card can get a static address, used by Arx and DSM alike. The address belongs to the card, not to a name like eth0, and eth0 in Arx is eth0 in DSM
- Everything in the Addons section below applies to Arx as well — sleeping disks, M.2 cards, drive compatibility and more
- Notifications now say which loader booted DSM, e.g. "DSM (Arx 1.0.1) is running @ …"
- LED control and notifications find Arx's settings, so UGREEN LEDs and Arc Control's alerts work on Arx too
- The documentation now covers signing in, the boot menu, network, advanced mode, power and fans

**Addons (Arc & Arx)**

**Disks Can Sleep Again**
- **SATA disks spin down again.** A disk temperature sensor asked the disks for their temperature every few seconds (for the fan curve), which kept them awake around the clock. DSM reads disk temperatures itself, so the sensor is no longer used
- A disk check that was meant to leave sleeping disks alone woke them up first. Fixed
- powersched wrote a log line every minute, which kept every data disk awake. It is now filtered out (reducelogs)

**Disks & Storage Manager**
- **Generic M.2 adapter cards work properly** (QNAP QM2 and other ASM2824-based cards). DSM mistook them for a Synology FX2422N, so the drives got no M.2 slot or showed as "unverified". They now show up as normal M.2 drives. addincards is only needed for Synology's own cards now
- **Onboard SATA comes first.** On machines with onboard SATA plus an HBA, the onboard disks could end up as Drive 7–10 behind the HBA. Now it is onboard first, then HBAs
- Disks behind an HBA are ordered by their bay and keep matching their slot
- **Faster boot.** Several services waited 30 seconds each — about a minute in total — for disks that were already there. Most noticeable on VMs (VMware, VirtIO) and on the first boot after an install or model change
- **Fixed a startup conflict that could leave your storage pool unassembled and all packages stopped.** It was caused by the apppatch addon, which has been removed
- Storage Manager's disk panel and the compatibility checks now wait until all disks are mapped, so a slow disk is no longer skipped until the next boot
- Drives no longer show as unsupported on DSM 7.4
- Disks that take long to spin up are no longer missed at boot

**Drive Compatibility (hdddb)**
- **Drives no longer flip back to "Not verified" after the first boot.** DSM installs an online update pack during the first boot that overwrote hdddb's changes. hdddb now runs after it
- **diskcompat is now part of hdddb** — one addon instead of two. Configs that still list diskcompat keep building
- The check no longer fails because of drives that are not even in your NAS
- On a first boot the check could fail because DSM's storage service was not ready yet. It now waits and retries
- No more "dhm_tool is not installed" / IronWolf errors in the log
- Every run is written to /var/log/hdddb.log, so problems during a first boot can still be looked at afterwards

**Notifications**
- **All settings are in Arc Control now** — alerts, limits and DSM's own notifications. Only the update and boot alerts are on by default
- One daily update check replaces updatenotify's reminder every two hours

**Network (DSM)**
- **Static IPs in DSM fixed:** they now work with Open vSwitch (the address used to land on eth0) and bonds, each card goes back to DHCP when its static address is removed, and DNS and gateway are no longer lost
- sortnetif is always installed now and no longer listed in the addon selection; netfix was removed
- **Hyper-V: DSM could start without eth0.** Fixed
- "Reboot to loader" now also works from the DSM installer and from recovery mode

**After DSM Updates**
- **Addons no longer put back files from an older DSM version.** After a DSM update or a model change, several addons restored a backup taken on the old release. Backups are now tied to the DSM version they came from
- **No more 502 errors on the login page at boot** (cpuinfo), and an old web server config no longer comes back after a DSM update
- DSM config backups (dsmconfigbackup) are now stored on the loader's third partition, old ones are cleaned up properly, and a failed unmount can no longer wipe the loader partition

**Hardware**
- UGREEN iDX6011 Pro: the new fan driver is loaded automatically (see Custom Kernel)

**Custom Kernel (epyc7002 / epyc7003 / geminilakenk / icelaked / r1000nk / v1000nk)**

**Two New Platforms**
- **epyc7003 and icelaked** now get the custom kernel too (DSM 7.4 only). Both keep what makes them different in Synology's own kernel — epyc7003 its SAS HBA and multipath support, icelaked its Intel sensors and IOMMU — and get the same extras as epyc7002 on top: GPU drivers, Realtek network cards and more
- **epyc7002 can use the custom kernel on DSM 7.2** as well

**Based on DSM 7.4-90080, with 5,000 Linux Fixes**
- **The custom kernel now uses Synology's DSM 7.4-90080 kernel source.** The old 7.4 build tools were pulled by Synology and can no longer be downloaded
- **About 5,000 fixes from the Linux long-term branch** are now included — security and stability fixes for filesystems (btrfs, ext4), networking, USB, storage and more, collected from 2021 to today. A handful were left out on purpose, because they would break DSM's own prebuilt drivers
- **Fixed crashes that came with these fixes in 26.10.24.** A few of them did not fit DSM's own prebuilt parts — snapshots and LUNs could crash, and so could parts of networking. They are taken out again
- **Realtek (r8125, r8126, r8127, r8168) and QLogic network cards work in the DSM installer.** They could fail to load while installing DSM

**Virtual Machines**
- **Proxmox's default LSI SCSI controller** (LSI 53C895A/53C810) and QEMU's AM53C974 are now supported
- **Windows VMs in Virtual Machine Manager are more stable.** Two fixes for Windows guests that could crash with a blue screen (0x0A) or hang
- When a VM touches a CPU feature the hypervisor does not know, it is now logged, so blue screens like 0x3D on newer hosts can finally be traced

**Thunderbolt / USB4**
- **Thunderbolt now starts on Intel Tiger Lake and newer** (Alder Lake, Raptor Lake, Meteor Lake, Arrow Lake). The controller was found but never came up
- **AMD USB4 hosts (Ryzen AI / Strix) work.** They were detected, then stopped responding after the first packet
- On AMD, devices plugged in after boot are detected now, and no longer fall back to a slower mode

**Fans**
- **Fan control for the UGREEN iDX6011 and iDX6011 Pro** — DSM could not drive their fans at all. The Pro's fans were also hidden in DSM, because the model name is replaced at boot; the driver now reads the real one
- **Fan control for the Minisforum N5, N5 Pro and N5 Air**

**Network & USB**
- **Aquantia/Marvell AQC 10GbE cards** no longer log "Driver has suspect GRO implementation" and TCP behaves as it should. Same speed as before; the hardware feature behind it is just off by default now
- **Mellanox cards:** a leftover DSM driver could mix with ours and crash once a Mellanox card was fitted. Fixed
- **Many more USB serial adapters** (USB-to-RS232/RS485 dongles) and **LTE/GSM modems** for SMS gateways. Zigbee, Thread and Z-Wave sticks were already supported
- eMMC tools (like mmc-utils) work again instead of failing on every multi-command request

**Graphics**
- **Graphics driver backport (Apex) updated** to `2026.02.3`
- **AMD Ryzen AI 300 (Strix Point) and Ryzen AI 9 465–475 (Gorgon Point):** the missing driver support and firmware have been added. Strix Halo, Krackan Point and RDNA 4 are not supported yet
- **Intel Arrow Lake** graphics runs on the i915 driver. Lunar Lake and Panther Lake still are not supported

**Closer to Synology's Own Kernel**
- Drivers that Synology builds into its kernel — CPU temperature, SMBus, the USB controller on r1000nk/v1000nk — are now built in again instead of being separate modules
- Loop devices are available right from the start

**Good to Know**
- PS/2 keyboard support is no longer included, to match Synology's kernel — this mainly affects VM consoles that emulate a PS/2 keyboard
- There is no longer a framebuffer console inside DSM (also on Hyper-V and Xen). Hardware transcoding through the GPU is not affected
- **IDE disks are not supported** — DSM itself has no IDE support, so the loaders no longer show IDE disks either. In Proxmox/QEMU, attach your disks as SATA, SCSI or VirtIO; on Hyper-V, use a Generation 2 VM; on bare metal, set the SATA controller to AHCI

**Tools**

**Arc/Arx Flash — new**
- **Flash** writes Arc or Arx to a USB stick. **Update** puts a newer release on an existing loader stick and keeps its settings, the DSM partition and your files
- One file, nothing to install — Windows, macOS (Apple silicon and Intel) and Linux
- Checks for its own updates

**Arc Utils**
- App Installer 1.6.10: fix for Surveillance Station 9.3.0, MailPlus Server 4.0.1 added, Active Backup for Business 3.2.2
- The benchmark script recognises Arx

**Included**
- Arc 4.2.1, Arx 1.1.1, Addons 26.10.27, Modules 26.10.19, LKMs 26.10.18, Custom 26.10.27, Arc Control 5.0.24, Arc/Arx Flash 1.0.4 (new)

## 4.2.0

*2026-10-27*

*Four weeks of making things just work: a static IP for every network card, disks that finally go to sleep, a "Format Disks" that really starts fresh, notifications rebuilt from the ground up, a custom kernel choice that sticks, and an end to the "Welcome back" loop. Arc Control becomes a health monitor for your NAS, Arx gets its first numbered releases, and there is a new tool to flash and update your loader stick.*

**Arc: Network**
- **A static IP for every network card — for the loader and for DSM.** Each card can stay on DHCP or get a fixed address. Arc checks address, netmask and gateway before saving, and you can apply it right away or with the next reboot
- **A static address in the loader now really sticks.** Before, the loader's DHCP client quietly put its own address back
- **Network card order is always on.** Every port keeps the same name (eth0, eth1 …) in the loader and in DSM. Cards are sorted by where they sit in the machine, USB adapters last. The NIC Order menu shows up whenever there is more than one card, and configuring no longer asks about it
- **Netfix is gone** — it is not needed anymore, since all of the above is now the default. Existing configs are cleaned up automatically
- Cards in higher slots (0a, 0b …) are no longer sorted in front of slot 09
- **Faster start with several network cards.** The loader now waits for all cards at the same time instead of one after the other, 60 seconds at most. A connected card that gets no address no longer holds up the start. If your network is slow to hand out addresses, the wait can be set to 90 or 120 seconds in the menu
- **Every card in DSM gets its own MAC address.** Two cards could end up with each other's MAC in DSM. Machines with more than four network cards now get all their MAC addresses in DSM, not just the first four

**Arc: Updates**
- **Update Loader now also updates the boot manager (GRUB)**, not just its menu
- **Updates run unattended from start to finish.** Two places could still stop and wait for someone at the screen — asking for MAC addresses, or after a failed download. If a download or check fails, Arc now says why and simply starts DSM with the build it already has. Failed downloads are retried
- **After a loader update, all modules of the new release are selected.** Before, the next build asked for modules that no longer existed and missed new ones
- **Offline Mode no longer switches itself on.** It was decided by a GitHub check that only allows 60 requests per hour, so a loader with internet could come up "offline" — and switching it off in the menu turned it right back on. Arc now checks once per boot, and your choice sticks
- Timezones with two slashes (like America/Argentina/Buenos_Aires) are set correctly

**Arc: Install & Disks**
- **"Format Disks" now really wipes the disks.** Old partition tables and RAID information were left behind, so the DSM installer found the old system, kept its settings and skipped installing the built-in packages — Storage Manager included. Disks are now wiped completely, the same way Arx does it
- DSM's extended partition (the one that holds your data partition) is no longer offered for formatting on its own — wiping it would have destroyed the data inside
- **No more "Welcome back" loop.** If DSM was installed from its own online download (no .pat uploaded), it failed a version check on every boot and showed "Welcome back" with Restore — and Restore did not help. Fixed (found on Arx, fixed in both)
- DSM config backups are read from their new location; backups made by older versions can still be downloaded
- **Clone Loader works like Arx now.** It copies the whole loader disk as it is, only offers disks that can take it, and tells you when a copy fails instead of reporting success
- **Rebuilding from Arc Control no longer ends in "Disk not installed".** A rebuild started from inside DSM could leave every addon unable to start. Fixed in Arc and Arc Control

**Arc: Custom Kernel & Models**
- **Your custom kernel choice is kept when you change the DSM version.** Before, it quietly went back to Synology's kernel. It now only does that if the new version has no custom kernel
- The menu always shows the kernel that will really be used
- epyc7003 and icelaked can choose the custom kernel on DSM 7.4, and epyc7002 now on DSM 7.2 as well
- **There is one custom kernel now: legacy.** "full" and "upstreamed" are gone; configs that used them switch to legacy automatically
- **Random serial numbers and MAC addresses look like real ones.** For models without Arc Patch, they now follow Synology's own pattern for that model
- RAID and SCSI controllers are shown as experimental on all Linux 5.x models, and HBAs no longer show a warning there

**Arc: Boot**
- **Machines no longer get stuck at the boot menu.** On boards with a serial port and nothing connected to it, electrical noise could stop the countdown. The menu is still shown on serial, but only the keyboard can interrupt it
- **New "DSM (Arc <version>) is booting" message** right before DSM starts. Webhook and Discord messages give up after 15 seconds, so an unreachable server can never hold up the boot
- Fixed a build step that could fail while preparing the kernel (thanks to **Sven Dreier**)

**Arc: Notifications**
- **Webhooks from DSM work again.** The setting was read from the wrong place, so DSM never sent one. Discord webhooks are fixed as well
- **Notifications are now built in** and replace the old notify and updatenotify addons. They are always installed; old configs are cleaned up automatically
- **The loader's webhook/Discord settings are only for the loader's own messages** (before DSM is running) and no longer need a rebuild. Where DSM sends its notifications is now set in Arc Control

**Arc: Web UI**
- **A new look**, shared with Arx and Arc Control: a cleaner sidebar with line icons, rounder cards and dialogs, and a new sign-in page
- The file manager matches the new look and follows the light/dark switch
- Dark mode no longer flashes white while the page loads

**Arc: Cleanup**
- An addon that is not available for your platform is now really removed from the config, instead of being looked for again on every build
- diskcompat is no longer a default addon — it is part of hdddb now
- The .vhd download is gone. For Hyper-V use the .vhdx, or one of the other images

**Arx**

*Arx — the evolution of Arc, set up entirely in the browser — got its first numbered release and is at 1.1.0 now.*

- **Arx 1.0.0.** Arx moved from date versions (26.10.xx) to numbered releases. DSM systems built with a date-versioned Arx are told about the new releases too
- **Your own serial number and MAC addresses.** In advanced mode you choose: Arc Patch, a random serial and MACs, or your own. Your own MACs are set per connection on the Network page
- **More models:** epyc7003 and icelaked (marked beta), and the remaining geminilakenk, r1000nk and v1000nk models — all without Arc Patch
- Arx only offers DSM versions it can really start: 7.4.0 and newer, on epyc7003 and icelaked 7.4.1 and newer
- **Back up and restore the hardware key** (DSM Options, advanced mode). A new loader stick needs it to unlock DSM's encrypted shared folders
- **DSM Recovery Mode**, as in Arc — in the boot menu and in the power menu. Reinstall and Recovery are only offered when there is a current build
- **Older CPUs start again**, like the Intel Atom D2550 or the AMD CPU in the HP N54L
- **The power button works again**
- Some network cards had no link in Arx on UEFI machines (for example Intel 10GbE on a Dell R340). Fixed
- Arx waits up to 60 seconds for an address instead of 20, and a connected card without an address no longer holds up the start. More than four network cards all get their MAC addresses in DSM
- Downloads check the connection first and name the server if it cannot be reached, stop when they stall, and show their speed
- If the rebuild after a DSM update fails, the page now says why
- Paste into the web terminal from the menu or with Shift+Insert
- A new glass look, shared with Arc Control
- **DSM updates are handled on the next start.** If DSM updates itself, Arx notices, patches the update's boot files and starts DSM — no rebuild and no network needed
- **Network at a glance.** Every connection with the address, gateway and DNS it has right now. In advanced mode each card can get a static address, used by Arx and DSM alike. The address belongs to the card, not to a name like eth0, and eth0 in Arx is eth0 in DSM
- Everything in the Addons section below applies to Arx as well — sleeping disks, M.2 cards, drive compatibility and more
- Notifications now say which loader booted DSM, e.g. "DSM (Arx 1.0.1) is running @ …"
- LED control and notifications find Arx's settings, so UGREEN LEDs and Arc Control's alerts work on Arx too
- The documentation now covers signing in, the boot menu, network, advanced mode, power and fans

**Addons (Arc & Arx)**

**Disks Can Sleep Again**
- **SATA disks spin down again.** A disk temperature sensor asked the disks for their temperature every few seconds (for the fan curve), which kept them awake around the clock. DSM reads disk temperatures itself, so the sensor is no longer used
- A disk check that was meant to leave sleeping disks alone woke them up first. Fixed
- powersched wrote a log line every minute, which kept every data disk awake. It is now filtered out (reducelogs)

**Disks & Storage Manager**
- **Generic M.2 adapter cards work properly** (QNAP QM2 and other ASM2824-based cards). DSM mistook them for a Synology FX2422N, so the drives got no M.2 slot or showed as "unverified". They now show up as normal M.2 drives. addincards is only needed for Synology's own cards now
- **Onboard SATA comes first.** On machines with onboard SATA plus an HBA, the onboard disks could end up as Drive 7–10 behind the HBA. Now it is onboard first, then HBAs
- Disks behind an HBA are ordered by their bay and keep matching their slot
- **Faster boot.** Several services waited 30 seconds each — about a minute in total — for disks that were already there. Most noticeable on VMs (VMware, VirtIO) and on the first boot after an install or model change
- **Fixed a startup conflict that could leave your storage pool unassembled and all packages stopped.** It was caused by the apppatch addon, which has been removed
- Storage Manager's disk panel and the compatibility checks now wait until all disks are mapped, so a slow disk is no longer skipped until the next boot
- Drives no longer show as unsupported on DSM 7.4
- Disks that take long to spin up are no longer missed at boot

**Drive Compatibility (hdddb)**
- **Drives no longer flip back to "Not verified" after the first boot.** DSM installs an online update pack during the first boot that overwrote hdddb's changes. hdddb now runs after it
- **diskcompat is now part of hdddb** — one addon instead of two. Configs that still list diskcompat keep building
- The check no longer fails because of drives that are not even in your NAS
- On a first boot the check could fail because DSM's storage service was not ready yet. It now waits and retries
- No more "dhm_tool is not installed" / IronWolf errors in the log
- Every run is written to /var/log/hdddb.log, so problems during a first boot can still be looked at afterwards

**Notifications**
- **All settings are in Arc Control now** — alerts, limits and DSM's own notifications. Only the update and boot alerts are on by default
- One daily update check replaces updatenotify's reminder every two hours

**Network (DSM)**
- **Static IPs in DSM fixed:** they now work with Open vSwitch (the address used to land on eth0) and bonds, each card goes back to DHCP when its static address is removed, and DNS and gateway are no longer lost
- sortnetif is always installed now and no longer listed in the addon selection; netfix was removed
- **Hyper-V: DSM could start without eth0.** Fixed
- "Reboot to loader" now also works from the DSM installer and from recovery mode

**After DSM Updates**
- **Addons no longer put back files from an older DSM version.** After a DSM update or a model change, several addons restored a backup taken on the old release. Backups are now tied to the DSM version they came from
- **No more 502 errors on the login page at boot** (cpuinfo), and an old web server config no longer comes back after a DSM update
- DSM config backups (dsmconfigbackup) are now stored on the loader's third partition, old ones are cleaned up properly, and a failed unmount can no longer wipe the loader partition

**Hardware**
- UGREEN iDX6011 Pro: the new fan driver is loaded automatically (see Custom Kernel)

**Custom Kernel (epyc7002 / epyc7003 / geminilakenk / icelaked / r1000nk / v1000nk)**

**Two New Platforms**
- **epyc7003 and icelaked** now get the custom kernel too (DSM 7.4 only). Both keep what makes them different in Synology's own kernel — epyc7003 its SAS HBA and multipath support, icelaked its Intel sensors and IOMMU — and get the same extras as epyc7002 on top: GPU drivers, Realtek network cards and more
- **epyc7002 can use the custom kernel on DSM 7.2** as well

**Based on DSM 7.4-90080, with 5,000 Linux Fixes**
- **The custom kernel now uses Synology's DSM 7.4-90080 kernel source.** The old 7.4 build tools were pulled by Synology and can no longer be downloaded
- **About 5,000 fixes from the Linux long-term branch** are now included — security and stability fixes for filesystems (btrfs, ext4), networking, USB, storage and more, collected from 2021 to today. A handful were left out on purpose, because they would break DSM's own prebuilt drivers
- **Fixed crashes that came with these fixes in 26.10.24.** A few of them did not fit DSM's own prebuilt parts — snapshots and LUNs could crash, and so could parts of networking. They are taken out again
- **Realtek (r8125, r8126, r8127, r8168) and QLogic network cards work in the DSM installer.** They could fail to load while installing DSM

**Virtual Machines**
- **Proxmox's default LSI SCSI controller** (LSI 53C895A/53C810) and QEMU's AM53C974 are now supported
- **Windows VMs in Virtual Machine Manager are more stable.** Two fixes for Windows guests that could crash with a blue screen (0x0A) or hang
- When a VM touches a CPU feature the hypervisor does not know, it is now logged, so blue screens like 0x3D on newer hosts can finally be traced

**Thunderbolt / USB4**
- **Thunderbolt now starts on Intel Tiger Lake and newer** (Alder Lake, Raptor Lake, Meteor Lake, Arrow Lake). The controller was found but never came up
- **AMD USB4 hosts (Ryzen AI / Strix) work.** They were detected, then stopped responding after the first packet
- On AMD, devices plugged in after boot are detected now, and no longer fall back to a slower mode

**Fans**
- **Fan control for the UGREEN iDX6011 and iDX6011 Pro** — DSM could not drive their fans at all. The Pro's fans were also hidden in DSM, because the model name is replaced at boot; the driver now reads the real one
- **Fan control for the Minisforum N5, N5 Pro and N5 Air**

**Network & USB**
- **Aquantia/Marvell AQC 10GbE cards** no longer log "Driver has suspect GRO implementation" and TCP behaves as it should. Same speed as before; the hardware feature behind it is just off by default now
- **Mellanox cards:** a leftover DSM driver could mix with ours and crash once a Mellanox card was fitted. Fixed
- **Many more USB serial adapters** (USB-to-RS232/RS485 dongles) and **LTE/GSM modems** for SMS gateways. Zigbee, Thread and Z-Wave sticks were already supported
- eMMC tools (like mmc-utils) work again instead of failing on every multi-command request

**Graphics**
- **Graphics driver backport (Apex) updated** to `2026.02.3`
- **AMD Ryzen AI 300 (Strix Point) and Ryzen AI 9 465–475 (Gorgon Point):** the missing driver support and firmware have been added. Strix Halo, Krackan Point and RDNA 4 are not supported yet
- **Intel Arrow Lake** graphics runs on the i915 driver. Lunar Lake and Panther Lake still are not supported

**Closer to Synology's Own Kernel**
- Drivers that Synology builds into its kernel — CPU temperature, SMBus, the USB controller on r1000nk/v1000nk — are now built in again instead of being separate modules
- Loop devices are available right from the start

**Good to Know**
- PS/2 keyboard support is no longer included, to match Synology's kernel — this mainly affects VM consoles that emulate a PS/2 keyboard
- There is no longer a framebuffer console inside DSM (also on Hyper-V and Xen). Hardware transcoding through the GPU is not affected
- **IDE disks are not supported** — DSM itself has no IDE support, so the loaders no longer show IDE disks either. In Proxmox/QEMU, attach your disks as SATA, SCSI or VirtIO; on Hyper-V, use a Generation 2 VM; on bare metal, set the SATA controller to AHCI

**Tools**

**Arc/Arx Flash — new**
- **Flash** writes Arc or Arx to a USB stick. **Update** puts a newer release on an existing loader stick and keeps its settings, the DSM partition and your files
- One file, nothing to install — Windows, macOS (Apple silicon and Intel) and Linux
- Checks for its own updates

**Arc Utils**
- App Installer 1.6.10: fix for Surveillance Station 9.3.0, MailPlus Server 4.0.1 added, Active Backup for Business 3.2.2
- The benchmark script recognises Arx

**Included**
- Arc 4.2.0, Arx 1.1.0, Addons 26.10.27, Modules 26.10.19, LKMs 26.10.18, Custom 26.10.27, Arc Control 5.0.24, Arc/Arx Flash 1.0.4 (new)

## 4.1.4

*2026-10-27*

Bug fixes and updated dependencies; no separate notes for this release.

## 4.1.3

*2026-10-25*

*Four weeks of making things just work: a static IP for every network card, disks that finally go to sleep, a "Format Disks" that really starts fresh, notifications rebuilt from the ground up, and an end to the "Welcome back" loop. Arx gets its first numbered release, and there is a new tool to flash and update your loader stick.*

**Arc: Network**
- **A static IP for every network card — for the loader and for DSM.** Each card can stay on DHCP or get a fixed address. Arc checks address, netmask and gateway before saving, and you can apply it right away or with the next reboot
- **A static address in the loader now really sticks.** Before, the loader's DHCP client quietly put its own address back
- **Network card order is always on.** Every port keeps the same name (eth0, eth1 …) in the loader and in DSM. Cards are sorted by where they sit in the machine, USB adapters last. The NIC Order menu shows up whenever there is more than one card, and configuring no longer asks about it
- **Netfix is gone** — it is not needed anymore, since all of the above is now the default. Existing configs are cleaned up automatically
- Cards in higher slots (0a, 0b …) are no longer sorted in front of slot 09

**Arc: Updates**
- **Update Loader now also updates the boot manager (GRUB)**, not just its menu
- **Updates run unattended from start to finish.** Two places could still stop and wait for someone at the screen — asking for MAC addresses, or after a failed download. If a download or check fails, Arc now says why and simply starts DSM with the build it already has. Failed downloads are retried
- **After a loader update, all modules of the new release are selected.** Before, the next build asked for modules that no longer existed and missed new ones
- **Offline Mode no longer switches itself on.** It was decided by a GitHub check that only allows 60 requests per hour, so a loader with internet could come up "offline" — and switching it off in the menu turned it right back on. Arc now checks once per boot, and your choice sticks
- Timezones with two slashes (like America/Argentina/Buenos_Aires) are set correctly

**Arc: Install & Disks**
- **"Format Disks" now really wipes the disks.** Old partition tables and RAID information were left behind, so the DSM installer found the old system, kept its settings and skipped installing the built-in packages — Storage Manager included. Disks are now wiped completely, the same way Arx does it
- DSM's extended partition (the one that holds your data partition) is no longer offered for formatting on its own — wiping it would have destroyed the data inside
- **No more "Welcome back" loop.** If DSM was installed from its own online download (no .pat uploaded), it failed a version check on every boot and showed "Welcome back" with Restore — and Restore did not help. Fixed (found on Arx, fixed in both)
- DSM config backups are read from their new location; backups made by older versions can still be downloaded

**Arc: Boot**
- **Machines no longer get stuck at the boot menu.** On boards with a serial port and nothing connected to it, electrical noise could stop the countdown. The menu is still shown on serial, but only the keyboard can interrupt it
- **New "DSM (Arc <version>) is booting" message** right before DSM starts. Webhook and Discord messages give up after 15 seconds, so an unreachable server can never hold up the boot
- Fixed a build step that could fail while preparing the kernel (thanks to **Sven Dreier**)

**Arc: Notifications**
- **Webhooks from DSM work again.** The setting was read from the wrong place, so DSM never sent one. Discord webhooks are fixed as well
- **Notifications are now built in** and replace the old notify and updatenotify addons. They are always installed; old configs are cleaned up automatically
- **The loader's webhook/Discord settings are only for the loader's own messages** (before DSM is running) and no longer need a rebuild. Where DSM sends its notifications is now set in Arc Control

**Arc: Web UI**
- **A new look**, shared with Arx and Arc Control: a cleaner sidebar with line icons, rounder cards and dialogs, and a new sign-in page
- The file manager matches the new look and follows the light/dark switch
- Dark mode no longer flashes white while the page loads

**Arc: Cleanup**
- An addon that is not available for your platform is now really removed from the config, instead of being looked for again on every build
- diskcompat is no longer a default addon — it is part of hdddb now

**Arx**

*Arx — the evolution of Arc, set up entirely in the browser — got its first numbered release and five updates since.*

- **Arx 1.0.0.** Arx moved from date versions (26.10.xx) to numbered releases. DSM systems built with a date-versioned Arx are told about the new releases too
- **DSM updates are handled on the next start.** If DSM updates itself, Arx notices, patches the update's boot files and starts DSM — no rebuild and no network needed
- **Network at a glance.** Every connection with the address, gateway and DNS it has right now. In advanced mode each card can get a static address, used by Arx and DSM alike. The address belongs to the card, not to a name like eth0, and eth0 in Arx is eth0 in DSM
- Everything in the Addons section below applies to Arx as well — sleeping disks, M.2 cards, drive compatibility, push service and more
- Notifications now say which loader booted DSM, e.g. "DSM (Arx 1.0.1) is running @ …"
- LED control and notifications find Arx's settings, so UGREEN LEDs and Arc Control's alerts work on Arx too
- The documentation now covers signing in, the boot menu, network, advanced mode, power and fans

**Addons (Arc & Arx)**

**Disks Can Sleep Again**
- **SATA disks spin down again.** A disk temperature sensor asked the disks for their temperature every few seconds (for the fan curve), which kept them awake around the clock. DSM reads disk temperatures itself, so the sensor is no longer used
- A disk check that was meant to leave sleeping disks alone woke them up first. Fixed
- powersched wrote a log line every minute, which kept every data disk awake. It is now filtered out (reducelogs)

**Disks & Storage Manager**
- **Generic M.2 adapter cards work properly** (QNAP QM2 and other ASM2824-based cards). DSM mistook them for a Synology FX2422N, so the drives got no M.2 slot or showed as "unverified". They now show up as normal M.2 drives. addincards is only needed for Synology's own cards now
- **Onboard SATA comes first.** On machines with onboard SATA plus an HBA, the onboard disks could end up as Drive 7–10 behind the HBA. Now it is onboard first, then HBAs
- Disks behind an HBA are ordered by their bay and keep matching their slot
- **Faster boot.** Several services waited 30 seconds each — about a minute in total — for disks that were already there. Most noticeable on VMs (VMware, VirtIO) and on the first boot after an install or model change
- **Fixed a startup conflict that could leave your storage pool unassembled and all packages stopped.** It was caused by the apppatch addon, which has been removed
- Storage Manager's disk panel and the compatibility checks now wait until all disks are mapped, so a slow disk is no longer skipped until the next boot
- Drives no longer show as unsupported on DSM 7.4

**Drive Compatibility (hdddb)**
- **Drives no longer flip back to "Not verified" after the first boot.** DSM installs an online update pack during the first boot that overwrote hdddb's changes. hdddb now runs after it
- **diskcompat is now part of hdddb** — one addon instead of two. Configs that still list diskcompat keep building
- The check no longer fails because of drives that are not even in your NAS
- On a first boot the check could fail because DSM's storage service was not ready yet. It now waits and retries
- No more "dhm_tool is not installed" / IronWolf errors in the log
- Every run is written to /var/log/hdddb.log, so problems during a first boot can still be looked at afterwards

**Notifications**
- **All settings are in Arc Control now** — alerts, limits and DSM's own notifications. Only the update and boot alerts are on by default
- One daily update check replaces updatenotify's reminder every two hours

**Network (DSM)**
- **Static IPs in DSM fixed:** they now work with Open vSwitch (the address used to land on eth0) and bonds, each card goes back to DHCP when its static address is removed, and DNS and gateway are no longer lost
- sortnetif is always installed now and no longer listed in the addon selection; netfix was removed

**After DSM Updates**
- **Addons no longer put back files from an older DSM version.** After a DSM update or a model change, several addons restored a backup taken on the old release. Backups are now tied to the DSM version they came from
- **No more 502 errors on the login page at boot** (cpuinfo), and an old web server config no longer comes back after a DSM update
- DSM config backups (dsmconfigbackup) are now stored on the loader's third partition, old ones are cleaned up properly, and a failed unmount can no longer wipe the loader partition

**Hardware**
- UGREEN iDX6011 Pro: the new fan driver is loaded automatically (see Custom Kernel)

**Custom Kernel (epyc7002 / epyc7003 / geminilakenk / icelaked / r1000nk / v1000nk)**

**Two New Platforms**
- **epyc7003 and icelaked** now get the custom kernel too (DSM 7.4 only). Both keep what makes them different in Synology's own kernel — epyc7003 its SAS HBA and multipath support, icelaked its Intel sensors and IOMMU — and get the same extras as epyc7002 on top: GPU drivers, Realtek network cards and more

**Based on DSM 7.4-90080, with 5,000 Linux Fixes**
- **The custom kernel now uses Synology's DSM 7.4-90080 kernel source.** The old 7.4 build tools were pulled by Synology and can no longer be downloaded
- **About 5,000 fixes from the Linux long-term branch** are now included — security and stability fixes for filesystems (btrfs, ext4), networking, USB, storage and more, collected from 2021 to today. A handful were left out on purpose, because they would break DSM's own prebuilt drivers

**Virtual Machines**
- **IDE disks in Proxmox/QEMU and Hyper-V Gen1 no longer disappear in DSM.** The loader could see them but DSM had no driver for them. The same goes for Intel SATA controllers set to IDE/legacy mode
- **Proxmox's default LSI SCSI controller** (LSI 53C895A/53C810) and QEMU's AM53C974 are now supported
- **Windows VMs in Virtual Machine Manager are more stable.** Two fixes for Windows guests that could crash with a blue screen (0x0A) or hang
- When a VM touches a CPU feature the hypervisor does not know, it is now logged, so blue screens like 0x3D on newer hosts can finally be traced

**Thunderbolt / USB4**
- **Thunderbolt now starts on Intel Tiger Lake and newer** (Alder Lake, Raptor Lake, Meteor Lake, Arrow Lake). The controller was found but never came up
- **AMD USB4 hosts (Ryzen AI / Strix) work.** They were detected, then stopped responding after the first packet
- On AMD, devices plugged in after boot are detected now, and no longer fall back to a slower mode

**Fans**
- **Fan control for the UGREEN iDX6011 and iDX6011 Pro** — DSM could not drive their fans at all. The Pro's fans were also hidden in DSM, because the model name is replaced at boot; the driver now reads the real one
- **Fan control for the Minisforum N5, N5 Pro and N5 Air**

**Network & USB**
- **Aquantia/Marvell AQC 10GbE cards** no longer log "Driver has suspect GRO implementation" and TCP behaves as it should. Same speed as before; the hardware feature behind it is just off by default now
- **Mellanox cards:** a leftover DSM driver could mix with ours and crash once a Mellanox card was fitted. Fixed
- **Many more USB serial adapters** (USB-to-RS232/RS485 dongles) and **LTE/GSM modems** for SMS gateways. Zigbee, Thread and Z-Wave sticks were already supported
- eMMC tools (like mmc-utils) work again instead of failing on every multi-command request

**Graphics**
- **Graphics driver backport (Apex) updated** to `2026.02.3`
- **AMD Ryzen AI 300 (Strix Point) and Ryzen AI 9 465–475 (Gorgon Point):** the missing driver support and firmware have been added. Strix Halo, Krackan Point and RDNA 4 are not supported yet
- **Intel Arrow Lake** graphics runs on the i915 driver. Lunar Lake and Panther Lake still are not supported

**Closer to Synology's Own Kernel**
- Drivers that Synology builds into its kernel — CPU temperature, SMBus, the USB controller on r1000nk/v1000nk — are now built in again instead of being separate modules
- Loop devices are available right from the start

**Good to Know**
- PS/2 keyboard support is no longer included, to match Synology's kernel — this mainly affects VM consoles that emulate a PS/2 keyboard
- There is no longer a framebuffer console inside DSM (also on Hyper-V and Xen). Hardware transcoding through the GPU is not affected

**Tools**

**Arc/Arx Flash — new**
- **Flash** writes Arc or Arx to a USB stick. **Update** puts a newer release on an existing loader stick and keeps its settings, the DSM partition and your files
- One file, nothing to install — Windows, macOS (Apple silicon and Intel) and Linux
- Checks for its own updates

**Arc Utils**
- App Installer 1.6.9: fix for Surveillance Station 9.3.0, MailPlus Server 4.0.1 added
- The benchmark script recognises Arx

**Included**
- Arc 4.1.3, Arx 1.0.5, Addons 26.10.25, Modules 26.10.19, LKMs 26.10.18, Custom 26.10.24, Arc Control 5.0.20, Arc/Arx Flash 1.0.4 (new)

## 4.1.2

*2026-10-22*

Bug fixes and updated dependencies; no separate notes for this release.

## 4.1.1

*2026-10-16*

Bug fixes and updated dependencies; no separate notes for this release.

## 4.1.0

*2026-10-11*

*A fix release, in three parts: disks that were missing or in the wrong bay, virtual machines that would not boot, and a menu that fought back. Plus two data-loss bugs found and closed, a simple way to choose your network card order, and a fresh look for the web interface.*

**Arc: Loader Disk**
- **The loader no longer touches the partition table of its own disk on every boot.** This could leave the loader read-only and, when it went wrong, left no hint as to why. The partition is big enough as it is, so all of the resizing is simply gone
- Cloning the loader to another disk now works properly

**Arc: Virtual Machines**
- **Hyper-V now uses direct boot instead of kexec.** Hyper-V and the loader were fighting over memory during the handover, which showed up much later as a random hang or crash deep inside DSM. Rebooting into DSM the normal way avoids the whole problem
- **VirtIO/SCSI virtual machines are no longer pushed out of the model list.** Any SCSI or RAID controller used to make every Linux 5.x model disappear unless you enabled "Show all" — virtual machines were hit hardest, since their disk controller is exactly that kind of device

**Arc: Menus**
- **The main menu no longer hangs when you press OK on a "===== Main =====" heading.** It also stopped throwing your cursor back to the top of the list every time — the menu now remembers where you were
- **The menu sizes itself to what is in it.** Opening Arc Options used to visibly jump the whole frame wider
- **Custom .dts files can be saved again.** A stray character in the file path meant the check always failed, so every edited .dts was rejected as "Not a valid dts file" no matter what was in it. It also stopped dropping a stray test.dtb wherever you happened to run the loader from
- "Rebuild Loader (existing)" is gone — **"Build Loader" now always builds clean.** The rebuild path only re-patched files that were already there, so a half-written file survived it. One entry, one predictable result
- The "Switching Kernel" message no longer wraps mid-sentence

**Arc: Network**
- **A static IP now actually gets its gateway.** If a DHCP default route was already in place, setting the gateway failed silently — you ended up with the right address and no route off the box
- **Choose which network card becomes eth0, eth1 and so on.** With the sortnetif addon selected, Arc asks once while you configure the loader, and a new **NIC Order** entry under Arc Options lets you change it later. Just pick the card for each slot — every card is shown with its driver, link state and IP, so plugging a cable into the port you want is the easiest way to spot it. Before, the order could only be set by hand-editing the config file
- **Changing the order takes effect on the next boot** — no rebuild needed

**Arc: Web UI**
- **The web interface restarts itself if it crashes.** On a headless box it is the only way in, and it used to stay down until the next reboot
- **The HTTP port dialog reads your actual port again.** It always showed 7080, so confirming the dialog silently reset a custom port — and switching back to 7080 never restarted the server
- **A fresh look.** The web interface now matches Arc Control and arx: calmer colours in light and dark mode, a cleaner sidebar and tidier dialogs. It also works better on a phone
- **Restart from the browser.** The power button in the header now offers Restart as well as Shut down
- **Your account in the corner.** Click your name in the header to change your password or sign out
- The Wiki link is now **Documentation**, and the FAQ entry was removed

**Arc: Cleanup**
- DSM version detection from /etc/VERSION was reading the wrong thing
- Update mode runs unattended instead of stopping to ask
- **Automated builds no longer get stuck waiting for someone to press OK** — for example when a DSM file is missing in offline mode. They stop with a clear message instead
- No more jq parse errors printed over the boot screen when GitHub rate-limits the update check
- An unused file is no longer written to the loader partition

**Arc: Addons**

**Arc: Data Loss — two fixed**
- **mountloader could delete straight through a mounted partition.** It force-unmounted, then deleted regardless — and a "lazy" unmount only detaches the *name*; the filesystem stays live underneath. This emptied p1 on a running system and took part of p2 with it. Unmounting is now retried properly, a partition that will not release is left alone and logged, and deletion only happens when nothing is mounted there. What is left behind is recoverable instead of gone
- The same pattern sat on the mount path, deleting the mount point right before mounting it. Also gone
- "mountLoaderDisk -all" never actually found the ramdisk — it looked for a filename the loader never writes — and reported success having extracted nothing

**Arc: Disks**
- **NVMe drives missing from Storage Manager.** Several separate faults, each of which silently dropped a drive: a controller address written two different ways so nothing matched, an empty-vs-empty comparison that discarded a real disk as if it were the loader, NVMe-only machines skipping the wait for late-appearing drives entirely (M.2 carrier cards), and everything past roughly 15 drives vanishing with nothing in the log. Every skip is now logged with the drive and the reason, so "some disks are missing" is finally diagnosable
- **Phantom NVMe bays** that inflated the panel count and could never fill are gone, and plugging in an NVMe no longer rebuilds and reshuffles the whole disk layout on a live system
- **Disks behind a SAS/HBA controller get their own bay again.** Storage Manager listed every one of them as "Disk 1" — right model, right size, right pool, but no slot identity. Twelve disks, one bay. Now each disk lands where it belongs
- **…and they stay in that bay.** A disk's bay now follows the cable it is plugged into, so it no longer moves to a different bay after a reboot or a drive swap
- **Disks that start slowly no longer disappear.** A drive that took a moment to spin up could be removed for the whole boot. Only empty card readers and empty USB dock bays are hidden now
- **Late SATA disks get a bay too** — for example with staggered spin-up or cards like JMB585/ASM1166
- **Disks on add-in controller cards and most M.2 slots are placed correctly**, including the default Proxmox q35 layout (thanks to **Milkreis** for PR #943). The disk layout is also no longer rebuilt over and over during boot
- **Storage Manager errors and a missing File Station after a disk change are fixed** — boot no longer stalls while the disk panel waits for Storage Manager
- M.2 slots on bare-metal machines point at the right slot again
- **An uploaded custom .dts stopped working once DSM was up.** It was saved where nothing ever read it back, so any later regeneration quietly overwrote your slot layout with an auto-generated one. It is now a real source that survives upgrades — and a .dts that fails to compile is kept as user_model.dts.bad instead of being deleted, so you still have the file to fix
- Disks that never got named correctly are picked up in a second pass, so they are no longer simply missing
- **NVMe and SATA no longer collide on epyc7003ntb**, which produced a broken device tree on mixed systems
- Fixed a crash in the recovery ramdisk that stopped the disk layout from being generated at all
- KVM guests now load their VirtIO storage drivers by name instead of hoping they are picked up automatically

**Arc: Network Card Order**
- **Interfaces swapping places between boots.** A USB-network-card rule was firing for *every* PCIe NIC too, and it ran the network setup per interface, straight from udev, while sortnetif was still renaming things. On machines whose NICs sit on separate PCI roots, eth2 and eth3 traded places from one boot to the next. Reported on 4.0.4, absent in 3.1.0 — the rule was added in between
- The rule now checks the bus properly *and* the script re-checks before doing anything, so a PCIe NIC stops short either way

**Arc: Cpuinfo / Resource Monitor**
- **GPU charts in Resource Monitor now actually work.** DSM hides them on non-DVA models; Arc supplies the data for NVIDIA, AMD and Intel, so the panels are unhidden
- **The GPU chart keeps updating** instead of freezing after the first reading
- **Large file uploads in DSM work again.** The earlier way of feeding the GPU chart got in their way; the chart now gets its data differently
- Nvidia cards are no longer listed as "NVIDIA NVIDIA GeForce ..."
- The change to DSM's web server config is now checked before it is applied and rolled back if anything is wrong, so a bad edit can never make DSM unreachable

**Arc: UGREEN LEDs**
- **Disk LEDs now follow the actual bay a disk sits in**, read from the hardware instead of a per-model table. An empty bay darkens *that* LED — bay 6 empty darkens disk6, not disk4 — and pulling one disk no longer shifts every LED behind it
- **disk5 and disk6 light up again on the DXP6800.** Boxes that split their bays across two disk controllers had the last two LEDs permanently dark
- **Every disk LED showed a neighbour's temperature colour** on the DXP6800 and DXP8800 — shifted by two bays, so six of six disks were wrong. Fixed
- **All remaining UGREEN models added**: DXP480T Plus, the DXP4800 family (Plus/Pro/GT), DX4600 Pro, DX4700+, DXP2800 (and GT), and iDX6011 (and Pro). This also gets the bay count right, so a 2-bay DXP2800 no longer looks for eight disks
- The LED control script can now be started through Arc's privilege helper
- **A new disk LED map saved in Arc Control takes effect right away** — the old one no longer keeps running alongside it

**Arc: Misc**
- The fan control task no longer starts out full of commented-out example lines that look exactly like real settings
- A platform-specific patch no longer runs on all 41 platforms

**Arc: LKMs (redpill)**

*This is where most of the work went. Nearly all of it is about disks showing up correctly.*

**Arc: Virtual Machines**
- **Hyper-V disks are found again.** With the loader on the synthetic SCSI controller, DSM rejected every disk and dropped into recovery mode with "No devices found". Hyper-V disks are now recognized and given proper bay information
- **VirtIO disks are visible on DSM 7.x / kernel 4.4 device-tree models** (DS920+ and friends) — they existed, they were just never placed in a bay
- **LEDs, beeps and boot progress work in a VM again.** The emulated serial port was being registered and then immediately thrown away, because the kernel went looking for real hardware at that address and found nothing. Every write to it failed, which DSM sees as the front-panel controller being broken

**Arc: HBA / SAS**
- **HBAs that report no port type work again.** An LSI HBA on SA6400/epyc7002 lost its disk completely — not renamed, not misplaced, simply never appearing as a disk at all. This was a regression from an earlier VirtIO fix
- **Disks behind a SAS expander keep their own slots** instead of all collapsing into one bay
- **No more "-1 °C" and "Loading..." for a disk.** On a SAS HBA, the disk that took longest to spin up lost its serial number and temperature for the whole boot — a different disk each time. Slow disks now get the time they need
- **USB data disks can now be presented as internal bays** on device-tree models, matching the usbinternal option that already worked elsewhere

**Arc: Disk Identity**
- **Disks that report no serial number get a stable one.** The old fallback used the disk name (sata1, sda), which changes when disks or controllers are re-ordered — DSM read that as a drive having been swapped out. The new one is derived from where the disk actually sits and does not move
- Those disks also stopped costing 2 seconds of waiting on every single query
- Fixed a memory-corruption bug in the firmware-version handling that could write over kernel data shared by the whole storage subsystem

**Arc: Stability**
- Fixed a crash where a disk-identification helper called itself in a loop and took down the boot as soon as one real SATA disk was present
- Storage controllers are now identified by what they actually are, instead of by a hardcoded list of driver names that was always wrong somewhere
- Build fixes for the 5.10 platforms and for purley

**Arc: Build**
- Source and releases were split into separate repositories, matching how Arc Control is organized. Downloads stay where they always were

**Arc: Custom Kernel (epyc7002 / geminilakenk / r1000nk / v1000nk)**

**Arc: Crashes**
- **Fixed a kernel panic on Intel I225-V network cards.** A link flap during heavy transfers could take the whole system down; two upstream fixes are now included
- **Fixed a crash during CPU idle-state setup** where the kernel read from a pointer it never checked

**Arc: Hybrid CPUs (12th gen and newer, P-cores + E-cores)**
- **E-cores were advertising a higher maximum clock than P-cores** — and one they physically cannot reach. On an i5-14400 the E-cores claimed 4862 MHz against a real 3500 MHz ceiling. No core now advertises a clock it cannot hit
- **The kernel spent the first ~22 seconds of every boot using guessed core strengths** instead of the real ones, because the code that reads them ran too late to ever see them. The scheduler was balancing load on bad numbers for that whole window

**Arc: Network & GPU**
- **Intel X550/E610 virtual functions** now use Intel's own out-of-tree driver, matching the pairing Synology's own modules use — E610 VFs previously matched nothing at all and stayed unbound
- **AMD Ryzen Embedded (r1000nk/v1000nk) get the backported AMD graphics driver**, which fixes missing VA-API hardware transcoding on the Ryzen Embedded refreshes
- **Drivers that DSM loads itself work again** — Realtek r8168/r8125 network cards, QLogic cards, the Intel SMBus driver and HFS+ disks failed to load because a part they depend on was missing
- Intel iavf now actually builds — no iavf.ko had ever shipped, so an i40e card went out without its matching VF driver
- Display drivers that these boards have no output for were dropped, and the GPU config unified across all four platforms

**Arc: Virtual Machines**
- **Hyper-V integration support added** (hv_sock). This is the channel Hyper-V Integration Services and PowerShell Direct use — the host-to-guest connection that keeps working even when guest networking does not
- GPU passthrough to a VM is now supported on the kernel side
- The KVM and virtualization stack is now verified present on every platform, not just some

**Arc: Hardware**
- **ASM116x-based boxes power off properly.** The platform hardware module could not load, and DSM read that missing module as a hardware fault — loading the web UI triggered a shutdown. Fixes disk LED control on these boards as well

**Included**
- Arc 26.09.26, Addons 26.09.26, LKMs 26.09.20, Custom 26.09.25

## 4.0.4

*2026-09-13*

Bug fixes and updated dependencies; no separate notes for this release.

## 4.0.3

*2026-09-12*

*Mostly a fix release: virtual machines, HBAs and disk detection. If your disks all showed up as "Disk 1", or a VM would not boot, this is the update you were waiting for.*

**Arc: Loader Disk**
- **The loader no longer touches the partition table of its own disk on every boot.** This could leave the loader read-only and, when it went wrong, left no hint as to why. The partition is big enough as it is, so all of the resizing is simply gone
- Cloning the loader to another disk now works properly

**Arc: Virtual Machines**
- **Hyper-V now uses direct boot instead of kexec.** Hyper-V and the loader were fighting over memory during the handover, which showed up much later as a random hang or crash deep inside DSM. Rebooting into DSM the normal way avoids the whole problem
- **VirtIO/SCSI virtual machines are no longer pushed out of the model list.** Any SCSI or RAID controller used to make every Linux 5.x model disappear unless you enabled "Show all" — virtual machines were hit hardest, since their disk controller is exactly that kind of device

**Arc: Boot & Modules**
- **Unloading drivers before boot is now a setting** (Modules menu, entry 6, off by default). It helps some hardware and hangs others, so it is your choice now
- **Deselecting graphics drivers now removes all of them**, not just Intel — AMD and Nvidia users no longer have to hunt down `amdgpu`, `radeon`, `nouveau` and the shared parts by hand
- A warning was added for Linux 5.x models on non-DT systems, so the caveat is not lost

**Arc: Web UI**
- **The web interface restarts itself if it crashes.** On a headless box it is the only way in, and it used to stay down until the next reboot
- **The HTTP port dialog reads your actual port again.** It always showed 7080, so confirming the dialog silently reset a custom port — and switching back to 7080 never restarted the server

**Arc: Cleanup**
- No more `jq` parse errors printed over the boot screen when GitHub rate-limits the update check
- An unused file is no longer written to the loader partition

**Arc: Addons**

**Arc: Disks**
- **Disks behind a SAS/HBA controller get their own bay again.** Storage Manager listed every one of them as "Disk 1" — right model, right size, right pool, but no slot identity. Twelve disks, one bay. Now each disk lands where it belongs
- Disks that never got named correctly are picked up in a second pass, so they are no longer simply missing
- **NVMe and SATA no longer collide on `epyc7003ntb`**, which produced a broken device tree on mixed systems
- Fixed a crash in the recovery ramdisk that stopped the disk layout from being generated at all
- KVM guests now load their VirtIO storage drivers by name instead of hoping they are picked up automatically

**Arc: Cpuinfo / Resource Monitor**
- **GPU charts in Resource Monitor now actually work.** DSM hides them on non-DVA models; Arc supplies the data for NVIDIA, AMD and Intel, so the panels are unhidden
- **The GPU chart no longer freezes after the first reading** — the live update channel was going straight to DSM and skipping Arc entirely, so you saw one sample and nothing more
- Nvidia cards are no longer listed as "NVIDIA NVIDIA GeForce ..."
- The change to DSM's web server config is now checked before it is applied and rolled back if anything is wrong, so a bad edit can never make DSM unreachable

**Arc: UGREEN LEDs**
- **Disk LEDs now follow the actual bay a disk sits in**, read from the hardware instead of a per-model table. An empty bay darkens *that* LED — bay 6 empty darkens disk6, not disk4 — and pulling one disk no longer shifts every LED behind it
- **disk5 and disk6 light up again on the DXP6800.** Boxes that split their bays across two disk controllers had the last two LEDs permanently dark
- **Every disk LED showed a neighbour's temperature colour** on the DXP6800 and DXP8800 — shifted by two bays, so six of six disks were wrong. Fixed
- **All remaining UGREEN models added**: DXP480T Plus, the DXP4800 family (Plus/Pro/GT), DX4600 Pro, DX4700+, DXP2800 (and GT), and iDX6011 (and Pro). This also gets the bay count right, so a 2-bay DXP2800 no longer looks for eight disks
- The LED control script can now be started through Arc's privilege helper

**Arc: Misc**
- A platform-specific patch no longer runs on all 41 platforms

**Arc: LKMs (redpill)**

*This is where most of the work went. Nearly all of it is about disks showing up correctly.*

**Arc: Virtual Machines**
- **Hyper-V disks are found again.** With the loader on the synthetic SCSI controller, DSM rejected every disk and dropped into recovery mode with "No devices found". Hyper-V disks are now recognized and given proper bay information
- **VirtIO disks are visible on DSM 7.x / kernel 4.4 device-tree models** (DS920+ and friends) — they existed, they were just never placed in a bay

**Arc: HBA / SAS**
- **HBAs that report no port type work again.** An LSI HBA on SA6400/epyc7002 lost its disk completely — not renamed, not misplaced, simply never appearing as a disk at all. This was a regression from an earlier VirtIO fix
- **Disks behind a SAS expander keep their own slots** instead of all collapsing into one bay
- **USB data disks can now be presented as internal bays** on device-tree models, matching the `usbinternal` option that already worked elsewhere

**Arc: Disk Identity**
- **Disks that report no serial number get a stable one.** The old fallback used the disk name (`sata1`, `sda`), which changes when disks or controllers are re-ordered — DSM read that as a drive having been swapped out. The new one is derived from where the disk actually sits and does not move
- Those disks also stopped costing 2 seconds of waiting on every single query
- Fixed a memory-corruption bug in the firmware-version handling that could write over kernel data shared by the whole storage subsystem

**Arc: Stability**
- Fixed a crash where a disk-identification helper called itself in a loop and took down the boot as soon as one real SATA disk was present
- Storage controllers are now identified by what they actually are, instead of by a hardcoded list of driver names that was always wrong somewhere
- Build fixes for the 5.10 platforms

**Arc: Build**
- Source and releases were split into separate repositories, matching how Arc Control is organized. Downloads stay where they always were

**Arc: Custom Kernel (epyc7002 / geminilakenk / r1000nk / v1000nk)**

- **Hyper-V integration support added** (`hv_sock`). This is the channel Hyper-V Integration Services and PowerShell Direct use — the host-to-guest connection that keeps working even when guest networking does not

**Included**
- Arc 26.09.12, Addons 26.09.11, LKMs 26.09.11, Custom 26.09.11

## 4.0.2

*2026-09-12*

*Mostly a fix release: virtual machines, HBAs and disk detection. If your disks all showed up as "Disk 1", or a VM would not boot, this is the update you were waiting for.*

**Arc: Loader Disk**
- **The loader no longer touches the partition table of its own disk on every boot.** This could leave the loader read-only and, when it went wrong, left no hint as to why. The partition is big enough as it is, so all of the resizing is simply gone
- Cloning the loader to another disk now works properly

**Arc: Virtual Machines**
- **Hyper-V now uses direct boot instead of kexec.** Hyper-V and the loader were fighting over memory during the handover, which showed up much later as a random hang or crash deep inside DSM. Rebooting into DSM the normal way avoids the whole problem
- **VirtIO/SCSI virtual machines are no longer pushed out of the model list.** Any SCSI or RAID controller used to make every Linux 5.x model disappear unless you enabled "Show all" — virtual machines were hit hardest, since their disk controller is exactly that kind of device

**Arc: Boot & Modules**
- **Unloading drivers before boot is now a setting** (Modules menu, entry 6, off by default). It helps some hardware and hangs others, so it is your choice now
- **Deselecting graphics drivers now removes all of them**, not just Intel — AMD and Nvidia users no longer have to hunt down `amdgpu`, `radeon`, `nouveau` and the shared parts by hand
- A warning was added for Linux 5.x models on non-DT systems, so the caveat is not lost

**Arc: Web UI**
- **The web interface restarts itself if it crashes.** On a headless box it is the only way in, and it used to stay down until the next reboot
- **The HTTP port dialog reads your actual port again.** It always showed 7080, so confirming the dialog silently reset a custom port — and switching back to 7080 never restarted the server

**Arc: Cleanup**
- No more `jq` parse errors printed over the boot screen when GitHub rate-limits the update check
- An unused file is no longer written to the loader partition

**Arc: Addons**

**Arc: Disks**
- **Disks behind a SAS/HBA controller get their own bay again.** Storage Manager listed every one of them as "Disk 1" — right model, right size, right pool, but no slot identity. Twelve disks, one bay. Now each disk lands where it belongs
- Disks that never got named correctly are picked up in a second pass, so they are no longer simply missing
- **NVMe and SATA no longer collide on `epyc7003ntb`**, which produced a broken device tree on mixed systems
- Fixed a crash in the recovery ramdisk that stopped the disk layout from being generated at all
- KVM guests now load their VirtIO storage drivers by name instead of hoping they are picked up automatically

**Arc: Cpuinfo / Resource Monitor**
- **GPU charts in Resource Monitor now actually work.** DSM hides them on non-DVA models; Arc supplies the data for NVIDIA, AMD and Intel, so the panels are unhidden
- **The GPU chart no longer freezes after the first reading** — the live update channel was going straight to DSM and skipping Arc entirely, so you saw one sample and nothing more
- Nvidia cards are no longer listed as "NVIDIA NVIDIA GeForce ..."
- The change to DSM's web server config is now checked before it is applied and rolled back if anything is wrong, so a bad edit can never make DSM unreachable

**Arc: UGREEN LEDs**
- **Disk LEDs now follow the actual bay a disk sits in**, read from the hardware instead of a per-model table. An empty bay darkens *that* LED — bay 6 empty darkens disk6, not disk4 — and pulling one disk no longer shifts every LED behind it
- **disk5 and disk6 light up again on the DXP6800.** Boxes that split their bays across two disk controllers had the last two LEDs permanently dark
- **Every disk LED showed a neighbour's temperature colour** on the DXP6800 and DXP8800 — shifted by two bays, so six of six disks were wrong. Fixed
- **All remaining UGREEN models added**: DXP480T Plus, the DXP4800 family (Plus/Pro/GT), DX4600 Pro, DX4700+, DXP2800 (and GT), and iDX6011 (and Pro). This also gets the bay count right, so a 2-bay DXP2800 no longer looks for eight disks
- The LED control script can now be started through Arc's privilege helper

**Arc: Misc**
- A platform-specific patch no longer runs on all 41 platforms

**Arc: LKMs (redpill)**

*This is where most of the work went. Nearly all of it is about disks showing up correctly.*

**Arc: Virtual Machines**
- **Hyper-V disks are found again.** With the loader on the synthetic SCSI controller, DSM rejected every disk and dropped into recovery mode with "No devices found". Hyper-V disks are now recognized and given proper bay information
- **VirtIO disks are visible on DSM 7.x / kernel 4.4 device-tree models** (DS920+ and friends) — they existed, they were just never placed in a bay

**Arc: HBA / SAS**
- **HBAs that report no port type work again.** An LSI HBA on SA6400/epyc7002 lost its disk completely — not renamed, not misplaced, simply never appearing as a disk at all. This was a regression from an earlier VirtIO fix
- **Disks behind a SAS expander keep their own slots** instead of all collapsing into one bay
- **USB data disks can now be presented as internal bays** on device-tree models, matching the `usbinternal` option that already worked elsewhere

**Arc: Disk Identity**
- **Disks that report no serial number get a stable one.** The old fallback used the disk name (`sata1`, `sda`), which changes when disks or controllers are re-ordered — DSM read that as a drive having been swapped out. The new one is derived from where the disk actually sits and does not move
- Those disks also stopped costing 2 seconds of waiting on every single query
- Fixed a memory-corruption bug in the firmware-version handling that could write over kernel data shared by the whole storage subsystem

**Arc: Stability**
- Fixed a crash where a disk-identification helper called itself in a loop and took down the boot as soon as one real SATA disk was present
- Storage controllers are now identified by what they actually are, instead of by a hardcoded list of driver names that was always wrong somewhere
- Build fixes for the 5.10 platforms

**Arc: Build**
- Source and releases were split into separate repositories, matching how Arc Control is organized. Downloads stay where they always were

**Arc: Custom Kernel (epyc7002 / geminilakenk / r1000nk / v1000nk)**

- **Hyper-V integration support added** (`hv_sock`). This is the channel Hyper-V Integration Services and PowerShell Direct use — the host-to-guest connection that keeps working even when guest networking does not

**Included**
- Arc 26.09.12, Addons 26.09.11, LKMs 26.09.11, Custom 26.09.11

## 4.0.1

*2026-09-12*

*Mostly a fix release: virtual machines, HBAs and disk detection. If your disks all showed up as "Disk 1", or a VM would not boot, this is the update you were waiting for.*

**Arc: Loader Disk**
- **The loader no longer touches the partition table of its own disk on every boot.** This could leave the loader read-only and, when it went wrong, left no hint as to why. The partition is big enough as it is, so all of the resizing is simply gone
- Cloning the loader to another disk now works properly

**Arc: Virtual Machines**
- **Hyper-V now uses direct boot instead of kexec.** Hyper-V and the loader were fighting over memory during the handover, which showed up much later as a random hang or crash deep inside DSM. Rebooting into DSM the normal way avoids the whole problem
- **VirtIO/SCSI virtual machines are no longer pushed out of the model list.** Any SCSI or RAID controller used to make every Linux 5.x model disappear unless you enabled "Show all" — virtual machines were hit hardest, since their disk controller is exactly that kind of device

**Arc: Boot & Modules**
- **Unloading drivers before boot is now a setting** (Modules menu, entry 6, off by default). It helps some hardware and hangs others, so it is your choice now
- **Deselecting graphics drivers now removes all of them**, not just Intel — AMD and Nvidia users no longer have to hunt down `amdgpu`, `radeon`, `nouveau` and the shared parts by hand
- A warning was added for Linux 5.x models on non-DT systems, so the caveat is not lost

**Arc: Web UI**
- **The web interface restarts itself if it crashes.** On a headless box it is the only way in, and it used to stay down until the next reboot
- **The HTTP port dialog reads your actual port again.** It always showed 7080, so confirming the dialog silently reset a custom port — and switching back to 7080 never restarted the server

**Arc: Cleanup**
- No more `jq` parse errors printed over the boot screen when GitHub rate-limits the update check
- An unused file is no longer written to the loader partition

**Arc: Addons**

**Arc: Disks**
- **Disks behind a SAS/HBA controller get their own bay again.** Storage Manager listed every one of them as "Disk 1" — right model, right size, right pool, but no slot identity. Twelve disks, one bay. Now each disk lands where it belongs
- Disks that never got named correctly are picked up in a second pass, so they are no longer simply missing
- **NVMe and SATA no longer collide on `epyc7003ntb`**, which produced a broken device tree on mixed systems
- Fixed a crash in the recovery ramdisk that stopped the disk layout from being generated at all
- KVM guests now load their VirtIO storage drivers by name instead of hoping they are picked up automatically

**Arc: Cpuinfo / Resource Monitor**
- **GPU charts in Resource Monitor now actually work.** DSM hides them on non-DVA models; Arc supplies the data for NVIDIA, AMD and Intel, so the panels are unhidden
- **The GPU chart no longer freezes after the first reading** — the live update channel was going straight to DSM and skipping Arc entirely, so you saw one sample and nothing more
- Nvidia cards are no longer listed as "NVIDIA NVIDIA GeForce ..."
- The change to DSM's web server config is now checked before it is applied and rolled back if anything is wrong, so a bad edit can never make DSM unreachable

**Arc: UGREEN LEDs**
- **Disk LEDs now follow the actual bay a disk sits in**, read from the hardware instead of a per-model table. An empty bay darkens *that* LED — bay 6 empty darkens disk6, not disk4 — and pulling one disk no longer shifts every LED behind it
- **disk5 and disk6 light up again on the DXP6800.** Boxes that split their bays across two disk controllers had the last two LEDs permanently dark
- **Every disk LED showed a neighbour's temperature colour** on the DXP6800 and DXP8800 — shifted by two bays, so six of six disks were wrong. Fixed
- **All remaining UGREEN models added**: DXP480T Plus, the DXP4800 family (Plus/Pro/GT), DX4600 Pro, DX4700+, DXP2800 (and GT), and iDX6011 (and Pro). This also gets the bay count right, so a 2-bay DXP2800 no longer looks for eight disks
- The LED control script can now be started through Arc's privilege helper

**Arc: Misc**
- A platform-specific patch no longer runs on all 41 platforms

**Arc: LKMs (redpill)**

*This is where most of the work went. Nearly all of it is about disks showing up correctly.*

**Arc: Virtual Machines**
- **Hyper-V disks are found again.** With the loader on the synthetic SCSI controller, DSM rejected every disk and dropped into recovery mode with "No devices found". Hyper-V disks are now recognized and given proper bay information
- **VirtIO disks are visible on DSM 7.x / kernel 4.4 device-tree models** (DS920+ and friends) — they existed, they were just never placed in a bay

**Arc: HBA / SAS**
- **HBAs that report no port type work again.** An LSI HBA on SA6400/epyc7002 lost its disk completely — not renamed, not misplaced, simply never appearing as a disk at all. This was a regression from an earlier VirtIO fix
- **Disks behind a SAS expander keep their own slots** instead of all collapsing into one bay
- **USB data disks can now be presented as internal bays** on device-tree models, matching the `usbinternal` option that already worked elsewhere

**Arc: Disk Identity**
- **Disks that report no serial number get a stable one.** The old fallback used the disk name (`sata1`, `sda`), which changes when disks or controllers are re-ordered — DSM read that as a drive having been swapped out. The new one is derived from where the disk actually sits and does not move
- Those disks also stopped costing 2 seconds of waiting on every single query
- Fixed a memory-corruption bug in the firmware-version handling that could write over kernel data shared by the whole storage subsystem

**Arc: Stability**
- Fixed a crash where a disk-identification helper called itself in a loop and took down the boot as soon as one real SATA disk was present
- Storage controllers are now identified by what they actually are, instead of by a hardcoded list of driver names that was always wrong somewhere
- Build fixes for the 5.10 platforms

**Arc: Build**
- Source and releases were split into separate repositories, matching how Arc Control is organized. Downloads stay where they always were

**Arc: Custom Kernel (epyc7002 / geminilakenk / r1000nk / v1000nk)**

- **Hyper-V integration support added** (`hv_sock`). This is the channel Hyper-V Integration Services and PowerShell Direct use — the host-to-guest connection that keeps working even when guest networking does not

**Included**
- Arc 26.09.12, Addons 26.09.11, LKMs 26.09.11, Custom 26.09.11

## 4.0.0

*2026-09-07*

**DSM 7.3/7.4 Note**
Read before update to DSM 7.3/7.4:
- Starting with DSM 7.3, Synology will officially drop support for older hardware. (Missing movbe support by CPU)
- Starting with DSM 7.4, Synology will officially drop support for older hardware. (Missing movbe and bmi2 support by CPU)
- These changes are made by Synology and there are enough discussion around how they did to bypass this for their own "unsupported" systems

**Update Note**
For Loader before 4.0 and beta:
- A full clean installation of DSM is RECOMMENDED but you can try to update it. (Don't forget to backup your Data before you format the disks!)
- It will be like a complete rebuild of Arc -> Replace Bootimage and reconfigure to get all working
- Reselect the model and configure again to add missing parts.
- DSM 7.0/7.1 is not supported by loader anymore

**Arc: DSM 7.4 Support**
- Full DSM 7.4 support across the loader — build, updates and version selection
- Version selection reworked and refined
- Clearer warning for DSM 7.3 with kernel 5.x
- `epyc7003`, `epyc7003ntb`, `icelaked` platforms added

**Arc: Kernel Selection Rework**
- Kernel choice is now a **3-way selection**: *official* / *legacy* / *full*
- The right kernel and module set are picked automatically; options only show up when they actually exist for your platform
- Older configs using `custom` switch over to `legacy` on their own — nothing to do
- The **`full` kernel** is back as its own separate option, and every option now explains what it is
- Core limits are handled per kernel: high-core-count systems are no longer hidden, you just get a warning
- Compatibility checks now run before the warnings, so the messages you see are the ones that matter
- The kernel menu opens directly instead of asking "are you sure?" first
- The CPU thread warning is now highlighted in red so it is not missed

**Arc: Web UI**
- **Complete rework** of the web interface, styled to match Arc Control - user `root` / password: `arc`
- Added **dark mode**
- New **web server** under the hood (lighttpd) - the old one is no longer maintained
- Added **FAQ** and **Arc Management** links, and DSM now has its own section
- Terminal is usable again instead of read-only
- System Info no longer drawn as a box inside a box
- Added shutdown action; button order and sidebar fixed; logo sizing corrected
- Login no longer crashes the web server
- The UI recovers on its own if it was left in a stuck state
- Password handling updated; system info fixed and extended — GPUs are now detected regardless of how the card reports itself, and network cards and controllers are listed with their exact device IDs
- `arc-functions` can now be called externally from the web UI

**Arc: Boot & Stability**
- Extensive boot-path rework, cleanup and stabilization
- More reliable module unloading before boot; pstate code restored
- GPU workaround for virtual machines
- **New option: GPU Passthrough (IOMMU)** - decide whether the GPU is used *in DSM* (default) or handed to a *virtual machine*. Transcoding and DSM rendering work either way; only pick VM if you actually want to pass the card through
- IOMMU boot settings are now only applied when a matching GPU is really present, instead of always
- NVIDIA GPU reset now actually runs
- `scsi_transport_sas` blacklisted on broadwell/broadwellnk
- Boot sanity checks and new warnings added
- Boot options trimmed and corrected, plus a fix for serial console on certain MSI boards
- **CPU frequency scaling**: Arc now ships its own governor modules and sets them up correctly on 5.x kernels
- **Fan control** detection improved — it now looks for real fan control signals instead of guessing from temperature sensors
- Netfix improved and made more reliable; marker path fixed, PAT lookup now live-patched; the confusing "force" mode is gone - it is simply on or off
- External controllers are only reported as such when disks are actually attached
- Port count limits lifted for virtual machines

**Arc: GRUB**
- Fallback resolution for BIOS boot
- Stale default entry ID fixed; cmdline and video-mode settings fixed
- `intel_iommu` handling revised
- Boot image **slimmed down to fit 4GB USB sticks** again
- Old kernels and theme leftovers are cleaned up on update

**Arc: Loader Management**
- Update/upgrade path reworked; **beta upgrade option** added
- Multiple loader disks supported — internal loader can be updated from USB
- Loader-update issue during init fixed
- Format dialog reworked, with a **"format all"** option
- Hardware ID replaced by access token
- Menu reworked and reordered; model selection reworked
- Fancontrol unlocked for all supported physical systems
- `hdddb` restored alongside `diskcompat` as default
- Docker support added to the build tree

**Arc: Removed**
- **Easy UI (`evo.sh`) removed entirely** — it had drifted out of sync with the Advanced UI; removal also shrinks the loader
- Unused flags, dead helpers, and ttyd/dufs port-change logic removed

**Arc: Security**
- Fixed a security finding in the GitHub Actions workflows; general hardening added

**Arc: Addons**

**Arc: Eudev**
- Module backups packed as `.tgz`; stale platform/productver backups cleaned up
- Backups are **verified before anything is replaced** — no more broken module sets
- `MODDIR` always rebuilt from stock backup before overlaying custom modules
- DSM's `pgdrv` dropped; `modules.order` / `modules.builtin` generation restored
- Modules losing the boot insmod dependency race are now retried
- `udevadm trigger --type=subsystem` → `subsystems` fix
- AMD/amdgpu handling optimized; boot speed improved; rules updated
- iGPU detection widened — Intel graphics are now found on boards that report themselves unusually
- **AMD-only systems keep their graphics stack** — it used to be thrown away because only Intel GPUs were looked for, leaving `amdgpu` unable to load and no hardware transcoding at all
- `amdgpu` is loaded automatically when a real AMD graphics card is present — and only then, so AMD boards *without* a GPU no longer try to load it for nothing. Newer cards (RX 7000) are recognized as well
- Better hardware sensor detection order
- Fixed a power management issue with Intel `e1000e` network cards

**Arc: Sensors / Fancontrol**
- **Fancontrol updated to 2.0**, moved to cmdline control
- PWM control extended to **per-PWM** granularity
- Fan curve not applying — fixed; mode default consolidated
- fan2go config format fixed and startup hang resolved
- AMD workaround added; checks for existing temp/PWM values
- The fan mode now lives in the Arc task and defaults to **Cool**; changing it in DSM syncs back automatically
- DSM's *silent* mode is recognized and the quiet curve restored, matching DSM's real modes
- Fans that report 0 RPM are still recognized as controllable
- Detection gives up after ~2 minutes instead of retrying forever

**Arc: Disks / hdddb**
- `diskcompat` is back as its **own addon**, patching both the disk database and the live disk state — the description now carries a clear warning
- `support_disk_compatibility` enabled by default, matching upstream
- Faster boot: the disk firmware check is now time-limited and the HBA wait was shortened drastically — first boots that used to hang for **over 5 minutes** on the disk check now move on, and the controller wait can no longer hold the login screen for minutes
- **Drives no longer show as "not supported" on DSM 7.4** — DSM changed how it marks incompatible disks, and diskcompat now clears the new marker too
- `hdddb` brought up to the current upstream version: better model detection, and it only touches the database of *your* model instead of everyone's
- A missing optional tool no longer aborts the whole script
- NVMe lock removed; NVMe `power_limit` fixed on non-DT platforms
- Boot-disk guard added and boot-disk logic fixed
- `supportsas` added to merge; Ironwolf fix removed from automated execution
- Partitions are no longer mistaken for disks
- USB slots are always reserved on non-DT models
- Disk logic rewritten and cleaned up

**Arc: Misc**
- NUMA workaround added
- `apparmor.sh` patched to skip package-profile load when AppArmor isn't built into the kernel (currently disabled)
- `loader-reboot`: automated marker now created on p1 before rebooting
- `cpuinfo`: multiple fixes, incl. preventing errors on the login screen
- `cpuinfo`: the DSM 7.4 GPU section now renders, fan RPM is shown cleanly, PCIe slot list narrowed to network, storage and GPU, and the addon now causes **noticeably less system load**
- `cpuinfo`: **CPU clock in Resource Monitor is finally correct** — a busy machine used to look idle (e.g. 800 MHz shown while the core actually ran at 3.0 GHz). DSM and Arc Control now show the same value
- **Power button** no longer triggers a double shutdown on boards that report the button twice (e.g. UGREEN DXP2800)
- Bundled tools refreshed (`jq`, `yq`, `inxi`) and duplicate copies removed, which makes the addons a bit smaller
- Files are installed to the correct system paths again, fixing tools that were silently kept as old versions
- CPU frequency scaling had several fixes
- `ledcontrol` and `notification` service fixes
- Failing services are now reported instead of failing silently
- `updatenotify`: beta logic added
- `mountloader` reworked; `storagepanel`, `nvmesystem`, `blockupdate`, `memory`, `vmtools` fixes
- IPv6 disabled; `redpill` synced to latest changes
- Platforms added: `epyc7003`, `epyc7003ntb`, `icelaked`

**Arc: Modules**

- Build updated for **DSM 7.4**
- Missing firmware added; firmware always comes from the modules package
- AMD firmware completed for newer graphics — including **Strix Point** (GFX 11.5) and its video engine
- Module archive `update` folder is now respected
- Missing sensor modules added, unused entries dropped
- HBA module set updated; backported modules synced
- movbe emulator added, then removed again
- 7.0 / 7.1 support removed; tree reworked, stripped before packing
- License changed to **GPL 3.0**

**Arc: Configs**

- Platforms updated to **DSM 7.4**
- **26 new models** added
- `epyc7003ntb` platform added; `epyc7003` temporarily disabled
- Platform typo fixes and build updates
- License updated

**Arc: Patches**

- Patch tree synced to local (`26.04.22`)
- Patch tree updated (`26.05.30`)

**Arc: Custom Kernel (epyc7002 / geminilakenk / r1000nk / v1000nk)**

**Arc: New Hardware Support**
- **Broadcom 9600-series HBAs** now supported
- **Coral Edge TPU** support added (for Frigate and similar) — covers the M.2 and mini-PCIe accelerators
- **GPU passthrough to virtual machines** now works properly, including cards that need the legacy VGA path
- Intel 10G network cards (`ixgbe`) now use Intel's own current driver instead of the old in-kernel one
- Mellanox ConnectX cards now come up as proper network interfaces
- **`tty0tty`** and **`acpi_call`** added and enabled on x86 NAS platforms

**Arc: Realtek Networking**
- `r8168` / `r8125` / `r8126` / `r8127` updated to current Realtek sources and properly integrated into the build
- `r8169` and `r8152` restored/enabled alongside the Realtek vendor drivers, so both work
- **RTL8125D / RTL8126A support** added, plus an energy-efficiency fix
- Several build warnings and errors cleaned up

**Arc: Graphics**
- **i915 and amdgpu now work side by side**
- Intel and AMD graphics are built from a much newer upstream base — the backport now tracks **Linux 6.18**
- `FB_EFI` / `FB_VESA` disabled so the panel-quirks module can be `=m`
- `amdgpu`: new PCI IDs for **Renoir** and **Sienna Cichlid**, plus cleanup of stale entries and firmware references
- AMD support reaches up to **RDNA 3.5**: RX 5000 / RX 6000 / RX 7000 and Ryzen integrated graphics including **Ryzen AI 300** (Strix Point)

**Arc: Hybrid CPU Support**
- **P-core / E-core awareness** added to the scheduler — Intel hybrid CPUs are now scheduled correctly
- Extended to **AMD hybrid CPUs** as well
- Cores are correctly reported as *performance* or *efficiency*
- Enabled on every kernel branch, with a hybrid option in the build menu
- **Zen 4 and Zen 5** support, including temperature readings
- Fixed a case where CPU frequency was boosted unnecessarily
- The build now fails loudly if hybrid support silently falls out, so it can never ship broken again

**Arc: Storage & Network Device Support**
- **MegaRAID SAS** and newgen (PERC3/PERC4) drivers enabled
- **SAS-4 (22.5 Gbps)** link speed support
- New IDs for **LSI/Broadcom** (SAS3716, ATTO ExpressSAS H12xx GT) and **Emulex** (Lancer G7+, ATTO Celerity/ThunderLink) HBAs
- Intel network cards: many new **I219**, **I226**, **X710** and **X722** variants
- **SATA controllers**: ASMedia ASM106x/116x, AMD Hudson-2 / Green Sardine and two missing Intel IDs
- **Marvell/Aquantia** 10G: AQC113CA/AQC116C added, AQC115C link speeds fixed
- Realtek USB adapters from **D-Link, Trendnet and Dell**
- Chipset support for **Alder Lake through Panther Lake / Lunar Lake** (SMBus, power management, LPSS)
- Thunderbolt support for newer Intel platforms was added but **reverted again** for now
- Broad storage/net PCI ID backport covering the gap between 5.10.55 and upstream 5.10.260, extended with IDs found by comparing against a known-working module set
- **Temperature sensors**: TI **TMP461** support, MSI / ASRock / AMD board recognition, and `it87` replaced with a much better maintained driver
- Fibre Channel firmware loading fixed for QLogic and Broadcom cards
- Wider **sensor and fan module set** restored across platforms
- `virtiofs` support added for virtual machines
- Dead weight removed: drivers for hardware no x86 NAS has

**Arc: Build System**
- `CONFIG_SYNO_DM_FLASHCACHE` enabled for epyc7002
- `drivers/syno/` Kconfig/Makefile wiring restored after upstream rebase loss
- Backport-shadowed modules kept out of vmlinux where possible
- dmabuf tracepoint fixup keyed on host config instead of platform name
- Centralized bzImage build workflow, now one clear menu: *legacy / full / new / firmware*
- Core count is taken from each platform's own configuration
- Kernel build cache is **shared across platforms** — much faster rebuilds
- Firmware is now synced and audited instead of blindly downloaded, with a firmware-only build mode
- Several build reliability fixes, so a broken build fails loudly instead of silently
- New internal tooling to test backports and compare driver support between builds
- The scheduler now accounts for interrupt load, so a machine busy with disk I/O is no longer reported as idle
- **A README was added** explaining in plain words which hardware these kernels support and which build to download (short version: `epyc7002` is the generic x86 image and is the right one for Intel machines too)

**Arc: LKMs (redpill)**

**Arc: Crash / Deadlock Fixes**
- `override_symbol`: page (un)protection serialized across all instances — fixes **4.4.x invalid-opcode panic**
- `override_symbol`: IRQs-disabled `on_each_cpu()` deadlock in enable/disable fixed
- `smart_shim`: deadlock in the `sd_ioctl_canary()` install/uninstall path fixed
- `memory_helper`: `flush_tlb_kernel_range()` gated to kernel >= 5.10, falls back to `flush_tlb_all()` on 4.4.x
- `uart`: `serial_remote_read/write` guarded against out-of-range `port->line`

**Arc: Disk / Port Shims**
- `dt_disk_port_shim`: no longer panics on 4.4.x DT platforms missing the DT symbol; matches 4.4.302's camelCase symbol name; only compiled on DT-capable platforms
- DT disk-slot lookup log spam silenced on non-DT platforms
- `sata_port_shim`: VirtIO/SAS disk detection no longer blocked on DT platforms
- `smart_shim`: no longer fails the ioctl when gendisk fops isn't populated yet; firmware version and temperature reading fixed
- `scsi`: disk firmware version fixed, SATA temps fixed, `scsi_disk_serial` fixed, `sg*` handling added
- HBA temperature reading fixed; disk index mapping added
- PSU logic in shim rewritten

**Arc: Build**
- Build updated for **DSM 7.4**; Docker LKM build added; Makefile cleaned up and reworked
- 7.0 / 7.1 build targets removed

**Included**
- Arc 26.09.06, Addons 26.09.05, Modules 26.09.06, Configs 26.09.06, Patches 26.05.30, Custom 26.09.06, LKMs 26.08.01

## 3.1.0

*2026-03-19*

**DSM 7.3 Note**
Read before update to DSM 7.3:
- DSM 7.3 support is still in Beta stage
- DSM 7.3 will not work with some NIC for now (No eeprom read possible) <- can fail sometimes
- DSM 7.3 will not be able to use iGPU for now (No eeprom read possible) <- can fail sometimes
- DSM 7.3 should work for all Linux 4.4.x based DSM Platforms
- DSM 7.3 should work with SA6400 and enabled custom kernel for DSM (all official 5.x kernel are not working)

**Update Note**
For Loader before 3.1.0 (also for Beta):
- It will be like a complete rebuild of Arc -> Replace Bootimage and reconfigure to get all working
- It is possible that the NIC are ordered different than before, best to remove the static ip before update

**There are much more changes than written in the list below**

**Apex & evo**
- basesystem: merge both basesystem into one loader (allow switch between both in grub)
- apex/evo:  different ways to load DSM (check which is working for you and report back)
- apex: Reduced hardware support to match DSM compatible hardware (better optimized, smaller Loader)
- evo: Full hardware support including not DSM compatible hardware (larger Loader)

**Arc**
- arc: add more addon/settings preset to automated
- arc: show thread count in model selection
- arc: update functions code
- arc/arc-functions: add more logic
- arc: new version selection (7.3 marked as Beta)
- arc: add user control for screen timeout (Config Mode - Boot Options - Screen Timeout)
- arc: add user control for NETFIX that is required for DSM 7.3 (Config Mode - DSM Options - Cmdline - Netfix)
- arc: remove restore dialog before running arc overlay (Config Mode - Backup/Restore/Recovery - Restore Loader (from DSM Disk))
- boot: rework logic
- boot: back to old usb cmdline handling
- boot: optimize boot execution
- ramdisk: rework and optimize logic
- ramdisk: optimize fancontrol logic for supported systems
- ramdisk: rework some patching related functions
- patch: show more information to user
- functions: add fallback for portmapping
- genArc: fix typo in DS1825+ and SA3400 patch
- genArc: add more
- tree: change more build reset to the new version
- tree: much more fix all around

**Addons**
- disks: back to old usb cmdline handling
- eudev: update logic and binary
- hdddb: update
- misc: change order of community packages
- fancontrol: remove from unsupported Linux 4.x platforms
- virtiofs: remove from unsupported Linux 4.x platforms
- vmtools: fix issue
- nvmevolume: remove old not working code
- netfix: add new system addon to prevent MAC issues
- tree: fix much more issues in addons

**Configs**
- models: add more
- platforms: enable 7.3 for SA6400

**Custom**
- custom: update and rework for 7.3
- custom: update and fix some modules

**Lkm**
- tree: update and rework some functions

**Modules**
- tree: rework modules tree
- tree: add modules for DSM 7.3
- tree: use stable DSM 7.2 modules for DSM 7.3
- tree: cleanup

**Basesystem**
- tree: add new and more optimized apex basesystem
- tree: speedup DSM to make it more responsive than before
- tree: optimize basesystem
- tree: full rework and shrink down (removed useless functions and optimization)
- tree: fix issues with not known usb (loader) disks
- tree: fix issues with vmtools
- tree: fix multisocket/multicpu systems
- tree: fix more issue with multisocket systems
- tree: more optimization for apex base
- open-vm-tools: fix loading in apex
- grub: add basesystem apex/evo switch to grub menu
- grub: add grub timeout switch to grub menu

## 3.0.7

*2025-10-25*

**Note**
Still no DSM 7.3 for the Linux 5.x Models and maybe some Linux 4.x Models not stable

For Loader before 3.0.0:
- It will be like a complete rebuild of Arc -> Replace Bootimage and reconfigure to get all working
- It is possible that the NIC are ordered different than before, best to remove the static ip before update

**Addons**
- redpill: fix loading

**Patches**
- redpill: fix loading

## 3.0.6

*2025-10-24*

**Note**
Still no DSM 7.3 for the Linux 5.x Models and maybe some Linux 4.x Models not stable

For Loader before 3.0.0:
- It will be like a complete rebuild of Arc -> Replace Bootimage and reconfigure to get all working
- It is possible that the NIC are ordered different than before, best to remove the static ip before update

**Arc**
- update: fix essential update issue
- addons: add powersched back to default selection

## 3.0.5

*2025-10-24*

**Note**
Still no DSM 7.3 for the Linux 5.x Models and maybe some Linux 4.x Models not stable

For Loader before 3.0.0:
- It will be like a complete rebuild of Arc -> Replace Bootimage and reconfigure to get all working
- It is possible that the NIC are ordered different than before, best to remove the static ip before update

**Arc**
- update: fix missing sn after using update mode

## 3.0.4

*2025-10-23*

**Note**
Still no DSM 7.3 for the Linux 5.x Models and maybe some Linux 4.x Models not stable

For Loader before 3.0.0:
- It will be like a complete rebuild of Arc -> Replace Bootimage and reconfigure to get all working
- It is possible that the NIC are ordered different than before, best to remove the static ip before update

**Arc**
- arc: add new full backup function (restore will only work if your old loader is > 3.0.4 -> so don't use it in this release)
- arc: optimize logic
- genArc: add more models for Arc Patch

**Addons**
- revert: update for new backup function
- tree: more rework

**Configs**
- serials: add more

**Modules**
- tree: fix more modules (sorry for the issues since we use default linux source tree)

## 3.0.3

*2025-10-18*

**Note**
Still no DSM 7.3 for the 5.x Kernel.

For Loader before 3.0.0:
- It will be like a complete rebuild of Arc -> Replace Bootimage and reconfigure to get all working
- It is possible that the NIC are ordered different than before, best to remove the static ip before update

**Arc**
- arc: unlock 7.3 for 4.x kernel
- update: fix automated update mode
- tree: multiple changes and optimization around
- directboot: fix the new directboot mode
- arcpatch: update script and fix generation
- grub: fix output
- ramdisk: cleanup script
- arc-functions: fix and cleanup

**Addons**
- eudev: fix
- notification: move from GO to C
- misc: fix
- tree: more rework

**Configs**
- platforms: update
- serials: update

**Modules**
- tree: fix for some special hardware

(there is much more work in background done, can't remember everything)

## 3.0.2

*2025-10-07*

**Note**
For Loader before 3.0.0:
- It will be like a complete rebuild of Arc -> Replace Bootimage and reconfigure to get all working
- It is possible that the NIC are ordered different than before, best to remove the static ip before update

- arc-functions: add colors to model selection
- r8152: fix?

## 3.0.1

*2025-10-06*

**Note**
For Loader before 3.0.0:
- It will be like a complete rebuild of Arc -> Replace Bootimage and reconfigure to get all working
- It is possible that the NIC are ordered different than before, best to remove the static ip before update

- arc-functions: remove flag restriction for some models
- boot: fix boot reset issue

## 3.0.0

*2025-10-05*

**Note**
- It will be like a complete rebuild of Arc -> Replace Bootimage and reconfigure to get all working
- It is possible that the NIC are ordered different than before, best to remove the static ip before update

**Summary**
- arc: full code rewrite and optimization
- addons: code rewrite and optimization
- dsm: fix dsm file download links and update extracted data for install
- modules: new modules tree (most modules are replaced by updated one)

**Arc**
- arc: make arc patch usage free again (without discord registration)
- arc: add new "Online Options" menu
  - register hwid for discord notification
  - set notification for discord and webhook
  - online config backup
  - remote assistance
  - more incoming
- arc/evo: rework the menu
- arc-functions: update and optimize functions
- arc-functions: fix offline mode
- boot: add sanity check and failsafe for booting
- boot: rework directboot (RC II)
- functions: rework and optimize functions
- init: add sanity check for usb disk
- init: add development mode
- ramdisk: fix ipv6 settings
- ramdisk: speedup patching files (RC II)
- update: new update code to make sure we replace all files
- update: more rewrite (RC III)
- tree: rename functions
- tree: add different sanity check
- tree: cleanup old code
- tree: simplify code (RC IV)
- tree: rework and fix more functions (Beta II)
- more ...

**Addons**
- acpid: update
- amepatch: remove (we have arc utils)
- cpuinfo: add GPU RAM amount to DSM
- eudev: update
- eudev: change modules copy to dsm (RC VII)
- eudev: optimize more (RC X)
- i915: fix installation and update
- misc: update and fix
- mountloader: update
- notification: update
- sensors: fix and update
- smartctl: fix
- vmtools: update
- tree: rework installation scripts
- tree: fix not reading config in arc control (FINAL)
- more ...

**Basesystem**
- move away from "Evolution" base and use "Essential" base (based on VisionZ Eternity Project) (RC XII)

**Dsm**
- tree: change pat file location for downloads from syno server while installation (old location was blocked in some region)

**Modules**
- tree: update and add new
- tree: full rework modules (RC VII)
- tree: fix mpt controller related modules (RC X)

**Modules-ex**
- tree: update and add more

**Apps**
- arc-control: fix dsm spk selection for arc control (FINAL)

**Web (xpenology.tech)**
- faq/wiki: update informations

Older releases: see https://github.com/AuxXxilium/arc/releases

