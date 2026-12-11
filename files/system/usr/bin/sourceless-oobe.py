#!/usr/bin/env python3
"""SourceLess OS First-Boot OOBE (Obsidian & Cyber Glass Multi-Step Setup).

Full-screen PyQt6 setup wizard replacing stock KDE plasma-setup.
Guides the user through:
  01 Welcome      — Architectural overview & startup acoustic chime
  02 Network      — Live Ethernet check & Wi-Fi setup (system-stored NM profile)
  03 Appearance   — Official SourceLess Theme & 4K Wallpaper selection
  04 Account      — Personal workspace provisioning via /usr/bin/sourceless-oobe-apply
Includes Restart and Shut Down controls in a bottom glass HUD footer.
"""

import glob
import math
import os
import re
import shutil
import subprocess
import sys

from PyQt6.QtCore import QDateTime, QEasingCurve, QPointF, QPropertyAnimation, Qt, QThread, QTimer, pyqtSignal
from PyQt6.QtGui import (
    QColor,
    QLinearGradient,
    QPainter,
    QPen,
    QPixmap,
    QRadialGradient,
)
from PyQt6.QtWidgets import (
    QApplication,
    QButtonGroup,
    QFrame,
    QGraphicsOpacityEffect,
    QGridLayout,
    QHBoxLayout,
    QLabel,
    QLineEdit,
    QListWidget,
    QListWidgetItem,
    QMainWindow,
    QMessageBox,
    QProgressBar,
    QPushButton,
    QStackedWidget,
    QVBoxLayout,
    QWidget,
)

RESERVED_USERS = {
    "root",
    "liveuser",
    "sourceless-setup",
    "daemon",
    "bin",
    "sys",
    "sync",
    "games",
    "man",
    "mail",
    "news",
    "uucp",
    "operator",
    "adm",
    "wheel",
    "nobody",
    "sddm",
    "systemd-network",
    "systemd-resolve",
    "polkitd",
    "dbus",
}

LOGO_PATHS = [
    "/usr/share/icons/hicolor/scalable/apps/sourceless-logo.svg",
    "/usr/share/pixmaps/sourceless-logo.png",
    "/usr/share/sourceless/Resources/sourceless-team.png",
]

THEMES = [
    (
        "SourcelessGlass",
        "Liquid Obsidian",
        "Cosmic glass + Violet & Lime",
        ["#0E121F", "#6054F2", "#A7FF52"],
    ),
    (
        "SourcelessLunaria",
        "Lunaria Pearl",
        "Daylight frosted glass (Light)",
        ["#EEF2FA", "#4F46E5", "#0EA5E9"],
    ),
    (
        "SourcelessCrimson",
        "Crimson Nebula",
        "Velvet ruby + Scarlet & Gold",
        ["#1B0811", "#F43F5E", "#FB923C"],
    ),
    (
        "SourcelessAurora",
        "Emerald Borealis",
        "Northern mint + Glacier Cyan",
        ["#051914", "#10B981", "#22D3EE"],
    ),
    (
        "SourcelessSolaris",
        "Solaris Gold",
        "Warm bronze + Solar Amber",
        ["#171109", "#F59E0B", "#FDE047"],
    ),
    (
        "SourcelessObsidian",
        "Stealth Carbon",
        "OLED black finish, zero blur",
        ["#050609", "#38BDF8", "#7DD3FC"],
    ),
]

THEME_CANVAS_PALETTES = {
    "SourcelessGlass": ("#05070E", "#090C18", QColor(96, 84, 242, 66), QColor(167, 255, 82, 34), QColor(42, 195, 162, 46)),
    "SourcelessLunaria": ("#141A2E", "#222E50", QColor(79, 70, 229, 95), QColor(14, 165, 233, 82), QColor(165, 180, 252, 65)),
    "SourcelessCrimson": ("#100308", "#1F0712", QColor(244, 63, 94, 80), QColor(251, 146, 60, 56), QColor(251, 191, 36, 36)),
    "SourcelessAurora": ("#030D0A", "#061C16", QColor(16, 185, 129, 82), QColor(34, 211, 238, 60), QColor(52, 211, 153, 44)),
    "SourcelessSolaris": ("#0D0904", "#1A1207", QColor(245, 158, 11, 80), QColor(253, 224, 71, 52), QColor(251, 146, 60, 40)),
    "SourcelessObsidian": ("#020305", "#05070C", QColor(56, 189, 248, 45), QColor(125, 211, 252, 24), QColor(30, 41, 59, 40)),
}


def discover_wallpapers():
    """Discover up to 6 curated SourceLess 4K wallpapers cleanly."""
    candidates = []
    wp_root = "/usr/share/wallpapers"
    if not os.path.isdir(wp_root):
        return candidates
    preferred_order = [
        "SourceLess",
        "Sourceless-Lunaria-Pearl",
        "Sourceless-Crimson-Nebula",
        "Sourceless-Cyber-Aurora",
        "Sourceless-Solaris-Gold",
        "Sourceless-Dark-Carbon",
        "Sourceless-Dark-Void",
        "Sourceless-Dark-Minimal",
        "Sourceless-Dark-Grid",
    ]
    dirs = [d for d in sorted(os.listdir(wp_root)) if not os.path.islink(os.path.join(wp_root, d))]
    dirs.sort(key=lambda n: preferred_order.index(n) if n in preferred_order else 999)
    for d in dirs:
        base = os.path.join(wp_root, d)
        for sub in ("contents/images_dark/3840x2160.*", "contents/images/3840x2160.*", "contents/images/*.*"):
            matches = sorted(glob.glob(os.path.join(base, sub)))
            if matches:
                candidates.append((d.replace("-", " "), matches[0]))
                break
        if len(candidates) >= 6:
            break
    return candidates


class CyberCanvas(QWidget):
    """Animated deep backdrop with drifting aurora halos that live-morph on theme selection."""

    def __init__(self, parent=None):
        super().__init__(parent)
        self._phase = 0.0
        self._palette = THEME_CANVAS_PALETTES["SourcelessGlass"]
        self._timer = QTimer(self)
        self._timer.timeout.connect(self._tick)
        self._timer.start(45)

    def set_palette(self, theme_id):
        if theme_id in THEME_CANVAS_PALETTES:
            self._palette = THEME_CANVAS_PALETTES[theme_id]
            self.update()

    def _tick(self):
        self._phase += 0.025
        if self.isVisible():
            self.update()

    def paintEvent(self, event):
        p = QPainter(self)
        p.setRenderHint(QPainter.RenderHint.Antialiasing, True)
        w, h = self.width(), self.height()
        bg0, bg1, orb1, orb2, orb3 = self._palette

        bg = QLinearGradient(0, 0, w, h)
        bg.setColorAt(0.0, QColor(bg0))
        bg.setColorAt(0.55, QColor(bg1))
        bg.setColorAt(1.0, QColor(bg0))
        p.fillRect(0, 0, w, h, bg)

        dx = math.sin(self._phase) * 0.03
        dy = math.cos(self._phase * 0.8) * 0.03
        for cx, cy, r, col in [
            (w * (0.18 + dx), h * (0.24 + dy), max(w, h) * 0.56, orb1),
            (w * (0.84 - dx), h * (0.78 - dy), max(w, h) * 0.52, orb2),
            (w * (0.76 + dy), h * (0.22 - dx), max(w, h) * 0.44, orb3),
        ]:
            rg = QRadialGradient(QPointF(cx, cy), r)
            rg.setColorAt(0.0, col)
            rg.setColorAt(1.0, QColor(0, 0, 0, 0))
            p.fillRect(0, 0, w, h, rg)

        p.setPen(QPen(QColor(232, 236, 255, 8), 1))
        step = 48
        for x in range(0, w, step):
            p.drawLine(x, 0, x, h)
        for y in range(0, h, step):
            p.drawLine(0, y, w, y)
        p.end()


