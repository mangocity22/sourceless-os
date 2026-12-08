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
    ("opacity:0.90;fill:#0f121e", "opacity:0.97;fill:#eef2fa"),
    ("opacity:0.86;fill:#0f121e", "opacity:0.95;fill:#eef2fa"),
    ('fill="#FFFFFF" fill-opacity="0.14"', 'fill="#161C30" fill-opacity="0.10"'),
    ('fill="#FFFFFF" fill-opacity="0.22"', 'fill="#161C30" fill-opacity="0.17"'),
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
    ("#eff0f1", "#334155"),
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
    ("opacity:0.90;fill:#0f121e", "opacity:0.99;fill:#050609"),
    ("opacity:0.86;fill:#0f121e", "opacity:0.97;fill:#050609"),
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
    from PyQt6.QtCore import QByteArray, QPointF, QRectF, Qt
    from PyQt6.QtGui import (
        QBrush,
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

    def build_logo_svg(col_start, col_end, dot_col, include_hex=False):
        hex_part = ""
        if include_hex:
            hex_part = (
                '<path fill="url(#slg)" d="M255.8,510.2c-8.4,0-16.7-2.2-24.2-6.5l-178.4-103'
                'c-14.9-8.6-24.2-24.6-24.2-41.8v-206.1c0-17.2,9.3-33.2,24.2-41.8L231.7,8'
                'c14.9-8.6,33.4-8.6,48.3,0l178.4,103c14.9,8.6,24.2,24.6,24.2,41.8v206.1'
                'c0,17.2-9.3,33.2-24.2,41.8l-178.4,103c-7.5,4.3-15.8,6.5-24.2,6.5Z'
                'M255.8,8c-7.2,0-14.5,1.9-20.9,5.6L56.4,116.6c-12.9,7.5-20.9,21.4-20.9,36.3v206.1'
                'c0,14.9,8,28.8,20.9,36.3l178.4,103c12.9,7.5,29,7.5,41.9,0l178.4-103'
                'c12.9-7.5,20.9-21.4,20.9-36.3v-206.1c0-14.9-8-28.8-20.9-36.3L276.8,13.6'
                'c-6.5-3.7-13.7-5.6-20.9-5.6Z"/>'
            )
        p1 = (
            "M281.4,340.3c.1.6.2,1.1.2,1.7,0,3.7-2.6,7-6.3,7.8l-112.9,23.9-30.8-33.1"
            "-32.7-35.1-29-31.1,48.9-179.7,61.3,68.1-36.2,133.2,92.9-19.7"
            "c4.1-.9,8.5,1.4,9.7,5.4.7,2.4.3,4.8-1,6.7-1.1,1.7-2.9,3-5,3.4l-19.6,4.2"
            "c-4.3.9-7.1,5.1-6.2,9.5h0c.9,4.3,5.2,7.1,9.5,6.2l48.8-10.3"
            "c4.3-.9,8.6,1.8,9.5,6.2.1.5.2,1.1.2,1.6,0,3.7-2.6,7-6.3,7.8l-48.8,10.3"
            "c-4.3.9-7.1,5.1-6.2,9.5.8,3.8,4.1,6.3,7.8,6.3s1.1,0,1.6-.2l41.4-8.8"
            "c4.3-.9,8.6,1.8,9.5,6.2Z"
        )
        p2 = (
            "M230.3,171.5c-.1-.6-.2-1.1-.2-1.7,0-3.7,2.6-7,6.3-7.8l112.9-23.9,30.8,33.1"
            ",32.7,35.1,29,31.1-48.9,179.7-61.3-68.1,36.2-133.2-92.9,19.7"
            "c-4.1.9-8.5-1.4-9.7-5.4-.7-2.4-.3-4.8,1-6.7,1.1-1.7,2.9-3,5-3.4l19.6-4.2"
            "c4.3-.9,7.1-5.1,6.2-9.5h0c-.9-4.3-5.2-7.1-9.5-6.2l-48.8,10.3"
            "c-4.3.9-8.6-1.8-9.5-6.2-.1-.5-.2-1.1-.2-1.6,0-3.7,2.6-7,6.3-7.8l48.8-10.3"
            "c4.3-.9,7.1-5.1,6.2-9.5-.8-3.8-4.1-6.3-7.8-6.3s-1.1,0-1.6.2l-41.4,8.8"
            "c-4.3.9-8.6-1.8-9.5-6.2Z"
        )
        return (
            '<?xml version="1.0" encoding="UTF-8"?>\n'
            '<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 512 512">\n'
            '  <defs>\n'
            '    <linearGradient id="slg" x1="29.1" y1="255.9" x2="482.6" y2="255.9" gradientUnits="userSpaceOnUse">\n'
            f'      <stop offset="0" stop-color="{col_start}"/>\n'
            f'      <stop offset="1" stop-color="{col_end}"/>\n'
            '    </linearGradient>\n'
            '  </defs>\n'
            f'  {hex_part}\n'
            f'  <circle fill="{dot_col}" cx="261.7" cy="277.6" r="6"/>\n'
            f'  <circle fill="{dot_col}" cx="297.7" cy="303.3" r="6"/>\n'
            f'  <circle fill="{dot_col}" cx="249.8" cy="235.5" r="6"/>\n'
            f'  <circle fill="{dot_col}" cx="213.7" cy="209.8" r="6"/>\n'
            f'  <path fill="url(#slg)" d="{p1}"/>\n'
            f'  <path fill="url(#slg)" d="{p2}"/>\n'
            '</svg>\n'
        )

    def render_logo_image(size_px, col_start, col_end, dot_col, include_hex=False):
        svg_bytes = build_logo_svg(col_start, col_end, dot_col, include_hex=include_hex).encode("utf-8")
        img = QImage.fromData(QByteArray(svg_bytes), "SVG")
        if img.isNull():
            try:
                from PyQt6.QtSvg import QSvgRenderer
                img = QImage(size_px, size_px, QImage.Format.Format_ARGB32_Premultiplied)
                img.fill(Qt.GlobalColor.transparent)
                sp = QPainter(img)
                renderer = QSvgRenderer(QByteArray(svg_bytes))
                renderer.render(sp, QRectF(0, 0, size_px, size_px))
                sp.end()
            except Exception:
                img = QImage()
        if img.isNull():
            fallback_png = pathlib.Path("/usr/share/plymouth/themes/spinner/sourceless-logo.png")
            if fallback_png.exists():
                base = QImage(str(fallback_png)).convertToFormat(QImage.Format.Format_ARGB32_Premultiplied)
                if not base.isNull():
                    base = base.scaled(
                        size_px,
                        size_px,
                        Qt.AspectRatioMode.KeepAspectRatio,
                        Qt.TransformationMode.SmoothTransformation,
                    )
                    tp = QPainter(base)
                    tp.setCompositionMode(QPainter.CompositionMode.CompositionMode_SourceIn)
                    grad = QLinearGradient(0, 0, base.width(), base.height())
                    grad.setColorAt(0.0, QColor(col_start))
                    grad.setColorAt(1.0, QColor(col_end))
                    tp.fillRect(base.rect(), grad)
                    tp.end()
                    return base
            return img
        if img.width() != size_px or img.height() != size_px:
            img = img.scaled(
                size_px,
                size_px,
                Qt.AspectRatioMode.KeepAspectRatio,
                Qt.TransformationMode.SmoothTransformation,
            )
        return img

    def draw_sourceless_wordmark(painter, cx, cy, h, stops, shadow_color):
        w = h * 1.06
        gap = h * 0.34
        r = h * 0.22
        sw = h * 0.132
        letters = "SOURCELESS"
        total_w = len(letters) * w + (len(letters) - 1) * gap
        x_start = cx - total_w * 0.5
        top = cy - h * 0.5
        bot = cy + h * 0.5
        mid_y = cy

        gp = QPainterPath()
        for idx, ch in enumerate(letters):
            x = x_start + idx * (w + gap)
            if ch == "S":
                gp.moveTo(x + w, top)
                gp.lineTo(x + r, top)
                gp.quadTo(x, top, x, top + r)
                gp.lineTo(x, mid_y - r)
                gp.quadTo(x, mid_y, x + r, mid_y)
                gp.lineTo(x + w - r, mid_y)
                gp.quadTo(x + w, mid_y, x + w, mid_y + r)
                gp.lineTo(x + w, bot - r)
                gp.quadTo(x + w, bot, x + w - r, bot)
                gp.lineTo(x, bot)
            elif ch == "O":
                gp.addRoundedRect(QRectF(x, top, w, h), r, r)
            elif ch == "U":
                gp.moveTo(x, top)
                gp.lineTo(x, bot - r)
                gp.quadTo(x, bot, x + r, bot)
                gp.lineTo(x + w - r, bot)
                gp.quadTo(x + w, bot, x + w, bot - r)
                gp.lineTo(x + w, top)
            elif ch == "R":
                gp.moveTo(x, bot)
                gp.lineTo(x, top)
                gp.lineTo(x + w - r, top)
                gp.quadTo(x + w, top, x + w, top + r)
                gp.lineTo(x + w, mid_y - r)
                gp.quadTo(x + w, mid_y, x + w - r, mid_y)
                gp.lineTo(x, mid_y)
                gp.moveTo(x + w * 0.56, mid_y)
                gp.lineTo(x + w, bot)
            elif ch == "C":
                gp.moveTo(x + w, top)
                gp.lineTo(x + r, top)
                gp.quadTo(x, top, x, top + r)
                gp.lineTo(x, bot - r)
                gp.quadTo(x, bot, x + r, bot)
                gp.lineTo(x + w, bot)
            elif ch == "E":
                gp.moveTo(x, top)
                gp.lineTo(x + w, top)
                gp.moveTo(x, mid_y)
                gp.lineTo(x + w, mid_y)
                gp.moveTo(x, bot)
                gp.lineTo(x + w, bot)
            elif ch == "L":
                gp.moveTo(x, top)
                gp.lineTo(x, bot - r)
                gp.quadTo(x, bot, x + r, bot)
                gp.lineTo(x + w, bot)

        painter.save()
        painter.setBrush(Qt.BrushStyle.NoBrush)

        # Soft ambient depth shadow behind glyphs
        sh_pen = QPen(shadow_color, sw + 4.0, Qt.PenStyle.SolidLine, Qt.PenCapStyle.RoundCap, Qt.PenJoinStyle.RoundJoin)
        painter.translate(0.0, 6.0)
        painter.setPen(sh_pen)
        painter.drawPath(gp)
        painter.translate(0.0, -6.0)

        wgrad = QLinearGradient(x_start, cy, x_start + total_w, cy)
        for pos, col_hex in stops:
            wgrad.setColorAt(pos, QColor(col_hex))
        main_pen = QPen(QBrush(wgrad), sw, Qt.PenStyle.SolidLine, Qt.PenCapStyle.RoundCap, Qt.PenJoinStyle.RoundJoin)
        painter.setPen(main_pen)
        painter.drawPath(gp)
        painter.restore()
        return total_w

    def render_4k_wallpaper(dir_name, display_name, sky_stops, orbs, waves, brand=None):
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
        p.setRenderHint(QPainter.RenderHint.SmoothPixmapTransform, True)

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

        if brand:
            is_light = brand.get("is_light", False)
            shadow_col = QColor(15, 23, 42, 34) if is_light else QColor(0, 0, 0, 95)
            glow_col = QColor(brand["glow_col"])

            if brand.get("layout") == "stacked":
                cx, logo_cy, word_cy = 1920.0, 810.0, 1120.0
                halo = QRadialGradient(QPointF(cx, logo_cy + 30.0), 560.0)
                halo.setColorAt(0.0, glow_col)
                halo.setColorAt(1.0, QColor(0, 0, 0, 0))
                p.fillRect(0, 0, 3840, 2160, halo)

                for ring_r, ring_op in ((258.0, 72), (336.0, 34)):
                    rc = QColor(brand["logo_c2"])
                    rc.setAlpha(ring_op)
                    p.setPen(QPen(rc, 2.2))
                    p.setBrush(Qt.BrushStyle.NoBrush)
                    p.drawEllipse(QPointF(cx, logo_cy), ring_r, ring_r)

                logo_size = 380
                logo_img = render_logo_image(
                    logo_size,
                    brand["logo_c1"],
                    brand["logo_c2"],
                    brand["dot_col"],
                    include_hex=brand.get("include_hex", True),
                )
                if not logo_img.isNull():
                    p.drawImage(
                        QRectF(cx - logo_img.width() * 0.5, logo_cy - logo_img.height() * 0.5, logo_img.width(), logo_img.height()),
                        logo_img,
                    )
                draw_sourceless_wordmark(p, cx, word_cy, 74.0, brand["word_stops"], shadow_col)
            else:
                cx, cy = 1920.0, 930.0
                halo = QRadialGradient(QPointF(cx, cy), 820.0)
                halo.setColorAt(0.0, glow_col)
                halo.setColorAt(1.0, QColor(0, 0, 0, 0))
                p.fillRect(0, 0, 3840, 2160, halo)

                logo_size = 188
                word_h = 84.0
                spacing = 54.0
                word_w = (10 * 1.06 + 9 * 0.34) * word_h
                total_lockup = logo_size + spacing + word_w
                left_x = cx - total_lockup * 0.5

                logo_img = render_logo_image(
                    logo_size,
                    brand["logo_c1"],
                    brand["logo_c2"],
                    brand["dot_col"],
                    include_hex=brand.get("include_hex", False),
                )
                if not logo_img.isNull():
                    if brand.get("rings", False):
                        logo_center = QPointF(left_x + logo_size * 0.5, cy)
                        for ring_r, ring_op in ((128.0, 54), (168.0, 26)):
                            rc = QColor(brand["logo_c2"])
                            rc.setAlpha(ring_op)
                            p.setPen(QPen(rc, 2.0))
                            p.setBrush(Qt.BrushStyle.NoBrush)
                            p.drawEllipse(logo_center, ring_r, ring_r)
                    p.drawImage(
                        QRectF(left_x + (logo_size - logo_img.width()) * 0.5, cy - logo_img.height() * 0.5, logo_img.width(), logo_img.height()),
                        logo_img,
                    )

                word_cx = left_x + logo_size + spacing + word_w * 0.5
                draw_sourceless_wordmark(p, word_cx, cy, word_h, brand["word_stops"], shadow_col)

                if brand.get("hairline", False):
                    line_y = cy + 92.0
                    lg = QLinearGradient(cx - 520.0, line_y, cx + 520.0, line_y)
                    lc0 = QColor(brand["logo_c1"]); lc0.setAlpha(0)
                    lc1 = QColor(brand["logo_c2"]); lc1.setAlpha(150)
                    lc2 = QColor(brand["logo_c1"]); lc2.setAlpha(0)
                    lg.setColorAt(0.0, lc0)
                    lg.setColorAt(0.5, lc1)
                    lg.setColorAt(1.0, lc2)
                    p.setPen(QPen(QBrush(lg), 2.4))
                    p.drawLine(QPointF(cx - 520.0, line_y), QPointF(cx + 520.0, line_y))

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
        brand={
            "layout": "horizontal",
            "logo_c1": "#4F46E5",
            "logo_c2": "#0EA5E9",
            "dot_col": "#0284C7",
            "word_stops": [(0.0, "#1E293B"), (0.5, "#4F46E5"), (1.0, "#0284C7")],
            "glow_col": QColor(255, 255, 255, 195),
            "is_light": True,
            "include_hex": False,
            "rings": True,
        },
    )
    render_4k_wallpaper(
        "Sourceless-Crimson-Nebula",
        "SourceLess Crimson Nebula",
        [(0.0, "#0F0308"), (0.5, "#1E0612"), (1.0, "#080205")],
        [(900, 620, 1450, QColor(244, 63, 94, 88)), (2980, 1460, 1500, QColor(251, 146, 60, 64)), (2150, 480, 1100, QColor(251, 191, 36, 36))],
        [(1320, 920, 1280, "#F43F5E", "#FB923C", 78, QColor(15, 3, 8, 0)),
         (1490, 1080, 1430, "#FB7185", "#FBBF24", 54, QColor(15, 3, 8, 0)),
         (1650, 1230, 1570, "#E11D48", "#FB923C", 40, QColor(15, 3, 8, 0))],
        brand={
            "layout": "horizontal",
            "logo_c1": "#F43F5E",
            "logo_c2": "#FB923C",
            "dot_col": "#FBBF24",
            "word_stops": [(0.0, "#FFF1F4"), (0.55, "#FB7185"), (1.0, "#FB923C")],
            "glow_col": QColor(244, 63, 94, 68),
            "is_light": False,
            "include_hex": False,
        },
    )
    render_4k_wallpaper(
        "Sourceless-Cyber-Aurora",
        "SourceLess Emerald Borealis",
        [(0.0, "#030D0A"), (0.5, "#061C16"), (1.0, "#020806")],
        [(920, 640, 1450, QColor(16, 185, 129, 86)), (2980, 1480, 1500, QColor(34, 211, 238, 66)), (2250, 520, 1100, QColor(52, 211, 153, 42))],
        [(1320, 920, 1280, "#10B981", "#22D3EE", 78, QColor(3, 13, 10, 0)),
         (1480, 1080, 1420, "#34D399", "#38BDF8", 54, QColor(3, 13, 10, 0)),
         (1640, 1220, 1560, "#059669", "#2DD4BF", 40, QColor(3, 13, 10, 0))],
        brand={
            "layout": "stacked",
            "logo_c1": "#10B981",
            "logo_c2": "#22D3EE",
            "dot_col": "#A7FF52",
            "word_stops": [(0.0, "#A7F3D0"), (0.5, "#10B981"), (1.0, "#22D3EE")],
            "glow_col": QColor(16, 185, 129, 72),
            "is_light": False,
            "include_hex": True,
        },
    )
    render_4k_wallpaper(
        "Sourceless-Solaris-Gold",
        "SourceLess Solaris Gold",
        [(0.0, "#0D0904"), (0.5, "#1A1207"), (1.0, "#070502")],
        [(920, 600, 1450, QColor(245, 158, 11, 86)), (2980, 1480, 1500, QColor(250, 204, 21, 58)), (2200, 500, 1100, QColor(251, 146, 60, 38))],
        [(1320, 920, 1280, "#F59E0B", "#FDE047", 76, QColor(13, 9, 4, 0)),
         (1480, 1080, 1420, "#FBBF24", "#FB923C", 54, QColor(13, 9, 4, 0)),
         (1640, 1220, 1560, "#D97706", "#FACC15", 40, QColor(13, 9, 4, 0))],
        brand={
            "layout": "horizontal",
            "logo_c1": "#FEF08A",
            "logo_c2": "#F59E0B",
            "dot_col": "#FEF08A",
            "word_stops": [(0.0, "#FEFCE8"), (0.5, "#FDE047"), (1.0, "#F59E0B")],
            "glow_col": QColor(245, 158, 11, 68),
            "is_light": False,
            "include_hex": False,
            "hairline": True,
        },
    )
    print("[Sourceless] Rendered 6 theme previews & 4 bespoke 4K wallpapers.")
