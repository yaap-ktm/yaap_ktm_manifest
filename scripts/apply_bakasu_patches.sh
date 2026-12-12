#!/usr/bin/env bash
# Reproducible patch script to integrate BakaSU + SuSFS + BBG + Droidspaces + NTSync + NoMount
# into LineageOS/android_kernel_oneplus_sm8750 for inline YAAP 17 builds.
#
# Usage: bash apply_bakasu_patches.sh /path/to/kernel/oneplus/sm8750
set -euo pipefail

KERNEL_DIR="${1:?Usage: apply_bakasu_patches.sh <kernel_dir>}"
PATCH_TMP="${PATCH_TMP:-/tmp/kpatches_yaap_ktm}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

rm -rf "$PATCH_TMP"
mkdir -p "$PATCH_TMP"
git clone --depth 1 -b gki-android15-6.6 https://gitlab.com/simonpunk/susfs4ksu.git "$PATCH_TMP/susfs4ksu"
git clone --depth 1 https://github.com/WildKernels/kernel_patches.git "$PATCH_TMP/kernel_patches"
git clone --depth 1 https://github.com/ravindu644/Droidspaces-OSS.git "$PATCH_TMP/Droidspaces-OSS"

cd "$KERNEL_DIR"

# 1. BakaSU
curl -fLSs "https://raw.githubusercontent.com/Baka-SU/BakaSU/main/kernel/setup.sh" | bash -s -- main
rm -rf KernelSU/.git

# 2. SuSFS (gki-android15-6.6)
cp -v "$PATCH_TMP/susfs4ksu/kernel_patches/fs/"* ./fs/
cp -v "$PATCH_TMP/susfs4ksu/kernel_patches/include/linux/"* ./include/linux/
patch -p1 --batch --forward --fuzz=3 < "$PATCH_TMP/susfs4ksu/kernel_patches/50_add_susfs_in_gki-android15-6.6.patch"
# Fix missing SUSFS_LOGI_RL/SUSFS_LOGE_RL stubs when CONFIG_KSU_SUSFS_ENABLE_LOG is disabled
if ! grep -q '#define SUSFS_LOGI_RL(fmt, \.\.\.)$' fs/susfs.c; then
  sed -i '/^#else$/,/^#endif$/ s/^#define SUSFS_LOGE(fmt, \.\.\.)[[:space:]]*$/#define SUSFS_LOGE(fmt, ...)\n#define SUSFS_LOGI_RL(fmt, ...)\n#define SUSFS_LOGE_RL(fmt, ...)/' fs/susfs.c
fi

# 3. Baseband Guard
curl -fLSs "https://raw.githubusercontent.com/vc-teahouse/Baseband-guard/main/setup.sh" | bash
rm -rf Baseband-guard/.git
sed -i '/^config LSM$/,/^help$/{ /^[[:space:]]*default/ { /baseband_guard/! s/selinux/selinux,baseband_guard/ } }' security/Kconfig

# 4. Droidspaces SYSVIPC KABI
patch -p1 --batch --forward --fuzz=3 < "$PATCH_TMP/Droidspaces-OSS/Documentation/resources/kernel-patches/GKI/below-kernel-6.12/001.GKI-below-6.12-fix_sysvipc_kabi_6_7_8.patch"

# 5. NTSync backport
patch -p1 --batch --forward --fuzz=3 < "$PATCH_TMP/kernel_patches/common/ntsync/ntsync_compat_android15-6.6.patch"
patch -p1 --batch --forward --fuzz=3 < "$PATCH_TMP/kernel_patches/common/ntsync/ntsync_base.patch"

# 6. NoMount
curl -fLSs "https://raw.githubusercontent.com/maxsteeel/nomount/refs/heads/dev/kernel/setup.sh" | bash -s dev
find . -mindepth 2 -name ".git" -exec rm -rf {} +

# 7. Verify zero rejects
REJ=$(find . -name "*.rej" -not -path "./.git/*")
if [ -n "$REJ" ]; then
  echo "ERROR: Found rejected patch hunks: $REJ"
  exit 1
fi

# 8. Install bakasu.config fragment
if [ -f "$SCRIPT_DIR/../bakasu.config" ]; then
  cp -v "$SCRIPT_DIR/../bakasu.config" arch/arm64/configs/vendor/oplus/bakasu.config
fi

echo "All patches applied cleanly with zero .rej conflicts!"
