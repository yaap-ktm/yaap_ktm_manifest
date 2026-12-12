# YAAP 17 (`ktm`) Roadmap & Next-Version Improvements

## v1 (In Progress — First Formal `yaap_ktm-user` Release)
- [x] Port `device_oneplus_ktm`, `device_oneplus_sm8750-common`, `hardware_oplus`, and SM8750 QCOM-CAF HALs to YAAP 17 (`seventeen`, Android 17 + GApps)
- [x] Inline-build full-featured Linux 6.6 kernel (`BakaSU + SuSFS + NoMount + Baseband Guard + NTSync + Droidspaces`) + all 54/54 external `sm8750-modules`
- [x] De-LineageOS stealth cleanup (`vendor_yaap` fork): remove `org.lineageos.*` prebuilt apps, `OplusDoze`, `ro.modversion`, `MatLog`, `OpenDelta`, `strace`, `sshd`, and trailing `+` from kernel release; switch to AOSP `Camera2`
- [x] Formal `user` build signed with local `release-keys` (`~/.android-certs`, staged via EC2 `/dev/shm` RAM disk)
- [ ] First boot & hardware/banking-app verification on OnePlus Ace 6 (`ktm`)

## v2 Planned Improvements (After v1 Boot Verification)

### 1. Port `USE_OPLUSTOUCH` to YAAP Native HIDL 1.0 Touch HAL (Option 1)
- **Goal**: Restore High Touch Polling Rate (gaming mode), Glove Mode, and Touchscreen Gestures with native YAAP/YASP Settings integration and zero `org.lineageos.*` app footprint.
- **Implementation**:
  - In `yaap-ktm/hardware_oplus/hidl/touch/`, wrap LineageOS 24.0's `vendor.oplus.hardware.touch-V2-ndk` (`USE_OPLUSTOUCH`) logic for `HighTouchPollingRate`, `GloveMode`, and `TouchscreenGesture` into YAAP's `vendor.lineage.touch@1.0-service.oplus` HIDL 1.0 service.
  - Enable `vendor.lineage.touch@1.0-service.oplus` + `OPLUS_LINEAGE_TOUCH_HAL` flags (`USE_OPLUSTOUCH=true`, `ENABLE_GM=true`, `HTPR_ENABLE_NODE=REPORT_RATE_NODE`, `HTPR_ENABLE_VALUE=6`) in `device_oneplus_sm8750-common` / `device_oneplus_ktm`.
  - Add `config_supportHighTouchRate=true` in `device_oneplus_sm8750-common/overlay-yaap/packages/apps/Settings/res/values/yaap_configs.xml`.

### 2. Replace Built-in Camera2 with GrapheneOS Camera (`app.grapheneos.camera`)
- **Goal**: Ship a modern, Apache-2.0-compliant, Material You multi-camera app with QR scanning and high-FPS video, with zero LineageOS branding.
- **Implementation**:
  - Add GrapheneOS Camera repository/prebuilt project to `ktm.xml`.
  - Replace `Camera2` with GrapheneOS Camera in `yaap-ktm/vendor_yaap/config/packages.mk` and update `preinstalled-packages-platform-yaap-product.xml`.

### 3. Cloud Sync Speed & Reliability Optimization
- Update `scripts/cloud_build_yaap.sh` to use `repo sync -c --no-clone-bundle --no-tags --force-sync -j8 --retry-fetches=5` (removing `--fail-fast`) to avoid Google AOSP HTTP 429 rate-limit interruptions and keep clean sync times around 10–12 minutes.

### 4. Post-Flash Polish (Based on v1 Real-Device Testing)
- Address any `user`-build Enforcing SELinux `avc: denied` rules found in `dmesg` on real hardware.
- Verify YAAP DC Dimming (`config_showDcDimSettings`), 165Hz refresh rate switching, charging curve, and banking app checks with SuSFS (`spoof_cmdline_or_bootconfig`).