except Exception as exc:
    print(f"[Sourceless] Warning: headless PyQt6 image rendering skipped: {exc}")


# -----------------------------------------------------------------------------
# Part D: Generate 6 Theme-Matched "Frosted Bento" Icon Packs
# -----------------------------------------------------------------------------
def render_bento_folder(pal, glyph_kind, stroke_w=2.1):
    t1, t2 = pal["tab"]
    p1, p2 = pal["pocket"]
    r1, r2 = pal["rim"]
    sheet = pal["sheet"]
    sheet_op = pal["sheet_op"]
    sheen_op = pal["sheen_op"]
    glyph = pal["glyph"]
    acc = pal["accent"]

    glyph_svg = ""
    if glyph_kind in ("folder", "inode-directory"):
        glyph_svg = f'<rect x="24" y="37" width="16" height="3" rx="1.5" fill="{glyph}" fill-opacity="0.34"/>'
    elif glyph_kind in ("user-home", "folder-home"):
        glyph_svg = (
            f'<path d="M32,30.2 L40.5,37.4 V45.2 C40.5,46.1 39.8,46.8 38.9,46.8 H34.8 V41.0 H29.2 V46.8 '
            f'H25.1 C24.2,46.8 23.5,46.1 23.5,45.2 V37.4 Z" '
            f'fill="none" stroke="{glyph}" stroke-width="{stroke_w}" stroke-linejoin="round" stroke-linecap="round"/>'
        )
    elif glyph_kind in ("folder-desktop", "user-desktop"):
        glyph_svg = (
            f'<rect x="22" y="30.5" width="20" height="12.5" rx="2.4" fill="none" stroke="{glyph}" stroke-width="{stroke_w}"/>'
            f'<path d="M27.5,46.8 H36.5 M32,43 V46.8" stroke="{glyph}" stroke-width="{stroke_w}" stroke-linecap="round"/>'
        )
    elif glyph_kind == "folder-documents":
        glyph_svg = (
            f'<rect x="24.5" y="29.8" width="15" height="17.2" rx="2.3" fill="none" stroke="{glyph}" stroke-width="{stroke_w}"/>'
            f'<path d="M28,35.2 H36 M28,39.2 H36 M28,43.2 H33" stroke="{glyph}" stroke-width="{max(1.7, stroke_w - 0.2):.1f}" stroke-linecap="round"/>'
        )
    elif glyph_kind == "folder-download":
        glyph_svg = (
            f'<path d="M32,30 V41.2 M27.2,36.8 L32,41.8 L36.8,36.8 M24,45.8 H40" '
            f'fill="none" stroke="{glyph}" stroke-width="{stroke_w}" stroke-linecap="round" stroke-linejoin="round"/>'
        )
    elif glyph_kind == "folder-music":
        glyph_svg = (
            f'<path d="M29,42.5 V32.2 L38.5,30.4 V40.5" fill="none" stroke="{glyph}" stroke-width="{stroke_w}" stroke-linecap="round" stroke-linejoin="round"/>'
            f'<circle cx="26.5" cy="43.5" r="2.7" fill="{glyph}"/>'
            f'<circle cx="36" cy="41.5" r="2.7" fill="{glyph}"/>'
        )
    elif glyph_kind == "folder-pictures":
        glyph_svg = (
            f'<rect x="22.5" y="30.8" width="19" height="15.2" rx="2.6" fill="none" stroke="{glyph}" stroke-width="{stroke_w}"/>'
            f'<circle cx="27.5" cy="35.6" r="1.7" fill="{glyph}"/>'
            f'<path d="M24.2,44 L30.2,38.4 L34.2,42 L37,39.4 L40.2,44" fill="none" stroke="{glyph}" stroke-width="{max(1.7, stroke_w - 0.2):.1f}" stroke-linecap="round" stroke-linejoin="round"/>'
        )
    elif glyph_kind == "folder-videos":
        glyph_svg = (
            f'<rect x="22.5" y="30.8" width="19" height="15.2" rx="2.6" fill="none" stroke="{glyph}" stroke-width="{stroke_w}"/>'
            f'<polygon points="29.5,34.8 36.8,38.4 29.5,42" fill="{glyph}"/>'
        )
    elif glyph_kind in ("folder-public", "folder-publicshare"):
        glyph_svg = (
            f'<circle cx="29" cy="34.5" r="3" fill="none" stroke="{glyph}" stroke-width="{stroke_w}"/>'
            f'<path d="M23.5,45.5 C23.5,41.8 25.8,39.8 29,39.8 C32.2,39.8 34.5,41.8 34.5,45.5" fill="none" stroke="{glyph}" stroke-width="{stroke_w}" stroke-linecap="round"/>'
            f'<circle cx="37.2" cy="35.6" r="2.2" fill="none" stroke="{glyph}" stroke-width="{max(1.6, stroke_w - 0.3):.1f}"/>'
            f'<path d="M36.5,40.4 C38.8,40.8 40.5,42.6 40.5,45.5" fill="none" stroke="{glyph}" stroke-width="{max(1.6, stroke_w - 0.3):.1f}" stroke-linecap="round"/>'
        )
    elif glyph_kind == "folder-sandbox":
        glyph_svg = (
            f'<path d="M24,33.8 L29.5,38.5 L24,43.2 M32,43.2 H39.5" '
            f'fill="none" stroke="{acc}" stroke-width="{stroke_w + 0.3:.1f}" stroke-linecap="round" stroke-linejoin="round"/>'
        )
    elif glyph_kind == "folder-templates":
        glyph_svg = (
            f'<rect x="23.5" y="30.8" width="17" height="15.2" rx="2.4" fill="none" stroke="{glyph}" stroke-width="{stroke_w}"/>'
            f'<path d="M23.5,36.2 H40.5 M30.5,36.2 V46" stroke="{glyph}" stroke-width="{max(1.7, stroke_w - 0.2):.1f}" stroke-linecap="round"/>'
        )
    elif glyph_kind in ("folder-recent", "document-open-recent"):
        glyph_svg = (
            f'<circle cx="32" cy="38.5" r="7.5" fill="none" stroke="{glyph}" stroke-width="{stroke_w}"/>'
            f'<path d="M32,34.4 V38.8 L35.2,41" fill="none" stroke="{glyph}" stroke-width="{stroke_w}" stroke-linecap="round" stroke-linejoin="round"/>'
        )
    elif glyph_kind in ("folder-network", "network-workgroup"):
        glyph_svg = (
            f'<circle cx="32" cy="38.5" r="7.5" fill="none" stroke="{glyph}" stroke-width="{stroke_w}"/>'
            f'<ellipse cx="32" cy="38.5" rx="3.4" ry="7.5" fill="none" stroke="{glyph}" stroke-width="{max(1.5, stroke_w - 0.4):.1f}"/>'
            f'<line x1="24.8" y1="38.5" x2="39.2" y2="38.5" stroke="{glyph}" stroke-width="{max(1.5, stroke_w - 0.4):.1f}"/>'
        )

    return f"""<?xml version="1.0" encoding="UTF-8"?>
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">
  <defs>
    <linearGradient id="ft" x1="8" y1="10" x2="54" y2="48" gradientUnits="userSpaceOnUse">
      <stop offset="0" stop-color="{t1}"/>
      <stop offset="1" stop-color="{t2}"/>
    </linearGradient>
    <linearGradient id="fp" x1="10" y1="23" x2="54" y2="54" gradientUnits="userSpaceOnUse">
      <stop offset="0" stop-color="{p1}" stop-opacity="0.93"/>
      <stop offset="1" stop-color="{p2}" stop-opacity="0.97"/>
    </linearGradient>
    <linearGradient id="fr" x1="8" y1="23" x2="56" y2="54" gradientUnits="userSpaceOnUse">
      <stop offset="0" stop-color="{r1}" stop-opacity="0.82"/>
      <stop offset="1" stop-color="{r2}" stop-opacity="0.34"/>
    </linearGradient>
  </defs>
  <path d="M8,16 C8,12.7 10.7,10 14,10 H25.2 C27.4,10 29.4,11 30.6,12.7 L33.2,16 H50 C53.3,16 56,18.7 56,22 V46.5 C56,50.6 52.6,54 48.5,54 H15.5 C11.4,54 8,50.6 8,46.5 Z" fill="url(#ft)"/>
  <rect x="13" y="18.2" width="38" height="14" rx="3" fill="{sheet}" fill-opacity="{sheet_op}"/>
  <rect x="6" y="23" width="52" height="31" rx="8.5" fill="url(#fp)" stroke="url(#fr)" stroke-width="1.2"/>
  <line x1="14" y1="24.2" x2="50" y2="24.2" stroke="#FFFFFF" stroke-opacity="{sheen_op}" stroke-width="1.1" stroke-linecap="round"/>
  {glyph_svg}
</svg>
"""