class ApplyWorker(QThread):
    """Runs root provisioning off the UI thread."""

    finished_signal = pyqtSignal(bool, str)

    def __init__(self, fullname, username, hostname, password, theme_id, wallpaper_path):
        super().__init__()
        self.fullname = fullname
        self.username = username
        self.hostname = hostname
        self.password = password
        self.theme_id = theme_id
        self.wallpaper_path = wallpaper_path

    def run(self):
        try:
            cmd = [
                "sudo",
                "-n",
                "/usr/bin/sourceless-oobe-apply",
                "--fullname",
                self.fullname,
                "--username",
                self.username,
                "--hostname",
                self.hostname,
                "--theme",
                self.theme_id,
            ]
            if self.wallpaper_path:
                cmd.extend(["--wallpaper", self.wallpaper_path])
            proc = subprocess.run(
                cmd,
                input=f"{self.password}\n",
                capture_output=True,
                text=True,
                timeout=35,
            )
            if proc.returncode == 0:
                self.finished_signal.emit(True, "Workspace provisioned. Launching login screen...")
            else:
                err = (proc.stderr or proc.stdout or "Provisioning failed.").strip()
                self.finished_signal.emit(False, err)
        except Exception as exc:
            self.finished_signal.emit(False, str(exc))


def _split_nmcli_terse(line):
    """Split a colon-delimited nmcli -t line while honoring backslash escapes."""
    fields = []
    cur = []
    i = 0
    n = len(line)
    while i < n:
        ch = line[i]
        if ch == "\\" and i + 1 < n:
            cur.append(line[i + 1])
            i += 2
        elif ch == ":":
            fields.append("".join(cur))
            cur = []
            i += 1
        else:
            cur.append(ch)
            i += 1
    fields.append("".join(cur))
    return fields


class WifiScanWorker(QThread):
    """Asynchronous NetworkManager Ethernet & Wi-Fi scanner for First-Boot OOBE."""

    result_signal = pyqtSignal(dict)

    def run(self):
        connected_type = ""
        connected_name = ""
        networks = []
        wifi_available = False

        try:
            p_act = subprocess.run(
                ["nmcli", "-t", "-f", "NAME,TYPE,DEVICE", "connection", "show", "--active"],
                capture_output=True,
                text=True,
                timeout=5,
                check=False,
            )
            for raw in (p_act.stdout or "").splitlines():
                parts = _split_nmcli_terse(raw.strip())
                if len(parts) >= 3:
                    cname, ctype = parts[0].strip(), parts[1].strip().lower()
                    if ctype == "loopback" or cname == "lo":
                        continue
                    if "ethernet" in ctype:
                        connected_type = "Ethernet"
                        connected_name = cname
                        break
                    if "wireless" in ctype or "wifi" in ctype:
                        connected_type = "Wi-Fi"
                        connected_name = cname
        except Exception:
            pass

        try:
            p_dev = subprocess.run(
                ["nmcli", "-t", "-f", "TYPE,STATE", "device"],
                capture_output=True,
                text=True,
                timeout=5,
                check=False,
            )
            for raw in (p_dev.stdout or "").splitlines():
                parts = _split_nmcli_terse(raw.strip())
                if len(parts) >= 1 and parts[0].strip().lower() == "wifi":
                    wifi_available = True
                    break
        except Exception:
            pass

        if wifi_available:
            try:
                p_scan = subprocess.run(
                    ["nmcli", "-t", "-f", "IN-USE,SSID,SIGNAL,SECURITY", "device", "wifi", "list", "--rescan", "auto"],
                    capture_output=True,
                    text=True,
                    timeout=12,
                    check=False,
                )
                by_ssid = {}
                for raw in (p_scan.stdout or "").splitlines():
                    parts = _split_nmcli_terse(raw.strip())
                    if len(parts) < 4:
                        continue
                    in_use = parts[0].strip() == "*"
                    ssid = parts[1].strip()
                    if not ssid:
                        continue
                    try:
                        signal = int(parts[2].strip() or 0)
                    except ValueError:
                        signal = 0
                    sec = parts[3].strip() or "Open"
                    prev = by_ssid.get(ssid)
                    if prev is None or in_use or signal > prev["signal"]:
                        by_ssid[ssid] = {
                            "ssid": ssid,
                            "signal": signal,
                            "security": sec,
                            "in_use": in_use,
                        }
                networks = sorted(by_ssid.values(), key=lambda x: (not x["in_use"], -x["signal"], x["ssid"].lower()))
            except Exception:
                pass

        self.result_signal.emit(
            {
                "connected_type": connected_type,
                "connected_name": connected_name,
                "wifi_available": wifi_available,
                "networks": networks,
            }
        )


class WifiConnectWorker(QThread):
    """Connect to a Wi-Fi network using system-wide NetworkManager secrets (no KWallet)."""

    done_signal = pyqtSignal(bool, str)

    def __init__(self, ssid, security, password):
        super().__init__()
        self.ssid = ssid
        self.security = security
        self.password = password

    def run(self):
        try:
            is_open = self.security.lower() in ("", "open", "--", "none")
            if is_open:
                proc = subprocess.run(
                    ["nmcli", "device", "wifi", "connect", self.ssid],
                    capture_output=True,
                    text=True,
                    timeout=25,
                    check=False,
                )
                if proc.returncode == 0:
                    self.done_signal.emit(True, f"Connected to {self.ssid}")
                    return
                err = (proc.stderr or proc.stdout or "Connection failed.").strip()
                self.done_signal.emit(False, err)
                return

            subprocess.run(
                ["nmcli", "connection", "delete", "id", self.ssid],
                capture_output=True,
                text=True,
                timeout=6,
                check=False,
            )
            add_proc = subprocess.run(
                [
                    "nmcli", "connection", "add", "type", "wifi", "ifname", "*",
                    "con-name", self.ssid, "ssid", self.ssid,
                    "wifi-sec.key-mgmt", "wpa-psk",
                    "wifi-sec.psk", self.password,
                    "wifi-sec.psk-flags", "0",
                ],
                capture_output=True,
                text=True,
                timeout=10,
                check=False,
            )
            if add_proc.returncode == 0:
                up_proc = subprocess.run(
                    ["nmcli", "connection", "up", "id", self.ssid],
                    capture_output=True,
                    text=True,
                    timeout=25,
                    check=False,
                )
                if up_proc.returncode == 0:
                    self.done_signal.emit(True, f"Connected to {self.ssid}")
                    return

            # Fallback for WPA3-SAE or mixed security profiles
            subprocess.run(
                ["nmcli", "connection", "delete", "id", self.ssid],
                capture_output=True,
                text=True,
                timeout=6,
                check=False,
            )
            fb_proc = subprocess.run(
                ["nmcli", "device", "wifi", "connect", self.ssid, "password", self.password],
                capture_output=True,
                text=True,
                timeout=25,
                check=False,
            )
            if fb_proc.returncode == 0:
                subprocess.run(
                    ["nmcli", "connection", "modify", "id", self.ssid, "wifi-sec.psk-flags", "0"],
                    capture_output=True,
                    text=True,
                    timeout=6,
                    check=False,
                )
                self.done_signal.emit(True, f"Connected to {self.ssid}")
                return

            err = (fb_proc.stderr or fb_proc.stdout or "Wrong Wi-Fi password or timeout.").strip()
            self.done_signal.emit(False, err)
        except Exception as exc:
            self.done_signal.emit(False, str(exc))


