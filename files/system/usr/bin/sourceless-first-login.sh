#!/usr/bin/env bash
set -uo pipefail

CURRENT_USER="$(id -un 2>/dev/null || true)"
if [ "$CURRENT_USER" = "sourceless-setup" ] || grep -qw "liveinst" /proc/cmdline 2>/dev/null; then
    exit 0
fi

STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/sourceless"
MARKER="$STATE_DIR/first-login.done"
DESIGN_V3_MARKER="$STATE_DIR/design-v3.done"
DESIGN_V4_MARKER="$STATE_DIR/design-v4.done"
DESIGN_V5_MARKER="$STATE_DIR/design-v5.done"

mkdir -p "$STATE_DIR"

IS_SAFE_MODE=0
if grep -qw "sourceless.safemode=1" /proc/cmdline 2>/dev/null; then
    IS_SAFE_MODE=1
fi

# Re-apply persisted display scale on every login unless Safe Mode is active (keep 100% fallback scale)
DISPLAY_CONF="$HOME/.config/sourceless/display.conf"
if [[ "$IS_SAFE_MODE" -eq 0 && -f "$DISPLAY_CONF" ]] && command -v kscreen-doctor >/dev/null 2>&1; then
    SAVED_SCALE="$(grep -m1 '^scale=' "$DISPLAY_CONF" 2>/dev/null | cut -d= -f2 | tr -dc '0-9')"
    if [[ -n "$SAVED_SCALE" ]] && (( SAVED_SCALE >= 100 && SAVED_SCALE <= 200 )); then
        (
            for _i in {1..20}; do
                JSON_OUT="$(kscreen-doctor -j 2>/dev/null || true)"
                if [[ -n "$JSON_OUT" ]]; then
                    OUT_NAME="$(python3 -c 'import json,sys
try:
    d=json.loads(sys.argv[1])
    outs=[o for o in d.get("outputs",[]) if o.get("connected") and o.get("enabled")]
    outs.sort(key=lambda o: (0 if o.get("primary") else 1, o.get("id", 999)))
    print(outs[0]["name"] if outs else "")
except Exception:
    print("")' "$JSON_OUT" 2>/dev/null || true)"
                    if [[ -n "$OUT_NAME" ]]; then
                        SCALE_VAL="$(python3 -c 'print(f"{int(sys.argv[1])/100:g}")' "$SAVED_SCALE" 2>/dev/null || echo "1")"
                        kscreen-doctor "output.${OUT_NAME}.scale.${SCALE_VAL}" >/dev/null 2>&1 || true
                        break
                    fi
                fi
                sleep 0.5
            done
        ) &
    fi
fi

if [[ "$IS_SAFE_MODE" -eq 1 ]] && command -v kwriteconfig6 >/dev/null 2>&1; then
    (
        kwriteconfig6 --file kwinrc --group Plugins --key blurEnabled false >/dev/null 2>&1 || true
        QDBUS_SM="$(command -v qdbus-qt6 || command -v qdbus6 || true)"
        if [[ -n "$QDBUS_SM" ]]; then
            "$QDBUS_SM" org.kde.KWin /KWin reconfigure >/dev/null 2>&1 || true
        fi
    ) &
fi

if [[ -f "$MARKER" && -f "$DESIGN_V3_MARKER" && -f "$DESIGN_V4_MARKER" && -f "$DESIGN_V5_MARKER" ]]; then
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

