#!/usr/bin/bash
# =============================================================================
# SourceLess OS Build-Time Asset Generator
# Generates:
#   1. Studio-quality 48kHz stereo WAV acoustic suite (/usr/share/sounds/sourceless/)
#   2. SourcelessAurora and SourcelessObsidian themes derived from SourcelessGlass
#   3. 480x270 Plasma theme preview thumbnails & 4K Cyber-Aurora wallpaper
# =============================================================================

set -uo pipefail

mkdir -p /usr/share/sounds/sourceless

QT_QPA_PLATFORM=offscreen python3 - << 'PYEOF'
import array
import json
import math
import os
import pathlib
import shutil
import wave

SOUND_DIR = pathlib.Path("/usr/share/sounds/sourceless")
SOUND_DIR.mkdir(parents=True, exist_ok=True)
SR = 48000


def synthesize_wav(filename, duration, voices, reverb_mix=0.26, gain=0.707):
    """Render stereo 48kHz 16-bit PCM WAV with soft multi-tap reverb and limiter."""
    n = int(SR * duration)
    buf_l = [0.0] * n
    buf_r = [0.0] * n
    two_pi = 2.0 * math.pi

    for freq, amp, t0, attack, decay, pan, detune, overtone in voices:
        start_i = max(0, int(t0 * SR))
        pan_l = math.cos((pan + 1.0) * math.pi * 0.25)
        pan_r = math.sin((pan + 1.0) * math.pi * 0.25)
        f_l = freq * (1.0 - detune)
        f_r = freq * (1.0 + detune)
        w_l = two_pi * f_l / SR
        w_r = two_pi * f_r / SR
        atk_samples = max(1, int(attack * SR))

        for i in range(start_i, n):
            dt = (i - start_i) / SR
            env_atk = min(1.0, (i - start_i) / atk_samples)
            env_atk = 0.5 - 0.5 * math.cos(math.pi * env_atk)
            env = env_atk * math.exp(-dt / decay)
            if env < 1e-4:
                if dt > attack:
                    break
                continue
            # Fundamental + gentle second harmonic crystal shimmer
            s_l = math.sin(w_l * (i - start_i)) + overtone * math.sin(2.0 * w_l * (i - start_i))
            s_r = math.sin(w_r * (i - start_i)) + overtone * math.sin(2.0 * w_r * (i - start_i))
            val_l = s_l * amp * env * pan_l
            val_r = s_r * amp * env * pan_r
            buf_l[i] += val_l + 0.14 * val_r
            buf_r[i] += val_r + 0.14 * val_l

    # Cross-stereo acoustic glass reverb (3 warm delay taps)
    taps = [(1776, 0.42), (3120, 0.28), (4752, 0.18)]
    wet_l = [0.0] * n
    wet_r = [0.0] * n
    for d, coeff in taps:
        for i in range(d, n):
            wet_l[i] += buf_r[i - d] * coeff + wet_r[i - d] * 0.18
            wet_r[i] += buf_l[i - d] * coeff + wet_l[i - d] * 0.18

    # Smooth head & tail fades + find peak for -3 dBFS normalization
    fade_in = min(n, int(0.015 * SR))
    fade_out = min(n, int(0.32 * SR))
    peak = 1e-9
    out_l = [0.0] * n
    out_r = [0.0] * n

    for i in range(n):
        sl = buf_l[i] + reverb_mix * wet_l[i]
        sr_val = buf_r[i] + reverb_mix * wet_r[i]
        if i < fade_in:
            f = 0.5 - 0.5 * math.cos(math.pi * i / fade_in)
            sl *= f
            sr_val *= f
        if i >= n - fade_out:
            rem = n - 1 - i
            f = 0.5 - 0.5 * math.cos(math.pi * rem / fade_out)
            sl *= f
            sr_val *= f
        out_l[i] = sl
        out_r[i] = sr_val
        p = max(abs(sl), abs(sr_val))
        if p > peak:
            peak = p

    scale = (gain * 32767.0) / peak
    pcm = array.array("h")
    for i in range(n):
        # Soft tanh saturation for silky analog warmth
        l_norm = math.tanh(out_l[i] * (1.15 / peak)) / math.tanh(1.15)
        r_norm = math.tanh(out_r[i] * (1.15 / peak)) / math.tanh(1.15)
        pcm.append(max(-32767, min(32767, int(l_norm * gain * 32767.0))))
        pcm.append(max(-32767, min(32767, int(r_norm * gain * 32767.0))))

    out_path = SOUND_DIR / filename
    with wave.open(str(out_path), "wb") as wf:
        wf.setnchannels(2)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())
    os.chmod(out_path, 0o644)