class SourcelessOOBEWindow(QMainWindow):
    """Full-screen Cyber Glass First-Boot OOBE wizard."""

    def __init__(self):
        super().__init__()
        self._username_edited = False
        self._setup_complete = False
        self._worker = None
        self._wifi_scan_worker = None
        self._wifi_connect_worker = None
        self._wifi_networks = []
        self._selected_wifi = None
        self._network_online = False
        self._selected_theme = "SourcelessGlass"
        self._wallpapers = discover_wallpapers()
        self._selected_wallpaper = self._wallpapers[0][1] if self._wallpapers else ""

        self.setWindowTitle("SourceLess OS — First-Boot Setup")
        self.setWindowFlags(
            Qt.WindowType.FramelessWindowHint | Qt.WindowType.WindowStaysOnTopHint
        )

        self._build_ui()
        self._apply_styles()
        self._update_clock()
        self._set_step(0)

        self._clock_timer = QTimer(self)
        self._clock_timer.timeout.connect(self._update_clock)
        self._clock_timer.start(1000)

        QTimer.singleShot(450, self._play_intro_chime)

    def _play_intro_chime(self):
        wav = "/usr/share/sounds/sourceless/startup.wav"
        if not os.path.exists(wav):
            return
        for player in ("pw-play", "paplay", "aplay"):
            if shutil.which(player):
                try:
                    subprocess.Popen([player, wav], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
                except Exception:
                    pass
                break

    def closeEvent(self, event):
        if not self._setup_complete:
            event.ignore()
            return
        super().closeEvent(event)

    def keyPressEvent(self, event):
        if event.key() in (Qt.Key.Key_Escape, Qt.Key.Key_F4) and (
            event.modifiers() & Qt.KeyboardModifier.AltModifier
        ):
            event.ignore()
            return
        super().keyPressEvent(event)

    def _find_logo(self):
        for p in LOGO_PATHS:
            if os.path.exists(p):
                return p
        return None

    def _build_ui(self):
        root = CyberCanvas()
        self._canvas = root
        self.setCentralWidget(root)

        outer = QVBoxLayout(root)
        outer.setContentsMargins(0, 0, 0, 0)
        outer.setSpacing(0)

        # Top Cyber HUD Bar
        hud = QFrame()
        hud.setObjectName("cyberHud")
        hud.setFixedHeight(56)
        hud_layout = QHBoxLayout(hud)
        hud_layout.setContentsMargins(28, 0, 28, 0)
        hud_layout.setSpacing(12)

        logo_path = self._find_logo()
        logo_label = QLabel()
        if logo_path:
            logo_label.setPixmap(
                QPixmap(logo_path).scaled(
                    26, 26, Qt.AspectRatioMode.KeepAspectRatio, Qt.TransformationMode.SmoothTransformation
                )
            )
        hud_layout.addWidget(logo_label)

        brand_lbl = QLabel("SOURCELESS OS")
        brand_lbl.setObjectName("hudBrand")
        hud_layout.addWidget(brand_lbl)

        sep1 = QFrame()
        sep1.setObjectName("hudSep")
        sep1.setFixedSize(1, 16)
        hud_layout.addWidget(sep1)

        dot = QLabel()
        dot.setObjectName("hudDot")
        dot.setFixedSize(8, 8)
        hud_layout.addWidget(dot)

        sub_lbl = QLabel("FIRST BOOT // WORKSPACE INITIALIZATION")
        sub_lbl.setObjectName("hudSub")
        hud_layout.addWidget(sub_lbl)

        hud_layout.addStretch(1)

        # Step indicator pills in HUD
        self._step_pills = []
        for idx, label in enumerate(("01 WELCOME", "02 NETWORK", "03 APPEARANCE", "04 ACCOUNT")):
            pill = QLabel(label)
            pill.setObjectName("stepPill")
            self._step_pills.append(pill)
            hud_layout.addWidget(pill)

        hud_layout.addStretch(1)

        self.date_lbl = QLabel()
        self.date_lbl.setObjectName("hudDate")
        hud_layout.addWidget(self.date_lbl)

        sep2 = QFrame()
        sep2.setObjectName("hudSep")
        sep2.setFixedSize(1, 16)
        hud_layout.addWidget(sep2)

        self.clock_lbl = QLabel()
        self.clock_lbl.setObjectName("hudClock")
        hud_layout.addWidget(self.clock_lbl)

        outer.addWidget(hud)

        # Center Card Stage
        center_wrap = QVBoxLayout()
        center_wrap.setContentsMargins(24, 20, 24, 20)
        center_wrap.addStretch(1)

        card_row = QHBoxLayout()
        card_row.addStretch(1)

        card_border = QFrame()
        card_border.setObjectName("cardGradientBorder")
        card_border.setFixedWidth(680)
        border_layout = QVBoxLayout(card_border)
        border_layout.setContentsMargins(2, 2, 2, 2)

        card = QFrame()
        card.setObjectName("oobeCard")
        card_layout = QVBoxLayout(card)
        card_layout.setContentsMargins(36, 30, 36, 30)
        card_layout.setSpacing(0)

        self.stack = QStackedWidget()
        self.stack.addWidget(self._build_welcome_page(logo_path))
        self.stack.addWidget(self._build_network_page())
        self.stack.addWidget(self._build_appearance_page())
        self.stack.addWidget(self._build_account_page())
        card_layout.addWidget(self.stack)

        border_layout.addWidget(card)
        card_row.addWidget(card_border)
        card_row.addStretch(1)
        center_wrap.addLayout(card_row)
        center_wrap.addStretch(1)
        outer.addLayout(center_wrap, stretch=1)

        # Bottom Glass HUD Footer (Branding + Restart / Shut Down)
        footer = QFrame()
        footer.setObjectName("cyberFooter")
        footer.setFixedHeight(54)
        foot_layout = QHBoxLayout(footer)
        foot_layout.setContentsMargins(28, 0, 28, 0)
        foot_layout.setSpacing(12)

        powered = QLabel("Powered by SourceLess Immutable Core  •  OSTree + Cosign + SELinux Enforcing")
        powered.setObjectName("footerText")
        foot_layout.addWidget(powered)
        foot_layout.addStretch(1)

        reboot_btn = QPushButton("Restart")
        reboot_btn.setObjectName("powerBtn")
        reboot_btn.setFixedHeight(34)
        reboot_btn.setCursor(Qt.CursorShape.PointingHandCursor)
        reboot_btn.clicked.connect(lambda: self._power_action("--reboot", "Restart computer?"))
        foot_layout.addWidget(reboot_btn)

        poweroff_btn = QPushButton("Shut Down")
        poweroff_btn.setObjectName("powerBtnDanger")
        poweroff_btn.setFixedHeight(34)
        poweroff_btn.setCursor(Qt.CursorShape.PointingHandCursor)
        poweroff_btn.clicked.connect(lambda: self._power_action("--poweroff", "Shut down computer?"))
        foot_layout.addWidget(poweroff_btn)

        outer.addWidget(footer)

    def _build_welcome_page(self, logo_path):
        page = QWidget()
        lay = QVBoxLayout(page)
        lay.setContentsMargins(0, 0, 0, 0)
        lay.setSpacing(16)

        hero_row = QHBoxLayout()
        hero_row.setSpacing(18)
        emblem = QLabel()
        if logo_path:
            emblem.setPixmap(
                QPixmap(logo_path).scaled(
                    68, 68, Qt.AspectRatioMode.KeepAspectRatio, Qt.TransformationMode.SmoothTransformation
                )
            )
        hero_row.addWidget(emblem)

        title_col = QVBoxLayout()
        title_col.setSpacing(6)
        badge = QLabel("NEXT-GEN SECURE WORKSPACE")
        badge.setObjectName("welcomeBadge")
        title_col.addWidget(badge, alignment=Qt.AlignmentFlag.AlignLeft)

        title = QLabel("Welcome to SourceLess OS")
        title.setObjectName("heroTitle")
        title_col.addWidget(title)

        sub = QLabel(
            "An immutable Cyber-Glass desktop built for stability, verified privacy, "
            "and safe isolated software workflows."
        )
        sub.setObjectName("cardDesc")
        sub.setWordWrap(True)
        title_col.addWidget(sub)
        hero_row.addLayout(title_col, stretch=1)
        lay.addLayout(hero_row)

        lay.addSpacing(6)

        grid = QGridLayout()
        grid.setSpacing(12)
        features = [
            ("Immutable Signed Core", "Read-only OSTree system image verified via Cosign cryptographic keys.", "#6054F2"),
            ("Liquid Glass Desktop", "Hardware-accelerated translucent panels, custom icons, and 6 curated themes.", "#2AC3A2"),
            ("Real-Time YARA Shield", "Live malware & infostealer scanning on downloads and locked privilege gates.", "#A7FF52"),
            ("Ubuntu 24.04 CLI Sandbox", "Install packages freely inside an isolated container mapped only to ~/Sandbox.", "#38BDF8"),
        ]
        for idx, (ftitle, fdesc, accent) in enumerate(features):
            box = QFrame()
            box.setObjectName("featureBox")
            box_lay = QVBoxLayout(box)
            box_lay.setContentsMargins(16, 14, 16, 14)
            box_lay.setSpacing(5)

            bar = QFrame()
            bar.setFixedSize(28, 3)
            bar.setStyleSheet(f"background-color: {accent}; border-radius: 1px;")
            box_lay.addWidget(bar)

            t = QLabel(ftitle)
            t.setObjectName("featureTitle")
            d = QLabel(fdesc)
            d.setObjectName("featureDesc")
            d.setWordWrap(True)
            box_lay.addWidget(t)
            box_lay.addWidget(d)
            grid.addWidget(box, idx // 2, idx % 2)
        lay.addLayout(grid)

        lay.addSpacing(8)

        begin_btn = QPushButton("Begin Setup  →")
        begin_btn.setObjectName("primaryBtn")
        begin_btn.setFixedHeight(46)
        begin_btn.setCursor(Qt.CursorShape.PointingHandCursor)
        begin_btn.clicked.connect(lambda: self._set_step(1))
        lay.addWidget(begin_btn)
        return page

    def _build_network_page(self):
        page = QWidget()
        lay = QVBoxLayout(page)
        lay.setContentsMargins(0, 0, 0, 0)
        lay.setSpacing(12)

        badge = QLabel("STEP 2 OF 4  •  NETWORK & CONNECTIVITY")
        badge.setObjectName("welcomeBadge")
        lay.addWidget(badge, alignment=Qt.AlignmentFlag.AlignLeft)

        title = QLabel("Connect to a Network")
        title.setObjectName("cardTitle")
        lay.addWidget(title)

        desc = QLabel(
            "Connect via Ethernet or Wi-Fi to enroll this device with SourceLess Fleet Console and receive verified updates. "
            "You can also continue offline and connect later in Control Center."
        )
        desc.setObjectName("cardDesc")
        desc.setWordWrap(True)
        lay.addWidget(desc)

        # Live network status bar
        status_box = QFrame()
        status_box.setObjectName("featureBox")
        sb_lay = QHBoxLayout(status_box)
        sb_lay.setContentsMargins(14, 10, 14, 10)
        sb_lay.setSpacing(10)

        self.net_status_lbl = QLabel("Scanning available networks...")
        self.net_status_lbl.setObjectName("featureTitle")
        self.net_status_lbl.setWordWrap(True)
        sb_lay.addWidget(self.net_status_lbl, stretch=1)

        self.wifi_refresh_btn = QPushButton("Rescan Wi-Fi")
        self.wifi_refresh_btn.setObjectName("secondaryBtn")
        self.wifi_refresh_btn.setFixedHeight(32)
        self.wifi_refresh_btn.setCursor(Qt.CursorShape.PointingHandCursor)
        self.wifi_refresh_btn.clicked.connect(self._scan_wifi)
        sb_lay.addWidget(self.wifi_refresh_btn)
        lay.addWidget(status_box)

        # Wi-Fi networks list
        self.wifi_list = QListWidget()
        self.wifi_list.setObjectName("wifiList")
        self.wifi_list.setFixedHeight(176)
        self.wifi_list.currentRowChanged.connect(self._on_wifi_row_selected)
        lay.addWidget(self.wifi_list)

        # Inline password + Connect row
        self.wifi_connect_box = QFrame()
        self.wifi_connect_box.setObjectName("featureBox")
        wc_lay = QHBoxLayout(self.wifi_connect_box)
        wc_lay.setContentsMargins(12, 10, 12, 10)
        wc_lay.setSpacing(10)

        self.wifi_pass_input = QLineEdit()
        self.wifi_pass_input.setObjectName("oobeInput")
        self.wifi_pass_input.setEchoMode(QLineEdit.EchoMode.Password)
        self.wifi_pass_input.setPlaceholderText("Enter Wi-Fi password...")
        self.wifi_pass_input.returnPressed.connect(self._connect_selected_wifi)
        wc_lay.addWidget(self.wifi_pass_input, stretch=1)

        self.wifi_connect_btn = QPushButton("Connect")
        self.wifi_connect_btn.setObjectName("primaryBtn")
        self.wifi_connect_btn.setFixedHeight(38)
        self.wifi_connect_btn.setFixedWidth(116)
        self.wifi_connect_btn.setCursor(Qt.CursorShape.PointingHandCursor)
        self.wifi_connect_btn.clicked.connect(self._connect_selected_wifi)
        wc_lay.addWidget(self.wifi_connect_btn)
        self.wifi_connect_box.hide()
        lay.addWidget(self.wifi_connect_box)

        self.wifi_feedback_lbl = QLabel("")
        self.wifi_feedback_lbl.setObjectName("statusError")
        self.wifi_feedback_lbl.setWordWrap(True)
        self.wifi_feedback_lbl.hide()
        lay.addWidget(self.wifi_feedback_lbl)

        lay.addSpacing(4)
        nav = QHBoxLayout()
        nav.setSpacing(12)
        back_btn = QPushButton("← Back")
        back_btn.setObjectName("secondaryBtn")
        back_btn.setFixedHeight(44)
        back_btn.setFixedWidth(130)
        back_btn.setCursor(Qt.CursorShape.PointingHandCursor)
        back_btn.clicked.connect(lambda: self._set_step(0))

        self.net_next_btn = QPushButton("Skip for now  →")
        self.net_next_btn.setObjectName("primaryBtn")
        self.net_next_btn.setFixedHeight(44)
        self.net_next_btn.setCursor(Qt.CursorShape.PointingHandCursor)
        self.net_next_btn.clicked.connect(lambda: self._set_step(2))

        nav.addWidget(back_btn)
        nav.addWidget(self.net_next_btn, stretch=1)
        lay.addLayout(nav)
        return page

    def _build_appearance_page(self):
        page = QWidget()
        lay = QVBoxLayout(page)
        lay.setContentsMargins(0, 0, 0, 0)
        lay.setSpacing(14)

        badge = QLabel("STEP 3 OF 4  •  PERSONALIZATION")
        badge.setObjectName("welcomeBadge")
        lay.addWidget(badge, alignment=Qt.AlignmentFlag.AlignLeft)

        title = QLabel("Choose Your Visual Style")
        title.setObjectName("cardTitle")
        lay.addWidget(title)

        desc = QLabel("Select an official SourceLess system theme and backdrop. You can switch anytime in Control Center.")
        desc.setObjectName("cardDesc")
        desc.setWordWrap(True)
        lay.addWidget(desc)

        # Theme Cards (3x2 grid covering all 6 SourceLess visual suites)
        t_lbl = QLabel("System Theme")
        t_lbl.setObjectName("fieldLabel")
        lay.addWidget(t_lbl)

        theme_grid = QGridLayout()
        theme_grid.setSpacing(10)
        self._theme_group = QButtonGroup(self)
        self._theme_group.setExclusive(True)

        for idx, (tid, tname, tdesc, swatches) in enumerate(THEMES):
            btn = QPushButton()
            btn.setObjectName("choiceCard")
            btn.setCheckable(True)
            btn.setChecked(tid == self._selected_theme)
            btn.setCursor(Qt.CursorShape.PointingHandCursor)
            btn.setMinimumHeight(82)
            btn_lay = QVBoxLayout(btn)
            btn_lay.setContentsMargins(12, 9, 12, 9)
            btn_lay.setSpacing(4)

            sw_row = QHBoxLayout()
            sw_row.setSpacing(5)
            for col in swatches:
                sw = QFrame()
                sw.setFixedSize(14, 14)
                sw.setStyleSheet(f"background-color: {col}; border-radius: 7px; border: 1px solid rgba(255,255,255,0.28);")
                sw_row.addWidget(sw)
            sw_row.addStretch(1)
            btn_lay.addLayout(sw_row)

            tl = QLabel(tname)
            tl.setObjectName("featureTitle")
            dl = QLabel(tdesc)
            dl.setObjectName("featureDesc")
            dl.setWordWrap(True)
            btn_lay.addWidget(tl)
            btn_lay.addWidget(dl)

            self._theme_group.addButton(btn, idx)
            btn.clicked.connect(lambda _chk, theme_id=tid: self._select_theme(theme_id))
            theme_grid.addWidget(btn, idx // 3, idx % 3)
        lay.addLayout(theme_grid)

        # Wallpaper Grid (up to 6 curated 4K backdrops)
        if self._wallpapers:
            w_lbl = QLabel("4K Desktop Backdrop")
            w_lbl.setObjectName("fieldLabel")
            lay.addWidget(w_lbl)

            wp_grid = QGridLayout()
            wp_grid.setSpacing(10)
            self._wp_group = QButtonGroup(self)
            self._wp_group.setExclusive(True)
            self._wp_buttons = {}
            for idx, (wname, wpath) in enumerate(self._wallpapers):
                wbtn = QPushButton()
                wbtn.setObjectName("choiceCard")
                wbtn.setCheckable(True)
                wbtn.setChecked(wpath == self._selected_wallpaper)
                wbtn.setCursor(Qt.CursorShape.PointingHandCursor)
                wbtn.setFixedHeight(96)
                wl = QVBoxLayout(wbtn)
                wl.setContentsMargins(6, 6, 6, 6)
                wl.setSpacing(4)

                thumb = QLabel()
                thumb.setAlignment(Qt.AlignmentFlag.AlignCenter)
                pix = QPixmap(wpath)
                if not pix.isNull():
                    thumb.setPixmap(
                        pix.scaled(148, 60, Qt.AspectRatioMode.KeepAspectRatioByExpanding, Qt.TransformationMode.SmoothTransformation)
                    )
                wl.addWidget(thumb)

                cap = QLabel(wname)
                cap.setObjectName("featureDesc")
                cap.setAlignment(Qt.AlignmentFlag.AlignCenter)
                wl.addWidget(cap)

                self._wp_group.addButton(wbtn, idx)
                self._wp_buttons[wpath] = wbtn
                wbtn.clicked.connect(lambda _chk, wp=wpath: self._select_wallpaper(wp))
                wp_grid.addWidget(wbtn, idx // 3, idx % 3)
            lay.addLayout(wp_grid)

        lay.addSpacing(8)
        nav = QHBoxLayout()
        nav.setSpacing(12)
        back_btn = QPushButton("← Back")
        back_btn.setObjectName("secondaryBtn")
        back_btn.setFixedHeight(44)
        back_btn.setFixedWidth(130)
        back_btn.setCursor(Qt.CursorShape.PointingHandCursor)
        back_btn.clicked.connect(lambda: self._set_step(1))

        next_btn = QPushButton("Continue  →")
        next_btn.setObjectName("primaryBtn")
        next_btn.setFixedHeight(44)
        next_btn.setCursor(Qt.CursorShape.PointingHandCursor)
        next_btn.clicked.connect(lambda: self._set_step(3))

        nav.addWidget(back_btn)
        nav.addWidget(next_btn, stretch=1)
        lay.addLayout(nav)
        return page

    def _build_account_page(self):
        page = QWidget()
        lay = QVBoxLayout(page)
        lay.setContentsMargins(0, 0, 0, 0)
        lay.setSpacing(10)

        badge = QLabel("STEP 4 OF 4  •  LOCAL WORKSPACE")
        badge.setObjectName("welcomeBadge")
        lay.addWidget(badge, alignment=Qt.AlignmentFlag.AlignLeft)

        title = QLabel("Create Your Account")
        title.setObjectName("cardTitle")
        lay.addWidget(title)

        desc = QLabel(
            "Configure your personal workspace before entering SourceLess OS. "
            "Administrative privileges stay protected unless explicitly authorized by Support."
        )
        desc.setObjectName("cardDesc")
        desc.setWordWrap(True)
        lay.addWidget(desc)

        lay.addSpacing(2)

        row_top = QHBoxLayout()
        row_top.setSpacing(12)
        col_fn = QVBoxLayout()
        col_fn.setSpacing(4)
        self.fullname_input = self._add_field(col_fn, "Full Name", "e.g. Alex Mercer")
        self.fullname_input.textChanged.connect(self._on_fullname_changed)

        col_un = QVBoxLayout()
        col_un.setSpacing(4)
        self.username_input = self._add_field(col_un, "Username", "lowercase letters, digits, '-' or '_'")
        self.username_input.textEdited.connect(self._on_username_edited)

        row_top.addLayout(col_fn, stretch=1)
        row_top.addLayout(col_un, stretch=1)
        lay.addLayout(row_top)

        self.hostname_input = self._add_field(
            lay, "Device Name (Hostname)", "sourceless-pc", default_val="sourceless-pc"
        )

        pw_row = QHBoxLayout()
        pw_row.setSpacing(12)

        pw_col = QVBoxLayout()
        pw_col.setSpacing(4)
        pw_lbl = QLabel("Password (min 6 chars)")
        pw_lbl.setObjectName("fieldLabel")
        self.password_input = QLineEdit()
        self.password_input.setObjectName("oobeInput")
        self.password_input.setEchoMode(QLineEdit.EchoMode.Password)
        self.password_input.setPlaceholderText("Enter password")
        self.password_input.textChanged.connect(self._update_password_strength)
        pw_col.addWidget(pw_lbl)
        pw_col.addWidget(self.password_input)

        cf_col = QVBoxLayout()
        cf_col.setSpacing(4)
        cf_lbl = QLabel("Confirm Password")
        cf_lbl.setObjectName("fieldLabel")
        self.confirm_input = QLineEdit()
        self.confirm_input.setObjectName("oobeInput")
        self.confirm_input.setEchoMode(QLineEdit.EchoMode.Password)
        self.confirm_input.setPlaceholderText("Repeat password")
        self.confirm_input.returnPressed.connect(self._handle_submit)
        cf_col.addWidget(cf_lbl)
        cf_col.addWidget(self.confirm_input)

        pw_row.addLayout(pw_col)
        pw_row.addLayout(cf_col)
        lay.addLayout(pw_row)

        # Password Strength + Show Toggle Row
        strength_row = QHBoxLayout()
        strength_row.setSpacing(10)
        self.strength_bar = QProgressBar()
        self.strength_bar.setObjectName("strengthBar")
        self.strength_bar.setRange(0, 100)
        self.strength_bar.setValue(0)
        self.strength_bar.setTextVisible(False)
        self.strength_bar.setFixedHeight(6)
        self.strength_lbl = QLabel("Strength: Empty")
        self.strength_lbl.setObjectName("featureDesc")

        self.show_pw_btn = QPushButton("Show Passwords")
        self.show_pw_btn.setObjectName("ghostBtn")
        self.show_pw_btn.setCheckable(True)
        self.show_pw_btn.setCursor(Qt.CursorShape.PointingHandCursor)
        self.show_pw_btn.toggled.connect(self._toggle_password_visibility)

        strength_row.addWidget(self.strength_bar, stretch=1)
        strength_row.addWidget(self.strength_lbl)
        strength_row.addStretch(1)
        strength_row.addWidget(self.show_pw_btn)
        lay.addLayout(strength_row)

        self.status_lbl = QLabel("")
        self.status_lbl.setObjectName("statusError")
        self.status_lbl.setWordWrap(True)
        self.status_lbl.hide()
        lay.addWidget(self.status_lbl)

        lay.addSpacing(4)
        nav = QHBoxLayout()
        nav.setSpacing(12)
        self.back_acct_btn = QPushButton("← Back")
        self.back_acct_btn.setObjectName("secondaryBtn")
        self.back_acct_btn.setFixedHeight(44)
        self.back_acct_btn.setFixedWidth(130)
        self.back_acct_btn.setCursor(Qt.CursorShape.PointingHandCursor)
        self.back_acct_btn.clicked.connect(lambda: self._set_step(2))

        self.submit_btn = QPushButton("Complete Setup & Launch Desktop")
        self.submit_btn.setObjectName("primaryBtn")
        self.submit_btn.setFixedHeight(44)
        self.submit_btn.setCursor(Qt.CursorShape.PointingHandCursor)
        self.submit_btn.clicked.connect(self._handle_submit)

        nav.addWidget(self.back_acct_btn)
        nav.addWidget(self.submit_btn, stretch=1)
        lay.addLayout(nav)
        return page

    def _add_field(self, parent_layout, label_text, placeholder, default_val=""):
        lbl = QLabel(label_text)
        lbl.setObjectName("fieldLabel")
        inp = QLineEdit()
        inp.setObjectName("oobeInput")
        inp.setPlaceholderText(placeholder)
        if default_val:
            inp.setText(default_val)
        parent_layout.addWidget(lbl)
        parent_layout.addWidget(inp)
        return inp

    def _set_step(self, idx):
        self.stack.setCurrentIndex(idx)
        cur_w = self.stack.currentWidget()
        if cur_w is not None:
            eff = QGraphicsOpacityEffect(cur_w)
            cur_w.setGraphicsEffect(eff)
            anim = QPropertyAnimation(eff, b"opacity", cur_w)
            anim.setDuration(200)
            anim.setStartValue(0.0)
            anim.setEndValue(1.0)
            anim.setEasingCurve(QEasingCurve.Type.OutCubic)
            anim.finished.connect(lambda: cur_w.setGraphicsEffect(None))
            anim.start(QPropertyAnimation.DeletionPolicy.DeleteWhenStopped)
        for i, pill in enumerate(self._step_pills):
            pill.setProperty("state", "active" if i == idx else ("done" if i < idx else "pending"))
            pill.style().unpolish(pill)
            pill.style().polish(pill)
        if idx == 1:
            self._scan_wifi()
        elif idx == 3:
            self.fullname_input.setFocus()

    def _scan_wifi(self):
        if self._wifi_scan_worker is not None and self._wifi_scan_worker.isRunning():
            return
        self.wifi_refresh_btn.setEnabled(False)
        self.wifi_refresh_btn.setText("Scanning...")
        self.net_status_lbl.setText("Scanning Ethernet and Wi-Fi adapters...")
        self.wifi_feedback_lbl.hide()
        self._wifi_scan_worker = WifiScanWorker()
        self._wifi_scan_worker.result_signal.connect(self._on_wifi_scan_done)
        self._wifi_scan_worker.start()

    def _on_wifi_scan_done(self, data):
        self.wifi_refresh_btn.setEnabled(True)
        self.wifi_refresh_btn.setText("Rescan Wi-Fi")
        ctype = data.get("connected_type") or ""
        cname = data.get("connected_name") or ""
        self._network_online = bool(ctype)
        self._wifi_networks = data.get("networks") or []

        if ctype:
            self.net_status_lbl.setText(f"Connected via {ctype}: {cname}")
            self.net_status_lbl.setStyleSheet("color: #A7FF52; font-weight: 700;")
            self.net_next_btn.setText("Continue  →")
        elif data.get("wifi_available"):
            self.net_status_lbl.setText("Not connected — select a Wi-Fi network below or continue offline.")
            self.net_status_lbl.setStyleSheet("color: #E8ECFF; font-weight: 600;")
            self.net_next_btn.setText("Skip for now  →")
        else:
            self.net_status_lbl.setText("No Wi-Fi adapter detected — plug in Ethernet or continue offline.")
            self.net_status_lbl.setStyleSheet("color: #F5A623; font-weight: 600;")
            self.net_next_btn.setText("Skip for now  →")

        self.wifi_list.clear()
        self._selected_wifi = None
        self.wifi_connect_box.hide()
        for net in self._wifi_networks:
            prefix = "✓ " if net["in_use"] else "  "
            label = f"{prefix}{net['ssid']}    •    {net['signal']}%    •    {net['security']}"
            item = QListWidgetItem(label)
            self.wifi_list.addItem(item)
        if not self._wifi_networks and data.get("wifi_available"):
            self.wifi_list.addItem(QListWidgetItem("  No Wi-Fi networks found yet — click Rescan Wi-Fi"))

    def _on_wifi_row_selected(self, row):
        self.wifi_feedback_lbl.hide()
        if row < 0 or row >= len(self._wifi_networks):
            self._selected_wifi = None
            self.wifi_connect_box.hide()
            return
        net = self._wifi_networks[row]
        self._selected_wifi = net
        if net["in_use"]:
            self.wifi_connect_box.hide()
            return
        is_open = net["security"].lower() in ("", "open", "--", "none")
        self.wifi_pass_input.setVisible(not is_open)
        self.wifi_pass_input.clear()
        self.wifi_pass_input.setPlaceholderText(f"Enter password for {net['ssid']}...")
        self.wifi_connect_box.show()
        if not is_open:
            self.wifi_pass_input.setFocus()

    def _connect_selected_wifi(self):
        if not self._selected_wifi:
            return
        if self._wifi_connect_worker is not None and self._wifi_connect_worker.isRunning():
            return
        net = self._selected_wifi
        is_open = net["security"].lower() in ("", "open", "--", "none")
        pw = self.wifi_pass_input.text()
        if not is_open and not pw:
            self.wifi_feedback_lbl.setObjectName("statusError")
            self.wifi_feedback_lbl.setText(f"Please enter the Wi-Fi password for {net['ssid']}.")
            self.wifi_feedback_lbl.show()
            return
        self.wifi_connect_btn.setEnabled(False)
        self.wifi_connect_btn.setText("Connecting...")
        self.wifi_feedback_lbl.hide()
        self._wifi_connect_worker = WifiConnectWorker(net["ssid"], net["security"], pw)
        self._wifi_connect_worker.done_signal.connect(self._on_wifi_connect_done)
        self._wifi_connect_worker.start()

    def _on_wifi_connect_done(self, ok, msg):
        self.wifi_connect_btn.setEnabled(True)
        self.wifi_connect_btn.setText("Connect")
        self.wifi_feedback_lbl.setStyleSheet(
            "color: #A7FF52; font-size: 12px; font-weight: 600;"
            if ok else "color: #F2546D; font-size: 12px; font-weight: 600;"
        )
        self.wifi_feedback_lbl.setText(msg)
        self.wifi_feedback_lbl.show()
        if ok:
            self.wifi_pass_input.clear()
            self.wifi_connect_box.hide()
            self._scan_wifi()

    def _select_theme(self, theme_id):
        self._selected_theme = theme_id
        if hasattr(self, "_canvas"):
            self._canvas.set_palette(theme_id)
        preferred = {
            "SourcelessGlass": ("SourceLess",),
            "SourcelessLunaria": ("Sourceless-Lunaria-Pearl", "Sourceless-Dark-Minimal"),
            "SourcelessCrimson": ("Sourceless-Crimson-Nebula", "Sourceless-Dark-Void"),
            "SourcelessAurora": ("Sourceless-Cyber-Aurora", "Sourceless-Dark-Grid"),
            "SourcelessSolaris": ("Sourceless-Solaris-Gold", "SourceLess"),
            "SourcelessObsidian": ("Sourceless-Dark-Carbon", "Sourceless-Dark-Void"),
        }.get(theme_id, ())
        for target_dir in preferred:
            matched = next((wp for _, wp in self._wallpapers if f"/{target_dir}/" in wp), None)
            if matched:
                self._selected_wallpaper = matched
                wbtn = getattr(self, "_wp_buttons", {}).get(matched)
                if wbtn is not None:
                    wbtn.setChecked(True)
                break

    def _select_wallpaper(self, wallpaper_path):
        self._selected_wallpaper = wallpaper_path

    def _update_password_strength(self, pw):
        score = 0
        if len(pw) >= 6:
            score += 30
        if len(pw) >= 10:
            score += 20
        if any(c.isupper() for c in pw) and any(c.islower() for c in pw):
            score += 20
        if any(c.isdigit() for c in pw):
            score += 15
        if any(not c.isalnum() for c in pw):
            score += 15
        score = min(100, score)
        self.strength_bar.setValue(score)
        if not pw:
            color, txt = "#5E6687", "Strength: Empty"
        elif score < 40:
            color, txt = "#F2546D", "Too Short"
        elif score < 70:
            color, txt = "#F5A623", "Fair"
        elif score < 90:
            color, txt = "#2AC3A2", "Strong"
        else:
            color, txt = "#A7FF52", "Fortress"
        self.strength_bar.setStyleSheet(
            f"QProgressBar {{ background-color: rgba(255,255,255,0.08); border-radius: 3px; }}"
            f"QProgressBar::chunk {{ background-color: {color}; border-radius: 3px; }}"
        )
        self.strength_lbl.setText(txt)
        self.strength_lbl.setStyleSheet(f"color: {color}; font-size: 11px; font-weight: 700;")

    def _power_action(self, flag, prompt):
        res = QMessageBox.question(self, "Power Confirmation", prompt, QMessageBox.StandardButton.Yes | QMessageBox.StandardButton.No)
        if res == QMessageBox.StandardButton.Yes:
            try:
                subprocess.run(["sudo", "-n", "/usr/bin/sourceless-oobe-apply", flag], timeout=10)
            except Exception:
                pass

    def _apply_styles(self):
        self.setStyleSheet(
            """
            #cyberHud {
                background-color: rgba(11, 14, 24, 0.88);
                border-bottom: 1px solid rgba(115, 104, 247, 0.32);
            }
            #cyberFooter {
                background-color: rgba(11, 14, 24, 0.88);
                border-top: 1px solid rgba(255, 255, 255, 0.08);
            }
            #hudBrand {
                color: #E8ECFF;
                font-size: 13px;
                font-weight: 800;
                letter-spacing: 2px;
            }
            #hudSep {
                background-color: rgba(148, 155, 192, 0.28);
            }
            #hudDot {
                background-color: #A7FF52;
                border-radius: 4px;
            }
            #hudSub, #hudDate, #footerText {
                color: #949BC0;
                font-size: 11px;
                font-weight: 600;
                letter-spacing: 1.2px;
            }
            #hudClock {
                color: #E8ECFF;
                font-size: 13px;
                font-weight: 700;
            }
            #stepPill {
                padding: 4px 11px;
                border-radius: 999px;
                font-size: 10px;
                font-weight: 700;
                letter-spacing: 1px;
                color: #7D85AA;
                background-color: rgba(255, 255, 255, 0.04);
                border: 1px solid rgba(255, 255, 255, 0.08);
            }
            #stepPill[state="active"] {
                color: #070B12;
                background-color: #A7FF52;
                border: 1px solid #A7FF52;
            }
            #stepPill[state="done"] {
                color: #2AC3A2;
                background-color: rgba(42, 195, 162, 0.14);
                border: 1px solid rgba(42, 195, 162, 0.45);
            }
            #cardGradientBorder {
                border-radius: 22px;
                background: qlineargradient(
                    x1:0, y1:0, x2:1, y2:1,
                    stop:0 #A7FF52, stop:0.5 #6054F2, stop:1 #2AC3A2
                );
            }
            #oobeCard {
                background-color: #0E121F;
                border-radius: 20px;
            }
            #welcomeBadge {
                color: #A7FF52;
                background-color: rgba(167, 255, 82, 0.13);
                border: 1px solid rgba(167, 255, 82, 0.38);
                border-radius: 999px;
                padding: 4px 12px;
                font-size: 10px;
                font-weight: 700;
                letter-spacing: 1.4px;
            }
            #heroTitle {
                color: #E8ECFF;
                font-size: 27px;
                font-weight: 800;
            }
            #cardTitle {
                color: #E8ECFF;
                font-size: 23px;
                font-weight: 700;
            }
            #cardDesc {
                color: #949BC0;
                font-size: 12px;
            }
            #featureBox {
                background-color: rgba(20, 25, 42, 0.85);
                border: 1px solid rgba(255, 255, 255, 0.09);
                border-radius: 12px;
            }
            #featureTitle {
                color: #E8ECFF;
                font-size: 13px;
                font-weight: 700;
            }
            #featureDesc {
                color: #949BC0;
                font-size: 11px;
            }
            #choiceCard {
                background-color: rgba(20, 25, 42, 0.85);
                border: 1px solid rgba(255, 255, 255, 0.10);
                border-radius: 12px;
                text-align: left;
            }
            #choiceCard:hover {
                border: 1px solid rgba(115, 104, 247, 0.70);
                background-color: rgba(28, 35, 58, 0.92);
            }
            #choiceCard:checked {
                border: 2px solid #A7FF52;
                background-color: rgba(96, 84, 242, 0.18);
            }
            #fieldLabel {
                color: #E8ECFF;
                font-size: 12px;
                font-weight: 600;
            }
            #oobeInput {
                background-color: #090C15;
                border: 1px solid rgba(148, 155, 192, 0.28);
                border-radius: 9px;
                padding: 9px 12px;
                color: #E8ECFF;
                font-size: 13px;
            }
            #oobeInput:focus {
                border: 1px solid #A7FF52;
            }
            #wifiList {
                background-color: #090C15;
                border: 1px solid rgba(148, 155, 192, 0.24);
                border-radius: 10px;
                color: #E8ECFF;
                font-size: 13px;
                padding: 4px;
                outline: none;
            }
            #wifiList::item {
                padding: 9px 10px;
                border-radius: 7px;
            }
            #wifiList::item:hover {
                background-color: rgba(96, 84, 242, 0.16);
            }
            #wifiList::item:selected {
                background-color: rgba(96, 84, 242, 0.34);
                color: #FFFFFF;
                font-weight: 700;
            }
            #primaryBtn {
                background-color: #6054F2;
                border: 1px solid rgba(167, 255, 82, 0.35);
                border-radius: 10px;
                color: #FFFFFF;
                font-size: 14px;
                font-weight: 700;
            }
            #primaryBtn:hover {
                background-color: #7368F7;
            }
            #primaryBtn:disabled {
                background-color: rgba(96, 84, 242, 0.45);
                color: rgba(255, 255, 255, 0.6);
            }
            #secondaryBtn, #powerBtn {
                background-color: rgba(255, 255, 255, 0.06);
                border: 1px solid rgba(255, 255, 255, 0.14);
                border-radius: 10px;
                color: #E8ECFF;
                font-size: 13px;
                font-weight: 600;
                padding: 0 16px;
            }
            #secondaryBtn:hover, #powerBtn:hover {
                background-color: rgba(255, 255, 255, 0.12);
            }
            #powerBtnDanger {
                background-color: rgba(242, 84, 109, 0.14);
                border: 1px solid rgba(242, 84, 109, 0.42);
                border-radius: 10px;
                color: #FF8DA1;
                font-size: 13px;
                font-weight: 600;
                padding: 0 16px;
            }
            #powerBtnDanger:hover {
                background-color: rgba(242, 84, 109, 0.28);
                color: #FFFFFF;
            }
            #ghostBtn {
                background: transparent;
                border: none;
                color: #A7FF52;
                font-size: 11px;
                font-weight: 600;
            }
            #statusError {
                color: #F2546D;
                font-size: 12px;
                font-weight: 600;
            }
            #statusSuccess {
                color: #A7FF52;
                font-size: 12px;
                font-weight: 600;
            }
            """
        )

    def _update_clock(self):
        now = QDateTime.currentDateTime()
        self.date_lbl.setText(now.toString("ddd, dd MMM yyyy").upper())
        self.clock_lbl.setText(now.toString("HH:mm:ss"))

    def _on_fullname_changed(self, text):
        if self._username_edited:
            return
        slug = re.sub(r"[^a-z0-9_-]", "", text.strip().lower().replace(" ", ""))
        if slug and not re.match(r"^[a-z_]", slug):
            slug = "u" + slug
        self.username_input.setText(slug[:31])

    def _on_username_edited(self, _text):
        self._username_edited = True

    def _toggle_password_visibility(self, checked):
        mode = QLineEdit.EchoMode.Normal if checked else QLineEdit.EchoMode.Password
        self.password_input.setEchoMode(mode)
        self.confirm_input.setEchoMode(mode)
        self.show_pw_btn.setText("Hide Passwords" if checked else "Show Passwords")

    def _show_status(self, message, is_error=True):
        self.status_lbl.setObjectName("statusError" if is_error else "statusSuccess")
        self.status_lbl.style().unpolish(self.status_lbl)
        self.status_lbl.style().polish(self.status_lbl)
        self.status_lbl.setText(message)
        self.status_lbl.show()

    def _validate(self):
        fullname = self.fullname_input.text().strip()
        username = self.username_input.text().strip()
        hostname = self.hostname_input.text().strip().lower()
        pw = self.password_input.text()
        cf = self.confirm_input.text()

        if not fullname:
            return None, "Please enter your full name."
        if not re.match(r"^[a-z_][a-z0-9_-]{0,31}$", username):
            return None, "Username must start with a lowercase letter and use only a-z, 0-9, '-', or '_'."
        if username in RESERVED_USERS:
            return None, f"The username '{username}' is reserved by the system."
        if not re.match(r"^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$", hostname):
            return None, "Hostname may contain lowercase letters, digits, and interior hyphens only."
        if len(pw) < 6:
            return None, "Password must be at least 6 characters long."
        if pw != cf:
            return None, "Passwords do not match."

        return (fullname, username, hostname, pw), None

    def _handle_submit(self):
        if self._worker is not None and self._worker.isRunning():
            return

        payload, err = self._validate()
        if err:
            self._show_status(err, is_error=True)
            return

        fullname, username, hostname, pw = payload
        self.submit_btn.setEnabled(False)
        self.back_acct_btn.setEnabled(False)
        self.submit_btn.setText("Provisioning Workspace...")
        self._show_status("Applying account and theme configuration...", is_error=False)

        self._worker = ApplyWorker(
            fullname,
            username,
            hostname,
            pw,
            self._selected_theme,
            self._selected_wallpaper,
        )
        self._worker.finished_signal.connect(self._on_apply_finished)
        self._worker.start()

    def _on_apply_finished(self, ok, message):
        if ok:
            self._setup_complete = True
            self._show_status(message, is_error=False)
            QTimer.singleShot(1200, self.close)
        else:
            self.submit_btn.setEnabled(True)
            self.back_acct_btn.setEnabled(True)
            self.submit_btn.setText("Complete Setup & Launch Desktop")
            self._show_status(f"Setup failed: {message}", is_error=True)


def main():
    app = QApplication(sys.argv)
    win = SourcelessOOBEWindow()
    win.showFullScreen()
    sys.exit(app.exec())


if __name__ == "__main__":
    main()