def render_bento_trash(pal, full=False):
    p1, p2 = pal["pocket"]
    r1, r2 = pal["rim"]
    glyph = pal["glyph"]
    acc = pal["accent"]
    fill_badge = (
        f'<rect x="20" y="19" width="24" height="7" rx="3" fill="{acc}" fill-opacity="0.82"/>'
        f'<circle cx="28" cy="18" r="3" fill="{glyph}" fill-opacity="0.72"/>'
        f'<circle cx="37" cy="19" r="2.5" fill="{acc}" fill-opacity="0.9"/>'
    ) if full else ""
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">
  <defs>
    <linearGradient id="tr-b" x1="14" y1="18" x2="50" y2="56" gradientUnits="userSpaceOnUse">
      <stop offset="0" stop-color="{p1}" stop-opacity="0.90"/>
      <stop offset="1" stop-color="{p2}" stop-opacity="0.96"/>
    </linearGradient>
    <linearGradient id="tr-r" x1="14" y1="18" x2="50" y2="56" gradientUnits="userSpaceOnUse">
      <stop offset="0" stop-color="{r1}" stop-opacity="0.80"/>
      <stop offset="1" stop-color="{r2}" stop-opacity="0.35"/>
    </linearGradient>
  </defs>
  {fill_badge}
  <path d="M25.5,13.5 C25.5,11.6 27,10 29,10 H35 C37,10 38.5,11.6 38.5,13.5 V15.5 H25.5 Z" fill="none" stroke="{r1}" stroke-opacity="0.85" stroke-width="2.1"/>
  <rect x="13" y="15.5" width="38" height="4.8" rx="2.4" fill="url(#tr-b)" stroke="url(#tr-r)" stroke-width="1"/>
  <path d="M17,22.5 H47 L44.4,49.5 C44.1,52.6 41.5,55 38.4,55 H25.6 C22.5,55 19.9,52.6 19.6,49.5 Z" fill="url(#tr-b)" stroke="url(#tr-r)" stroke-width="1.2"/>
  <path d="M26,29.5 L26.8,47 M32,29.5 V47 M38,29.5 L37.2,47" stroke="{glyph}" stroke-opacity="0.82" stroke-width="2.1" stroke-linecap="round"/>