# One-time migration for Frosted Bento Icons + Modern Dolphin & Window Frame (v4)
if [[ ! -f "$DESIGN_V4_MARKER" ]]; then
    ACTIVE_THEME="SourcelessGlass"
    if [ -f "$HOME/.config/plasmarc" ]; then
        DETECTED_THEME="$(grep -m1 '^name=' "$HOME/.config/plasmarc" 2>/dev/null | cut -d= -f2 | tr -d '[:space:]')"
        [ -n "$DETECTED_THEME" ] && ACTIVE_THEME="$DETECTED_THEME"
    fi

    ICON_THEME="SourcelessIcons"
    case "$ACTIVE_THEME" in
        SourcelessLunaria) ICON_THEME="SourcelessIcons-Lunaria" ;;
        SourcelessCrimson) ICON_THEME="SourcelessIcons-Crimson" ;;
        SourcelessAurora) ICON_THEME="SourcelessIcons-Aurora" ;;
        SourcelessSolaris) ICON_THEME="SourcelessIcons-Solaris" ;;
        SourcelessObsidian) ICON_THEME="SourcelessIcons-Obsidian" ;;
    esac
    [ -d "/usr/share/icons/${ICON_THEME}" ] || ICON_THEME="SourcelessIcons"

    if command -v kwriteconfig6 >/dev/null 2>&1; then
        kwriteconfig6 --file "$HOME/.config/kdeglobals" --group Icons --key Theme "$ICON_THEME" 2>/dev/null || true
        kwriteconfig6 --file "$HOME/.config/dolphinrc" --group General --key BrowseThroughArchives "true" 2>/dev/null || true
        kwriteconfig6 --file "$HOME/.config/dolphinrc" --group General --key GlobalViewProps "true" 2>/dev/null || true
        kwriteconfig6 --file "$HOME/.config/dolphinrc" --group General --key RememberOpenedTabs "false" 2>/dev/null || true
        kwriteconfig6 --file "$HOME/.config/dolphinrc" --group General --key ShowFullPath "false" 2>/dev/null || true
        kwriteconfig6 --file "$HOME/.config/dolphinrc" --group General --key ShowSelectionToggle "false" 2>/dev/null || true
        kwriteconfig6 --file "$HOME/.config/dolphinrc" --group General --key ShowSpaceInfo "false" 2>/dev/null || true
        kwriteconfig6 --file "$HOME/.config/dolphinrc" --group General --key ShowStatusBar "false" 2>/dev/null || true
        kwriteconfig6 --file "$HOME/.config/dolphinrc" --group General --key ShowZoomSlider "false" 2>/dev/null || true
        kwriteconfig6 --file "$HOME/.config/dolphinrc" --group IconsMode --key IconSize "64" 2>/dev/null || true
        kwriteconfig6 --file "$HOME/.config/dolphinrc" --group IconsMode --key PreviewSize "64" 2>/dev/null || true
        kwriteconfig6 --file "$HOME/.config/dolphinrc" --group IconsMode --key MaximumTextLines "2" 2>/dev/null || true
        kwriteconfig6 --file "$HOME/.config/dolphinrc" --group IconsMode --key TextWidthIndex "2" 2>/dev/null || true
        kwriteconfig6 --file "$HOME/.config/dolphinrc" --group PlacesPanel --key IconSize "22" 2>/dev/null || true
        kwriteconfig6 --file "$HOME/.config/dolphinrc" --group MainWindow --key MenuBar "Disabled" 2>/dev/null || true
        kwriteconfig6 --file "$HOME/.config/dolphinrc" --group MainWindow --key ToolBarsMovable "Disabled" 2>/dev/null || true
        kwriteconfig6 --file "$HOME/.config/dolphinrc" --group MainWindow --group "Toolbar mainToolBar" --key IconSize "22" 2>/dev/null || true
        kwriteconfig6 --file "$HOME/.config/dolphinrc" --group MainWindow --group "Toolbar mainToolBar" --key ToolButtonStyle "IconOnly" 2>/dev/null || true
    fi

    if [ -x /usr/libexec/plasma-changeicons ]; then
        /usr/libexec/plasma-changeicons "$ICON_THEME" >/dev/null 2>&1 || true
    fi
    if command -v dbus-send >/dev/null 2>&1; then
        dbus-send --session --type=signal /KGlobalSettings org.kde.KGlobalSettings.notifyChange int32:4 int32:0 >/dev/null 2>&1 || true
    fi

    for gtk_sub in gtk-3.0 gtk-4.0; do
        mkdir -p "$HOME/.config/${gtk_sub}"
        if [ "$ACTIVE_THEME" = "SourcelessLunaria" ]; then
            printf '[Settings]\ngtk-application-prefer-dark-theme=0\ngtk-theme-name=Breeze\ngtk-icon-theme-name=%s\ngtk-cursor-theme-name=breeze_cursors\ngtk-font-name=Noto Sans 10\n' "$ICON_THEME" > "$HOME/.config/${gtk_sub}/settings.ini"
        else
            printf '[Settings]\ngtk-application-prefer-dark-theme=1\ngtk-theme-name=Breeze-Dark\ngtk-icon-theme-name=%s\ngtk-cursor-theme-name=breeze_cursors\ngtk-font-name=Noto Sans 10\n' "$ICON_THEME" > "$HOME/.config/${gtk_sub}/settings.ini"
        fi
    done

    mkdir -p "$HOME/.local/share"
    cat << EOF > "$HOME/.local/share/user-places.xbel"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE xbel>
