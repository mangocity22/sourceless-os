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
# Part B: Derive SourcelessAurora & SourcelessObsidian from SourcelessGlass
# -----------------------------------------------------------------------------
def remap_text(text, replacements):
    for src, dst in replacements:
        text = text.replace(src, dst)
    return text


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


AURORA_REMAP = [
    ("SourceLess Liquid Glass", "SourceLess Cyber Aurora"),
    ("SourcelessGlass", "SourcelessAurora"),
    ("Frosted Obsidian glass with Cyber Violet & Lime rim lighting (GPU Blur)",
     "Frosted Midnight Ocean glass with Emerald & Cyan rim lighting (GPU Blur)"),
    ("#0f121e", "#08131d"), ("#0F121E", "#08131D"),
    ("15,18,30", "8,19,29"),
    ("#0b0e17", "#061019"), ("#0B0E17", "#061019"),
    ("11,14,23", "6,16,25"),
    ("#0e121f", "#081520"), ("#0E121F", "#081520"),
    ("14,18,31", "8,21,32"),
    ("#0c101c", "#07141f"), ("#0C101C", "#07141F"),
    ("#0a0d16", "#050d15"), ("#0A0D16", "#050D15"),
    ("10,13,22", "5,13,21"),
    ("#101420", "#091826"),
    ("#141827", "#0d1c2a"), ("#141929", "#0d1c2a"),
    ("20,24,39", "13,28,42"),
    ("#181d2f", "#132738"), ("#181D2F", "#132738"),
    ("24,29,47", "19,39,56"),
    ("#191f32", "#142a3d"), ("#212840", "#1a354d"), ("#28304c", "#20415e"),
    ("#6054f2", "#14b8a6"), ("#6054F2", "#14B8A6"),
    ("96,84,242", "20,184,166"),
    ("#7368f7", "#38bdf8"), ("#7368F7", "#38BDF8"),
    ("115,104,247", "56,189,248"),
    ("#7c6aff", "#2dd4bf"), ("#7c72ff", "#38bdf8"), ("#7C72FF", "#38BDF8"),
    ("#a7ff52", "#2dd4bf"), ("#A7FF52", "#2DD4BF"),
    ("167,255,82", "45,212,191"),
]

OBSIDIAN_REMAP = [
    ("SourceLess Liquid Glass", "SourceLess Stealth Matte"),
    ("SourcelessGlass", "SourcelessObsidian"),
    ("Frosted Obsidian glass with Cyber Violet & Lime rim lighting (GPU Blur)",
     "Pure OLED pitch-carbon solid finish with razor contrast (Zero Blur)"),
    ('"enabled": true', '"enabled": false'),
    ("translucent_windows=true", "translucent_windows=false"),
    ("blurring=true", "blurring=false"),
    ("popup_blurring=true", "popup_blurring=false"),
    ("blur_translucent=true", "blur_translucent=false"),
    ('fill-opacity="0.64"', 'fill-opacity="0.97"'),
    ('fill-opacity="0.62"', 'fill-opacity="0.97"'),
    ('fill-opacity="0.88"', 'fill-opacity="0.98"'),
    ('fill-opacity="0.84"', 'fill-opacity="0.96"'),
    ("#0f121e", "#080a10"), ("#0F121E", "#080A10"),
    ("15,18,30", "8,10,16"),
    ("#0b0e17", "#06080d"), ("#0B0E17", "#06080D"),
    ("11,14,23", "6,8,13"),
    ("#0e121f", "#090b12"), ("#0E121F", "#090B12"),
    ("14,18,31", "9,11,18"),
    ("#0c101c", "#080a10"), ("#0C101C", "#080A10"),
    ("#101420", "#080a10"),
    ("#141827", "#0d1018"), ("#141929", "#0d1018"),
    ("20,24,39", "13,16,24"),
    ("#181d2f", "#151926"), ("#181D2F", "#151926"),
    ("24,29,47", "21,25,38"),
]

