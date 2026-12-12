#!/usr/bin/env bash
# Local post-flash verification & boot log collector for OnePlus Ace 6 (ktm) YAAP 17
# Usage:
#   bash local_verify_device.sh [check|logs]
set -euo pipefail

MODE="${1:-check}"

if [ "$MODE" = "logs" ]; then
  OUT_DIR="./ktm_logs_$(date +%Y%m%d_%H%M%S)"
  mkdir -p "$OUT_DIR"
  echo "Collecting logcat and dmesg into $OUT_DIR ..."
  adb wait-for-device
  adb logcat -b all -d > "$OUT_DIR/logcat_all.txt"
  adb shell "su -c dmesg 2>/dev/null || dmesg" > "$OUT_DIR/dmesg.txt" 2>/dev/null || true
  echo "=== First 30 FATAL / crash lines ==="
  grep -niE "FATAL EXCEPTION|backtrace:|SIGSEGV|SIGABRT|hal.*died" "$OUT_DIR/logcat_all.txt" | head -n 30 || true
  echo "=== First 30 avc: denied lines ==="
  grep -n "avc: denied" "$OUT_DIR/dmesg.txt" "$OUT_DIR/logcat_all.txt" 2>/dev/null | head -n 30 || true
  echo "Saved full logs to $OUT_DIR"
  exit 0
fi

echo "=== Waiting for ADB device ==="
adb wait-for-device

echo "--- Device & Build Props ---"
adb shell getprop ro.product.device
adb shell getprop ro.product.model
adb shell getprop ro.build.fingerprint
adb shell getprop ro.build.type
adb shell getprop ro.build.tags

echo "--- Kernel uname & LSM (BBG check) ---"
adb shell uname -a
adb shell cat /sys/kernel/security/lsm

echo "--- /dev/ntsync & container namespaces ---"
adb shell ls -l /dev/ntsync 2>/dev/null || echo "WARN: /dev/ntsync not found"
adb shell "zcat /proc/config.gz 2>/dev/null | grep -E '^(CONFIG_KSU|CONFIG_KSU_SUSFS|CONFIG_BBG|CONFIG_NOMOUNT|CONFIG_NTSYNC|CONFIG_SYSVIPC|CONFIG_USER_NS)=' | head -n 30" || true

echo "--- Display refresh rate & Fingerprint HAL ---"
adb shell "dumpsys display | grep -E 'mActiveMode|SupportedModes' | head -n 10" || true
adb shell "lshal 2>/dev/null | grep -iE 'fingerprint|vibrator|ir|audio|composer' | head -n 20" || true

echo "--- Lineage branding leak check in getprop ---"
adb shell "getprop | grep -i lineage | grep -vE 'vendor\.lineage\.' | head -n 20" || echo "CLEAN: No unexpected lineage props!"
