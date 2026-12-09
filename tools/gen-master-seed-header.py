#!/usr/bin/env python3
"""Build-time obfuscated HMAC-SHA256 midstate generator for sourceless-unlock-verify.

Reads MASTER_UNLOCK_SEED from the environment (never from CLI arguments and never logs
the seed or raw digests), precomputes the one-way SHA-256 ipad/opad midstates, verifies
against Python's hmac stdlib, and emits an obfuscated C++ header file.
"""

import hashlib
import hmac
import os
import secrets
import stat
import struct
import sys
from pathlib import Path

SHA256_IV = (
    0x6A09E667,
    0xBB67AE85,
    0x3C6EF372,
    0xA54FF53A,
    0x510E527F,
    0x9B05688C,
    0x1F83D9AB,
    0x5BE0CD19,
)

SHA256_K = (
    0x428A2F98, 0x71374491, 0xB5C0FBCF, 0xE9B5DBA5, 0x3956C25B, 0x59F111F1, 0x923F82A4, 0xAB1C5ED5,
    0xD807AA98, 0x12835B01, 0x243185BE, 0x550C7DC3, 0x72BE5D74, 0x80DEB1FE, 0x9BDC06A7, 0xC19BF174,
    0xE49B69C1, 0xEFBE4786, 0x0FC19DC6, 0x240CA1CC, 0x2DE92C6F, 0x4A7484AA, 0x5CB0A9DC, 0x76F988DA,
    0x983E5152, 0xA831C66D, 0xB00327C8, 0xBF597FC7, 0xC6E00BF3, 0xD5A79147, 0x06CA6351, 0x14292967,
    0x27B70A85, 0x2E1B2138, 0x4D2C6DFC, 0x53380D13, 0x650A7354, 0x766A0ABB, 0x81C2C92E, 0x92722C85,
    0xA2BFE8A1, 0xA81A664B, 0xC24B8B70, 0xC76C51A3, 0xD192E819, 0xD6990624, 0xF40E3585, 0x106AA070,
    0x19A4C116, 0x1E376C08, 0x2748774C, 0x34B0BCB5, 0x391C0CB3, 0x4ED8AA4A, 0x5B9CCA4F, 0x682E6FF3,
    0x748F82EE, 0x78A5636F, 0x84C87814, 0x8CC70208, 0x90BEFFFA, 0xA4506CEB, 0xBEF9A3F7, 0xC67178F2,
)


def _rotr(x: int, n: int) -> int:
    return ((x >> n) | (x << (32 - n))) & 0xFFFFFFFF


def sha256_compress(state, block64: bytes) -> list[int]:
    if len(block64) != 64:
        raise ValueError("SHA-256 block must be 64 bytes")
    w = list(struct.unpack(">16I", block64)) + [0] * 48
    for i in range(16, 64):
        s0 = _rotr(w[i - 15], 7) ^ _rotr(w[i - 15], 18) ^ (w[i - 15] >> 3)
        s1 = _rotr(w[i - 2], 17) ^ _rotr(w[i - 2], 19) ^ (w[i - 2] >> 10)
        w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & 0xFFFFFFFF

    a, b, c, d, e, f, g, h = state
    for i in range(64):
        S1 = _rotr(e, 6) ^ _rotr(e, 11) ^ _rotr(e, 25)
        ch = (e & f) ^ ((~e) & g)
        temp1 = (h + S1 + ch + SHA256_K[i] + w[i]) & 0xFFFFFFFF
        S0 = _rotr(a, 2) ^ _rotr(a, 13) ^ _rotr(a, 22)
        maj = (a & b) ^ (a & c) ^ (b & c)
        temp2 = (S0 + maj) & 0xFFFFFFFF

        h = g
        g = f
        f = e
        e = (d + temp1) & 0xFFFFFFFF
        d = c
        c = b
        b = a
        a = (temp1 + temp2) & 0xFFFFFFFF

    return [
        (state[0] + a) & 0xFFFFFFFF,
        (state[1] + b) & 0xFFFFFFFF,
        (state[2] + c) & 0xFFFFFFFF,
        (state[3] + d) & 0xFFFFFFFF,
        (state[4] + e) & 0xFFFFFFFF,
        (state[5] + f) & 0xFFFFFFFF,
        (state[6] + g) & 0xFFFFFFFF,
        (state[7] + h) & 0xFFFFFFFF,
    ]