# 1. Obsidian Crystal Horizon Startup Chime (Dmaj9, 3.2s)
synthesize_wav(
    "startup.wav",
    3.2,
    [
        # Warm sub foundation (D2 + A2)
        (73.42, 0.34, 0.02, 0.14, 1.85, 0.0, 0.0012, 0.08),
        (110.00, 0.24, 0.05, 0.16, 1.75, 0.0, 0.0015, 0.06),
        # Blooming glass Dmaj9 arpeggio
        (293.66, 0.28, 0.08, 0.08, 1.45, -0.32, 0.0020, 0.12),   # D4
        (369.99, 0.26, 0.18, 0.07, 1.35, 0.28, 0.0022, 0.14),    # F#4
        (440.00, 0.27, 0.28, 0.06, 1.30, -0.22, 0.0020, 0.14),   # A4
        (554.37, 0.24, 0.38, 0.06, 1.28, 0.34, 0.0024, 0.16),    # C#5
        (659.25, 0.23, 0.48, 0.06, 1.32, 0.00, 0.0025, 0.15),    # E5
        # Crystalline shimmer harmonics
        (880.00, 0.14, 0.56, 0.04, 1.15, -0.42, 0.0018, 0.10),   # A5
        (1318.51, 0.10, 0.64, 0.04, 0.95, 0.42, 0.0016, 0.06),   # E6
    ],
    reverb_mix=0.28,
    gain=0.707,
)

# 2. Unlock confirmation chime (0.85s)
synthesize_wav(
    "unlock.wav",
    0.85,
    [
        (440.00, 0.32, 0.01, 0.015, 0.36, -0.25, 0.0015, 0.12),  # A4
        (659.25, 0.34, 0.11, 0.015, 0.42, 0.25, 0.0018, 0.14),   # E5
        (1318.51, 0.12, 0.12, 0.012, 0.30, 0.15, 0.0012, 0.05),  # E6 shimmer
    ],
    reverb_mix=0.20,
    gain=0.68,
)

# 3. Notification chime (0.65s)
synthesize_wav(
    "notification.wav",
    0.65,
    [
        (659.25, 0.32, 0.01, 0.012, 0.24, -0.20, 0.0012, 0.10),  # E5
        (987.77, 0.30, 0.08, 0.012, 0.28, 0.20, 0.0014, 0.10),   # B5
    ],
    reverb_mix=0.18,
    gain=0.65,
)

# 4. Logout cadence (1.5s)
synthesize_wav(
    "logout.wav",
    1.5,
    [
        (659.25, 0.26, 0.02, 0.03, 0.55, 0.25, 0.0018, 0.10),    # E5
        (554.37, 0.26, 0.14, 0.03, 0.55, -0.20, 0.0018, 0.10),   # C#5
        (440.00, 0.28, 0.26, 0.04, 0.65, 0.15, 0.0016, 0.08),    # A4
        (146.83, 0.30, 0.34, 0.08, 0.85, 0.00, 0.0010, 0.06),    # D3
    ],
    reverb_mix=0.24,
    gain=0.68,
)
print("[Sourceless] Synthesized 48kHz stereo WAV suite in /usr/share/sounds/sourceless/")


# -----------------------------------------------------------------------------
# Part B: Derive 5 Distinct Official Theme Suites from SourcelessGlass
# -----------------------------------------------------------------------------
import re


def remap_text(text, replacements):
    if not replacements:
        return text
    mapping = dict(replacements)
    pattern = re.compile("|".join(re.escape(k) for k in sorted(mapping, key=len, reverse=True)))
    return pattern.sub(lambda m: mapping[m.group(0)], text)


def clone_tree_with_remap(src_dir, dst_dir, replacements, rename_prefix=None):
    src = pathlib.Path(src_dir)
    dst = pathlib.Path(dst_dir)
    if not src.exists():
        return
    if dst.exists():
        shutil.rmtree(dst)
    dst.mkdir(parents=True, exist_ok=True)
    for item in src.rglob("*"):
        rel = item.relative_to(src)
        rel_str = str(rel)
        if rename_prefix and rel_str.endswith("rc") and "Glass" in item.name:
            rel = rel.with_name(item.name.replace("SourcelessGlass", rename_prefix))
        target = dst / rel
        if item.is_dir():
            target.mkdir(parents=True, exist_ok=True)
        else:
            target.parent.mkdir(parents=True, exist_ok=True)
            if item.suffix.lower() in {".svg", ".json", ".colors", ".kvconfig", ".desktop", ""} or item.name.endswith("rc"):
                try:
                    raw = item.read_text(encoding="utf-8")
                    target.write_text(remap_text(raw, replacements), encoding="utf-8")
                    continue
                except UnicodeDecodeError:
                    pass
            shutil.copy2(item, target)


