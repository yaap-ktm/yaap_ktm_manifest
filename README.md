# OnePlus Ace 6 (`ktm` / `PLQ110`) — YAAP 17 (`seventeen`) Local Manifest & Bringup Kit

Local manifest, build automation scripts, and inline **BakaSU + SuSFS + NoMount + BBG + NTSync + Droidspaces** kernel configuration for bringing up **YAAP 17 (`seventeen`, Android 17 + GApps)** on **OnePlus Ace 6 (`ktm`, SM8750 / `sun`)**.

## Related Open-Source Repositories

| Role | Repository | Branch |
| :--- | :--- | :--- |
| Device Tree (`ktm`) | [`meanlint/device_oneplus_ktm`](https://github.com/meanlint/device_oneplus_ktm) | `seventeen` |
| Common Tree (`sm8750-common`) | [`meanlint/device_oneplus_sm8750-common`](https://github.com/meanlint/device_oneplus_sm8750-common) | `seventeen` |
| OnePlus Hardware HAL | [`meanlint/hardware_oplus`](https://github.com/meanlint/hardware_oplus) | `seventeen` |
| Pre-patched Inline Kernel | [`meanlint/kernel_oneplus_sm8750`](https://github.com/meanlint/kernel_oneplus_sm8750) | `seventeen-bakasu` |
| Proprietary Blobs | `TheMuppets/proprietary_vendor_oneplus_{ktm,sm8750-common}` | `lineage-24.0` |
| Kernel DTBs & Modules | `LineageOS/android_kernel_oneplus_sm8750-{devicetrees,modules}` | `lineage-24.0` |

## Quick Build (Ubuntu 24.04 x86_64, 64GB RAM, 500GB SSD/NVMe)

```bash
mkdir -p ~/yaap && cd ~/yaap
repo init -u https://github.com/yaap/manifest.git -b seventeen --git-lfs --depth=1
mkdir -p .repo/local_manifests
curl -fsSL https://raw.githubusercontent.com/meanlint/yaap_ktm_manifest/seventeen/ktm.xml \
  -o .repo/local_manifests/ktm.xml
repo sync -c --no-clone-bundle --no-tags -j$(nproc)

source build/envsetup.sh
export TARGET_BUILD_GAPPS=true
export KBUILD_BUILD_USER="build-user"
export KBUILD_BUILD_HOST="build-host"
lunch yaap_ktm-userdebug
m yaap -j$(nproc)
```

Or run the all-in-one Ubuntu 24.04 cloud bootstrap script inside `tmux`:

```bash
bash scripts/cloud_build_yaap.sh userdebug
```

## Included Scripts

- [`ktm.xml`](ktm.xml) — Verified YAAP 17 local manifest adding SM8750 QCOM-CAF HALs, `sepolicy_vndr/sm8750`, `libqspa`, `commonsys/audio`, and upgrading outdated `lineage-22.x` QCOM repos (`thermal`, `bootctrl`, `sepolicy`, `display`, `st-hal-ar`, `healthd-ext`) to `lineage-24.0`.
- [`bakasu.config`](bakasu.config) — Independent Kconfig fragment merged via `TARGET_KERNEL_CONFIG += vendor/oplus/bakasu.config`.
- [`scripts/apply_bakasu_patches.sh`](scripts/apply_bakasu_patches.sh) — Reproducible patch script for rebasing `kernel_oneplus_sm8750` on future upstream LineageOS updates.
- [`scripts/aws_spot_launch.sh`](scripts/aws_spot_launch.sh) — AWS EC2 Spot live price advisor, quota checker, safe Spot launcher (`DeleteOnTermination=true`), and cleanup verifier.
- [`scripts/cloud_build_yaap.sh`](scripts/cloud_build_yaap.sh) — One-shot Ubuntu 24.04 cloud build script (NVMe auto-mount, deps, sync, ccache, build, config verification).
- [`scripts/local_verify_device.sh`](scripts/local_verify_device.sh) — Post-flash ADB verification & boot crash/SELinux AVC log collector.

## Notes for Flashing & Root

- Because the BakaSU + SuSFS + NoMount + BBG + NTSync + Droidspaces kernel and all `/vendor_dlkm/*.ko` modules are compiled inline together, **do not patch `init_boot.img` with an LKM and do not flash an external AnyKernel3 zip**—simply install the BakaSU Manager app after booting.
- Never commit release signing private keys (`~/.android-certs`) or cloud credentials to any public repository.
