# YAAP 17 (`ktm`) Roadmap & Release Checklist

## v1 (Completed & Real-Device Verified — `YAAP-17-HOMEMADE-ktm-20261212.zip`)
- [x] Port `device_oneplus_ktm`, `device_oneplus_sm8750-common`, `hardware_oplus`, `device_lineage_sepolicy`, and SM8750 QCOM-CAF HALs to YAAP 17 (`seventeen`, Android 17 + GApps)
- [x] Inline-build full-featured Linux 6.6 kernel (`BakaSU + SuSFS + Stealth Hardening + NoMount + Baseband Guard + NTSync + Droidspaces + AmneziaWG + zstd 1.5.7`) + all 54/54 external `sm8750-modules`
- [x] Port SM8750 `USE_OPLUSTOUCH` (`vendor.oplus.hardware.touch-V2-ndk`) to YAAP native HIDL 1.0 `vendor.lineage.touch@1.0-service.oplus` (High Touch Polling Rate, Glove Mode, Touchscreen Gestures)
- [x] De-LineageOS stealth cleanup (`vendor_yaap` fork): 0 LineageOS APKs/Overlays, 0 `Inconsistent Mount`, clean `/proc/config.gz`, `user`/`release-keys`/`ro.adb.secure=1`/`Enforcing`
- [x] First-boot real-device verification on OnePlus Ace 6 (`PLQ110`): booted cleanly, Native Detector 0 Root / 0 Mount / 0 LineageOS APK detections

### v1 Post-Flash Findings (Root-Caused & Fixed for v2)
1. **Play Integrity stuck at `MEETS_BASIC_INTEGRITY` (单绿) & Hang Seng Bank RASP block**:
   - **Root cause**: v1 local signing certs (`~/.android-certs/*.x509.pem`) used AOSP's default X.509 Subject DN (`CN=Android, O=Android, L=Mountain View, emailAddress=android@android.com`), causing Google Play Integrity / DroidGuard and Promon SHIELD to classify `framework-res.apk` identically to `test-keys` (and Android 17 ART blocks `PlayIntegrityFork v19`'s `PackageInfo.CREATOR` reflection fallback). Additionally, `BUILD_NUMBER` was unset so `ro.build.version.incremental` initially defaulted to `eng.androi`.
   - **Fix**: Regenerated permanent private `~/.android-certs/` with clean custom Subject DN (`O=YAAP-KTM, OU=Release, CN=YAAP-KTM, emailAddress=release@yaap-ktm.local`, old v1 keys archived locally); added `BUILD_NUMBER` + pre-build Subject DN guard to `scripts/cloud_build_yaap.sh`.
   - **Upgrade note**: Moving from v1 (`CN=Android` key) to v2 (`YAAP-KTM` key) requires a **one-time clean flash (wipe data)**; all v2+ releases share the permanent `YAAP-KTM` key for seamless online A/B OTA.
2. **Missing Refresh Rate toggle in Settings**:
   - **Root cause**: LineageOS's `config_show_peak_refresh_rate_switch` is ignored by YAAP 17 Settings.
   - **Fix**: Switched to `config_show_smooth_display=true` in `device_oneplus_ktm` (boot default stays 120Hz; toggle unlocks 165Hz).
3. **GrapheneOS Camera lacks Simplified Chinese UI**:
   - **Fix**: Replaced with prebuilt **Fossify Camera 1.5.0** (`org.fossify.camera`, GPL-3.0, full Chinese UI, CameraX).
4. **Online A/B OTA missing in v1**:
   - **Fix**: Re-enabled `OpenDelta`, added `OpenDeltaOverlayKtm`, created `yaap-ktm/ota-info`, verified SourceForge FRS SSH (`serwelia@frs.sourceforge.net:/home/frs/project/yaap-ktm/ktm/`), and integrated automated `gen_ota_json.py` + `publish_ota_sf.sh`.

---

## Standard Pre-Rebuild Sync Policy (Mandatory Before Every Release)
Every rebuild must synchronize **all three upstreams** before launching cloud compilation:
1. **YAAP `seventeen` upstream**: Rebase `yaap-ktm/vendor_yaap` onto `yaap/vendor_yaap` (`seventeen`) and re-check `yaap/manifest` (`seventeen`) for any changed/added projects.
2. **LineageOS `lineage-24.0` upstream**: Rebase `yaap-ktm/{device_oneplus_ktm,device_oneplus_sm8750-common,hardware_oplus,kernel_oneplus_sm8750}` onto upstream LineageOS `lineage-24.0` fixes.
3. **Personal Kernel Builder (`meanlint/oneplus-ace6-ktm-bakasu-kernel` `main`)**: Trigger GitHub Actions workflow `.github/workflows/sync-upstream-bakasu.yml` in `yaap-ktm/kernel_oneplus_sm8750` (auto-tracks all upstream repos, patches, `bakasu.config` delta, and passes Kconfig merge gate).

---