LUNARIA_REMAP = [
    ("SourceLess Liquid Glass", "SourceLess Lunaria Pearl"),
    ("SourcelessGlass", "SourcelessLunaria"),
    ("Frosted Obsidian glass with Cyber Violet & Lime rim lighting (GPU Blur)",
     "Frosted Alabaster daylight glass with Royal Sapphire & Sky Cyan accents (Light • GPU Blur)"),
    ("respect_darkness=true", "respect_darkness=false"),
    ("opaque_colors=false", "opaque_colors=false"),
    ('fill="#0C101C" fill-opacity="0.64"', 'fill="#F4F7FD" fill-opacity="0.78"'),
    ('fill="#101420" fill-opacity="0.62"', 'fill="#F6F9FF" fill-opacity="0.82"'),
    ('fill="#ffffff" fill-opacity="0.07"', 'fill="#161C30" fill-opacity="0.06"'),
    ('fill="#ffffff" fill-opacity="0.16"', 'fill="#161C30" fill-opacity="0.14"'),
    ('fill="#ffffff" fill-opacity="0.14"', 'fill="#161C30" fill-opacity="0.10"'),
    ('fill="#ffffff" fill-opacity="0.22"', 'fill="#161C30" fill-opacity="0.18"'),
    ('fill="#FFFFFF" fill-opacity="0.08"', 'fill="#161C30" fill-opacity="0.07"'),
    ('fill="#FFFFFF" fill-opacity="0.04"', 'fill="#161C30" fill-opacity="0.04"'),
    ('fill="#FFFFFF" fill-opacity="0.03"', 'fill="#161C30" fill-opacity="0.03"'),
    ('stroke="#FFFFFF" stroke-opacity="0.14"', 'stroke="#161C30" stroke-opacity="0.14"'),
    ("#D5DCFA", "#242E4C"),
    ("#eff0f1", "#161C30"),
    ("15,18,30", "238,242,250"),
    ("20,24,39", "228,234,247"),
    ("11,14,23", "255,255,255"),
    ("16,20,33", "245,248,254"),
    ("24,29,47", "226,232,245"),
    ("30,36,58", "215,223,240"),
    ("13,16,27", "232,238,249"),
    ("18,22,36", "245,248,254"),
    ("14,18,31", "238,242,250"),
    ("10,13,22", "226,232,245"),
    ("232,236,255", "22,28,48"),
    ("148,155,192", "94,104,136"),
    ("94,102,135", "140,150,178"),
    ("167,255,82", "79,70,229"),
    ("96,84,242", "79,70,229"),
    ("115,104,247", "14,165,233"),
    ("124,114,255", "67,56,202"),
    ("#0f121e", "#eef2fa"), ("#0F121E", "#EEF2FA"),
    ("#0b0e17", "#ffffff"), ("#0B0E17", "#FFFFFF"),
    ("#111524", "#f4f7fd"), ("#111524", "#F4F7FD"),
    ("#0e121f", "#eef2fa"), ("#0E121F", "#EEF2FA"),
    ("#0c101c", "#f4f7fd"), ("#0C101C", "#F4F7FD"),
    ("#0a0d16", "#e2e8f5"), ("#0A0D16", "#E2E8F5"),
    ("#101420", "#f6f9ff"),
    ("#141929", "#e8eef9"),
    ("#181d2f", "#e2e8f5"), ("#181D2F", "#E2E8F5"),
    ("#191f32", "#e2e8f5"), ("#212840", "#d5ddf0"), ("#28304c", "#c8d2e8"),
    ("#232A42", "#FFFFFF"), ("#1E2438", "#EDF1FA"), ("#080A12", "#C8D2E8"),
    ("#E8ECFF", "#161C30"), ("#e8ecff", "#161c30"), ("#5E6687", "#8C96B2"),
    ("#6054f2", "#4f46e5"), ("#6054F2", "#4F46E5"),
    ("#4940B8", "#6366F1"),
    ("#7368f7", "#0ea5e9"), ("#7368F7", "#0EA5E9"),
    ("#7c6aff", "#4f46e5"), ("#7C72FF", "#4338CA"),
    ("#a7ff52", "#4f46e5"), ("#A7FF52", "#4F46E5"),
    ("#2ac3a2", "#0284c7"), ("#2AC3A2", "#0284C7"),
    ("#6E62FF", "#0EA5E9"),
]

