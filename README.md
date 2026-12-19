# MSI A520M-A PRO (Ryzen 5 5500 + Radeon RX 560) — macOS 26 Tahoe

[![macOS](https://img.shields.io/badge/macOS-26%20Tahoe%20(26.7.4)-0071e3?logo=apple&logoColor=white)](https://github.com/cnkzlyr/msi-a520m-ryzen5500-rx560-tahoe)
[![CPU](https://img.shields.io/badge/CPU-AMD%20Ryzen%205%205500%20(Cezanne)-ed1c24?logo=amd&logoColor=white)](https://github.com/cnkzlyr/msi-a520m-ryzen5500-rx560-tahoe)
[![dGPU](https://img.shields.io/badge/dGPU-Radeon%20RX%20560%204GB%20(1002%3A67FF)%20Native%20Metal%20%2B%20120Hz-ed1c24)](DOCS/DONANIM-VE-EFI.md)
[![OpenCore](https://img.shields.io/badge/Bootloader-OpenCore%201.0.8-black)](EFI/OC)

Complete, `ocvalidate`-clean **OpenCore 1.0.8 RELEASE** EFI, USB installer guide, and post-install scripts for running **macOS 26 Tahoe** on an **AMD Ryzen desktop** with **native Metal + H.264/HEVC hardware acceleration on the RX 560**, **1080p @ 120 Hz**, **working onboard audio on Tahoe (no AppleHDA) via SimpleHDA**, **Gigabit Ethernet**, **Bluetooth**, **TRIM**, **full SIP enabled**, and **triple boot (macOS + Windows + Fedora)** from a single SSD.

> 🇹🇷 **Türkçe detaylı dokümantasyon:** [`DOCS/DONANIM-VE-EFI.md`](DOCS/DONANIM-VE-EFI.md) · [`usb-kurulum/USB-HAZIRLAMA.md`](usb-kurulum/USB-HAZIRLAMA.md) · [`DOCS/SORUN-GIDERME.md`](DOCS/SORUN-GIDERME.md) · [`DOCS/SAFARI-EIMZA.md`](DOCS/SAFARI-EIMZA.md)

> [!IMPORTANT]
> **SMBIOS Privacy Notice:** Personal SMBIOS fields (`MLB`, `SystemSerialNumber`, `SystemUUID`, `ROM`) in [`EFI/OC/config.plist`](EFI/OC/config.plist) are **replaced with placeholders**. Generate your own `MacPro7,1` values with [GenSMBIOS](https://github.com/corpnewt/GenSMBIOS) before signing into Apple ID / iCloud / iMessage.

> [!WARNING]
> **Ryzen core count:** The AMD-OSX kernel patches use a **user-specified core count** (`cpuid_cores_per_package`) set for the **6-core Ryzen 5 5500**. If your CPU has a different number of physical cores, edit those patches (see the [AMD_Vanilla](https://github.com/AMD-OSX/AMD_Vanilla) instructions) or the system will not boot.

---

## Hardware Compatibility Matrix

Verified on **MSI A520M-A PRO** running **macOS 26.7.4 (`25G429`)**:

| Component | Hardware / PCI ID | Status | Details & Driver Stack |
| :--- | :--- | :---: | :--- |
| **Motherboard** | MSI A520M-A PRO (`1462:7C96`) | ✅ | `SSDT-CPUR.aml` + `SSDT-EC-USBX-DESKTOP.aml` |
| **CPU** | AMD Ryzen 5 5500 (6C / 12T, Cezanne / Zen 3) | ✅ | AMD-OSX kernel patches (25 entries) + `ProvideCurrentCpuInfo` + `ForgedInvariant 1.5.0` (TSC sync) + `AppleMCEReporterDisabler` + `RestrictEvents` (correct CPU name) |
| **dGPU** | ASUS Radeon RX 560 4 GB (`1002:67FF` rev `C1`, Polaris 21 / Baffin) | ✅ | **Native** Metal (`AMDMTLBronzeDriver`) + H.264/HEVC hardware encode/decode (`AMDRadeonVADriver2`) + **1080p @ 120 Hz** + `WhateverGreen 1.7.1` |
| **Onboard Audio** | Realtek ALC897 (`1022:15E3` / `1462:9C96`) | ✅ | Tahoe dropped AppleHDA → `SimpleHDA 1.0.3` + `SimpleHDA-HAL-1.0.3.pkg` + `AppleALC 1.9.8` (`alcid=98`) |
| **HDMI Audio** | RX 560 HDMI (`1002:AAE0`) | ✅ | Native |
| **Ethernet** | Realtek RTL8111/8168 (`10EC:8168`) | ✅ | `RealtekRTL8111 3.0.4` |
| **Bluetooth** | CSR8510 A10 USB dongle (`0A12:0001`) | ✅ | `BlueToolFixup 2.7.2` + `-btlfxallowanyaddr` |
| **USB** | AMD 500 Series (`PTXH`) + CPU (`XHC0` / `XHC1`) | ✅ | Custom `USBMap.kext` (within the 15-port limit) |
| **Storage** | Verbatim Vi550 S3 256 GB SATA SSD | ✅ | `ThirdPartyDrives` (**TRIM on**) + `ExternalDiskIcons` |
| **SIP** | — | ✅ | **Fully enabled** (`csr-active-config = 00000000`), no AMFI tweaks needed |
| **Wi-Fi** | None installed | ➖ | Not tested (desktop on Ethernet) |
| **Sleep / CPU Power Management** | — | 🟡 | `AMDRyzenCPUPowerManagement` / `SMCAMDProcessor` are **intentionally not used** (unmaintained, cause random panics on Darwin 25). No CPU temp/frequency sensors in macOS |

---

## Verified Snapshot

```text
OS:         macOS 26.7.4 (25G429), OpenCore 1.0.8 RELEASE, SMBIOS MacPro7,1
Graphics:   Radeon RX 560 4 GB — Metal Supported, VideoToolbox H.264/HEVC HW
Display:    ASUS VA249HG 1920 x 1080 @ 120 Hz (HDMI, Full RGB 4:4:4 EDID override)
Audio:      ALC897 via SimpleHDA (line out / mic) + HDMI audio
boot-args:  alcid=98 shda-lang=tr -btlfxallowanyaddr
```

---

## Installation Guide

### Prerequisites
- **BIOS (MSI A520M-A PRO):** Fast Boot **off**, Secure Boot **off**, UEFI only (CSM off), Above 4G Decoding **on**, Re-Size BAR **off**, SATA **AHCI**, XHCI Hand-off **on**, Serial/Parallel port **off**. Full table → [`DOCS/DONANIM-VE-EFI.md`](DOCS/DONANIM-VE-EFI.md).
- A USB stick (4 GB+) and your own `MacPro7,1` SMBIOS.

### Step 1: Create the Installer USB (Online Recovery — ~900 MB)
```sh
git clone --depth=1 https://github.com/acidanthera/OpenCorePkg.git /tmp/OpenCorePkg
python3 /tmp/OpenCorePkg/Utilities/macrecovery/macrecovery.py \
  -b Mac-27AD2F918AE68F61 -m 00000000000000000 download
```
1. Format the USB as **GPT + FAT32**.
2. Copy this repo's [`EFI/`](EFI) folder and the downloaded `com.apple.recovery.boot/` folder to the USB root.
3. Fill in your SMBIOS in `EFI/OC/config.plist` → `PlatformInfo → Generic`.

An **offline (UnPlugged)** method using `InstallAssistant.pkg` is also documented in [`usb-kurulum/USB-HAZIRLAMA.md`](usb-kurulum/USB-HAZIRLAMA.md).

### Step 2: Install macOS
Boot with **F11** → USB → **macOS Recovery**, erase the target partition as **APFS** in Disk Utility, and install Tahoe.

### Step 3: Post-Install (Core)
```sh
git clone https://github.com/cnkzlyr/msi-a520m-ryzen5500-rx560-tahoe.git ~/tahoe-desktop
cd ~/tahoe-desktop
chmod +x scripts/*.sh scripts/*.py

sudo installer -pkg usb-kurulum/SimpleHDA-HAL-1.0.3.pkg -target /   # Onboard audio HAL (required on Tahoe)
bash scripts/1-ssd-efi-kur.sh                                       # Copy OpenCore to the SSD EFI (USB-less boot)
bash scripts/2-donanim-kontrol.sh                                   # Hardware, kexts & boot-args health check
```

> [!CAUTION]
> `1-ssd-efi-kur.sh` was written for **my disk layout** (`disk0s1` = shared EFI with Windows, `disk0s3` = separate Fedora EFI). It backs up the old EFI to `~/Downloads/SSD_EFI_BACKUP_*` and leaves `EFI/Microsoft` alone, but **read it and check your `diskutil list` before running it**. Keep a working OpenCore USB as a recovery key.

### Step 4: Optional Desktop Tweaks
```sh
bash scripts/5-mac-mouse-fix-kur.sh      # Mac Mouse Fix 2.2.6: 120 Hz smooth scrolling, cursor untouched
bash scripts/6-rgb-ekran-netlik-fix.sh   # Full RGB 4:4:4 EDID override for ASUS VA249HG over HDMI
```
`6-rgb-ekran-netlik-fix.sh` targets the **ASUS VA249HG** (vendor `6b3`, product `24de`). If your HDMI monitor also looks blurry in YCbCr/TV mode, adapt the vendor/product IDs in the script.

---

## Triple Boot (macOS + Windows + Fedora) & MSI UEFI Notes

- `disk0s1` (EFI): `EFI/OC` (OpenCore), `EFI/Microsoft` (Windows), `EFI/BOOT/BOOTx64.efi` (OpenCore).
- `disk0s3` (EFI): Fedora (`\EFI\fedora\shimx64.efi`), shown directly in the OpenCore picker as **Fedora Linux** via `Misc → Entries`.
- `LauncherOption = Full` registers OpenCore as the first entry in the MSI UEFI boot list.
- **If you see a `grub>` prompt after unplugging the USB:** run `1-ssd-efi-kur.sh` (it chains a stale `EFI/fedora/grub.cfg` to OpenCore), then boot OpenCore once via **F11** so MSI writes a permanent NVRAM entry. More → [`DOCS/SORUN-GIDERME.md`](DOCS/SORUN-GIDERME.md).

---

## Post-Install Tips & Troubleshooting

### Recommended Tweaks
- **Safari 120 FPS:** *Safari → Settings → Advanced → Show features for web developers*, then uncheck **Prefer Page Rendering Updates near 60fps** under *Feature Flags*.
- **Crisp text on a 1080p screen:** `6-rgb-ekran-netlik-fix.sh` also sets `AppleFontSmoothing=0`.
- **Why no `AMDRyzenCPUPowerManagement`?** Upstream hasn't been updated since 2024 and causes random kernel panics and sleep crashes on Tahoe. It's left out on purpose.

### Quick Checks
```sh
bash scripts/2-donanim-kontrol.sh                       # kexts, GPU, audio, USB, boot-args overview
system_profiler SPDisplaysDataType | grep -E "Chipset|Metal|Resolution"
kextstat | grep -E "Lilu|WhateverGreen|SimpleHDA|AppleALC|RealtekRTL8111"
```

---

## 🇹🇷 Turkey-Specific Extras (Optional — UYAP / e-İmza for Lawyers)

These scripts are for Turkish lawyers using **UYAP** and a USB **e-signature token**. Skip them if that's not you.

| Script | What it does |
| :--- | :--- |
| [`scripts/3-eimza-safari-kur.sh`](scripts/3-eimza-safari-kur.sh) | AKİS 6.8.13 + ArkSigner, headless `eimza-tray.jar` (no Dock icon) with Temurin JRE 21, local CA + **HTTPS :5977 bridge** so UYAP e-signing works **in Safari** without the official app. Details → [`DOCS/SAFARI-EIMZA.md`](DOCS/SAFARI-EIMZA.md) |
| [`scripts/4-uyap-caneditor-kur.sh`](scripts/4-uyap-caneditor-kur.sh) | UYAP Doküman Editörü (modern build) with an `apple-eawt` shim for Java 14, macOS `.icns` icons, and CanEditor. Pulls from separate repos; set `GITHUB_TOKEN` if those are private |
| [`scripts/0-hepsi-kur.sh`](scripts/0-hepsi-kur.sh) | Runs every step above in one go (**my personal setup**: review before using) |

---

## Repository Structure

| Path | Description |
| :--- | :--- |
| [`EFI/`](EFI) | `ocvalidate`-clean OpenCore 1.0.8 RELEASE EFI (`EFI/OC` + `EFI/BOOT/BOOTx64.efi`, SMBIOS placeholders, 11 kexts, quiet boot) |
| [`usb-kurulum/`](usb-kurulum) | Online/offline USB guide, `UnPlugged.command`, `SimpleHDA-HAL-1.0.3.pkg` |
| [`scripts/`](scripts) | SSD EFI install, hardware check, smooth scrolling, RGB EDID fix, and the optional UYAP / e-İmza scripts |
| [`safari/`](safari) | Userscript for Safari UYAP e-signing (`uyap-safari-eimza.user.js`) |
| [`DOCS/`](DOCS) | Hardware & BIOS / EFI details, troubleshooting, Safari e-İmza architecture (Turkish) |

---

## Kexts & Versions

| Kext | Version | Purpose |
| :--- | :--- | :--- |
| `Lilu` | 1.7.2 | Patching engine |
| `VirtualSMC` | 1.3.8 | SMC emulation |
| `WhateverGreen` | 1.7.1 | RX 560 (Polaris) fixes |
| `AppleALC` | 1.9.8 | ALC897 layout (`alcid=98`) |
| `SimpleHDA` | 1.0.3 | HDA audio on Tahoe (`MinKernel 25.0.0`) |
| `RealtekRTL8111` | 3.0.4 | Gigabit Ethernet |
| `RestrictEvents` | 1.1.6 | MacPro7,1 memory warning off + CPU name |
| `AppleMCEReporterDisabler` | 1.2 | Prevents MCE panics on AMD |
| `ForgedInvariant` | 1.5.0 | TSC sync on Cezanne |
| `BlueToolFixup` | 2.7.2 | CSR8510 USB Bluetooth |
| `USBMap` | 1.0 | Custom port map for this board |

---

## Credits & Acknowledgments

- **[Acidanthera](https://github.com/acidanthera)**: [OpenCorePkg](https://github.com/acidanthera/OpenCorePkg), [Lilu](https://github.com/acidanthera/Lilu), [VirtualSMC](https://github.com/acidanthera/VirtualSMC), [WhateverGreen](https://github.com/acidanthera/WhateverGreen), [AppleALC](https://github.com/acidanthera/AppleALC), [RestrictEvents](https://github.com/acidanthera/RestrictEvents), [BrcmPatchRAM](https://github.com/acidanthera/BrcmPatchRAM) (`BlueToolFixup`).
- **[AMD-OSX / AMD_Vanilla](https://github.com/AMD-OSX/AMD_Vanilla)**: Ryzen kernel patches (algrey, Shaneee & team).
- **[laobamac/SimpleHDA](https://github.com/laobamac/SimpleHDA)**: Onboard HDA audio on macOS 26 Tahoe.
- **[Mieze/RTL8111_driver_for_OS_X](https://github.com/Mieze/RTL8111_driver_for_OS_X)**: Realtek Gigabit Ethernet.
- **[ForgedInvariant](https://github.com/ChefKissInc/ForgedInvariant)** (ChefKiss): TSC synchronization for AMD.
- **AppleMCEReporterDisabler**, **[CorpNewt](https://github.com/corpnewt)** (`GenSMBIOS`, `USBMap`, `SSDTTime`) and the **[Dortania OpenCore Install Guide](https://dortania.github.io/OpenCore-Install-Guide/)**.
- **[Mac Mouse Fix](https://github.com/noah-nuebling/mac-mouse-fix)**: smooth scrolling.

---

## Licenses

- Original scripts and documentation in this repository are provided for personal/community use.
- Kexts in [`EFI/OC/Kexts/`](EFI/OC/Kexts), OpenCore binaries and `SimpleHDA-HAL-1.0.3.pkg` remain under their respective upstream licenses.
- UYAP, AKİS, ArkSigner and Adalet e-İmza components are **not** redistributed here; the scripts download them from their official sources.