## v2 Release (Built & Published — `YAAP-17-UNOFFICIAL-ktm-20261213.zip`)
- [x] **Clean Private Signing Keys (`~/.android-certs/`)**: Custom non-AOSP Subject DN (`O=YAAP-KTM, CN=YAAP-KTM, emailAddress=release@yaap-ktm.local`) + `cloud_build_yaap.sh` pre-build Subject DN guard
- [x] **Clean `BUILD_NUMBER`**: Export numeric UTC `BUILD_NUMBER` in `cloud_build_yaap.sh` (eliminates `eng.androi` in `ro.build.version.incremental`)
- [x] **Remove `config_certifiedKeybox` Detector Fingerprint & Disable Stale Built-in PIF by Default**: Pre-build rename `config_certifiedKeybox` -> `config_oemKeyProvisioning` in 3 internal `frameworks/base` files via `cloud_build_yaap.sh` (no `frameworks_base` fork needed); keep `CertifiedPropsOverlay` in system (compatible with `keybox-sync` dynamic RRO) but default `enabled="false"` in `vendor_yaap/overlay/config-system_ext.xml` so expired built-in Canary props do not conflict with `PlayIntegrityFork`/`keybox-sync`
- [x] **Kernel Dynamic SuSFS Debug**: Enabled `CONFIG_KSU_SUSFS_ENABLE_LOG=y` & `CONFIG_KSU_SUSFS_PRIORITY_UID_FILTER=y` in `kernel_oneplus_sm8750` (`ec1c13602`, BakaSU `ee6f4c6d`) + automated upstream sync workflow (`sync-upstream-bakasu.yml`)
- [x] **Refresh Rate Settings Fix**: `config_show_smooth_display=true` in `device_oneplus_ktm` (default 120Hz, up to 165Hz)
- [x] **Chinese Built-in Camera**: `packages_apps_FossifyCamera` (`1.5.0`) wired into `vendor_yaap` & `ktm.xml`
- [x] **Online Virtual A/B OTA + SourceForge Auto-Publish**:
  - `OpenDelta` re-enabled in `vendor_yaap`
  - `OpenDeltaOverlayKtm` in `device_oneplus_ktm` (`support_ab_perf_mode=true`)
  - `yaap-ktm/ota-info` published (`ktm.json`, `offset=4914`, `datetime=1797166859`, `Changelog.txt`)
  - `YAAP-17-UNOFFICIAL-ktm-20261213.zip` (3.1 GB, SHA-256 `fe3d96ea...`) + 4 fastboot images (`images/20261213/`) uploaded to SourceForge
- [x] **Charging Display & Fast-Charge Lockout Fixes**:
  - Set `TARGET_CHARGE_RATE_MULTIPLIER := 1000` in `device_oneplus_sm8750-common/BoardConfigCommon.mk` (fixes lockscreen "Slow charging" / 0.1A readout caused by OPLUS mA `battery/current_now`)
  - Extracted stock ColorOS 16 `odm/bin/hw/ufcsd` (`52 KB`, pure AOSP shared libs) into `device_oneplus_ktm/prebuilt/odm/bin/hw/` (`cc_prebuilt_binary`) — verified present in built `odm/bin/hw/ufcsd`
- [x] **Matching BakaSU Manager Mirror (GPL-3.0)**: Uploaded unmodified `BakaSU_v4.2.0-rc3_35308-arm64-v8a-release_ee6f4c6d.apk` + `LICENSE` + `README.txt` + `SHA256SUMS.txt` to SourceForge `ktm/bakasu-manager/`
- [x] **Cloud Build Completed & Cleaned Up**: Built on `i7i.8xlarge` (`ap-southeast-3c`, 32 vCPU / 247 GiB RAM + local NVMe) in ~1h28m, RAM keys shredded, EC2 & EBS deleted & audited clean
- [ ] **Post-v2 Real-Device Verification**: Clean-flash v2, verify Play Integrity **3 greens (`BASIC + DEVICE + STRONG`)**, Hang Seng Bank (`com.hangseng.rbmobile`), Native Detector (0 `config_certifiedKeybox`), Smooth Display 120/165Hz, Fossify Camera Chinese UI, charging readout + `ufcsd` running, and OpenDelta OTA check

---

## v3 Planned Improvements (Locked In for Next Build)
- [x] **Clean `UNOFFICIAL` Build Type**: Default `YAAP_BUILDTYPE=UNOFFICIAL` in `vendor_yaap` (`4c2fd0c`) & `cloud_build_yaap.sh` (both zip filename and `ro.yaap.version` in Settings will show `17-UNOFFICIAL-ktm-YYYYMMDD` cleanly, replacing `HOMEMADE`; upstream `generate_json_build_info.sh` skips `UNOFFICIAL`)
- [x] **Single OTA Assert Device (`OP6113L1`)**: Fixed `TARGET_OTA_ASSERT_DEVICE := OP6113L1` in `device_oneplus_ktm/BoardConfig.mk` (`4a6360e`) so AOSP/YAAP Recovery `adb sideload` passes device assertion natively
- [x] **Smooth Display Default ON (165Hz)**: Set `config_defaultPeakRefreshRate=165` in `device_oneplus_ktm/overlay/OPlusFrameworksResTarget` (priority 350 > common 300) so YAAP Smooth Display defaults to ON (60–165 Hz adaptive) on first boot
- [ ] **64-vCPU AWS Spot Build Strategy (`ap-southeast-3` quota upgraded to 64 vCPU)**:
  - **Fastest & cheapest**: `c7i.16xlarge` (64 vCPU / 128 GiB RAM, `~$0.33/hr`, `ap-southeast-3b/3c`, `$0.00` spread) or `m7i.16xlarge` (64 vCPU / 256 GiB RAM, `~$0.40/hr`) backed by a persistent 500 GB gp3 EBS volume (4000 IOPS / 500 MB/s) so any rare Spot interruption resumes incrementally without losing progress
  - **Lowest reclaim risk (local NVMe)**: `i7i.12xlarge` (48 vCPU / 384 GiB RAM + local NVMe, `~$0.54/hr`)
- [ ] **Mandatory Pre-v3 Sync**: Sync all 3 upstreams (`yaap/seventeen`, `LineageOS/lineage-24.0`, and `meanlint/oneplus-ace6-ktm-bakasu-kernel` via `sync-upstream-bakasu.yml`) before compiling
- [ ] **Seamless v2 -> v3 OTA Test**: Verify OpenDelta downloads and streams v3 directly over v2 without wiping data