CRIMSON_REMAP = [
    ("SourceLess Liquid Glass", "SourceLess Crimson Nebula"),
    ("SourcelessGlass", "SourcelessCrimson"),
    ("Frosted Obsidian glass with Cyber Violet & Lime rim lighting (GPU Blur)",
     "Velvet Ruby glass with Scarlet Rose & Molten Gold rim lighting (GPU Blur)"),
    ("#0f121e", "#1b0811"), ("#0F121E", "#1B0811"),
    ("15,18,30", "27,8,17"),
    ("#0b0e17", "#14060d"), ("#0B0E17", "#14060D"),
    ("11,14,23", "20,6,13"),
    ("#0e121f", "#1a0710"), ("#0E121F", "#1A0710"),
    ("14,18,31", "26,7,16"),
    ("#0c101c", "#18060f"), ("#0C101C", "#18060F"),
    ("#0a0d16", "#12050b"), ("#0A0D16", "#12050B"),
    ("10,13,22", "18,5,11"),
    ("#101420", "#1a0710"),
    ("#111524", "#210a15"),
    ("20,24,39", "38,12,24"),
    ("16,20,33", "28,9,18"),
    ("13,16,27", "23,7,15"),
    ("18,22,36", "34,11,22"),
    ("#141929", "#260c18"),
    ("#181d2f", "#2c0e1c"), ("#181D2F", "#2C0E1C"),
    ("24,29,47", "44,14,28"),
    ("30,36,58", "56,18,35"),
    ("#191f32", "#2f101f"), ("#212840", "#3c1427"), ("#28304c", "#4b1930"),
    ("#232A42", "#47182E"), ("#1E2438", "#3B1325"), ("#080A12", "#100409"),
    ("#E8ECFF", "#FFF1F4"), ("#e8ecff", "#fff1f4"),
    ("232,236,255", "255,241,244"),
    ("#6054f2", "#f43f5e"), ("#6054F2", "#F43F5E"),
    ("96,84,242", "244,63,94"),
    ("#7368f7", "#fb923c"), ("#7368F7", "#FB923C"),
    ("115,104,247", "251,146,60"),
    ("#7c6aff", "#f43f5e"), ("#7C72FF", "#FB7185"),
    ("#a7ff52", "#fbbf24"), ("#A7FF52", "#FBBF24"),
    ("167,255,82", "251,191,36"),
    ("#2ac3a2", "#fb923c"), ("#2AC3A2", "#FB923C"),
    ("#6E62FF", "#FB7185"),
]

AURORA_REMAP = [
    ("SourceLess Liquid Glass", "SourceLess Emerald Borealis"),
    ("SourcelessGlass", "SourcelessAurora"),
    ("Frosted Obsidian glass with Cyber Violet & Lime rim lighting (GPU Blur)",
     "Northern Forest emerald glass with Mint & Glacier Cyan rim lighting (GPU Blur)"),
    ("#0f121e", "#051914"), ("#0F121E", "#051914"),
    ("15,18,30", "5,25,20"),
    ("#0b0e17", "#04130f"), ("#0B0E17", "#04130F"),
    ("11,14,23", "4,19,15"),
    ("#0e121f", "#051813"), ("#0E121F", "#051813"),
    ("14,18,31", "5,24,19"),
    ("#0c101c", "#041611"), ("#0C101C", "#041611"),
    ("#0a0d16", "#03100c"), ("#0A0D16", "#03100C"),
    ("10,13,22", "3,16,12"),
    ("#101420", "#051813"),
    ("#111524", "#071f19"),
    ("20,24,39", "9,36,29"),
    ("16,20,33", "6,27,22"),
    ("13,16,27", "4,22,17"),
    ("18,22,36", "8,31,25"),
    ("#141929", "#09241d"),
    ("#181d2f", "#0c2c24"), ("#181D2F", "#0C2C24"),
    ("24,29,47", "12,44,36"),
    ("30,36,58", "16,56,46"),
    ("#191f32", "#0d3027"), ("#212840", "#113d32"), ("#28304c", "#164c3e"),
    ("#232A42", "#14483B"), ("#1E2438", "#0F382E"), ("#080A12", "#020B08"),
    ("#E8ECFF", "#ECFEFF"), ("#e8ecff", "#ecfeff"),
    ("232,236,255", "236,254,255"),
    ("#6054f2", "#10b981"), ("#6054F2", "#10B981"),
    ("96,84,242", "16,185,129"),
    ("#7368f7", "#22d3ee"), ("#7368F7", "#22D3EE"),
    ("115,104,247", "34,211,238"),
    ("#7c6aff", "#10b981"), ("#7C72FF", "#34D399"),
    ("#a7ff52", "#34d399"), ("#A7FF52", "#34D399"),
    ("167,255,82", "52,211,153"),
    ("#2ac3a2", "#22d3ee"), ("#2AC3A2", "#22D3EE"),
    ("#6E62FF", "#22D3EE"),
]

