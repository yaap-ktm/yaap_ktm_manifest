# YAAP 17 (`ktm`) Roadmap & Next-Version Improvements

## v1 (In Progress — First Formal `yaap_ktm-user` Release)
- [x] Port `device_oneplus_ktm`, `device_oneplus_sm8750-common`, `hardware_oplus`, and SM8750 QCOM-CAF HALs to YAAP 17 (`seventeen`, Android 17 + GApps)
- [x] Inline-build full-featured Linux 6.6 kernel (`BakaSU + SuSFS + NoMount + Baseband Guard + NTSync + Droidspaces`) + all 54/54 external `sm8750-modules`
- [x] De-LineageOS stealth cleanup (`vendor_yaap` fork): remove `org.lineageos.*` prebuilt apps, `OplusDoze`, `ro.modversion`, `MatLog`, `OpenDelta`, `strace`, `sshd`, and trailing `+` from kernel release; switch to AOSP `Camera2`
- [x] Formal `user` build signed with local `release-keys` (`~/.android-certs`, staged via EC2 `/dev/shm` RAM disk)
- [ ] First boot & hardware/banking-app verification on OnePlus Ace 6 (`ktm`)

## Standard Pre-Rebuild Sync Policy (Mandatory Before Every Release)
Every rebuild must synchronize **all three upstreams** before launching cloud compilation:
1. **YAAP `seventeen` upstream**: Rebase `yaap-ktm/vendor_yaap` onto `yaap/vendor_yaap` (`seventeen`) and re-check `yaap/manifest` (`seventeen`) for any changed/added projects.
2. **LineageOS `lineage-24.0` upstream**: Rebase `yaap-ktm/{device_oneplus_ktm,device_oneplus_sm8750-common,hardware_oplus,kernel_oneplus_sm8750}` onto upstream LineageOS `lineage-24.0` fixes.
3. **Personal Kernel Builder (`meanlint/oneplus-ace6-ktm-bakasu-kernel` `main`)**: Pull the latest patch stack & Kconfig updates (e.g., `apply_susfs.sh` / new features) into `yaap-ktm/kernel_oneplus_sm8750` (`seventeen-bakasu`) and `bakasu.config`, then verify locally with YAAP's exact Clang (`Image` + `ktm` DTB + all 54 `sm8750-modules`) before spinning up AWS.

## v2 Planned Improvements (After v1 Boot Verification)

### 1. Sync Latest Kernel Upgrades from `meanlint/oneplus-ace6-ktm-bakasu-kernel`
- Port commit `03b541f6` (and any newer `main` commits) into `yaap-ktm/kernel_oneplus_sm8750` (`seventeen-bakasu`) and `bakasu.config`:
  - **Stealth hardening**
  - **AmneziaWG**
  - **zstd 1.5.7**
  - **Performance tweaks**
- Keep vendored in-tree `KernelSU/kernel/Kbuild` fix and `SUSFS_LOGI_RL`/`SUSFS_LOGE_RL` no-log stub fix intact, and run full local `clang-r584948` compile verification (`Image` + `dtbs` + all 54 external `.ko`).

### 2. Port `USE_OPLUSTOUCH` to YAAP Native HIDL 1.0 Touch HAL (Option 1)
- **Goal**: Restore High Touch Polling Rate (gaming mode), Glove Mode, and Touchscreen Gestures with native YAAP/YASP Settings integration and zero `org.lineageos.*` app footprint.
- **Implementation**:
  - In `yaap-ktm/hardware_oplus/hidl/touch/`, wrap LineageOS 24.0's `vendor.oplus.hardware.touch-V2-ndk` (`USE_OPLUSTOUCH`) logic for `HighTouchPollingRate`, `GloveMode`, and `TouchscreenGesture` into YAAP's `vendor.lineage.touch@1.0-service.oplus` HIDL 1.0 service.
  - Enable `vendor.lineage.touch@1.0-service.oplus` + `OPLUS_LINEAGE_TOUCH_HAL` flags (`USE_OPLUSTOUCH=true`, `ENABLE_GM=true`, `HTPR_ENABLE_NODE=REPORT_RATE_NODE`, `HTPR_ENABLE_VALUE=6`) in `device_oneplus_sm8750-common` / `device_oneplus_ktm`.
  - Add `config_supportHighTouchRate=true` in `device_oneplus_sm8750-common/overlay-yaap/packages/apps/Settings/res/values/yaap_configs.xml`.

### 3. Replace Built-in Camera2 with GrapheneOS Camera (`app.grapheneos.camera`)
- **Goal**: Ship a modern, Apache-2.0-compliant, Material You multi-camera app with QR scanning and high-FPS video, with zero LineageOS branding.
- **Implementation**:
  - Add GrapheneOS Camera repository/prebuilt project to `ktm.xml`.
  - Replace `Camera2` with GrapheneOS Camera in `yaap-ktm/vendor_yaap/config/packages.mk` and update `preinstalled-packages-platform-yaap-product.xml`.

### 4. Cloud Sync Speed & Reliability Optimization
- Update `scripts/cloud_build_yaap.sh` to use `repo sync -c --no-clone-bundle --no-tags --force-sync -j8 --retry-fetches=5` (removing `--fail-fast`) to avoid Google AOSP HTTP 429 rate-limit interruptions and keep clean sync times around 10–12 minutes.

### 5. Post-Flash Polish (Based on v1 Real-Device Testing)
- Address any `user`-build Enforcing SELinux `avc: denied` rules found in `dmesg` on real hardware.
- Verify YAAP DC Dimming (`config_showDcDimSettings`), 165Hz refresh rate switching, charging curve, and banking app checks with SuSFS (`spoof_cmdline_or_bootconfig`).