def sha256_from_midstate(midstate, prehashed_len: int, data: bytes) -> bytes:
    total_bits = (prehashed_len + len(data)) * 8
    padded = bytearray(data)
    padded.append(0x80)
    while (len(padded) % 64) != 56:
        padded.append(0x00)
    padded.extend(struct.pack(">Q", total_bits))

    st = list(midstate)
    for offset in range(0, len(padded), 64):
        st = sha256_compress(st, bytes(padded[offset : offset + 64]))
    return struct.pack(">8I", *st)


def midstate_hmac(ipad_mid, opad_mid, msg: bytes) -> bytes:
    inner = sha256_from_midstate(ipad_mid, 64, msg)
    return sha256_from_midstate(opad_mid, 64, inner)


def write_secure_text(path: Path, content: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix(path.suffix + ".tmp")
    fd = os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    try:
        with os.fdopen(fd, "w", encoding="utf-8", newline="\n") as fh:
            fh.write(content)
    except Exception:
        try:
            tmp.unlink()
        except OSError:
            pass
        raise
    os.chmod(tmp, stat.S_IRUSR | stat.S_IWUSR)
    os.replace(tmp, path)


def format_u32_array(name: str, vals: list[int]) -> str:
    items = ", ".join(f"0x{v:08X}u" for v in vals)
    return f"static const volatile uint32_t {name}[8] = {{{items}}};"


def format_u8_array(name: str, vals: list[int]) -> str:
    items = ", ".join(str(v) for v in vals)
    return f"static const volatile uint8_t {name}[8] = {{{items}}};"


def main() -> int:
    if len(sys.argv) != 2:
        sys.stderr.write("Usage: gen-master-seed-header.py <output-header-path>\n")
        return 1

    out_path = Path(sys.argv[1])
    seed = os.environ.get("MASTER_UNLOCK_SEED", "").strip()

    if not seed:
        write_secure_text(
            out_path,
            "#pragma once\n#define SL_HAS_MASTER_SEED 0\n",
        )
        print("[Sourceless] Notice: MASTER_UNLOCK_SEED is unset; building without offline Master Key support.")
        return 0

    if len(seed) < 12:
        sys.stderr.write("ERROR: MASTER_UNLOCK_SEED must be at least 12 characters long.\n")
        return 1

    k_raw = seed.encode("utf-8")
    if len(k_raw) > 64:
        k_raw = hashlib.sha256(k_raw).digest()
    k_block = k_raw.ljust(64, b"\x00")

    ipad_mid = sha256_compress(SHA256_IV, bytes(b ^ 0x36 for b in k_block))
    opad_mid = sha256_compress(SHA256_IV, bytes(b ^ 0x5C for b in k_block))

    probe = b"SL-VERIFY-2026"
    expected = hmac.new(seed.encode("utf-8"), probe, hashlib.sha256).digest()
    if midstate_hmac(ipad_mid, opad_mid, probe) != expected:
        sys.stderr.write("ERROR: Internal HMAC midstate self-test failed.\n")
        return 1

    rng = secrets.SystemRandom()
    p1 = list(range(8))
    p2 = list(range(8))
    rng.shuffle(p1)
    rng.shuffle(p2)

    m1 = [rng.getrandbits(32) for _ in range(8)]
    s1 = [rng.getrandbits(32) for _ in range(8)]
    m2 = [rng.getrandbits(32) for _ in range(8)]
    s2 = [rng.getrandbits(32) for _ in range(8)]

    enc_ipad = [0] * 8
    enc_opad = [0] * 8
    for i in range(8):
        enc_ipad[p1[i]] = ((ipad_mid[i] - s1[i]) & 0xFFFFFFFF) ^ m1[i]
        enc_opad[p2[i]] = ((opad_mid[i] - s2[i]) & 0xFFFFFFFF) ^ m2[i]

    header_lines = [
        "// Auto-generated at build time from MASTER_UNLOCK_SEED. Do not commit.",
        "#pragma once",
        "#include <cstdint>",
        "",
        "#define SL_HAS_MASTER_SEED 1",
        "",
        format_u32_array("SL_ENC_IPAD", enc_ipad),
        format_u32_array("SL_M1", m1),
        format_u32_array("SL_S1", s1),
        format_u8_array("SL_P1", p1),
        "",
        format_u32_array("SL_ENC_OPAD", enc_opad),
        format_u32_array("SL_M2", m2),
        format_u32_array("SL_S2", s2),
        format_u8_array("SL_P2", p2),
        "",
    ]
    write_secure_text(out_path, "\n".join(header_lines))
    fp = hashlib.sha256(seed.encode("utf-8")).hexdigest()[:6].upper()
    print(f"[Sourceless] Generated obfuscated offline Master Key midstate header (len={len(seed)}, sha256[:6]={fp}).")
    return 0


if __name__ == "__main__":
    sys.exit(main())