SOLARIS_REMAP = [
    ("SourceLess Liquid Glass", "SourceLess Solaris Gold"),
    ("SourcelessGlass", "SourcelessSolaris"),
    ("Frosted Obsidian glass with Cyber Violet & Lime rim lighting (GPU Blur)",
     "Warm Espresso-Bronze glass with Solar Gold & Champagne accents (GPU Blur)"),
    ("#0f121e", "#171109"), ("#0F121E", "#171109"),
    ("15,18,30", "23,17,9"),
    ("#0b0e17", "#110c06"), ("#0B0E17", "#110C06"),
    ("11,14,23", "17,12,6"),
    ("#0e121f", "#161008"), ("#0E121F", "#161008"),
    ("14,18,31", "22,16,8"),
    ("#0c101c", "#140e07"), ("#0C101C", "#140E07"),
    ("#0a0d16", "#0e0a05"), ("#0A0D16", "#0E0A05"),
    ("10,13,22", "14,10,5"),
    ("#101420", "#161008"),
    ("#111524", "#1c150b"),
    ("20,24,39", "33,24,13"),
    ("16,20,33", "25,18,10"),
    ("13,16,27", "20,15,8"),
    ("18,22,36", "29,21,11"),
    ("#141929", "#21180d"),
    ("#181d2f", "#281e10"), ("#181D2F", "#281E10"),
    ("24,29,47", "40,30,16"),
    ("30,36,58", "51,38,20"),
    ("#191f32", "#2b2011"), ("#212840", "#382a16"), ("#28304c", "#47351c"),
    ("#232A42", "#42311A"), ("#1E2438", "#352715"), ("#080A12", "#0B0804"),
    ("#E8ECFF", "#FEFCE8"), ("#e8ecff", "#fefce8"),
    ("232,236,255", "254,252,232"),
    ("#6054f2", "#f59e0b"), ("#6054F2", "#F59E0B"),
    ("96,84,242", "245,158,11"),
    ("#7368f7", "#facc15"), ("#7368F7", "#FACC15"),
    ("115,104,247", "250,204,21"),
    ("#7c6aff", "#f59e0b"), ("#7C72FF", "#FBBF24"),
    ("#a7ff52", "#fde047"), ("#A7FF52", "#FDE047"),
    ("167,255,82", "253,224,71"),
    ("#2ac3a2", "#fb923c"), ("#2AC3A2", "#FB923C"),
    ("#6E62FF", "#FACC15"),
]

OBSIDIAN_REMAP = [
    ("SourceLess Liquid Glass", "SourceLess Stealth Carbon"),
    ("SourcelessGlass", "SourcelessObsidian"),
    ("Frosted Obsidian glass with Cyber Violet & Lime rim lighting (GPU Blur)",
     "Pure pitch-black OLED carbon with Ice-Cyan hairline contrast (Zero Blur)"),
    ('"enabled": true', '"enabled": false'),
    ("translucent_windows=true", "translucent_windows=false"),
    ("blurring=true", "blurring=false"),
    ("popup_blurring=true", "popup_blurring=false"),
    ("blur_translucent=true", "blur_translucent=false"),
    ('fill-opacity="0.64"', 'fill-opacity="0.98"'),
    ('fill-opacity="0.62"', 'fill-opacity="0.98"'),
    ('fill-opacity="0.88"', 'fill-opacity="0.99"'),
    ('fill-opacity="0.84"', 'fill-opacity="0.97"'),
    ("#0f121e", "#050609"), ("#0F121E", "#050609"),
    ("15,18,30", "5,6,9"),
    ("#0b0e17", "#030406"), ("#0B0E17", "#030406"),
    ("11,14,23", "3,4,6"),
    ("#0e121f", "#050609"), ("#0E121F", "#050609"),
    ("14,18,31", "5,6,9"),
    ("#0c101c", "#040507"), ("#0C101C", "#040507"),
    ("#0a0d16", "#020305"), ("#0A0D16", "#020305"),
    ("10,13,22", "2,3,5"),
    ("#101420", "#050609"),
    ("#141827", "#090b10"), ("#141929", "#090b10"),
    ("20,24,39", "9,11,16"),
    ("#181d2f", "#0e1118"), ("#181D2F", "#0E1118"),
    ("24,29,47", "14,17,24"),
    ("#6054f2", "#38bdf8"), ("#6054F2", "#38BDF8"),
    ("96,84,242", "56,189,248"),
    ("#7368f7", "#7dd3fc"), ("#7368F7", "#7DD3FC"),
    ("115,104,247", "125,211,252"),
    ("#a7ff52", "#38bdf8"), ("#A7FF52", "#38BDF8"),
    ("167,255,82", "56,189,248"),
]