</svg>
"""


def render_bento_drive(pal, removable=False):
    t1, t2 = pal["tab"]
    p1, p2 = pal["pocket"]
    r1, r2 = pal["rim"]
    acc = pal["accent"]
    glyph = pal["glyph"]
    sub = (
        f'<path d="M25,29 L32,22 L39,29 M32,22 V35" fill="none" stroke="{glyph}" stroke-opacity="0.88" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round"/>'
        if removable else
        f'<rect x="17" y="21" width="30" height="4" rx="2" fill="{glyph}" fill-opacity="0.22"/>'
        f'<rect x="17" y="29" width="18" height="3" rx="1.5" fill="{glyph}" fill-opacity="0.16"/>'
    )
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">
  <defs>
    <linearGradient id="dr-f" x1="10" y1="12" x2="54" y2="54" gradientUnits="userSpaceOnUse">
      <stop offset="0" stop-color="{p1}" stop-opacity="0.92"/>
      <stop offset="1" stop-color="{t2}" stop-opacity="0.97"/>
    </linearGradient>
    <linearGradient id="dr-r" x1="10" y1="12" x2="54" y2="54" gradientUnits="userSpaceOnUse">
      <stop offset="0" stop-color="{r1}" stop-opacity="0.80"/>
      <stop offset="1" stop-color="{r2}" stop-opacity="0.35"/>
    </linearGradient>
  </defs>
  <rect x="11" y="12" width="42" height="40" rx="8.5" fill="url(#dr-f)" stroke="url(#dr-r)" stroke-width="1.3"/>
  {sub}
  <rect x="12.5" y="40.5" width="39" height="10" rx="5.5" fill="{t1}" fill-opacity="0.68"/>
  <circle cx="44" cy="45.5" r="2.3" fill="{acc}"/>
  <rect x="18" y="44.2" width="16" height="2.6" rx="1.3" fill="{glyph}" fill-opacity="0.55"/>
</svg>
"""


