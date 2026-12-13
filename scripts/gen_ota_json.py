#!/usr/bin/env python3
"""
Generate YAAP OpenDelta OTA JSON (ktm.json) and .sha256sum from an A/B OTA zip.

Computes the exact byte offset of payload.bin from the ZIP local file header
(NOT central directory header) so Android update_engine streaming A/B OTA works
reliably.
"""

import argparse
import hashlib
import json
import os
import struct
import sys
import zipfile


def get_payload_offset(zip_path: str, member: str = "payload.bin") -> int:
    with zipfile.ZipFile(zip_path, "r") as zf:
        info = zf.getinfo(member)
        if info.compress_type != zipfile.ZIP_STORED:
            raise ValueError(f"{member} is compressed (type={info.compress_type}); streaming OTA requires STORED")
        header_offset = info.header_offset

    with open(zip_path, "rb") as f:
        f.seek(header_offset)
        lhdr = f.read(30)
        if len(lhdr) < 30 or lhdr[:4] != b"PK\x03\x04":
            raise ValueError(f"Invalid ZIP local file header at offset {header_offset}")
        fname_len, extra_len = struct.unpack("<HH", lhdr[26:30])
        return header_offset + 30 + fname_len + extra_len


def parse_kv_bytes(raw: bytes) -> dict:
    result = {}
    for line in raw.decode("utf-8", errors="replace").splitlines():
        line = line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        k, v = line.split("=", 1)
        result[k.strip()] = v.strip()
    return result


def sha256_file(path: str) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        while True:
            chunk = f.read(4 * 1024 * 1024)
            if not chunk:
                break
            h.update(chunk)
    return h.hexdigest()


def main() -> int:
    ap = argparse.ArgumentParser(description="Generate OpenDelta ktm.json and .sha256sum")
    ap.add_argument("zip_path", help="Path to YAAP-17-*.zip OTA package")
    ap.add_argument("--device", default="ktm", help="Device codename (default: ktm)")
    ap.add_argument("--sf-project", default="yaap-ktm", help="SourceForge project UNIX name")
    ap.add_argument("--ota-repo", default="yaap-ktm/ota-info", help="GitHub OTA metadata repo")
    ap.add_argument("--ota-branch", default="main", help="GitHub OTA metadata branch")
    ap.add_argument("--out-dir", default=".", help="Output directory for <device>.json and .sha256sum")
    ap.add_argument("--sha256", default="", help="Optional precomputed SHA-256 hex digest")
    args = ap.parse_args()

    zip_path = os.path.abspath(args.zip_path)
    if not os.path.isfile(zip_path):
        print(f"ERROR: file not found: {zip_path}", file=sys.stderr)
        return 1

    filename = os.path.basename(zip_path)

    with zipfile.ZipFile(zip_path, "r") as zf:
        meta = parse_kv_bytes(zf.read("META-INF/com/android/metadata"))
        pprops = parse_kv_bytes(zf.read("payload_properties.txt"))

    if "post-timestamp" in meta:
        datetime_val = int(meta["post-timestamp"])
    else:
        datetime_val = int(os.path.getmtime(zip_path))

    offset = get_payload_offset(zip_path, "payload.bin")

    required_props = ("FILE_HASH", "FILE_SIZE", "METADATA_HASH", "METADATA_SIZE")
    for k in required_props:
        if k not in pprops:
            raise ValueError(f"Missing {k} in payload_properties.txt")

    digest = args.sha256.strip().lower() if args.sha256 else sha256_file(zip_path)
    if len(digest) != 64:
        raise ValueError(f"Invalid SHA-256 digest: {digest}")

    download_url = f"https://sourceforge.net/projects/{args.sf_project}/files/{args.device}/{filename}/download"
    sha256_url = f"https://raw.githubusercontent.com/{args.ota_repo}/{args.ota_branch}/{args.device}/{filename}.sha256sum"

    ota_obj = {
        "response": [
            {
                "datetime": datetime_val,
                "filename": filename,
                "url": download_url,
                "sha256url": sha256_url,
                "payload": [
                    {
                        "offset": offset,
                        "FILE_HASH": pprops["FILE_HASH"],
                        "FILE_SIZE": pprops["FILE_SIZE"],
                        "METADATA_HASH": pprops["METADATA_HASH"],
                        "METADATA_SIZE": pprops["METADATA_SIZE"],
                    }
                ],
            }
        ]
    }

    os.makedirs(args.out_dir, exist_ok=True)
    json_path = os.path.join(args.out_dir, f"{args.device}.json")
    sum_path = os.path.join(args.out_dir, f"{filename}.sha256sum")

    with open(json_path, "w", encoding="utf-8") as f:
        json.dump(ota_obj, f, indent=2)
        f.write("\n")

    with open(sum_path, "w", encoding="utf-8") as f:
        f.write(f"{digest}  {filename}\n")

    print(f"Generated: {json_path}")
    print(f"Generated: {sum_path}")
    print(f"  filename : {filename}")
    print(f"  datetime : {datetime_val}")
    print(f"  offset   : {offset}")
    print(f"  sha256   : {digest}")
    print(f"  url      : {download_url}")
    print(f"  sha256url: {sha256_url}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