THEME_SUITES = [
    ("SourcelessLunaria", LUNARIA_REMAP),
    ("SourcelessCrimson", CRIMSON_REMAP),
    ("SourcelessAurora", AURORA_REMAP),
    ("SourcelessSolaris", SOLARIS_REMAP),
    ("SourcelessObsidian", OBSIDIAN_REMAP),
]

for t_id, t_remap in THEME_SUITES:
    clone_tree_with_remap("/usr/share/plasma/desktoptheme/SourcelessGlass", f"/usr/share/plasma/desktoptheme/{t_id}", t_remap)
    clone_tree_with_remap("/usr/share/aurorae/themes/SourcelessGlass", f"/usr/share/aurorae/themes/{t_id}", t_remap, rename_prefix=t_id)
    clone_tree_with_remap("/usr/share/Kvantum/SourcelessGlass", f"/usr/share/Kvantum/{t_id}", t_remap, rename_prefix=t_id)
    kdir = pathlib.Path(f"/usr/share/Kvantum/{t_id}")
    for ext in ("kvconfig", "svg"):
        old_f = kdir / f"SourcelessGlass.{ext}"
        new_f = kdir / f"{t_id}.{ext}"
        if old_f.exists():
            old_f.rename(new_f)

cs_src = pathlib.Path("/usr/share/color-schemes/SourcelessGlass.colors")
if cs_src.exists():
    cs_raw = cs_src.read_text(encoding="utf-8")
    for t_id, t_remap in THEME_SUITES:
        pathlib.Path(f"/usr/share/color-schemes/{t_id}.colors").write_text(remap_text(cs_raw, t_remap), encoding="utf-8")

print("[Sourceless] Generated 5 companion themes: Lunaria, Crimson, Aurora, Solaris, Obsidian.")


