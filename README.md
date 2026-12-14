# SourceLess OS &nbsp; [![bluebuild build badge](https://github.com/blue-build/template/actions/workflows/build.yml/badge.svg)](../../actions/workflows/build.yml)

**SourceLess OS** is a hardened, immutable desktop Linux distribution built with [BlueBuild](https://blue-build.org/) on top of Universal Blue's **Fedora Kinoite** (`ghcr.io/ublue-os/kinoite-main`), featuring **KDE Plasma 6 (Wayland)**, a 6-theme desktop engine led by **SourcelessGlass**, kernel/user-space lockdown controls, incremental Btrfs OTA updates, automatic GPU/eGPU & gaming driver orchestration, real-time YARA protection, a rootless Podman Terminal Sandbox, and the native **SourceLess Control Center**.

---

## Repository Structure

```text
.
├── .github/workflows/
│   ├── build.yml                 # Self-hosted OCI image build, Cosign signing, and :testing/:stable tagging
│   ├── promote-update.yml        # Manual promotion of :testing (or tagged builds) to :stable + Cosign sign
│   └── build-iso.yml             # Self-hosted 2-in-1 Live + Installer ISO build (optional GitHub 7z release)
├── recipes/
│   └── recipe.yml                # Main BlueBuild image recipe (packages, akmods nvidia-open, Flatpaks, systemd, kargs)
├── tools/
│   ├── gen-master-seed-header.py # Injects build-time MASTER_UNLOCK_SEED header for sourceless-unlock-verify
│   └── generate-master-key.py    # Operator utility for generating rolling 12-char UTC Master Rescue Keys
├── files/
│   ├── scripts/
│   │   ├── generate-sourceless-assets.sh # Build-time WAV sound suite, extra themes, icon variants & 4K wallpapers
│   │   ├── setup-permissions.sh          # Konsole/rpm-ostree wrappers, permissions, Flatpak & branding setup
│   │   ├── clean-default-themes.sh       # Removes upstream Breeze/Fedora look-and-feel packages
│   │   └── build-control-center.sh       # Compiles & installs Control Center and sourceless-unlock-verify
│   ├── sourceless-control-center/        # Native Qt6 / KF6 / C++20 / QML Settings, Hardware & Security app
│   │   ├── CMakeLists.txt
│   │   └── src/
│   │       ├── main.cpp                  # CLI page routing & QML engine bootstrap
│   │       ├── SystemBackend.{h,cpp}     # System/OTA, Hardware/eGPU/MOK, Display, Network, BT, CUPS, Apps, Security
│   │       ├── ControlCenter.qml         # Frameless multi-page UI with live search and theme sync
│   │       └── icons/                    # Embedded SVG icon resources
│   └── system/                           # Files overlaid directly onto `/` of the target OS image
│       ├── etc/                          # Anaconda profile, Flatpak filters, modprobe.d, NM Wi-Fi, polkit, sudoers, sysctl, systemd, udev, YARA rules
│       └── usr/
│           ├── bin/                      # Hardware manager, Btrfs OTA updater, fleet/job agent, OOBE, theme switcher, sandbox, guards & unlock tools
│           ├── lib/                      # Systemd units (`sourceless-fix-home.service`) & metadata paths
│           └── share/                    # Desktop entries, Anaconda WebUI (`sourceless/installer/`), themes, icons, sounds, wallpapers & plasmoids
├── installer-config.toml                 # Anaconda kickstart settings (graphical install, locked root account)
└── cosign.pub                            # Public key for verifying signed container images
```

---

## Key Architecture & Components

### Security, Lockdown & Fleet Management
* **Kernel, Boot & Network Hardening**: Enforces `lockdown=integrity` via kernel arguments ([recipes/recipe.yml](recipes/recipe.yml)), restrictive `sysctl` parameters ([99-sourceless-security.conf](files/system/etc/sysctl.d/99-sourceless-security.conf)), disabled virtual TTYs ([disable-tty.conf](files/system/etc/systemd/logind.conf.d/disable-tty.conf)), and DNS-over-TLS + DNSSEC ([10-sourceless-dns.conf](files/system/etc/systemd/resolved.conf.d/10-sourceless-dns.conf)).
* **Zero-Prompt Standard User Wi-Fi**: NetworkManager system-wide PSK storage and Polkit rules ([10-sourceless-wifi.conf](files/system/etc/NetworkManager/conf.d/10-sourceless-wifi.conf), [10-sourceless-security.rules](files/system/etc/polkit-1/rules.d/10-sourceless-security.rules), [kwalletrc](files/system/etc/xdg/kwalletrc)) allow non-admin users to connect to Wi-Fi networks without root password or KWallet secret errors.
* **Gated Host Terminal & Rootless Sandbox**: Relocates `/usr/bin/konsole` behind a policy wrapper (`konsole.real`) and enforces `sourceless-shell-guard.sh` unless a support or rescue session is active. Standard users can run an isolated Ubuntu 24.04 LTS CLI environment anytime via [sourceless-terminal-sandbox](files/system/usr/bin/sourceless-terminal-sandbox) and [sourceless-terminal-sandbox-entry](files/system/usr/bin/sourceless-terminal-sandbox-entry) (rootless Podman container mapped only to `~/Sandbox`, dynamic CPU/RAM caps, auto-stops to 0 MB RAM on close).
* **Fleet Telemetry, Remote Jobs, Support & Master Rescue Key**: [sourceless-client-boot.sh](files/system/usr/bin/sourceless-client-boot.sh) reports hardware/security telemetry, rotates per-device unlock secrets, executes signed fleet playbooks via [sourceless-job-runner](files/system/usr/bin/sourceless-job-runner), and prompts the active desktop user via [sourceless-support-dialog.py](files/system/usr/bin/sourceless-support-dialog.py) (with `kdialog` fallback) before launching RustDesk. For offline/unenrolled recovery, [sourceless-unlock](files/system/usr/bin/sourceless-unlock) and [sourceless-emergency-terminal](files/system/usr/bin/sourceless-emergency-terminal) validate rolling 12-character UTC Master Rescue Keys generated with [generate-master-key.py](tools/generate-master-key.py) against the build-time seed embedded by [gen-master-seed-header.py](tools/gen-master-seed-header.py) into `sourceless-unlock-verify`.
* **Real-Time Malware Protection**: `sourceless-shield.service` ([sourceless-downloads-watcher](files/system/usr/bin/sourceless-downloads-watcher)) monitors `~/Downloads` and `~/.config/autostart` with `inotifywait`, scanning new files with [sourceless-guard](files/system/usr/bin/sourceless-guard) and YARA rules ([rules](files/system/etc/sourceless/rules)), quarantining threats to `/var/quarantine` with live fleet alerts and scheduled cleanup (`sourceless-quarantine-purge.timer`). Untrusted desktop payloads can also be isolated with [sourceless-sandbox](files/system/usr/bin/sourceless-sandbox) (`bubblewrap`).

### Universal Hardware, Gaming & eGPU Stack (`sourceless-hw-manager`)
* **On-Demand NVIDIA Open Modules & eGPU Stability**: Includes pre-built, MOK-signed `nvidia-open` kernel modules via BlueBuild `akmods` ([recipes/recipe.yml](recipes/recipe.yml)). Kernel modules remain dormant on systems without NVIDIA hardware ([60-sourceless-nvidia-ondemand.conf](files/system/etc/modprobe.d/60-sourceless-nvidia-ondemand.conf)) and load dynamically via [sourceless-hw-manager](files/system/usr/bin/sourceless-hw-manager) and udev hotplug rules ([90-sourceless-hw-watch.rules](files/system/etc/udev/rules.d/90-sourceless-hw-watch.rules)). [zz-sourceless-nvidia-pm.conf](files/system/etc/modprobe.d/zz-sourceless-nvidia-pm.conf) and sysfs PCIe/ASPM stabilization prevent external PCIe/Mind Link GPUs (validated on Khadas Mind + Mind Graphics RTX 5060 Ti) from dropping off the bus (`NV_ERR_GPU_IS_LOST`).
* **Automatic dGPU Routing & Safe eGPU Eject**: Resolves canonical `/dev/dri/cardX` DRM nodes (passed to Plasma and SDDM via [10-sourceless-gpu.conf](files/system/etc/systemd/system/sddm.service.d/10-sourceless-gpu.conf)) and configures `__NV_PRIME_RENDER_OFFLOAD`, `__GLX_VENDOR_LIBRARY_NAME`, `VK_LOADER_DRIVERS_SELECT`, `DRI_PRIME`, and `LIBVA_DRIVER_NAME` automatically so external displays and 3D/Vulkan/Proton apps route to the dGPU, while supporting safe PCIe module unload and detach via `safe-eject-egpu`.
* **1-Click Secure Boot MOK Enrollment**: Non-interactive MOK queuing via `mokutil --import <cert> --hash-file` (`enroll-mok`), surfaced directly in the Control Center even before an eGPU is docked, with pending-reboot detection (`nvidiaMokPending`).
* **Gaming & Curated Flatpak Remotes**: Bundles 64-bit/32-bit Vulkan + Mesa drivers, GameMode, Gamescope, MangoHud, `steam-devices`, and kernel sysctl tuning ([95-sourceless-gaming.conf](files/system/etc/sysctl.d/95-sourceless-gaming.conf)). Removes `PackageKit` and `fwupd`; enforces `--subset=verified` on the primary `flathub` remote alongside a strict gaming allowlist (`flathub-gaming` via [sourceless-gaming.filter](files/system/etc/flatpak/sourceless-gaming.filter): Steam, Heroic, Lutris, ProtonUp-Qt, Bottles, and Moonlight).

### Incremental Btrfs OTA Updates & Release Channels
* **Self-Hosted Zot Registry & Channels**: Images are published and signed with Cosign to `updates.srcdev.site/sourceless/sourceless-os` across `:testing` ([build.yml](.github/workflows/build.yml)) and `:stable` ([promote-update.yml](.github/workflows/promote-update.yml)) streams.
* **Atomic Snapshots & Boot Health Rollback**: [sourceless-os-updater](files/system/usr/bin/sourceless-os-updater) stages OCI updates in the background (`sourceless-update-stage.timer`), creates read-only Btrfs snapshots (`/.snapshots/pre-update-*`) before applying changes on reboot (`sourceless-update-apply.service`), and verifies boot health via [sourceless-boot-health](files/system/usr/bin/sourceless-boot-health). Includes an `/usr/bin/rpm-ostree` compatibility wrapper ([setup-permissions.sh](files/scripts/setup-permissions.sh)).

### Installer, First-Boot OOBE & Desktop Themes
* **Live USB Anaconda Wi-Fi Setup**: Extends Anaconda WebUI ([sourceless-installer-helper.py](files/system/usr/bin/sourceless-installer-helper.py), [sourceless-webui.js](files/system/usr/share/sourceless/installer/sourceless-webui.js), [sourceless-webui.css](files/system/usr/share/sourceless/installer/sourceless-webui.css)) with integrated Wi-Fi & Network configuration, transferring saved NetworkManager connections into the installed system via [sourceless-fix-home.sh](files/system/usr/bin/sourceless-fix-home.sh).
* **First-Boot OOBE & Welcome Center**: [sourceless-oobe.py](files/system/usr/bin/sourceless-oobe.py) and [sourceless-oobe-apply](files/system/usr/bin/sourceless-oobe-apply) provision network settings, primary human user (`users` group membership materialized for NOPASSWD sudoers hardware helpers), and initial visual theme before launching [sourceless-welcome](files/system/usr/bin/sourceless-welcome).
* **Multi-Theme Engine (`SourcelessGlass` + 5 Variants)**: [generate-sourceless-assets.sh](files/scripts/generate-sourceless-assets.sh) and [sourceless-apply-theme](files/system/usr/bin/sourceless-apply-theme) provide live switching across 6 themes (`SourcelessGlass`, `SourcelessLunaria`, `SourcelessCrimson`, `SourcelessAurora`, `SourcelessSolaris`, `SourcelessObsidian`) with matching Frosted Bento icon packs, branded 4K wallpapers, custom SDDM theme, and `org.sourceless.start` / `org.sourceless.clock` Plasma 6 widgets—without closing user apps.

### SourceLess Control Center
Built with Qt6, Kirigami, and C++20 ([files/sourceless-control-center](files/sourceless-control-center)) via [build-control-center.sh](files/scripts/build-control-center.sh), providing Home overview, System & OTA Release Channels (`stable`/`testing`), Hardware/Drivers/eGPU controls (routing mode, Rescan, Safe Eject, Secure Boot MOK enrollment), Display scaling/Night Light, PipeWire audio, NetworkManager Wi-Fi, Bluetooth, CUPS printers, Personalization (live 6-theme switcher), Flatpak app management, Terminal Sandbox launch/reset, Accessibility, and live Security/Tamper status.

---

## Installation, ISO Generation & Verification

### Live + Installer ISO
Trigger the **Build ISO** workflow ([build-iso.yml](.github/workflows/build-iso.yml)) via `workflow_dispatch`. It builds a 2-in-1 Live/Installer ISO from `updates.srcdev.site/sourceless/sourceless-os:latest` on the self-hosted runner (and optionally splits it into 7z volumes for GitHub Releases when `publish_github_release` is enabled).

### Promote Testing Build to Stable
Run [promote-update.yml](.github/workflows/promote-update.yml) via `workflow_dispatch` (default source tag `testing`) to copy and Cosign-sign the validated image onto `updates.srcdev.site/sourceless/sourceless-os:stable`.

### Check or Trigger OTA Updates on a Device
```bash
sudo sourceless-os-updater status
sudo sourceless-os-updater check-and-stage --force
```

### Image Signature Verification
```bash
cosign verify --key cosign.pub updates.srcdev.site/sourceless/sourceless-os:stable
```