<xbel xmlns:bookmark="http://www.freedesktop.org/standards/desktop-bookmarks" xmlns:kdepriv="http://www.kde.org/kdepriv" xmlns:mime="http://www.freedesktop.org/standards/shared-mime-info">
 <bookmark href="file://${HOME}">
  <title>Home</title>
  <info><metadata owner="http://freedesktop.org"><bookmark:icon name="user-home"/></metadata><metadata owner="http://www.kde.org"><ID>1700000000/0</ID><isSystemItem>true</isSystemItem></metadata></info>
 </bookmark>
 <bookmark href="file://${HOME}/Desktop">
  <title>Desktop</title>
  <info><metadata owner="http://freedesktop.org"><bookmark:icon name="user-desktop"/></metadata><metadata owner="http://www.kde.org"><ID>1700000000/1</ID><isSystemItem>true</isSystemItem></metadata></info>
 </bookmark>
 <bookmark href="file://${HOME}/Documents">
  <title>Documents</title>
  <info><metadata owner="http://freedesktop.org"><bookmark:icon name="folder-documents"/></metadata><metadata owner="http://www.kde.org"><ID>1700000000/2</ID><isSystemItem>true</isSystemItem></metadata></info>
 </bookmark>
 <bookmark href="file://${HOME}/Downloads">
  <title>Downloads</title>
  <info><metadata owner="http://freedesktop.org"><bookmark:icon name="folder-download"/></metadata><metadata owner="http://www.kde.org"><ID>1700000000/3</ID><isSystemItem>true</isSystemItem></metadata></info>
 </bookmark>
 <bookmark href="file://${HOME}/Pictures">
  <title>Pictures</title>
  <info><metadata owner="http://freedesktop.org"><bookmark:icon name="folder-pictures"/></metadata><metadata owner="http://www.kde.org"><ID>1700000000/4</ID><isSystemItem>true</isSystemItem></metadata></info>
 </bookmark>
 <bookmark href="file://${HOME}/Music">
  <title>Music</title>
  <info><metadata owner="http://freedesktop.org"><bookmark:icon name="folder-music"/></metadata><metadata owner="http://www.kde.org"><ID>1700000000/5</ID><isSystemItem>true</isSystemItem></metadata></info>
 </bookmark>
 <bookmark href="file://${HOME}/Videos">
  <title>Videos</title>
  <info><metadata owner="http://freedesktop.org"><bookmark:icon name="folder-videos"/></metadata><metadata owner="http://www.kde.org"><ID>1700000000/6</ID><isSystemItem>true</isSystemItem></metadata></info>
 </bookmark>
 <bookmark href="file://${HOME}/Sandbox">
  <title>Sandbox</title>
  <info><metadata owner="http://freedesktop.org"><bookmark:icon name="folder-sandbox"/></metadata><metadata owner="http://www.kde.org"><ID>1700000000/7</ID></metadata></info>
 </bookmark>
 <bookmark href="trash:/">
  <title>Trash</title>
  <info><metadata owner="http://freedesktop.org"><bookmark:icon name="user-trash"/></metadata><metadata owner="http://www.kde.org"><ID>1700000000/8</ID><isSystemItem>true</isSystemItem></metadata></info>
 </bookmark>
 <bookmark href="remote:/">
  <title>Network</title>
  <info><metadata owner="http://freedesktop.org"><bookmark:icon name="folder-network"/></metadata><metadata owner="http://www.kde.org"><ID>1700000000/9</ID><isSystemItem>true</isSystemItem><isHidden>true</isHidden></metadata></info>
 </bookmark>
 <bookmark href="recentlyused:/files">
  <title>Recent Files</title>
  <info><metadata owner="http://freedesktop.org"><bookmark:icon name="document-open-recent"/></metadata><metadata owner="http://www.kde.org"><ID>1700000000/10</ID><isSystemItem>true</isSystemItem><isHidden>true</isHidden></metadata></info>
 </bookmark>
 <bookmark href="recentlyused:/locations">
  <title>Recent Locations</title>
  <info><metadata owner="http://freedesktop.org"><bookmark:icon name="folder-recent"/></metadata><metadata owner="http://www.kde.org"><ID>1700000000/11</ID><isSystemItem>true</isSystemItem><isHidden>true</isHidden></metadata></info>
 </bookmark>
