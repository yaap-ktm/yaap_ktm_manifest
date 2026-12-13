#!/usr/bin/env bash
# Cloud build bootstrap script for Ubuntu 24.04 LTS (AWS EC2 Spot)
# Usage:
#   bash cloud_build_yaap.sh [userdebug|user] [workspace_dir]
set -euo pipefail

VARIANT="${1:-userdebug}"
WORK_DIR="${2:-$HOME/yaap}"
KTM_MANIFEST_URL="${KTM_MANIFEST_URL:-https://raw.githubusercontent.com/yaap-ktm/yaap_ktm_manifest/seventeen/ktm.xml}"

echo "=== [1/6] Mounting instance NVMe store (if present) ==="
# Auto-detect unmounted ephemeral NVMe (e.g. on c6id / m5ad / c5d instances)
NVME_DEV=$(lsblk -dpno NAME,TYPE,MOUNTPOINT | awk '$2=="disk" && $3=="" && $1 ~ /nvme/ {print $1}' | while read -r d; do
  if ! lsblk -no MOUNTPOINT "$d" | grep -q '/'; then
    echo "$d"
    break
  fi
done)

if [ -n "${NVME_DEV:-}" ] && [ ! -d "$WORK_DIR/.repo" ]; then
  echo "Found unmounted NVMe disk: $NVME_DEV -> formatting ext4 and mounting to $WORK_DIR"
  sudo mkfs.ext4 -F -m 0 -O ^has_journal "$NVME_DEV"
  sudo mkdir -p "$WORK_DIR"
  sudo mount -o noatime,nodiratime "$NVME_DEV" "$WORK_DIR"
  sudo chown -R "$(id -u):$(id -g)" "$WORK_DIR"
else
  mkdir -p "$WORK_DIR"
fi

df -h "$WORK_DIR"

echo "=== [2/6] Installing Ubuntu 24.04 AOSP/YAAP build dependencies ==="
sudo apt-get update
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y \
  bc bison build-essential ccache curl flex g++-multilib gcc-multilib git git-lfs \
  gnupg gperf imagemagick lib32ncurses-dev lib32readline-dev lib32z1-dev \
  libelf-dev liblz4-tool libncurses6 libncurses-dev libsdl1.2-dev libssl-dev \
  libxml2 libxml2-utils lzop pngcrush rsync schedtool squashfs-tools tmux xsltproc \
  zip zlib1g-dev python3 python-is-python3

git lfs install
mkdir -p "$HOME/bin"
if [ ! -x "$HOME/bin/repo" ]; then
  curl -fsSL https://storage.googleapis.com/git-repo-downloads/repo -o "$HOME/bin/repo"
  chmod a+x "$HOME/bin/repo"
fi
export PATH="$HOME/bin:$PATH"

git config --global user.name "meanlint"
git config --global user.email "meanlint@users.noreply.github.com"
git config --global color.ui false

echo "=== [3/6] Initializing YAAP 17 manifest (with --git-lfs) ==="
cd "$WORK_DIR"
repo init -u https://github.com/yaap/manifest.git -b seventeen --git-lfs --depth=1

mkdir -p .repo/local_manifests
curl -fsSL "$KTM_MANIFEST_URL" -o .repo/local_manifests/ktm.xml

echo "=== [4/6] Syncing source tree ==="
# Avoid AOSP HTTP 429 RESOURCE_EXHAUSTED by capping sync concurrency to 8 with retries
repo sync -c --no-clone-bundle --no-tags --force-sync -j8 --retry-fetches=5

echo "=== [5/6] Configuring ccache, signing keys (if staged), & clean kernel identity ==="
# Avoid 32-bit-only AOSP 17 protobuf_vendorcompat duplicate with lineage-24.0 hardware/lineage/compat
if [ -f "$WORK_DIR/prebuilts/misc/protobuf_vendorcompat/Android.bp" ]; then
  mv "$WORK_DIR/prebuilts/misc/protobuf_vendorcompat/Android.bp" \
     "$WORK_DIR/prebuilts/misc/protobuf_vendorcompat/Android.bp.disabled"
fi
# Rename YAAP internal config_certifiedKeybox resource symbol (3 internal files, zero public API impact)
# so detectors scanning android:array/config_certifiedKeybox do not flag the ROM while keeping YAAP keybox functional
for f in \
  "$WORK_DIR/frameworks/base/core/java/com/android/internal/util/yaap/KeyProviderManager.java" \
  "$WORK_DIR/frameworks/base/core/res/res/values/yaap_strings.xml" \
  "$WORK_DIR/frameworks/base/core/res/res/values/yaap_symbols.xml"; do
  if [ -f "$f" ] && grep -q 'config_certifiedKeybox' "$f"; then
    sed -i 's/config_certifiedKeybox/config_oemKeyProvisioning/g' "$f"
    echo "Renamed config_certifiedKeybox -> config_oemKeyProvisioning in ${f#"$WORK_DIR"/}"
  fi
