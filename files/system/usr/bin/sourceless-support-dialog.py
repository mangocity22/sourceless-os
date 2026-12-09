#!/usr/bin/env python3
"""PyQt6 confirmation prompt displayed to the desktop user before starting a RustDesk support session."""

import configparser
import os
import sys

from PyQt6.QtCore import QTimer, Qt
from PyQt6.QtGui import QColor, QFont, QPixmap
from PyQt6.QtWidgets import (
    QApplication,
    QDialog,
    QFrame,
    QGraphicsDropShadowEffect,
    QHBoxLayout,
    QLabel,
    QPushButton,
    QVBoxLayout,
)


def _is_lunaria_light_theme():
    """Return True when the active SourceLess theme is SourcelessLunaria."""
    conf_path = os.path.expanduser("~/.config/sourceless/theme.conf")
    if not os.path.exists(conf_path):
        return False
    try:
        with open(conf_path, "r", encoding="utf-8", errors="ignore") as fh:
            raw = fh.read().strip()
        if "SourcelessLunaria" in raw:
            return True
        cfg = configparser.ConfigParser()
        cfg.read_string(raw)
        for sec in cfg.sections():
            if "SourcelessLunaria" in str(dict(cfg.items(sec)).values()):
                return True
    except OSError:
        pass
    return False