</xbel>
EOF

    if [[ -n "$QDBUS" ]]; then
        "$QDBUS" org.kde.KWin /KWin reconfigure >/dev/null 2>&1 || true
    fi

    touch "$DESIGN_V4_MARKER"
fi

# One-time migration to persist theme.conf and purge stale KDE icon caches (v5)
if [[ ! -f "$DESIGN_V5_MARKER" ]]; then
    ACTIVE_THEME=""
    if [ -f "$HOME/.config/sourceless/theme.conf" ]; then
        ACTIVE_THEME="$(grep -m1 '^theme=' "$HOME/.config/sourceless/theme.conf" 2>/dev/null | cut -d= -f2 | tr -d '[:space:]')"
    fi
    if [ -z "$ACTIVE_THEME" ] && [ -f "$HOME/.config/plasmarc" ]; then
        ACTIVE_THEME="$(grep -m1 '^name=' "$HOME/.config/plasmarc" 2>/dev/null | cut -d= -f2 | tr -d '[:space:]')"
    fi
    if [ -z "$ACTIVE_THEME" ] && [ -f "$HOME/.config/kdeglobals" ]; then
        ACTIVE_THEME="$(grep -m1 '^ColorScheme=' "$HOME/.config/kdeglobals" 2>/dev/null | cut -d= -f2 | tr -d '[:space:]')"
    fi
    [ -d "/usr/share/plasma/desktoptheme/${ACTIVE_THEME}" ] || ACTIVE_THEME="SourcelessGlass"

    mkdir -p "$HOME/.config/sourceless"
    printf 'theme=%s\n' "$ACTIVE_THEME" > "$HOME/.config/sourceless/theme.conf"

    ICON_THEME="SourcelessIcons"
    case "$ACTIVE_THEME" in
        SourcelessLunaria) ICON_THEME="SourcelessIcons-Lunaria" ;;
        SourcelessCrimson) ICON_THEME="SourcelessIcons-Crimson" ;;
        SourcelessAurora) ICON_THEME="SourcelessIcons-Aurora" ;;
        SourcelessSolaris) ICON_THEME="SourcelessIcons-Solaris" ;;
        SourcelessObsidian) ICON_THEME="SourcelessIcons-Obsidian" ;;
    esac
    [ -d "/usr/share/icons/${ICON_THEME}" ] || ICON_THEME="SourcelessIcons"

    if command -v kwriteconfig6 >/dev/null 2>&1; then
        kwriteconfig6 --file "$HOME/.config/kdeglobals" --group Icons --key Theme "$ICON_THEME" 2>/dev/null || true
    fi
    rm -rf "$HOME/.cache/icon-cache.kcache" \
           "$HOME"/.cache/plasma_theme_*.kcache \
           "$HOME"/.cache/plasma-svgelements* 2>/dev/null || true

    touch "$DESIGN_V5_MARKER"
fi

exit 0