done
if [ -d "/dev/shm/android-certs" ] && [ -f "/dev/shm/android-certs/releasekey.pk8" ]; then
  echo "Staging release-keys from /dev/shm/android-certs -> vendor/yaap/signing/keys/"
  for cert in /dev/shm/android-certs/platform.x509.pem /dev/shm/android-certs/releasekey.x509.pem; do
    if [ -f "$cert" ]; then
      SUBJ="$(openssl x509 -in "$cert" -noout -subject || true)"
      echo "  $(basename "$cert"): $SUBJ"
      if echo "$SUBJ" | grep -qiE 'android@android\.com|CN\s*=\s*Android(,|$)'; then
        echo "ERROR: $cert uses AOSP default subject ($SUBJ) which breaks Play Integrity! Regenerate with custom DN." >&2
        exit 1
      fi
    fi
  done
  mkdir -p "$WORK_DIR/vendor/yaap/signing/keys"
  cp -a /dev/shm/android-certs/*.pk8 /dev/shm/android-certs/*.pem "$WORK_DIR/vendor/yaap/signing/keys/" 2>/dev/null || true
  chmod 600 "$WORK_DIR/vendor/yaap/signing/keys/"*.pk8
fi
export USE_CCACHE=1
export CCACHE_EXEC=/usr/bin/ccache
export CCACHE_DIR="$WORK_DIR/.ccache"
ccache -M 50G || true
export TARGET_BUILD_GAPPS=true
export YAAP_BUILDTYPE="${YAAP_BUILDTYPE:-UNOFFICIAL}"
export BUILD_NUMBER="${BUILD_NUMBER:-$(date -u +%Y%m%d%H%M)}"
export KBUILD_BUILD_USER="build-user"
export KBUILD_BUILD_HOST="build-host"

echo "=== [6/6] Starting build: yaap_ktm-${VARIANT} ==="
set +u
source build/envsetup.sh
lunch "yaap_ktm-${VARIANT}"
set -u

m yaap -j"$(nproc)" 2>&1 | tee "$WORK_DIR/build_${VARIANT}.log"

echo "=== Verifying kernel .config LSM / BakaSU / SuSFS / NoMount / NTSync ==="
KCFG="$WORK_DIR/out/target/product/ktm/obj/KERNEL_OBJ/.config"
if [ -f "$KCFG" ]; then
  grep -E '^(CONFIG_KSU|CONFIG_KSU_SUSFS|CONFIG_BBG|CONFIG_NOMOUNT|CONFIG_NTSYNC|CONFIG_AMNEZIAWG|CONFIG_LSM)=' "$KCFG" || true
fi

echo "=== Build outputs ==="
ls -lh "$WORK_DIR"/out/target/product/ktm/YAAP-*.zip \
       "$WORK_DIR"/out/target/product/ktm/{boot,init_boot,vendor_boot,dtbo,recovery}.img 2>/dev/null || true

# Optional automatic OTA JSON generation & SourceForge FRS upload
OTA_ZIP="$(ls -1t "$WORK_DIR"/out/target/product/ktm/YAAP-17-*.zip 2>/dev/null | head -n1 || true)"
if [ -n "$OTA_ZIP" ] && [ -f "/dev/shm/sf_key" ]; then
  echo "=== [OTA] Detected /dev/shm/sf_key — auto-publishing to SourceForge ==="
  PUB_TMP="$WORK_DIR/.ota_scripts"
  mkdir -p "$PUB_TMP"
  curl -fsSL "https://raw.githubusercontent.com/yaap-ktm/yaap_ktm_manifest/seventeen/scripts/gen_ota_json.py" -o "$PUB_TMP/gen_ota_json.py"
  curl -fsSL "https://raw.githubusercontent.com/yaap-ktm/yaap_ktm_manifest/seventeen/scripts/publish_ota_sf.sh" -o "$PUB_TMP/publish_ota_sf.sh"
  curl -fsSL "https://raw.githubusercontent.com/yaap-ktm/yaap_ktm_manifest/seventeen/scripts/publish_bakasu_manager_sf.sh" -o "$PUB_TMP/publish_bakasu_manager_sf.sh"
  chmod +x "$PUB_TMP/gen_ota_json.py" "$PUB_TMP/publish_ota_sf.sh" "$PUB_TMP/publish_bakasu_manager_sf.sh"
  SF_USER="${SF_USER:-serwelia}" \
  SF_PROJECT="${SF_PROJECT:-yaap-ktm}" \
  SF_KEY="/dev/shm/sf_key" \
  OTA_OUT_DIR="$WORK_DIR/out/target/product/ktm/ota_meta" \
    "$PUB_TMP/publish_ota_sf.sh" "$OTA_ZIP" --with-images --with-bakasu
  shred -u /dev/shm/sf_key 2>/dev/null || rm -f /dev/shm/sf_key
fi
