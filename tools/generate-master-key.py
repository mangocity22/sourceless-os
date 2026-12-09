#!/usr/bin/env python3
"""Administrator CLI for SourceLess OS Offline Master Unlock Keys.

Zero third-party dependencies (Python 3 stdlib only).

Examples:
  # 1. Generate a new 256-bit seed once and save it in GitHub Actions Secrets:
  python tools/generate-master-key.py --generate-seed

  # 2. Generate Global & Device-Bound 1-hour keys for the current UTC hour:
  python tools/generate-master-key.py --device 03A8F0F8-59FF

  # 3. Match a device whose BIOS clock shows a different UTC time:
  python tools/generate-master-key.py --device 03A8F0F8-59FF --utc "2026-12-08 12:35"
"""

import argparse
from datetime import datetime, timedelta, timezone
import getpass
import hashlib
import hmac
import os
import secrets
import sys


def normalize_short_hwid(raw: str) -> str:
    alnum = "".join(ch for ch in str(raw or "").strip().upper() if ch.isascii() and ch.isalnum())
    if len(alnum) >= 12:
        return f"{alnum[:8]}-{alnum[-4:]}"
    return alnum


def parse_utc_time(raw: str | None) -> datetime:
    if not raw:
        return datetime.now(timezone.utc)
    cleaned = raw.strip()
    if cleaned.endswith(" UTC"):
        cleaned = cleaned[:-4].strip()
    elif cleaned.endswith("Z"):
        cleaned = cleaned[:-1].strip()

    for fmt in (
        "%Y-%m-%d %H:%M",
        "%Y-%m-%d %H:%M:%S",
        "%Y-%m-%dT%H:%M",
        "%Y-%m-%dT%H:%M:%S",
        "%Y-%m-%d-%H",
        "%Y-%m-%d %H",
    ):
        try:
            return datetime.strptime(cleaned, fmt).replace(tzinfo=timezone.utc)
        except ValueError:
            continue
    raise ValueError(
        f"Unrecognized UTC time '{raw}'. Expected e.g. '2026-12-08 12:35' or '2026-12-08-12'."
    )


def format_key_12(seed: str, message: str) -> str:
    digest_hex = hmac.new(seed.encode("utf-8"), message.encode("utf-8"), hashlib.sha256).hexdigest()[:12].upper()
    return f"{digest_hex[0:4]}-{digest_hex[4:8]}-{digest_hex[8:12]}"


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate SourceLess OS offline 1-hour Master Keys.")
    parser.add_argument(
        "--generate-seed",
        action="store_true",
        help="Generate a new cryptographically random MASTER_UNLOCK_SEED for GitHub Secrets.",
    )
    parser.add_argument(
        "--device",
        default="",
        help="Optional Device ID (e.g. 03A8F0F8-59FF or full UUID/machine-id) from Emergency Terminal.",
    )
    parser.add_argument(
        "--utc",
        default="",
        help="Optional target UTC timestamp (e.g. '2026-12-08 12:35' or '2026-12-08-12'). Defaults to now.",
    )
    parser.add_argument(
        "--seed-stdin",
        action="store_true",
        help="Read MASTER_UNLOCK_SEED from stdin (useful for scripted pipelines or GUI wrappers).",
    )
    args = parser.parse_args()

    if args.generate_seed:
        new_seed = secrets.token_urlsafe(32)
        fp = hashlib.sha256(new_seed.encode("utf-8")).hexdigest()[:6].upper()
        print("New MASTER_UNLOCK_SEED (store privately — never commit to git):")
        print("")
        print(f"  {new_seed}")
        print(f"  Fingerprint: len={len(new_seed)}, sha256[:6]={fp}")
        print("")
        print("Next steps:")
        print("  1. GitHub Repo -> Settings -> Secrets and variables -> Actions -> New repository secret")
        print("     Name : MASTER_UNLOCK_SEED")
        print("     Value: <paste the seed above>")
        print("  2. Keep a private copy (password manager / env var MASTER_UNLOCK_SEED) to run this script.")
        return 0

    if args.seed_stdin:
        seed = sys.stdin.read().strip()
    else:
        seed = (os.environ.get("MASTER_UNLOCK_SEED") or os.environ.get("SOURCELESS_MASTER_SEED") or "").strip()
    if not seed:
        try:
            seed = getpass.getpass("Enter MASTER_UNLOCK_SEED: ").strip()
        except Exception:
            seed = ""
        if not seed and sys.stdin and sys.stdin.isatty():
            seed = input("Paste MASTER_UNLOCK_SEED (visible fallback): ").strip()
    if len(seed) < 12:
        sys.stderr.write("ERROR: MASTER_UNLOCK_SEED must be at least 12 characters.\n")
        return 1

    try:
        target_utc = parse_utc_time(args.utc or None)
    except ValueError as exc:
        sys.stderr.write(f"ERROR: {exc}\n")
        return 1

    bucket = target_utc.strftime("%Y-%m-%d-%H")
    valid_from = (target_utc - timedelta(hours=1)).strftime("%Y-%m-%d %H:00 UTC")
    valid_to = (target_utc + timedelta(hours=1)).strftime("%Y-%m-%d %H:59 UTC")
    global_key = format_key_12(seed, f"MASTER:{bucket}")
    seed_fp = hashlib.sha256(seed.encode("utf-8")).hexdigest()[:6].upper()

    print(f"Seed Fingerprint        : len={len(seed)}, sha256[:6]={seed_fp}")
    print(f"Target Bucket (UTC)     : {bucket} (accepted window: {valid_from} .. {valid_to})")
    print(f"Global Master Key       : {global_key}")

    if args.device:
        short_hwid = normalize_short_hwid(args.device)
        if not short_hwid:
            sys.stderr.write("ERROR: Invalid --device identifier.\n")
            return 1
        device_key = format_key_12(seed, f"DEVICE:{short_hwid}:{bucket}")
        print(f"Device ID (Normalized)  : {short_hwid}")
        print(f"Device Master Key       : {device_key}")

    return 0


if __name__ == "__main__":
    sys.exit(main())