def render_bento_app_icon(pal):
    t1, t2 = pal["tab"]
    p1, p2 = pal["pocket"]
    r1, r2 = pal["rim"]
    sheet = pal["sheet"]
    acc = pal["accent"]
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">
  <defs>
    <linearGradient id="ap-bg" x1="6" y1="6" x2="58" y2="58" gradientUnits="userSpaceOnUse">
      <stop offset="0" stop-color="{t1}"/>
      <stop offset="1" stop-color="{t2}"/>
    </linearGradient>
    <linearGradient id="ap-pk" x1="12" y1="24" x2="52" y2="52" gradientUnits="userSpaceOnUse">
      <stop offset="0" stop-color="{p1}" stop-opacity="0.95"/>
      <stop offset="1" stop-color="{p2}" stop-opacity="0.98"/>
    </linearGradient>
    <linearGradient id="ap-rm" x1="6" y1="6" x2="58" y2="58" gradientUnits="userSpaceOnUse">
      <stop offset="0" stop-color="{r1}" stop-opacity="0.88"/>
      <stop offset="1" stop-color="{r2}" stop-opacity="0.40"/>
    </linearGradient>
  </defs>
  <rect x="5" y="5" width="54" height="54" rx="14" fill="url(#ap-bg)" stroke="url(#ap-rm)" stroke-width="1.4"/>
  <path d="M13,20 C13,17.2 15.2,15 18,15 H27.2 C29,15 30.6,15.8 31.6,17.2 L33.6,20 H46 C48.8,20 51,22.2 51,25 V44 C51,47.3 48.3,50 45,50 H19 C15.7,50 13,47.3 13,44 Z" fill="{sheet}" fill-opacity="0.22"/>
  <rect x="16" y="21.5" width="32" height="10" rx="2.5" fill="{sheet}" fill-opacity="0.86"/>
  <rect x="11.5" y="25.5" width="41" height="24.5" rx="7" fill="url(#ap-pk)" stroke="{r1}" stroke-opacity="0.65" stroke-width="1.1"/>
  <rect x="26" y="36" width="12" height="3.2" rx="1.6" fill="{acc}"/>