class SupportDialog(QDialog):
    """Frameless Cyber-Glass modal dialog asking the user to approve or decline remote support."""

    TIMEOUT_SECONDS = 90

    def __init__(self):
        super().__init__()
        self._drag_pos = None
        self._remaining = self.TIMEOUT_SECONDS
        self._is_light = _is_lunaria_light_theme()

        self.setWindowTitle("SourceLess Remote Support Request")
        self.setWindowFlags(
            Qt.WindowType.FramelessWindowHint
            | Qt.WindowType.Dialog
            | Qt.WindowType.WindowStaysOnTopHint
        )
        self.setAttribute(Qt.WidgetAttribute.WA_TranslucentBackground, True)
        self.setFixedSize(580, 310)

        outer = QVBoxLayout(self)
        outer.setContentsMargins(18, 18, 18, 18)

        card = QFrame(self)
        card.setObjectName("supportCard")
        shadow = QGraphicsDropShadowEffect(card)
        shadow.setBlurRadius(28)
        shadow.setOffset(0, 8)
        shadow.setColor(QColor(0, 0, 0, 90 if self._is_light else 170))
        card.setGraphicsEffect(shadow)
        outer.addWidget(card)

        if self._is_light:
            panel_bg = "rgba(248, 250, 255, 244)"
            panel_border = "rgba(79, 70, 229, 0.25)"
            text_main = "#0F172A"
            text_muted = "#475569"
            accent = "#4F46E5"
            accent_hover = "#4338CA"
            sec_bg = "rgba(15, 23, 42, 0.07)"
            sec_hover = "rgba(15, 23, 42, 0.13)"
            sec_text = "#1E293B"
            close_hover = "rgba(15, 23, 42, 0.10)"
        else:
            panel_bg = "rgba(13, 17, 30, 242)"
            panel_border = "rgba(96, 84, 242, 0.42)"
            text_main = "#F1F5FF"
            text_muted = "#9AA4C8"
            accent = "#6054F2"
            accent_hover = "#7368F7"
            sec_bg = "rgba(255, 255, 255, 0.08)"
            sec_hover = "rgba(255, 255, 255, 0.15)"
            sec_text = "#E2E8F0"
            close_hover = "rgba(255, 255, 255, 0.12)"

        self.setStyleSheet(
            f"""
            QFrame#supportCard {{
                background-color: {panel_bg};
                border: 1px solid {panel_border};
                border-radius: 16px;
            }}
            QFrame#accentStripe {{
                background: qlineargradient(x1:0, y1:0, x2:1, y2:0,
                    stop:0 {accent}, stop:0.6 #2AC3A2, stop:1 #38BDF8);
                border-radius: 2px;
            }}
            QLabel {{
                background: transparent;
                color: {text_main};
            }}
            QLabel#mutedText {{
                color: {text_muted};
            }}
            QLabel#countdownBadge {{
                background-color: {sec_bg};
                color: {text_muted};
                border-radius: 7px;
                padding: 4px 10px;
                font-size: 11px;
                font-weight: 600;
            }}
            QPushButton#closeBtn {{
                background: transparent;
                border: none;
                border-radius: 8px;
                color: {text_muted};
                font-size: 14px;
                font-weight: 700;
            }}
            QPushButton#closeBtn:hover {{
                background-color: {close_hover};
                color: {text_main};
            }}
            QPushButton#btnYes {{
                background-color: {accent};
                color: #FFFFFF;
                border: none;
                border-radius: 9px;
                font-size: 13px;
                font-weight: 700;
                padding: 8px 20px;
            }}
            QPushButton#btnYes:hover {{
                background-color: {accent_hover};
            }}
            QPushButton#btnNo {{
                background-color: {sec_bg};
                color: {sec_text};
                border: 1px solid {panel_border};
                border-radius: 9px;
                font-size: 13px;
                font-weight: 600;
                padding: 8px 20px;
            }}
            QPushButton#btnNo:hover {{
                background-color: {sec_hover};
            }}
            """
        )

        card_layout = QVBoxLayout(card)
        card_layout.setContentsMargins(24, 18, 24, 22)
        card_layout.setSpacing(14)

        stripe = QFrame(card)
        stripe.setObjectName("accentStripe")
        stripe.setFixedHeight(3)
        card_layout.addWidget(stripe)

        # Header row with brand banner and close control
        header = QHBoxLayout()
        header.setSpacing(10)

        logo_label = QLabel()
        logo_pixmap = QPixmap("/usr/share/sourceless/Resources/sourceless-team.png")
        if not logo_pixmap.isNull():
            logo_label.setPixmap(logo_pixmap.scaledToHeight(28, Qt.TransformationMode.SmoothTransformation))
        else:
            logo_label.setText("SourceLess Remote Support")
            logo_label.setFont(QFont("Inter", 13, QFont.Weight.Bold))
        header.addWidget(logo_label)
        header.addStretch()

        self._countdown_lbl = QLabel(f"Auto-decline in {self._remaining}s")
        self._countdown_lbl.setObjectName("countdownBadge")
        header.addWidget(self._countdown_lbl)

        close_btn = QPushButton("✕")
        close_btn.setObjectName("closeBtn")
        close_btn.setFixedSize(28, 28)
        close_btn.setCursor(Qt.CursorShape.PointingHandCursor)
        close_btn.clicked.connect(self.reject)
        header.addWidget(close_btn)
        card_layout.addLayout(header)

        # Body row with support emblem and prompt copy
        content = QHBoxLayout()
        content.setSpacing(18)

        icon_label = QLabel()
        icon_pixmap = QPixmap("/usr/share/sourceless/Resources/support-key.svg")
        if not icon_pixmap.isNull():
            icon_label.setPixmap(
                icon_pixmap.scaled(64, 64, Qt.AspectRatioMode.KeepAspectRatio, Qt.TransformationMode.SmoothTransformation)
            )
        icon_label.setFixedSize(64, 64)
        content.addWidget(icon_label, 0, Qt.AlignmentFlag.AlignTop)

        text_layout = QVBoxLayout()
        text_layout.setSpacing(6)

        lbl_title = QLabel("Remote Assistance Requested")
        lbl_title.setFont(QFont("Inter", 14, QFont.Weight.Bold))
        lbl_title.setWordWrap(True)

        lbl_msg = QLabel(
            "An authorized SourceLess administrator wants to view and control your desktop via RustDesk. "
            "You can end the session at any time."
        )
        lbl_msg.setObjectName("mutedText")
        lbl_msg.setFont(QFont("Inter", 11))
        lbl_msg.setWordWrap(True)

        lbl_confirm = QLabel("Do you approve starting this remote support session?")
        lbl_confirm.setFont(QFont("Inter", 11, QFont.Weight.DemiBold))
        lbl_confirm.setWordWrap(True)

        text_layout.addWidget(lbl_title)
        text_layout.addWidget(lbl_msg)
        text_layout.addWidget(lbl_confirm)
        content.addLayout(text_layout, 1)
        card_layout.addLayout(content)

        # Action buttons row
        btn_layout = QHBoxLayout()
        btn_layout.addStretch()

        btn_no = QPushButton("Decline")
        btn_no.setObjectName("btnNo")
        btn_no.setMinimumSize(116, 40)
        btn_no.setCursor(Qt.CursorShape.PointingHandCursor)
        btn_no.clicked.connect(self.reject)

        btn_yes = QPushButton("Allow Session")
        btn_yes.setObjectName("btnYes")
        btn_yes.setMinimumSize(136, 40)
        btn_yes.setCursor(Qt.CursorShape.PointingHandCursor)
        btn_yes.setDefault(True)
        btn_yes.clicked.connect(self.accept)

        btn_layout.addWidget(btn_no)
        btn_layout.addSpacing(8)
        btn_layout.addWidget(btn_yes)
        card_layout.addLayout(btn_layout)

        self._timer = QTimer(self)
        self._timer.setInterval(1000)
        self._timer.timeout.connect(self._tick_countdown)
        self._timer.start()

    def _tick_countdown(self):
        self._remaining -= 1
        if self._remaining <= 0:
            self._timer.stop()
            self.reject()
            return
        self._countdown_lbl.setText(f"Auto-decline in {self._remaining}s")

    def mousePressEvent(self, event):
        if event.button() == Qt.MouseButton.LeftButton:
            self._drag_pos = event.globalPosition().toPoint() - self.frameGeometry().topLeft()
            event.accept()
        super().mousePressEvent(event)

    def mouseMoveEvent(self, event):
        if self._drag_pos is not None and (event.buttons() & Qt.MouseButton.LeftButton):
            self.move(event.globalPosition().toPoint() - self._drag_pos)
            event.accept()
        super().mouseMoveEvent(event)

    def mouseReleaseEvent(self, event):
        self._drag_pos = None
        super().mouseReleaseEvent(event)


if __name__ == "__main__":
    app = QApplication(sys.argv)
    dialog = SupportDialog()

    # Exit 0 when approved, 1 when declined, closed, or timed out
    sys.exit(0 if dialog.exec() else 1)