clone_tree_with_remap("/usr/share/plasma/desktoptheme/SourcelessGlass", "/usr/share/plasma/desktoptheme/SourcelessAurora", AURORA_REMAP)
clone_tree_with_remap("/usr/share/plasma/desktoptheme/SourcelessGlass", "/usr/share/plasma/desktoptheme/SourcelessObsidian", OBSIDIAN_REMAP)
clone_tree_with_remap("/usr/share/aurorae/themes/SourcelessGlass", "/usr/share/aurorae/themes/SourcelessAurora", AURORA_REMAP, rename_prefix="SourcelessAurora")
clone_tree_with_remap("/usr/share/aurorae/themes/SourcelessGlass", "/usr/share/aurorae/themes/SourcelessObsidian", OBSIDIAN_REMAP, rename_prefix="SourcelessObsidian")
clone_tree_with_remap("/usr/share/Kvantum/SourcelessGlass", "/usr/share/Kvantum/SourcelessAurora", AURORA_REMAP, rename_prefix="SourcelessAurora")
clone_tree_with_remap("/usr/share/Kvantum/SourcelessGlass", "/usr/share/Kvantum/SourcelessObsidian", OBSIDIAN_REMAP, rename_prefix="SourcelessObsidian")

# Rename SVG/kvconfig files inside cloned Kvantum directories so Kvantum finds <ThemeName>/<ThemeName>.{kvconfig,svg}
for ktheme in ("SourcelessAurora", "SourcelessObsidian"):
    kdir = pathlib.Path(f"/usr/share/Kvantum/{ktheme}")
    for ext in ("kvconfig", "svg"):
        old_f = kdir / f"SourcelessGlass.{ext}"
        new_f = kdir / f"{ktheme}.{ext}"
        if old_f.exists():
            old_f.rename(new_f)

cs_src = pathlib.Path("/usr/share/color-schemes/SourcelessGlass.colors")
if cs_src.exists():
    cs_raw = cs_src.read_text(encoding="utf-8")
    pathlib.Path("/usr/share/color-schemes/SourcelessAurora.colors").write_text(remap_text(cs_raw, AURORA_REMAP), encoding="utf-8")
    pathlib.Path("/usr/share/color-schemes/SourcelessObsidian.colors").write_text(remap_text(cs_raw, OBSIDIAN_REMAP), encoding="utf-8")

print("[Sourceless] Generated SourcelessAurora and SourcelessObsidian theme suites.")