</svg>
"""


ICON_PALETTES = {
    "SourcelessIcons": {
        "name": "Sourceless Icons",
        "inherits": "breeze-dark,breeze,hicolor",
        "tab": ("#4F46E5", "#2E2878"),
        "pocket": ("#818CF8", "#4F46E5"),
        "rim": ("#E0E7FF", "#6366F1"),
        "sheet": "#EEF2FF",
        "sheet_op": "0.86",
        "sheen_op": "0.34",
        "glyph": "#FFFFFF",
        "accent": "#A7FF52",
    },
    "SourcelessIcons-Lunaria": {
        "name": "Sourceless Icons Lunaria Light",
        "inherits": "breeze,SourcelessIcons,hicolor",
        "tab": ("#4F46E5", "#3730A3"),
        "pocket": ("#38BDF8", "#4F46E5"),
        "rim": ("#FFFFFF", "#0EA5E9"),
        "sheet": "#FFFFFF",
        "sheet_op": "0.95",
        "sheen_op": "0.52",
        "glyph": "#FFFFFF",
        "accent": "#FDE047",
    },
    "SourcelessIcons-Crimson": {
        "name": "Sourceless Icons Crimson",
        "inherits": "SourcelessIcons,breeze-dark,breeze,hicolor",
        "tab": ("#BE123C", "#6E0B26"),
        "pocket": ("#FB7185", "#E11D48"),
        "rim": ("#FFE4E6", "#FB923C"),
        "sheet": "#FFF1F2",
        "sheet_op": "0.86",
        "sheen_op": "0.34",
        "glyph": "#FFFFFF",
        "accent": "#FBBF24",
    },
    "SourcelessIcons-Aurora": {
        "name": "Sourceless Icons Aurora",
        "inherits": "SourcelessIcons,breeze-dark,breeze,hicolor",
        "tab": ("#047857", "#064032"),
        "pocket": ("#34D399", "#059669"),
        "rim": ("#D1FAE5", "#22D3EE"),
        "sheet": "#ECFDF5",
        "sheet_op": "0.86",
        "sheen_op": "0.34",
        "glyph": "#FFFFFF",
        "accent": "#22D3EE",
    },
    "SourcelessIcons-Solaris": {
        "name": "Sourceless Icons Solaris",
        "inherits": "SourcelessIcons,breeze-dark,breeze,hicolor",
        "tab": ("#B45309", "#692E06"),
        "pocket": ("#FBBF24", "#D97706"),
        "rim": ("#FEF3C7", "#FDE047"),
        "sheet": "#FFFBEB",
        "sheet_op": "0.88",
        "sheen_op": "0.36",
        "glyph": "#FFFFFF",
        "accent": "#FDE047",
    },
    "SourcelessIcons-Obsidian": {
        "name": "Sourceless Icons Obsidian",
        "inherits": "SourcelessIcons,breeze-dark,breeze,hicolor",
        "tab": ("#141C2B", "#070B12"),
        "pocket": ("#1E293B", "#0B1120"),
        "rim": ("#7DD3FC", "#38BDF8"),
        "sheet": "#94A3B8",
        "sheet_op": "0.52",
        "sheen_op": "0.28",
        "glyph": "#E0F2FE",
        "accent": "#38BDF8",
    },
}

FOLDER_NAMES = [
    "folder",
    "inode-directory",
    "folder-desktop",
    "user-desktop",
    "folder-documents",
    "folder-download",
    "folder-home",
    "user-home",
    "folder-music",
    "folder-pictures",
    "folder-public",
    "folder-publicshare",
    "folder-recent",
    "document-open-recent",
    "folder-sandbox",
    "folder-templates",
    "folder-videos",
    "folder-network",
    "network-workgroup",
]


def build_all_icon_themes(icons_root_str="/usr/share/icons"):
    icons_root = pathlib.Path(icons_root_str)
    for pack_id, pal in ICON_PALETTES.items():
        pack_dir = icons_root / pack_id
        pack_dir.mkdir(parents=True, exist_ok=True)
        index_txt = (
            "[Icon Theme]\n"
            f"Name={pal['name']}\n"
            "Comment=SourceLess Frosted Bento Icons\n"
            f"Inherits={pal['inherits']}\n"
            "Directories=places/16,places/22,places/32,places/48,places/64,places/96,"
            "devices/16,devices/22,devices/64,scalable/apps,status/22\n\n"
            "[status/22]\nSize=22\nContext=Status\nType=Scalable\nMinSize=16\nMaxSize=256\nFollowColorScheme=true\n\n"
        )
        for sz in (16, 22, 32, 48, 64, 96):
            index_txt += f"[places/{sz}]\nSize={sz}\nContext=Places\nType=Scalable\nMinSize=16\nMaxSize=512\n\n"
        for sz in (16, 22, 64):
            index_txt += f"[devices/{sz}]\nSize={sz}\nContext=Devices\nType=Scalable\nMinSize=16\nMaxSize=512\n\n"
        index_txt += "[scalable/apps]\nSize=48\nContext=Applications\nType=Scalable\nMinSize=16\nMaxSize=512\n"
        (pack_dir / "index.theme").write_text(index_txt, encoding="utf-8")

        for sz in (16, 22, 32, 48, 64, 96):
            pdir = pack_dir / "places" / str(sz)
            pdir.mkdir(parents=True, exist_ok=True)
            sw = 2.6 if sz <= 22 else 2.1
            for fname in FOLDER_NAMES:
                (pdir / f"{fname}.svg").write_text(render_bento_folder(pal, fname, stroke_w=sw), encoding="utf-8")
            (pdir / "user-trash.svg").write_text(render_bento_trash(pal, full=False), encoding="utf-8")
            (pdir / "user-trash-full.svg").write_text(render_bento_trash(pal, full=True), encoding="utf-8")

        hdd_svg = render_bento_drive(pal, removable=False)
        usb_svg = render_bento_drive(pal, removable=True)
        for sz in (16, 22, 64):
            ddir = pack_dir / "devices" / str(sz)
            ddir.mkdir(parents=True, exist_ok=True)
            (ddir / "drive-harddisk.svg").write_text(hdd_svg, encoding="utf-8")
            (ddir / "drive-removable-media.svg").write_text(usb_svg, encoding="utf-8")
            (ddir / "drive-removable-media-usb.svg").write_text(usb_svg, encoding="utf-8")

        st22 = pack_dir / "status" / "22"
        st22.mkdir(parents=True, exist_ok=True)
        if pack_id == "SourcelessIcons-Lunaria":
            base_st22 = icons_root / "SourcelessIcons" / "status" / "22"
            if base_st22.exists():
                for src_svg in sorted(base_st22.glob("*.svg")):
                    if src_svg.name in ("drive-harddisk.svg", "drive-removable-media.svg"):
                        continue
                    remapped_svg = src_svg.read_text(encoding="utf-8")
                    remapped_svg = (
                        remapped_svg.replace("#eff0f1", "#334155")
                        .replace("#EFF0F1", "#334155")
                        .replace("#A7FF52", "#4F46E5")
                    )
                    (st22 / src_svg.name).write_text(remapped_svg, encoding="utf-8")
        (st22 / "drive-harddisk.svg").write_text(hdd_svg, encoding="utf-8")
        (st22 / "drive-removable-media.svg").write_text(usb_svg, encoding="utf-8")

        app_dir = pack_dir / "scalable" / "apps"
        app_dir.mkdir(parents=True, exist_ok=True)
        app_svg = render_bento_app_icon(pal)
        (app_dir / "org.kde.dolphin.svg").write_text(app_svg, encoding="utf-8")
        (app_dir / "system-file-manager.svg").write_text(app_svg, encoding="utf-8")

    # Replace legacy Breeze Dolphin icon fallback so taskbar & launcher always match
    default_app_svg = render_bento_app_icon(ICON_PALETTES["SourcelessIcons"])
    for rel in ("breeze/apps/scalable/org.kde.dolphin.svg", "breeze/places/scalable/org.kde.dolphin.svg"):
        target = icons_root / rel
        if target.parent.exists():
            target.write_text(default_app_svg, encoding="utf-8")


build_all_icon_themes("/usr/share/icons")
print("[Sourceless] Generated 6 Frosted Bento icon packs (places, devices, file manager).")
PYEOF
