#!/usr/bin/env bash
set -uo pipefail

CURRENT_USER="$(id -un 2>/dev/null || true)"
if [ "$CURRENT_USER" = "sourceless-setup" ] || grep -qw "liveinst" /proc/cmdline 2>/dev/null; then
    exit 0
fi

STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/sourceless"
MARKER="$STATE_DIR/first-login.done"
DESIGN_V3_MARKER="$STATE_DIR/design-v3.done"

mkdir -p "$STATE_DIR"

if [[ -f "$MARKER" && -f "$DESIGN_V3_MARKER" ]]; then
    exit 0
fi

# Wait for the graphical session to be fully initialized (up to 30 seconds)
waited=0
while ! pgrep -x plasmashell >/dev/null 2>&1 && (( waited < 30 )); do
    sleep 1
    waited=$((waited + 1))
done
sleep 2

QDBUS="$(command -v qdbus-qt6 || command -v qdbus6 || true)"
if [[ -n "$QDBUS" ]]; then
    for i in {1..20}; do
        if "$QDBUS" org.kde.plasmashell /PlasmaShell >/dev/null 2>&1; then
            break
        fi
        sleep 0.5
    done
fi

if [[ ! -f "$MARKER" ]]; then
    # Apply initial Sourceless theme unless OOBE already wrote a user choice
    if ! grep -q "name=" "$HOME/.config/plasmarc" 2>/dev/null; then
        if command -v plasma-apply-desktoptheme >/dev/null 2>&1; then
            plasma-apply-desktoptheme SourcelessGlass >/dev/null 2>&1 || true
        fi
        if command -v plasma-apply-colorscheme >/dev/null 2>&1; then
            plasma-apply-colorscheme SourcelessGlass >/dev/null 2>&1 || plasma-apply-colorscheme BreezeDark >/dev/null 2>&1 || true
        fi
    fi

    if [[ -n "$QDBUS" ]]; then
        "$QDBUS" org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript '
var ps = panels();
for (var i = 0; i < ps.length; i++) {
    if (ps[i].location === "bottom") {
        ps[i].floating = true;
        ps[i].hiding = "windowsgobelow";
        ps[i].height = 52;
    }
}
' >/dev/null 2>&1 || true
        "$QDBUS" org.kde.KWin /KWin reconfigure >/dev/null 2>&1 || true
    fi

    WALLPAPER_TARGET="/usr/share/wallpapers/SourceLess/contents/images_dark/3840x2160.jpg"
    OOBE_WP_FILE="$HOME/.config/sourceless-oobe-wallpaper"
    if [[ -f "$OOBE_WP_FILE" ]]; then
        CUSTOM_WP="$(head -n 1 "$OOBE_WP_FILE" 2>/dev/null || true)"
        if [[ -n "$CUSTOM_WP" && -f "$CUSTOM_WP" ]]; then
            WALLPAPER_TARGET="$CUSTOM_WP"
        fi
    fi
    if [[ -f "$WALLPAPER_TARGET" ]] && command -v plasma-apply-wallpaperimage >/dev/null 2>&1; then
        plasma-apply-wallpaperimage "$WALLPAPER_TARGET" >/dev/null 2>&1 || true
    fi

    touch "$MARKER"
fi

# One-time migration for Fluid Glass v3 (applies cleanly to both fresh and upgraded VMs)
if [[ ! -f "$DESIGN_V3_MARKER" ]]; then
    mkdir -p "$HOME/.config" "$HOME/Sandbox"
    printf '[Desktop Entry]\nIcon=folder-sandbox\n' > "$HOME/Sandbox/.directory"

    cat << 'EOF' > "$HOME/.config/plasma-welcomerc"
[General]
ShowAtLogin=false
LastSeenVersion=99.99.99
EOF

    if grep -q "SourcelessGlass" "$HOME/.config/plasmarc" 2>/dev/null || [ ! -f "$HOME/.config/plasmarc" ]; then
        if command -v plasma-apply-colorscheme >/dev/null 2>&1; then
            plasma-apply-colorscheme SourcelessGlass >/dev/null 2>&1 || true
        fi
    fi

    if command -v kwriteconfig6 >/dev/null 2>&1; then
        kwriteconfig6 --file "$HOME/.config/kdeglobals" --group KDE --key AnimationDurationFactor "0.75" 2>/dev/null || true
        kwriteconfig6 --file "$HOME/.config/kwinrc" --group Effect-blur --key BlurStrength "11" 2>/dev/null || true
        kwriteconfig6 --file "$HOME/.config/kwinrc" --group Effect-blur --key NoiseStrength "1" 2>/dev/null || true
        kwriteconfig6 --file "$HOME/.config/kwinrc" --group Effect-magiclamp --key AnimationDuration "230" 2>/dev/null || true
        kwriteconfig6 --file "$HOME/.config/kwinrc" --group Effect-scale --key Duration "180" 2>/dev/null || true
        kwriteconfig6 --file "$HOME/.config/kwinrc" --group Effect-scale --key InScale "0.90" 2>/dev/null || true
        kwriteconfig6 --file "$HOME/.config/kwinrc" --group Effect-scale --key OutScale "0.92" 2>/dev/null || true
        kwriteconfig6 --file "$HOME/.config/kwinrc" --group Plugins --key magiclampEnabled "true" 2>/dev/null || true
        kwriteconfig6 --file "$HOME/.config/kwinrc" --group Plugins --key scaleEnabled "true" 2>/dev/null || true
        kwriteconfig6 --file "$HOME/.config/kwinrc" --group Plugins --key slideEnabled "true" 2>/dev/null || true
        kwriteconfig6 --file "$HOME/.config/kwinrc" --group Plugins --key fadingpopupsEnabled "true" 2>/dev/null || true
        kwriteconfig6 --file "$HOME/.config/kwinrc" --group org.kde.kdecoration2 --key ButtonsOnLeft "" 2>/dev/null || true
        kwriteconfig6 --file "$HOME/.config/kwinrc" --group org.kde.kdecoration2 --key ButtonsOnRight "IAX" 2>/dev/null || true
        kwriteconfig6 --file "$HOME/.config/kcminputrc" --group Mouse --key cursorTheme "breeze_cursors" 2>/dev/null || true
    fi

    if [[ -n "$QDBUS" ]]; then
        "$QDBUS" org.kde.KWin /KWin reconfigure >/dev/null 2>&1 || true
    fi

    touch "$DESIGN_V3_MARKER"

    if [ -x /usr/bin/sourceless-welcome ]; then
        /usr/bin/sourceless-welcome --autostart >/dev/null 2>&1 &
    fi
fi

exit 0