# -----------------------------------------------------------------------------
# Part C: Render Theme Thumbnails & 4K Sourceless-Cyber-Aurora Wallpaper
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

    def render_theme_preview(theme_id, bg_top, bg_bot, win_col, accent1, accent2, glass_alpha):
        img = QImage(480, 270, QImage.Format.Format_ARGB32)
        p = QPainter(img)
        p.setRenderHint(QPainter.RenderHint.Antialiasing, True)

        grad = QLinearGradient(0, 0, 480, 270)
        grad.setColorAt(0.0, QColor(bg_top))
        grad.setColorAt(1.0, QColor(bg_bot))
        p.fillRect(0, 0, 480, 270, grad)

        # Ambient glow orb
        orb = QRadialGradient(QPointF(140, 80), 210)
        c1 = QColor(accent1)
        c1.setAlpha(72)
        orb.setColorAt(0.0, c1)
        orb.setColorAt(1.0, QColor(0, 0, 0, 0))
        p.fillRect(0, 0, 480, 270, orb)

        orb2 = QRadialGradient(QPointF(370, 195), 180)
        c2 = QColor(accent2)
        c2.setAlpha(55)
        orb2.setColorAt(0.0, c2)
        orb2.setColorAt(1.0, QColor(0, 0, 0, 0))
        p.fillRect(0, 0, 480, 270, orb2)

        # Mini window
        win_rect = QRectF(72, 34, 336, 174)
        wc = QColor(win_col)
        wc.setAlpha(glass_alpha)
        p.setBrush(wc)
        border = QLinearGradient(72, 34, 408, 208)
        border.setColorAt(0.0, QColor(accent2))
        border.setColorAt(1.0, QColor(accent1))
        p.setPen(QPen(border, 1.5))
        p.drawRoundedRect(win_rect, 12, 12)

        # Window header controls
        for idx, col in enumerate(["#F2546D", "#F5A623", "#2AC3A2"]):
            p.setBrush(QColor(col))
            p.setPen(Qt.PenStyle.NoPen)
            p.drawEllipse(QPointF(388 - idx * 14, 50), 3.6, 3.6)

        # Window content bars
        p.setBrush(QColor(accent1))
        p.drawRoundedRect(QRectF(94, 72, 92, 12), 5, 5)
        p.setBrush(QColor(232, 236, 255, 42))
        p.drawRoundedRect(QRectF(94, 96, 210, 8), 4, 4)
        p.drawRoundedRect(QRectF(94, 112, 160, 8), 4, 4)
        p.setBrush(QColor(232, 236, 255, 22))
        p.drawRoundedRect(QRectF(94, 134, 290, 52), 8, 8)

        # Floating glass dock
        dock = QColor(win_col)
        dock.setAlpha(min(250, glass_alpha + 18))
        p.setBrush(dock)
        p.setPen(QPen(QColor(255, 255, 255, 36), 1.0))
        p.drawRoundedRect(QRectF(140, 226, 200, 26), 13, 13)
        for i in range(4):
            p.setBrush(QColor(accent1 if i == 0 else (accent2 if i == 3 else "#E8ECFF")))
            p.setPen(Qt.PenStyle.NoPen)
            p.drawRoundedRect(QRectF(172 + i * 38, 233, 14, 12), 4, 4)

        p.end()
        out = pathlib.Path(f"/usr/share/plasma/desktoptheme/{theme_id}/preview.png")
        out.parent.mkdir(parents=True, exist_ok=True)
        img.save(str(out), "PNG")

    render_theme_preview("SourcelessGlass", "#0C1024", "#060810", "#0E121F", "#6054F2", "#A7FF52", 215)
    render_theme_preview("SourcelessAurora", "#081C2B", "#040D16", "#0D1C2A", "#14B8A6", "#38BDF8", 215)
    render_theme_preview("SourcelessObsidian", "#090B12", "#040508", "#0A0D16", "#6054F2", "#A7FF52", 252)

    # Render 4K Cyber Aurora Wallpaper
    wp_dir = pathlib.Path("/usr/share/wallpapers/Sourceless-Cyber-Aurora")
    wp_img_dir = wp_dir / "contents" / "images"
    wp_img_dir.mkdir(parents=True, exist_ok=True)
    wp_meta = {
        "KPlugin": {
            "Authors": [{"Name": "SourceLess Design Studio"}],
            "Id": "Sourceless-Cyber-Aurora",
            "Name": "SourceLess Cyber Aurora",
        }
    }
    (wp_dir / "metadata.json").write_text(json.dumps(wp_meta, indent=4) + "\n", encoding="utf-8")

    wp = QImage(3840, 2160, QImage.Format.Format_RGB32)
    p = QPainter(wp)
    p.setRenderHint(QPainter.RenderHint.Antialiasing, True)

    sky = QLinearGradient(0, 0, 3840, 2160)
    sky.setColorAt(0.0, QColor("#05070E"))
    sky.setColorAt(0.5, QColor("#090E1D"))
    sky.setColorAt(1.0, QColor("#04060C"))
    p.fillRect(0, 0, 3840, 2160, sky)

    for cx, cy, r, col in [
        (920, 640, 1450, QColor(96, 84, 242, 78)),
        (2980, 1480, 1500, QColor(42, 195, 162, 62)),
        (2250, 520, 1100, QColor(167, 255, 82, 34)),
    ]:
        rg = QRadialGradient(QPointF(cx, cy), r)
        rg.setColorAt(0.0, col)
        rg.setColorAt(1.0, QColor(0, 0, 0, 0))
        p.fillRect(0, 0, 3840, 2160, rg)

    # Layered translucent aurora waves
    waves = [
        (1320, 920, 1280, "#6054F2", "#2AC3A2", 75),
        (1480, 1080, 1420, "#2AC3A2", "#A7FF52", 52),
        (1640, 1220, 1560, "#7368F7", "#38BDF8", 40),
    ]
    for y0, c1y, y1, c_start, c_end, alpha in waves:
        path = QPainterPath()
        path.moveTo(0, y0)
        path.cubicTo(1100, c1y - 360, 2550, c1y + 420, 3840, y1 - 160)
        path.lineTo(3840, 2160)
        path.lineTo(0, 2160)
        path.closeSubpath()
        wg = QLinearGradient(0, y0 - 250, 3840, y1 + 250)
        cs = QColor(c_start)
        cs.setAlpha(alpha)
        ce = QColor(c_end)
        ce.setAlpha(max(12, alpha - 25))
        wg.setColorAt(0.0, cs)
        wg.setColorAt(0.55, ce)
        wg.setColorAt(1.0, QColor(5, 7, 14, 0))
        p.fillPath(path, wg)

        # Glowing top edge ribbon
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
    print("[Sourceless] Rendered theme previews & 4K Sourceless-Cyber-Aurora wallpaper.")
except Exception as exc:
    print(f"[Sourceless] Warning: headless PyQt6 image rendering skipped: {exc}")
PYEOF