# -----------------------------------------------------------------------------
# Part C: Render 6 Theme Thumbnails & 4 Bespoke 4K Wallpapers
# -----------------------------------------------------------------------------
try:
    from PyQt6.QtCore import QPointF, QRectF, Qt
    from PyQt6.QtGui import (
        QColor,
        QGuiApplication,
        QImage,
        QLinearGradient,
        QPainter,
        QPainterPath,
        QPen,
        QRadialGradient,
    )

    _app = QGuiApplication(["sourceless-asset-gen"])

    def render_theme_preview(theme_id, bg_top, bg_bot, win_col, accent1, accent2, glass_alpha, is_light=False):
        img = QImage(480, 270, QImage.Format.Format_ARGB32)
        p = QPainter(img)
        p.setRenderHint(QPainter.RenderHint.Antialiasing, True)

        grad = QLinearGradient(0, 0, 480, 270)
        grad.setColorAt(0.0, QColor(bg_top))
        grad.setColorAt(1.0, QColor(bg_bot))
        p.fillRect(0, 0, 480, 270, grad)

        orb = QRadialGradient(QPointF(140, 80), 210)
        c1 = QColor(accent1)
        c1.setAlpha(90 if is_light else 76)
        orb.setColorAt(0.0, c1)
        orb.setColorAt(1.0, QColor(0, 0, 0, 0))
        p.fillRect(0, 0, 480, 270, orb)

        orb2 = QRadialGradient(QPointF(370, 195), 185)
        c2 = QColor(accent2)
        c2.setAlpha(72 if is_light else 60)
        orb2.setColorAt(0.0, c2)
        orb2.setColorAt(1.0, QColor(0, 0, 0, 0))
        p.fillRect(0, 0, 480, 270, orb2)

        win_rect = QRectF(72, 34, 336, 174)
        wc = QColor(win_col)
        wc.setAlpha(glass_alpha)
        p.setBrush(wc)
        border = QLinearGradient(72, 34, 408, 208)
        border.setColorAt(0.0, QColor(accent2))
        border.setColorAt(1.0, QColor(accent1))
        p.setPen(QPen(border, 1.8))
        p.drawRoundedRect(win_rect, 12, 12)

        for idx, col in enumerate(["#F2546D", "#F5A623", "#2AC3A2"]):
            p.setBrush(QColor(col))
            p.setPen(Qt.PenStyle.NoPen)
            p.drawEllipse(QPointF(388 - idx * 14, 50), 3.6, 3.6)

        ink = QColor(22, 28, 48, 52) if is_light else QColor(232, 236, 255, 45)
        card_fill = QColor(22, 28, 48, 20) if is_light else QColor(232, 236, 255, 22)
        p.setBrush(QColor(accent1))
        p.drawRoundedRect(QRectF(94, 72, 92, 12), 5, 5)
        p.setBrush(ink)
        p.drawRoundedRect(QRectF(94, 96, 210, 8), 4, 4)
        p.drawRoundedRect(QRectF(94, 112, 160, 8), 4, 4)
        p.setBrush(card_fill)
        p.drawRoundedRect(QRectF(94, 134, 290, 52), 8, 8)

        dock = QColor(win_col)
        dock.setAlpha(min(250, glass_alpha + 18))
        p.setBrush(dock)
        p.setPen(QPen(QColor(22, 28, 48, 36) if is_light else QColor(255, 255, 255, 38), 1.0))
        p.drawRoundedRect(QRectF(140, 226, 200, 26), 13, 13)
        mid_dot = "#161C30" if is_light else "#E8ECFF"
        for i in range(4):
            p.setBrush(QColor(accent1 if i == 0 else (accent2 if i == 3 else mid_dot)))
            p.setPen(Qt.PenStyle.NoPen)
            p.drawRoundedRect(QRectF(172 + i * 38, 233, 14, 12), 4, 4)

        p.end()
        out = pathlib.Path(f"/usr/share/plasma/desktoptheme/{theme_id}/preview.png")
        out.parent.mkdir(parents=True, exist_ok=True)
        img.save(str(out), "PNG")

    render_theme_preview("SourcelessGlass", "#0C1024", "#060810", "#0E121F", "#6054F2", "#A7FF52", 215, False)
    render_theme_preview("SourcelessLunaria", "#DCE5F8", "#F4F7FE", "#FFFFFF", "#4F46E5", "#0EA5E9", 225, True)
    render_theme_preview("SourcelessCrimson", "#2E0B1A", "#100409", "#1B0811", "#F43F5E", "#FB923C", 220, False)
    render_theme_preview("SourcelessAurora", "#062920", "#020D0A", "#051914", "#10B981", "#22D3EE", 220, False)
    render_theme_preview("SourcelessSolaris", "#2B1E0D", "#0E0904", "#171109", "#F59E0B", "#FDE047", 220, False)
    render_theme_preview("SourcelessObsidian", "#05070B", "#020204", "#050609", "#38BDF8", "#7DD3FC", 252, False)

    def render_4k_wallpaper(dir_name, display_name, sky_stops, orbs, waves):
        wp_dir = pathlib.Path(f"/usr/share/wallpapers/{dir_name}")
        wp_img_dir = wp_dir / "contents" / "images"
        wp_img_dir.mkdir(parents=True, exist_ok=True)
        wp_meta = {
            "KPlugin": {
                "Authors": [{"Name": "SourceLess Design Studio"}],
                "Id": dir_name,
                "Name": display_name,
            }
        }
        (wp_dir / "metadata.json").write_text(json.dumps(wp_meta, indent=4) + "\n", encoding="utf-8")

        wp = QImage(3840, 2160, QImage.Format.Format_RGB32)
        p = QPainter(wp)
        p.setRenderHint(QPainter.RenderHint.Antialiasing, True)

        sky = QLinearGradient(0, 0, 3840, 2160)
        for pos, col in sky_stops:
            sky.setColorAt(pos, QColor(col))
        p.fillRect(0, 0, 3840, 2160, sky)

        for cx, cy, r, col in orbs:
            rg = QRadialGradient(QPointF(cx, cy), r)
            rg.setColorAt(0.0, col)
            rg.setColorAt(1.0, QColor(0, 0, 0, 0))
            p.fillRect(0, 0, 3840, 2160, rg)

        for y0, c1y, y1, c_start, c_end, alpha, end_fade in waves:
            path = QPainterPath()
            path.moveTo(0, y0)
            path.cubicTo(1100, c1y - 360, 2550, c1y + 420, 3840, y1 - 160)
            path.lineTo(3840, 2160)
            path.lineTo(0, 2160)
            path.closeSubpath()
            wg = QLinearGradient(0, y0 - 260, 3840, y1 + 260)
            cs = QColor(c_start)
            cs.setAlpha(alpha)
            ce = QColor(c_end)
            ce.setAlpha(max(14, alpha - 22))
            wg.setColorAt(0.0, cs)
            wg.setColorAt(0.55, ce)
            wg.setColorAt(1.0, end_fade)
            p.fillPath(path, wg)

            edge = QPainterPath()
            edge.moveTo(0, y0)
            edge.cubicTo(1100, c1y - 360, 2550, c1y + 420, 3840, y1 - 160)
            eg = QLinearGradient(0, 0, 3840, 0)
            es = QColor(c_start)
            es.setAlpha(min(220, alpha + 85))
            ee = QColor(c_end)
            ee.setAlpha(min(220, alpha + 70))
            eg.setColorAt(0.0, es)
            eg.setColorAt(1.0, ee)
            p.setPen(QPen(eg, 3.5))
            p.setBrush(Qt.BrushStyle.NoBrush)
            p.drawPath(edge)

        p.end()
        jpg_out = wp_img_dir / "3840x2160.jpg"
        if not wp.save(str(jpg_out), "JPG", 94):
            wp.save(str(wp_img_dir / "3840x2160.png"), "PNG")

    render_4k_wallpaper(
        "Sourceless-Lunaria-Pearl",
        "SourceLess Lunaria Pearl",
        [(0.0, "#EDF2FC"), (0.5, "#DDE7FB"), (1.0, "#EAEFF9")],
        [(880, 560, 1500, QColor(99, 102, 241, 78)), (3000, 1480, 1500, QColor(14, 165, 233, 68)), (1920, 360, 1200, QColor(255, 255, 255, 160))],
        [(1340, 920, 1280, "#6366F1", "#0EA5E9", 68, QColor(237, 242, 252, 0)),
         (1500, 1090, 1440, "#38BDF8", "#818CF8", 52, QColor(237, 242, 252, 0)),
         (1660, 1240, 1580, "#4F46E5", "#22D3EE", 38, QColor(237, 242, 252, 0))],
    )
    render_4k_wallpaper(
        "Sourceless-Crimson-Nebula",
        "SourceLess Crimson Nebula",
        [(0.0, "#0F0308"), (0.5, "#1E0612"), (1.0, "#080205")],
        [(900, 620, 1450, QColor(244, 63, 94, 88)), (2980, 1460, 1500, QColor(251, 146, 60, 64)), (2150, 480, 1100, QColor(251, 191, 36, 36))],
        [(1320, 920, 1280, "#F43F5E", "#FB923C", 78, QColor(15, 3, 8, 0)),
         (1490, 1080, 1430, "#FB7185", "#FBBF24", 54, QColor(15, 3, 8, 0)),
         (1650, 1230, 1570, "#E11D48", "#FB923C", 40, QColor(15, 3, 8, 0))],
    )
    render_4k_wallpaper(
        "Sourceless-Cyber-Aurora",
        "SourceLess Emerald Borealis",
        [(0.0, "#030D0A"), (0.5, "#061C16"), (1.0, "#020806")],
        [(920, 640, 1450, QColor(16, 185, 129, 86)), (2980, 1480, 1500, QColor(34, 211, 238, 66)), (2250, 520, 1100, QColor(52, 211, 153, 42))],
        [(1320, 920, 1280, "#10B981", "#22D3EE", 78, QColor(3, 13, 10, 0)),
         (1480, 1080, 1420, "#34D399", "#38BDF8", 54, QColor(3, 13, 10, 0)),
         (1640, 1220, 1560, "#059669", "#2DD4BF", 40, QColor(3, 13, 10, 0))],
    )
    render_4k_wallpaper(
        "Sourceless-Solaris-Gold",
        "SourceLess Solaris Gold",
        [(0.0, "#0D0904"), (0.5, "#1A1207"), (1.0, "#070502")],
        [(920, 600, 1450, QColor(245, 158, 11, 86)), (2980, 1480, 1500, QColor(250, 204, 21, 58)), (2200, 500, 1100, QColor(251, 146, 60, 38))],
        [(1320, 920, 1280, "#F59E0B", "#FDE047", 76, QColor(13, 9, 4, 0)),
         (1480, 1080, 1420, "#FBBF24", "#FB923C", 54, QColor(13, 9, 4, 0)),
         (1640, 1220, 1560, "#D97706", "#FACC15", 40, QColor(13, 9, 4, 0))],
    )
    print("[Sourceless] Rendered 6 theme previews & 4 bespoke 4K wallpapers.")
except Exception as exc:
    print(f"[Sourceless] Warning: headless PyQt6 image rendering skipped: {exc}")
PYEOF
