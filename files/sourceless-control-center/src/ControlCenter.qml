import QtQuick
import QtQuick.Window
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.coreaddons 1.0 as KCoreAddons
import org.kde.kirigamiaddons.components 1.0 as KirigamiComponents

ApplicationWindow {
    id: root
    width: 1160
    height: 780
    minimumWidth: 940
    minimumHeight: 640
    visible: true
    title: "SourceLess Control Center"
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"
    background: Item {}

    readonly property int windowRadius: (root.visibility === Window.Maximized || root.visibility === Window.FullScreen) ? 0 : 18

    KCoreAddons.KUser {
        id: kuser
    }

    Shortcut {
        sequence: "Escape"
        enabled: backend ? (backend.orientationConfirmSeconds > 0) : false
        onActivated: if (backend) backend.revertDisplayOrientation()
    }

    Shortcut {
        sequence: "Ctrl+F"
        onActivated: searchField.forceActiveFocus()
    }

    // Live Reactive Theme Tokens across all 6 Official SourceLess Themes
    readonly property string activeThemeId: backend ? backend.currentTheme : "SourcelessGlass"
    readonly property bool isLightTheme: activeThemeId === "SourcelessLunaria"
    readonly property color brandHighlight: {
        if (activeThemeId === "SourcelessLunaria") return "#4F46E5"
        if (activeThemeId === "SourcelessCrimson") return "#F43F5E"
        if (activeThemeId === "SourcelessAurora") return "#10B981"
        if (activeThemeId === "SourcelessSolaris") return "#F59E0B"
        if (activeThemeId === "SourcelessObsidian") return "#38BDF8"
        return "#6054F2"
    }
    readonly property color brandHighlightHover: {
        if (activeThemeId === "SourcelessLunaria") return "#0EA5E9"
        if (activeThemeId === "SourcelessCrimson") return "#FB923C"
        if (activeThemeId === "SourcelessAurora") return "#22D3EE"
        if (activeThemeId === "SourcelessSolaris") return "#FACC15"
        if (activeThemeId === "SourcelessObsidian") return "#7DD3FC"
        return "#7368F7"
    }
    readonly property color accentSecondary: {
        if (activeThemeId === "SourcelessLunaria") return "#0EA5E9"
        if (activeThemeId === "SourcelessCrimson") return "#FBBF24"
        if (activeThemeId === "SourcelessAurora") return "#34D399"
        if (activeThemeId === "SourcelessSolaris") return "#FDE047"
        if (activeThemeId === "SourcelessObsidian") return "#7DD3FC"
        return "#A7FF52"
    }
    readonly property color bgWindow: {
        if (activeThemeId === "SourcelessLunaria") return "#EEF2FA"
        if (activeThemeId === "SourcelessCrimson") return "#17070E"
        if (activeThemeId === "SourcelessAurora") return "#051712"
        if (activeThemeId === "SourcelessSolaris") return "#150F08"
        if (activeThemeId === "SourcelessObsidian") return "#040507"
        return "#0D101B"
    }
    readonly property color bgSidebar: {
        if (activeThemeId === "SourcelessLunaria") return "#E3E9F6"
        if (activeThemeId === "SourcelessCrimson") return "#11040A"
        if (activeThemeId === "SourcelessAurora") return "#03100C"
        if (activeThemeId === "SourcelessSolaris") return "#0E0A05"
        if (activeThemeId === "SourcelessObsidian") return "#020305"
        return "#090B14"
    }
    readonly property color bgPopup: isLightTheme ? Qt.rgba(0.98, 0.99, 1.0, 0.98) : Qt.rgba(0.06, 0.07, 0.12, 0.98)
    readonly property color bgCard: {
        if (activeThemeId === "SourcelessLunaria") return Qt.rgba(1.0, 1.0, 1.0, 0.88)
        if (activeThemeId === "SourcelessCrimson") return Qt.rgba(0.18, 0.06, 0.12, 0.80)
        if (activeThemeId === "SourcelessAurora") return Qt.rgba(0.04, 0.15, 0.12, 0.80)
        if (activeThemeId === "SourcelessSolaris") return Qt.rgba(0.14, 0.10, 0.05, 0.80)
        if (activeThemeId === "SourcelessObsidian") return Qt.rgba(0.05, 0.06, 0.09, 0.96)
        return Qt.rgba(0.12, 0.15, 0.23, 0.80)
    }
    readonly property color bgCardHover: {
        if (activeThemeId === "SourcelessLunaria") return Qt.rgba(1.0, 1.0, 1.0, 0.98)
        if (activeThemeId === "SourcelessCrimson") return Qt.rgba(0.24, 0.08, 0.16, 0.90)
        if (activeThemeId === "SourcelessAurora") return Qt.rgba(0.06, 0.20, 0.16, 0.90)
        if (activeThemeId === "SourcelessSolaris") return Qt.rgba(0.20, 0.14, 0.08, 0.90)
        if (activeThemeId === "SourcelessObsidian") return Qt.rgba(0.08, 0.10, 0.14, 0.98)
        return Qt.rgba(0.16, 0.19, 0.29, 0.90)
    }
    readonly property color bgInput: isLightTheme ? Qt.rgba(1.0, 1.0, 1.0, 0.95) : Qt.rgba(0.05, 0.07, 0.11, 0.92)
    readonly property color borderSubtle: isLightTheme ? Qt.rgba(0.09, 0.12, 0.22, 0.12) : Qt.rgba(1, 1, 1, 0.10)
    readonly property color textMain: isLightTheme ? "#161C30" : "#E8ECFF"
    readonly property color textMuted: isLightTheme ? "#5B668A" : "#949BC0"
    readonly property color statusGreen: "#2AC3A2"
    readonly property color statusAmber: "#F5A623"
    readonly property color statusRed: "#F2546D"

    property int currentPage: 0
    property string selectedWifiSsid: ""
    property string searchQuery: ""
    property var searchResults: []
    property int searchSelectedIndex: 0
    property string highlightedSection: ""
    property bool searchPopupOpen: false
    property bool searchPopupHovered: false
    property bool addingPrinter: false
    onCurrentPageChanged: {
        root.refreshPageData(root.currentPage)
        if (pageEnterAnim) pageEnterAnim.restart()
    }

    readonly property var searchCatalog: [
        // Personalization (Page 4)
        { title: "System Themes", subtitle: "Personalization • Themes", pageIdx: 4, sectionKey: "themes", iconName: "personalization",
          keywords: "theme themes appearance style look feel glass dark sourceless personalize tema teme aspect" },
        { title: "Background & Wallpapers", subtitle: "Personalization • Wallpaper", pageIdx: 4, sectionKey: "wallpaper", iconName: "personalization",
          keywords: "background wallpaper desktop picture image photo backdrop personalize dark sourceless glass fundal imagine poza tapet" },
        { title: "Smooth Desktop Animations", subtitle: "Personalization • Visual Effects", pageIdx: 4, sectionKey: "effects", iconName: "personalization",
          keywords: "animations transitions motion smooth workspace effects animatii tranzitii" },
        { title: "Reset Taskbar & Desktop Layout", subtitle: "Personalization • Visual Effects", pageIdx: 4, sectionKey: "effects", iconName: "personalization",
          keywords: "taskbar dock start menu panel layout reset restore default bara meniu" },
        { title: "Startup Sound & Login Chime", subtitle: "Personalization • Acoustics", pageIdx: 4, sectionKey: "effects", iconName: "audio-speakers",
          keywords: "startup sound chime audio login sound sunet pornire" },
        { title: "SourceLess Welcome Tour", subtitle: "Personalization • Onboarding", pageIdx: 4, sectionKey: "effects", iconName: "home",
          keywords: "welcome tour onboarding guide tutorial" },

        // System (Page 1)
        { title: "SourceLess OS Update (Windows Update)", subtitle: "System • OS Updates", pageIdx: 1, sectionKey: "os-update", iconName: "system",
          keywords: "windows update os system upgrade download stage restart shutdown channel stable testing actualizare sistem" },
        { title: "Display Brightness", subtitle: "System • Display & Graphics", pageIdx: 1, sectionKey: "display", iconName: "display",
          keywords: "display brightness backlight dim screen monitor luminozitate ecran" },
        { title: "Display Resolution", subtitle: "System • Display & Graphics", pageIdx: 1, sectionKey: "display", iconName: "display",
          keywords: "display resolution monitor screen graphics video pixels ecran rezolutie monitor" },
        { title: "Refresh Rate (Hz)", subtitle: "System • Display & Graphics", pageIdx: 1, sectionKey: "display", iconName: "display",
          keywords: "refresh rate hz fps hertz frequency monitor display rata reimprospatare" },
        { title: "Display Orientation & Rotation", subtitle: "System • Display & Graphics", pageIdx: 1, sectionKey: "display", iconName: "display",
          keywords: "display orientation rotation portrait landscape flipped 90 180 270 rotire orientare ecran" },
        { title: "Scale & Layout (DPI)", subtitle: "System • Display & Graphics", pageIdx: 1, sectionKey: "display", iconName: "scale",
          keywords: "scale scaling layout dpi zoom size text ui interface font marime scalare" },
        { title: "Preferred Color Accuracy", subtitle: "System • Display & Graphics", pageIdx: 1, sectionKey: "display", iconName: "display",
          keywords: "preferred color accuracy efficiency tradeoff icc profile hdr gamut acuratete culori eficienta" },
        { title: "Night Light (Eye Comfort)", subtitle: "System • Display & Graphics", pageIdx: 1, sectionKey: "display", iconName: "night-light",
          keywords: "night light eye comfort blue light warm color temperature kelvin sleep lumina nocturna ochi" },
        { title: "Sound & Output Volume", subtitle: "System • Sound", pageIdx: 1, sectionKey: "sound", iconName: "audio-speakers",
          keywords: "sound audio volume speaker headphones output mute unmute test sunet volum difuzor casti" },
        { title: "Microphone & Input Sensitivity", subtitle: "System • Sound", pageIdx: 1, sectionKey: "sound", iconName: "mic",
          keywords: "microphone mic input voice recording sensitivity mute microfon voce" },
        { title: "Power Mode & Battery", subtitle: "System • Power & Storage", pageIdx: 1, sectionKey: "power", iconName: "power",
          keywords: "power battery energy saver balanced performance charge ac adapter consum baterie energie performanta" },
        { title: "Screen Auto-Lock, Display Off & Sleep Timeout", subtitle: "System • Power & Storage", pageIdx: 1, sectionKey: "power", iconName: "power",
          keywords: "sleep suspend standby lock screen off timeout inactivity idle auto lock somn blocare ecran" },
        { title: "Storage Sense & Disk Cache", subtitle: "System • Power & Storage", pageIdx: 1, sectionKey: "power", iconName: "storage",
          keywords: "storage disk drive space free used ssd clean temp cache clear stocare spatiu disc memorie cache" },
        { title: "About this PC (Device Specs)", subtitle: "System • About", pageIdx: 1, sectionKey: "about", iconName: "system",
          keywords: "about pc device specs specifications hardware cpu processor gpu graphics ram memory os kernel uptime hostname hwid user account specificatii sistem procesor" },

        // Bluetooth & devices (Page 2)
        { title: "Bluetooth & Wireless Devices", subtitle: "Bluetooth & devices", pageIdx: 2, sectionKey: "bluetooth", iconName: "bluetooth",
          keywords: "bluetooth wireless pair connect disconnect devices headphones speaker mouse keyboard dispozitive" },
        { title: "Printers & Scanners", subtitle: "Bluetooth & devices • Printers", pageIdx: 2, sectionKey: "printers", iconName: "printer",
          keywords: "printer printers print scanner cups queue lpstat default test page network usb ipp imprimanta imprimante tiparire scaner coada" },
        { title: "Print Queue & Active Jobs", subtitle: "Bluetooth & devices • Printers", pageIdx: 2, sectionKey: "printers", iconName: "printer",
          keywords: "print queue jobs cancel clear spooler cups document page coada imprimare joburi anulare" },
        { title: "Mouse & Cursor Speed", subtitle: "Bluetooth & devices • Mouse & Touchpad", pageIdx: 2, sectionKey: "mouse", iconName: "mouse",
          keywords: "mouse cursor pointer speed sensitivity left handed buttons swap viteza cursor" },
        { title: "Touchpad, Tap to Click & Natural Scrolling", subtitle: "Bluetooth & devices • Mouse & Touchpad", pageIdx: 2, sectionKey: "mouse", iconName: "mouse",
          keywords: "touchpad trackpad natural scrolling scroll tap click gesture" },

        // Network & internet (Page 3)
        { title: "Wi-Fi & Wireless Networks", subtitle: "Network & internet • Wi-Fi", pageIdx: 3, sectionKey: "wifi", iconName: "network",
          keywords: "wifi wi-fi wireless wlan network ssid password connect scan internet retea parola" },
        { title: "Network Status, Ethernet, IP & DNS", subtitle: "Network & internet • Connection", pageIdx: 3, sectionKey: "net-status", iconName: "network-connected",
          keywords: "network internet ethernet lan cable ipv4 ip address dns quad9 cloudflare dot connection status offline online" },

        // Apps (Page 5)
        { title: "Installed Apps & Updates (Flatpak)", subtitle: "Apps", pageIdx: 5, sectionKey: "apps", iconName: "apps",
          keywords: "apps applications programs software flatpak sandbox install uninstall remove update launch open aplicatii programe dezinstalare actualizari" },

        // Time & language (Page 6)
        { title: "Date, Time, Timezone & 24-Hour Clock", subtitle: "Time & language", pageIdx: 6, sectionKey: "datetime", iconName: "time",
          keywords: "time date clock 24 hour military timezone ntp sync calendar ceas ora data fus orar" },
        { title: "Region & System Language", subtitle: "Time & language • Region & Language", pageIdx: 6, sectionKey: "region", iconName: "time",
          keywords: "region regional format language display language locale english romana romanian deutsch francais espanol italiano currency date format metric limba regiune sistem" },
        { title: "Keyboard Layout & Input Language", subtitle: "Time & language • Keyboard", pageIdx: 6, sectionKey: "keyboard", iconName: "time",
          keywords: "keyboard layout language input typing english romana romanian us uk de fr es it alt shift tastatura limba" },

        // Privacy & security (Page 7)
        { title: "Security Posture & Lockdown Status", subtitle: "Privacy & security", pageIdx: 7, sectionKey: "posture", iconName: "security-high",
          keywords: "security privacy policy posture score lockdown status seal intact modified warning securitate" },
        { title: "Active Protection Layers (OSTree, SELinux, Kernel)", subtitle: "Privacy & security • Telemetry", pageIdx: 7, sectionKey: "telemetry", iconName: "security-high",
          keywords: "protection layers telemetry ostree cosign immutable selinux enforcing kernel lockdown tamper seal" },
        { title: "YARA Malware & Infostealer Scanner", subtitle: "Privacy & security • Scanner", pageIdx: 7, sectionKey: "scanner", iconName: "security-scan",
          keywords: "yara malware virus threat scanner scan downloads autostart infostealer antivirus protectie scanare" },
        { title: "Security Audit Findings", subtitle: "Privacy & security • Audit", pageIdx: 7, sectionKey: "audit", iconName: "security-high",
          keywords: "audit findings events alerts logs warnings security" },
        { title: "Isolated Terminal Sandbox", subtitle: "Privacy & security • CLI Sandbox", pageIdx: 7, sectionKey: "sandbox", iconName: "terminal",
          keywords: "terminal sandbox cli ubuntu bash apt container podman reset workspace folder developer isolated" },
        { title: "Emergency Technician Support Terminal", subtitle: "Privacy & security • Support", pageIdx: 7, sectionKey: "support", iconName: "terminal",
          keywords: "support session technician emergency terminal shell console unlock key konsole suport tehnic" },
        { title: "Safe Mode & System Recovery", subtitle: "Privacy & security • Recovery", pageIdx: 7, sectionKey: "safemode", iconName: "shield",
          keywords: "safe mode recovery diagnostic troubleshooting rollback snapshot gpu fallback wifi repair reset display" },

        // Accessibility (Page 8)
        { title: "Screen Magnifier & Zoom", subtitle: "Accessibility • Vision", pageIdx: 8, sectionKey: "acc-vision", iconName: "accessibility",
          keywords: "accessibility vision magnifier zoom enlarge screen meta plus lupa marire zoom accesibilitate" },
        { title: "Color Blindness & Vision Filters", subtitle: "Accessibility • Vision", pageIdx: 8, sectionKey: "acc-vision", iconName: "accessibility",
          keywords: "accessibility color blindness protanopia deuteranopia tritanopia monochrome filter daltonism culori" },
        { title: "High Contrast & Screen Invert", subtitle: "Accessibility • Vision", pageIdx: 8, sectionKey: "acc-vision", iconName: "accessibility",
          keywords: "accessibility high contrast invert colors dark screen vision inversare culori contrast" },
        { title: "Screen Reader (Orca)", subtitle: "Accessibility • Vision", pageIdx: 8, sectionKey: "acc-vision", iconName: "accessibility",
          keywords: "accessibility screen reader orca speech tts voice blind cititor ecran voce" },
        { title: "Large Pointer, Shake Cursor & Mouse Keys", subtitle: "Accessibility • Pointer", pageIdx: 8, sectionKey: "acc-cursor", iconName: "accessibility",
          keywords: "accessibility cursor size large pointer shake find track mouse keys numpad cursor marime mouse" },
        { title: "Sticky Keys, Slow Keys & Bounce Keys", subtitle: "Accessibility • Keyboard", pageIdx: 8, sectionKey: "acc-keyboard", iconName: "accessibility",
          keywords: "accessibility keyboard sticky keys slow keys bounce keys latch toggle caps lock beep taste lipicioase lente" },
        { title: "Visual Bell & Hearing Alerts", subtitle: "Accessibility • Hearing", pageIdx: 8, sectionKey: "acc-bell", iconName: "accessibility",
          keywords: "accessibility hearing visual bell flash screen system alert beep deaf sunet alerta vizuala auz" },

        // User Account (Page 9)
        { title: "Hardware, GPU Drivers & eGPU Dock", subtitle: "System • Graphics & Drivers", pageIdx: 1, sectionKey: "hardware", iconName: "system",
          keywords: "hardware gpu driver nvidia amd intel vulkan mesa gaming egpu khadas mind graphics undock eject mok secure boot prime dgpu" },
        { title: "User Profile, Name & Avatar", subtitle: "Account • Profile Settings", pageIdx: 9, sectionKey: "user-profile", iconName: "system",
          keywords: "user account profile avatar picture photo full name email cont utilizator profil poza nume" },
        { title: "Change Account Password & Lock Screen", subtitle: "Account • Security & Sign-in", pageIdx: 9, sectionKey: "user-password", iconName: "security-high",
          keywords: "password change password sign in lock screen logout log out parola schimbare parola blocare" }
    ]

    Timer {
        id: highlightResetTimer
        interval: 2200
        onTriggered: root.highlightedSection = ""
    }

    function refreshPageData(pageIdx) {
        if (!backend) return
        if (pageIdx === 0) {
            backend.refreshAudio()
            backend.refreshDisplay()
            backend.refreshNetwork()
            backend.refreshSecurity()
        } else if (pageIdx === 1) {
            backend.refreshDisplay()
            backend.refreshAudio()
            backend.refreshPower()
            backend.refreshSystemUpdate()
            backend.refreshHardware()
        } else if (pageIdx === 2) {
            backend.refreshBluetooth()
            backend.refreshPrinters()
        } else if (pageIdx === 3) {
            backend.refreshNetwork()
        } else if (pageIdx === 4) {
            backend.refreshPersonalization()
        } else if (pageIdx === 5) {
            backend.refreshApps()
        } else if (pageIdx === 6) {
            backend.refreshTime()
        } else if (pageIdx === 7) {
            backend.refreshSecurity()
        } else if (pageIdx === 8) {
            backend.refreshAccessibility()
        } else if (pageIdx === 9) {
            backend.refreshUserProfile()
        }
    }

    function scrollToSection(pageIdx, sectionKey) {
        if (!sectionKey) return
        const scrollViews = [homeScroll, systemScroll, btScroll, netScroll, personalizationScroll, appsScroll, timeScroll, securityScroll, accessibilityScroll, userScroll]
        const cardMap = {
            "os-update": cardOsUpdate,
            "display": cardDisplay,
            "sound": cardSound,
            "power": cardPower,
            "hardware": cardHardware,
            "about": cardAbout,
            "bluetooth": cardBluetooth,
            "printers": cardPrinters,
            "mouse": cardMouse,
            "net-status": cardNetStatus,
            "wifi": cardWifi,
            "themes": cardThemes,
            "wallpaper": cardWallpaper,
            "effects": cardEffects,
            "apps": cardApps,
            "datetime": cardDateTime,
            "region": cardRegion,
            "keyboard": cardKeyboard,
            "posture": cardPosture,
            "telemetry": cardTelemetry,
            "scanner": cardScanner,
            "audit": cardAudit,
            "sandbox": cardSandbox,
            "support": cardSupport,
            "acc-vision": cardAccVision,
            "acc-cursor": cardAccCursor,
            "acc-keyboard": cardAccKeyboard,
            "acc-bell": cardAccBell,
            "user-profile": cardUserProfile,
            "user-password": cardUserPassword,
            "user-session": cardUserSession
        }
        const sv = scrollViews[pageIdx]
        const card = cardMap[sectionKey]
        if (!sv || !card) return
        Qt.callLater(function() {
            if (!sv.contentItem) return
            const maxScroll = Math.max(0, sv.contentItem.contentHeight - sv.height)
            sv.contentItem.contentY = Math.max(0, Math.min(card.y - 24, maxScroll))
        })
    }

    function navigateToSearchResult(item, closeDropdown) {
        if (!item) return
        if (root.currentPage !== item.pageIdx) {
            root.currentPage = item.pageIdx
        }
        root.highlightedSection = item.sectionKey || ""
        highlightResetTimer.restart()
        root.scrollToSection(item.pageIdx, item.sectionKey)
        if (closeDropdown) {
            root.searchPopupOpen = false
            searchField.focus = false
        }
    }

    function updateSearch(queryText) {
        const q = queryText.toLowerCase().trim()
        root.searchQuery = q
        if (q === "") {
            root.searchResults = []
            root.searchSelectedIndex = 0
            root.searchPopupOpen = false
            return
        }

        const tokens = q.split(/\s+/).filter(function(t) { return t.length > 0 })
        const matches = []

        for (let i = 0; i < root.searchCatalog.length; i++) {
            const item = root.searchCatalog[i]
            const titleLower = item.title.toLowerCase()
            const subLower = item.subtitle.toLowerCase()
            const haystack = titleLower + " " + subLower + " " + item.keywords

            let allMatch = true
            for (let t = 0; t < tokens.length; t++) {
                if (!haystack.includes(tokens[t])) {
                    allMatch = false
                    break
                }
            }
            if (!allMatch) continue

            let score = 1
            if (titleLower.startsWith(q)) score = 4
            else if (titleLower.includes(q)) score = 3
            else if (subLower.includes(q)) score = 2
            matches.push({ item: item, score: score, idx: i })
        }

        matches.sort(function(a, b) {
            if (b.score !== a.score) return b.score - a.score
            return a.idx - b.idx
        })

        root.searchResults = matches.slice(0, 6).map(function(m) { return m.item })
        root.searchSelectedIndex = 0
        root.searchPopupOpen = true

        if (root.searchResults.length > 0) {
            root.navigateToSearchResult(root.searchResults[0], false)
        }
    }

    Component.onCompleted: {
        const pageMap = {
            "home": 0,
            "system": 1,
            "bluetooth": 2,
            "printers": 2,
            "network": 3,
            "personalization": 4,
            "apps": 5,
            "time": 6,
            "security": 7,
            "accessibility": 8,
            "users": 9
        }
        if (backend && pageMap[backend.initialPage] !== undefined) {
            root.currentPage = pageMap[backend.initialPage]
            if (backend.initialPage === "printers") {
                root.highlightedSection = "printers"
                highlightResetTimer.restart()
                root.scrollToSection(2, "printers")
            }
        }
    }

    // 0. Sourceless NCH Cyber High-Tech SVG Icon Component
    component CyberIcon : Item {
        property string iconName: ""
        width: 22
        height: 22
        Layout.preferredWidth: width
        Layout.preferredHeight: height

        Image {
            anchors.fill: parent
            source: parent.iconName !== "" ? ("qrc:/icons/" + parent.iconName + ".svg") : ""
            sourceSize: Qt.size(64, 64)
            fillMode: Image.PreserveAspectFit
            smooth: true
            mipmap: true
        }
    }

    // 1. Reusable Windows 11 Setting Card Component
    component SettingCard : Rectangle {
        default property alias cardContent: innerCol.data
        property string sectionKey: ""
        readonly property bool isHighlighted: sectionKey !== "" && root.highlightedSection === sectionKey
        Layout.fillWidth: true
        implicitHeight: innerCol.implicitHeight + 32
        color: isHighlighted ? root.bgCardHover : root.bgCard
        radius: 10
        border.color: isHighlighted ? root.brandHighlight : root.borderSubtle
        border.width: isHighlighted ? 2 : 1
        Behavior on color { ColorAnimation { duration: 240; easing.type: Easing.OutCubic } }
        Behavior on border.color { ColorAnimation { duration: 180 } }

        ColumnLayout {
            id: innerCol
            anchors.fill: parent
            anchors.margins: 16
            spacing: 12
        }
    }

    // 2. Reusable Action Button
    component ActionButton : Rectangle {
        id: btnRoot
        property string labelText: ""
        property bool primary: false
        property bool danger: false
        property bool enabledBtn: true
        signal triggered()

        implicitWidth: Math.max(110, btnLbl.implicitWidth + 28)
        implicitHeight: 34
        radius: 7
        opacity: enabledBtn ? 1.0 : 0.45
        scale: btnMouse.pressed ? 0.96 : (btnMouse.containsMouse && enabledBtn ? 1.025 : 1.0)
        Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: 150 } }
        color: {
            if (!enabledBtn) return Qt.rgba(0.2, 0.22, 0.3, 0.5)
            if (danger) return btnMouse.containsMouse ? "#FF647C" : root.statusRed
            if (primary) return btnMouse.containsMouse ? root.brandHighlightHover : root.brandHighlight
            return btnMouse.containsMouse
                ? (root.isLightTheme ? Qt.rgba(0.84, 0.88, 0.96, 0.96) : Qt.rgba(0.24, 0.27, 0.38, 0.92))
                : (root.isLightTheme ? Qt.rgba(0.90, 0.93, 0.98, 0.92) : Qt.rgba(0.19, 0.21, 0.30, 0.85))
        }
        border.color: (primary || danger) ? "transparent" : (btnMouse.containsMouse ? root.brandHighlight : root.borderSubtle)
        border.width: 1

        Label {
            id: btnLbl
            anchors.centerIn: parent
            text: btnRoot.labelText
            color: (btnRoot.primary || btnRoot.danger) ? "#FFFFFF" : root.textMain
            font.pixelSize: 13
            font.bold: btnRoot.primary || btnRoot.danger
        }

        MouseArea {
            id: btnMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: btnRoot.enabledBtn ? Qt.PointingHandCursor : Qt.ForbiddenCursor
            onClicked: {
                if (btnRoot.enabledBtn) btnRoot.triggered()
            }
        }
    }

    // 3. Reusable Toggle Pill (Windows 11 Switch)
    component WinSwitch : Rectangle {
        id: switchRoot
        property bool checkedState: false
        signal toggled(bool newValue)

        width: 46
        height: 24
        radius: 12
        color: checkedState ? root.brandHighlight : (root.isLightTheme ? Qt.rgba(0.68, 0.72, 0.80, 0.9) : Qt.rgba(0.25, 0.28, 0.38, 0.9))
        border.color: checkedState ? root.brandHighlightHover : (root.isLightTheme ? Qt.rgba(0, 0, 0, 0.16) : Qt.rgba(1, 1, 1, 0.2))
        border.width: 1

        Rectangle {
            width: 16
            height: 16
            radius: 8
            anchors.verticalCenter: parent.verticalCenter
            x: switchRoot.checkedState ? switchRoot.width - width - 4 : 4
            color: "#FFFFFF"
            Behavior on x { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: switchRoot.toggled(!switchRoot.checkedState)
        }
    }

    // 4. Reusable Windows 11 Slider (Styled with #6054F2 Brand Highlight)
    component WinSlider : Slider {
        id: sliderControl
        implicitWidth: 200
        implicitHeight: 26

        background: Rectangle {
            x: sliderControl.leftPadding
            y: sliderControl.topPadding + sliderControl.availableHeight / 2 - height / 2
            implicitWidth: 200
            implicitHeight: 6
            width: sliderControl.availableWidth
            height: implicitHeight
            radius: 3
            color: root.isLightTheme ? Qt.rgba(0.80, 0.84, 0.91, 0.95) : Qt.rgba(0.22, 0.25, 0.35, 0.95)

            Rectangle {
                width: sliderControl.visualPosition * parent.width
                height: parent.height
                color: root.brandHighlight
                radius: 3
            }
        }

        handle: Rectangle {
            x: sliderControl.leftPadding + sliderControl.visualPosition * (sliderControl.availableWidth - width)
            y: sliderControl.topPadding + sliderControl.availableHeight / 2 - height / 2
            implicitWidth: 18
            implicitHeight: 18
            radius: 9
            scale: sliderControl.pressed ? 1.18 : (sliderControl.hovered ? 1.08 : 1.0)
            Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutBack } }
            color: sliderControl.pressed ? root.brandHighlightHover : root.brandHighlight
            border.color: "#FFFFFF"
            border.width: 3
        }
    }

    // 5. Reusable Windows 11 ProgressBar (Styled with #6054F2 or Custom Color)
    component WinProgressBar : Item {
        id: progRoot
        property real percentValue: 0
        property color barColor: root.brandHighlight
        Layout.fillWidth: true
        implicitHeight: 8

        Rectangle {
            anchors.fill: parent
            radius: 4
            color: root.isLightTheme ? Qt.rgba(0.82, 0.85, 0.92, 0.95) : Qt.rgba(0.22, 0.25, 0.35, 0.95)

            Rectangle {
                width: Math.max(6, Math.min(1.0, progRoot.percentValue / 100.0) * parent.width)
                height: parent.height
                radius: 4
                color: progRoot.barColor
                Behavior on width { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            }
        }
    }

    // 6. Reusable Windows 11 Dropdown List (ComboBox)
    component WinComboBox : ComboBox {
        id: comboControl
        implicitWidth: 210
        implicitHeight: 36

        delegate: ItemDelegate {
            id: itemDlgt
            required property var model
            required property int index
            width: comboControl.width
            height: 34
            highlighted: comboControl.highlightedIndex === index

            contentItem: Label {
                text: itemDlgt.model[comboControl.textRole] !== undefined ? itemDlgt.model[comboControl.textRole] : itemDlgt.modelData
                color: itemDlgt.highlighted ? "#FFFFFF" : root.textMain
                font.pixelSize: 13
                font.bold: comboControl.currentIndex === itemDlgt.index
                verticalAlignment: Text.AlignVCenter
                leftPadding: 10
            }

            background: Rectangle {
                radius: 6
                color: itemDlgt.highlighted ? root.brandHighlight : (comboControl.currentIndex === itemDlgt.index ? Qt.rgba(root.brandHighlight.r, root.brandHighlight.g, root.brandHighlight.b, 0.22) : "transparent")
            }
        }

        indicator: Canvas {
            id: canvas
            x: comboControl.width - width - 12
            y: comboControl.topPadding + (comboControl.availableHeight - height) / 2
            width: 10
            height: 6
            contextType: "2d"

            onPaint: {
                context.reset();
                context.moveTo(0, 0);
                context.lineTo(width, 0);
                context.lineTo(width / 2, height);
                context.closePath();
                context.fillStyle = root.textMain.toString();
                context.fill();
            }

            Connections {
                target: root
                function onIsLightThemeChanged() { canvas.requestPaint() }
                function onActiveThemeIdChanged() { canvas.requestPaint() }
            }
        }

        contentItem: Label {
            leftPadding: 12
            rightPadding: comboControl.indicator.width + 18
            text: comboControl.displayText
            font.pixelSize: 13
            font.bold: true
            color: root.textMain
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }

        background: Rectangle {
            implicitWidth: 210
            implicitHeight: 36
            color: comboControl.down || comboControl.popup.visible ? (root.isLightTheme ? Qt.rgba(0.90, 0.92, 0.97, 0.98) : Qt.rgba(0.18, 0.20, 0.29, 0.98)) : root.bgInput
            border.color: comboControl.popup.visible || comboControl. hovered ? root.brandHighlight : root.borderSubtle
            border.width: 1
            radius: 6
        }

        popup: Popup {
            y: comboControl.height + 4
            width: comboControl.width
            implicitHeight: Math.min(280, contentItem.implicitHeight + 12)
            padding: 6

            contentItem: ListView {
                clip: true
                implicitHeight: contentHeight
                model: comboControl.popup.visible ? comboControl.delegateModel : null
                currentIndex: comboControl.highlightedIndex
                ScrollIndicator.vertical: ScrollIndicator { }
            }

            background: Rectangle {
                color: root.bgPopup
                border.color: root.brandHighlight
                border.width: 1
                radius: 8
            }
        }
    }

    // Main Translucent Window Container
    Rectangle {
        anchors.fill: parent
        color: root.bgWindow
        radius: root.windowRadius
        clip: true
        Behavior on color { ColorAnimation { duration: 240; easing.type: Easing.OutCubic } }

        RowLayout {
            anchors.fill: parent
            spacing: 0

            // =================================================================
            // LEFT SIDEBAR (Windows 11 Navigation Pane)
            // =================================================================
            Item {
                id: sidebarItem
                Layout.preferredWidth: 280
                Layout.fillHeight: true
                clip: true

                // Rounded left corners (top-left & bottom-left = 18px) while keeping the right separator straight
                Rectangle {
                    x: 0
                    y: 0
                    width: parent.width + root.windowRadius
                    height: parent.height
                    radius: root.windowRadius
                    color: root.bgSidebar
                    Behavior on color { ColorAnimation { duration: 240; easing.type: Easing.OutCubic } }
                }

                Rectangle {
                    width: 1
                    height: parent.height
                    anchors.right: parent.right
                    color: root.borderSubtle
                }

                ColumnLayout {
                    id: sidebarCol
                    anchors.fill: parent
                    anchors.leftMargin: 18
                    anchors.rightMargin: 18
                    anchors.topMargin: 12
                    anchors.bottomMargin: 18
                    spacing: 10

                    // Integrated Window Title Row (Draggable)
                    Item {
                        Layout.fillWidth: true
                        height: 24

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 6
                            spacing: 8

                            CyberIcon {
                                iconName: "sourceless-control-center"
                                width: 18
                                height: 18
                            }

                            Label {
                                Layout.fillWidth: true
                                text: "SourceLess Control Center"
                                color: root.textMuted
                                font.pixelSize: 12
                                font.bold: true
                                elide: Text.ElideRight
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton
                            onPressed: root.startSystemMove()
                            onDoubleClicked: {
                                if (root.visibility === Window.Maximized) root.showNormal()
                                else root.showMaximized()
                            }
                        }
                    }

                    // 1. Dynamic User Profile Card with Real Profile Photo
                    Rectangle {
                        Layout.fillWidth: true
                        height: 68
                        radius: 10
                        color: root.currentPage === 9 ? Qt.rgba(root.brandHighlight.r, root.brandHighlight.g, root.brandHighlight.b, 0.22) : (profileMouse.containsMouse ? root.bgCardHover : "transparent")
                        border.color: root.currentPage === 9 ? root.brandHighlight : "transparent"
                        border.width: root.currentPage === 9 ? 1 : 0

                        Rectangle {
                            visible: root.currentPage === 9
                            width: 4
                            height: 24
                            radius: 2
                            anchors.left: parent.left
                            anchors.leftMargin: 4
                            anchors.verticalCenter: parent.verticalCenter
                            color: root.brandHighlight
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 10
                            spacing: 12

                            // Real User Avatar (Matches Start Menu & Account Page)
                            Item {
                                width: 48
                                height: 48

                                KirigamiComponents.Avatar {
                                    id: sidebarAvatar
                                    anchors.fill: parent
                                    source: (backend && backend.userAvatar !== "") ? backend.userAvatar : kuser.faceIconUrl
                                    name: (backend && backend.userFullName !== "") ? backend.userFullName : kuser.fullName
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                Label {
                                    Layout.fillWidth: true
                                    text: (backend && backend.userFullName !== "") ? backend.userFullName : ((kuser.fullName && kuser.fullName !== "") ? kuser.fullName : "User")
                                    color: root.textMain
                                    font.pixelSize: 15
                                    font.bold: true
                                    elide: Text.ElideRight
                                }

                                Label {
                                    Layout.fillWidth: true
                                    text: backend ? (backend.userName + "@" + backend.hostname) : "@sourceless"
                                    color: root.textMuted
                                    font.pixelSize: 12
                                    elide: Text.ElideRight
                                }
                            }
                        }

                        MouseArea {
                            id: profileMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.currentPage = 9
                        }
                    }

                    // 2. Windows 11 Search Box
                    Rectangle {
                        id: searchBox
                        Layout.fillWidth: true
                        height: 36
                        radius: 8
                        color: root.bgInput
                        border.color: searchField.activeFocus ? root.brandHighlight : root.borderSubtle
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 8
                            spacing: 8

                            CyberIcon {
                                iconName: "search"
                                width: 16
                                height: 16
                            }

                            TextField {
                                id: searchField
                                Layout.fillWidth: true
                                placeholderText: "Find a setting..."
                                placeholderTextColor: root.textMuted
                                color: root.textMain
                                font.pixelSize: 13
                                background: Item {}
                                onTextChanged: root.updateSearch(text)
                                onActiveFocusChanged: {
                                    if (activeFocus && text.trim().length > 0) {
                                        root.searchPopupOpen = true
                                    } else if (!activeFocus && !root.searchPopupHovered) {
                                        root.searchPopupOpen = false
                                    }
                                }
                                Keys.onDownPressed: {
                                    if (root.searchResults.length > 0) {
                                        root.searchPopupOpen = true
                                        root.searchSelectedIndex = (root.searchSelectedIndex + 1) % root.searchResults.length
                                        root.navigateToSearchResult(root.searchResults[root.searchSelectedIndex], false)
                                    }
                                }
                                Keys.onUpPressed: {
                                    if (root.searchResults.length > 0) {
                                        root.searchPopupOpen = true
                                        root.searchSelectedIndex = (root.searchSelectedIndex - 1 + root.searchResults.length) % root.searchResults.length
                                        root.navigateToSearchResult(root.searchResults[root.searchSelectedIndex], false)
                                    }
                                }
                                Keys.onEscapePressed: {
                                    root.searchPopupOpen = false
                                    focus = false
                                }
                                onAccepted: {
                                    if (root.searchResults.length > 0) {
                                        const idx = Math.min(root.searchSelectedIndex, root.searchResults.length - 1)
                                        root.navigateToSearchResult(root.searchResults[idx], true)
                                    }
                                }
                            }

                            Rectangle {
                                visible: searchField.text.length > 0
                                width: 22
                                height: 22
                                radius: 11
                                color: clearSearchMouse.containsMouse ? (root.isLightTheme ? Qt.rgba(0, 0, 0, 0.08) : Qt.rgba(1, 1, 1, 0.12)) : "transparent"

                                Label {
                                    anchors.centerIn: parent
                                    text: "✕"
                                    color: root.textMuted
                                    font.pixelSize: 11
                                }

                                MouseArea {
                                    id: clearSearchMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        searchField.text = ""
                                        root.searchPopupOpen = false
                                        root.highlightedSection = ""
                                    }
                                }
                            }
                        }
                    }

                    // 3. Navigation Categories (Windows 11 Structure)
                    Repeater {
                        model: [
                            { title: "Home", iconName: "home", pageIdx: 0 },
                            { title: "System", iconName: "system", pageIdx: 1 },
                            { title: "Bluetooth & devices", iconName: "bluetooth", pageIdx: 2 },
                            { title: "Network & internet", iconName: "network", pageIdx: 3 },
                            { title: "Personalization", iconName: "personalization", pageIdx: 4 },
                            { title: "Apps", iconName: "apps", pageIdx: 5 },
                            { title: "Time & language", iconName: "time", pageIdx: 6 },
                            { title: "Accessibility", iconName: "accessibility", pageIdx: 8 },
                            { title: "Privacy & security", iconName: "security-high", pageIdx: 7 }
                        ]

                        delegate: Rectangle {
                            id: navItem
                            required property var modelData
                            readonly property bool isSelected: root.currentPage === modelData.pageIdx

                            Layout.fillWidth: true
                            height: 40
                            radius: 8
                            color: isSelected
                                ? Qt.rgba(root.brandHighlight.r, root.brandHighlight.g, root.brandHighlight.b, root.isLightTheme ? 0.16 : 0.24)
                                : (navMouse.containsMouse ? Qt.rgba(root.brandHighlight.r, root.brandHighlight.g, root.brandHighlight.b, 0.08) : "transparent")
                            Behavior on color { ColorAnimation { duration: 150 } }

                            // Animated Left Accent Bar
                            Rectangle {
                                width: 4
                                height: navItem.isSelected ? 20 : 0
                                opacity: navItem.isSelected ? 1.0 : 0.0
                                radius: 2
                                anchors.left: parent.left
                                anchors.leftMargin: 4
                                anchors.verticalCenter: parent.verticalCenter
                                color: root.brandHighlight
                                Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
                                Behavior on opacity { NumberAnimation { duration: 150 } }
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: (navMouse.containsMouse && !navItem.isSelected) ? 20 : 16
                                anchors.rightMargin: 12
                                spacing: 12
                                Behavior on anchors.leftMargin { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

                                CyberIcon {
                                    iconName: navItem.modelData.iconName
                                    width: 22
                                    height: 22
                                }

                                Label {
                                    Layout.fillWidth: true
                                    text: navItem.modelData.title
                                    color: navItem.isSelected ? (root.isLightTheme ? root.brandHighlight : "#FFFFFF") : root.textMain
                                    font.pixelSize: 14
                                    font.bold: navItem.isSelected
                                }

                                // Red Warning Badge on Privacy & Security if system is Modified
                                Rectangle {
                                    visible: navItem.modelData.pageIdx === 7 && backend && !backend.overallSecurityOk
                                    width: 8
                                    height: 8
                                    radius: 4
                                    color: root.statusRed
                                }
                            }

                            MouseArea {
                                id: navMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.currentPage = navItem.modelData.pageIdx
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }

                    // Footer Status Pill (Turns RED if Modified/Negative, GREEN if Intact)
                    Rectangle {
                        readonly property bool secOk: backend ? backend.overallSecurityOk : true
                        Layout.fillWidth: true
                        height: 38
                        radius: 8
                        color: secOk ? Qt.rgba(0.16, 0.76, 0.63, 0.12) : Qt.rgba(0.95, 0.33, 0.43, 0.16)
                        border.color: secOk ? Qt.rgba(0.16, 0.76, 0.63, 0.35) : Qt.rgba(0.95, 0.33, 0.43, 0.45)
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 8

                            Rectangle {
                                width: 8
                                height: 8
                                radius: 4
                                color: (backend && !backend.overallSecurityOk) ? root.statusRed : root.statusGreen
                            }

                            Label {
                                Layout.fillWidth: true
                                text: {
                                    if (backend && backend.statusMessage !== "") return backend.statusMessage
                                    if (backend && !backend.overallSecurityOk) return "Status: " + backend.systemIntegrity
                                    return "SourceLess Lockdown Active"
                                }
                                color: (backend && !backend.overallSecurityOk) ? root.statusRed : root.textMain
                                font.pixelSize: 12
                                font.bold: backend ? !backend.overallSecurityOk : false
                                elide: Text.ElideRight
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.currentPage = 7
                        }
                    }
                }

                // Floating Search Results Dropdown Overlay
                Rectangle {
                    id: searchDropdown
                    visible: root.searchPopupOpen && root.searchQuery.length > 0
                    z: 100
                    x: sidebarCol.anchors.leftMargin
                    y: sidebarCol.y + searchBox.y + searchBox.height + 6
                    width: searchBox.width
                    height: dropdownCol.implicitHeight + 12
                    radius: 10
                    color: root.bgPopup
                    border.color: root.brandHighlight
                    border.width: 1

                    HoverHandler {
                        id: dropdownHover
                        onHoveredChanged: root.searchPopupHovered = hovered
                    }

                    ColumnLayout {
                        id: dropdownCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 6
                        spacing: 3

                        Label {
                            visible: root.searchResults.length === 0
                            Layout.fillWidth: true
                            padding: 8
                            text: "No matching settings found"
                            color: root.textMuted
                            font.pixelSize: 12
                            horizontalAlignment: Text.AlignHCenter
                        }

                        Repeater {
                            model: root.searchResults
                            delegate: Rectangle {
                                id: resRow
                                required property var modelData
                                required property int index
                                readonly property bool isRowActive: root.searchSelectedIndex === index || resMouse.containsMouse

                                Layout.fillWidth: true
                                height: 46
                                radius: 7
                                color: isRowActive ? Qt.rgba(root.brandHighlight.r, root.brandHighlight.g, root.brandHighlight.b, 0.24) : "transparent"

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    spacing: 10

                                    CyberIcon {
                                        iconName: resRow.modelData.iconName
                                        width: 18
                                        height: 18
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 1

                                        Label {
                                            Layout.fillWidth: true
                                            text: resRow.modelData.title
                                            color: (resRow.isRowActive && !root.isLightTheme) ? "#FFFFFF" : root.textMain
                                            font.pixelSize: 12
                                            font.bold: true
                                            elide: Text.ElideRight
                                        }

                                        Label {
                                            Layout.fillWidth: true
                                            text: resRow.modelData.subtitle
                                            color: root.textMuted
                                            font.pixelSize: 11
                                            elide: Text.ElideRight
                                        }
                                    }
                                }

                                MouseArea {
                                    id: resMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: root.searchSelectedIndex = resRow.index
                                    onClicked: {
                                        root.searchSelectedIndex = resRow.index
                                        root.searchPopupHovered = false
                                        root.navigateToSearchResult(resRow.modelData, true)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // =================================================================
            // RIGHT CONTENT AREA (Integrated Titlebar + Scrollable Pages)
            // =================================================================
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                // Seamless Integrated Top Bar (Drag Area + Window Controls)
                Item {
                    Layout.fillWidth: true
                    height: 38

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton
                        onPressed: root.startSystemMove()
                        onDoubleClicked: {
                            if (root.visibility === Window.Maximized) root.showNormal()
                            else root.showMaximized()
                        }
                    }

                    RowLayout {
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.rightMargin: 10
                        anchors.topMargin: 8
                        spacing: 6

                        // Minimize Button
                        Rectangle {
                            width: 34
                            height: 26
                            radius: 7
                            color: minMouse.containsMouse ? (root.isLightTheme ? Qt.rgba(0, 0, 0, 0.08) : Qt.rgba(1, 1, 1, 0.09)) : "transparent"

                            Label {
                                anchors.centerIn: parent
                                text: "─"
                                color: root.textMain
                                font.pixelSize: 12
                                font.bold: true
                            }

                            MouseArea {
                                id: minMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.showMinimized()
                            }
                        }

                        // Maximize / Restore Button
                        Rectangle {
                            width: 34
                            height: 26
                            radius: 7
                            color: maxMouse.containsMouse ? (root.isLightTheme ? Qt.rgba(0, 0, 0, 0.08) : Qt.rgba(1, 1, 1, 0.09)) : "transparent"

                            Rectangle {
                                anchors.centerIn: parent
                                width: 10
                                height: 10
                                radius: 2
                                color: "transparent"
                                border.color: root.textMain
                                border.width: 1
                            }

                            MouseArea {
                                id: maxMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (root.visibility === Window.Maximized) root.showNormal()
                                    else root.showMaximized()
                                }
                            }
                        }

                        // Close Button (Red Hover like Windows 11)
                        Rectangle {
                            width: 34
                            height: 26
                            radius: 7
                            color: closeMouse.containsMouse ? root.statusRed : "transparent"

                            Label {
                                anchors.centerIn: parent
                                text: "✕"
                                color: closeMouse.containsMouse ? "#FFFFFF" : root.textMain
                                font.pixelSize: 13
                            }

                            MouseArea {
                                id: closeMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.close()
                            }
                        }
                    }
                }

                Item {
                    id: pageStage
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true

                    // Subtle breathing ambient aurora aura reflecting active theme
                    Rectangle {
                        width: 440
                        height: 440
                        radius: 220
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.rightMargin: -120
                        anchors.topMargin: -140
                        color: root.brandHighlight
                        opacity: 0.10
                        SequentialAnimation on opacity {
                            loops: Animation.Infinite
                            NumberAnimation { from: 0.07; to: 0.15; duration: 3600; easing.type: Easing.InOutSine }
                            NumberAnimation { from: 0.15; to: 0.07; duration: 3600; easing.type: Easing.InOutSine }
                        }
                        SequentialAnimation on scale {
                            loops: Animation.Infinite
                            NumberAnimation { from: 0.92; to: 1.08; duration: 4200; easing.type: Easing.InOutSine }
                            NumberAnimation { from: 1.08; to: 0.92; duration: 4200; easing.type: Easing.InOutSine }
                        }
                    }

                    ParallelAnimation {
                        id: pageEnterAnim
                        NumberAnimation { target: pageStack; property: "opacity"; from: 0.28; to: 1.0; duration: 190; easing.type: Easing.OutCubic }
                        NumberAnimation { target: pageSlide; property: "y"; from: 14; to: 0; duration: 220; easing.type: Easing.OutCubic }
                    }

                    StackLayout {
                        id: pageStack
                        anchors.fill: parent
                        currentIndex: root.currentPage
                        transform: Translate { id: pageSlide; y: 0 }

                    // -------------------------------------------------------------
                    // PAGE 0: HOME (Windows 11 Hero Overview + Quick Settings)
                    // -------------------------------------------------------------
                    ScrollView {
                        id: homeScroll
                        clip: true
                        contentWidth: availableWidth

                        ColumnLayout {
                            width: parent.width - 64
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 18

                            Item { height: 2 }

                        Label {
                            text: "Home"
                            color: root.textMain
                            font.pixelSize: 28
                            font.bold: true
                        }

                        // Hero Device Banner (Windows 11 Top Overview)
                        SettingCard {
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 20

                                Rectangle {
                                    width: 64
                                    height: 64
                                    radius: 14
                                    color: Qt.rgba(root.brandHighlight.r, root.brandHighlight.g, root.brandHighlight.b, 0.18)
                                    border.color: root.brandHighlight
                                    border.width: 1

                                    CyberIcon {
                                        anchors.centerIn: parent
                                        iconName: "system"
                                        width: 38
                                        height: 38
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 4

                                    Label {
                                        text: backend ? backend.hostname : "sourceless-node"
                                        color: root.textMain
                                        font.pixelSize: 20
                                        font.bold: true
                                    }

                                    Label {
                                        text: backend ? (backend.osName + "  •  " + backend.cpuModel) : "SourceLess OS"
                                        color: root.textMuted
                                        font.pixelSize: 13
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }

                                    Flow {
                                        Layout.fillWidth: true
                                        spacing: 16
                                        Label {
                                            text: backend && backend.networkConnected ? ("● " + backend.connectionType + ": " + backend.activeNetworkName) : "● Network: Offline"
                                            color: backend && backend.networkConnected ? root.statusGreen : root.statusRed
                                            font.pixelSize: 13
                                            font.bold: true
                                        }
                                        Label {
                                            width: Math.min(implicitWidth, parent.width)
                                            text: (backend && !backend.overallSecurityOk) ? ("● System: " + backend.systemIntegrity) : "● Shield: Protected"
                                            color: (backend && !backend.overallSecurityOk) ? root.statusRed : root.statusGreen
                                            font.pixelSize: 13
                                            font.bold: true
                                            wrapMode: Text.WordWrap
                                        }
                                    }
                                }

                                ActionButton {
                                    labelText: "Device specs"
                                    onTriggered: root.currentPage = 1
                                }
                            }
                        }

                        // Quick Settings Grid
                        Label {
                            text: "Quick settings"
                            color: root.textMain
                            font.pixelSize: 16
                            font.bold: true
                        }

                        SettingCard {
                            // Volume Quick Slider
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 14

                                CyberIcon {
                                    iconName: backend && backend.muted ? "audio-muted" : "audio-high"
                                    width: 22; height: 22
                                }
                                Label {
                                    text: "Sound Volume"
                                    color: root.textMain
                                    font.pixelSize: 14
                                    Layout.preferredWidth: 140
                                }
                                WinSlider {
                                    Layout.fillWidth: true
                                    from: 0; to: 100
                                    value: backend ? backend.volume : 70
                                    onMoved: backend.setVolume(Math.round(value))
                                }
                                Label {
                                    text: (backend ? backend.volume : 70) + "%"
                                    color: root.textMuted
                                    font.pixelSize: 13
                                    Layout.preferredWidth: 42
                                    horizontalAlignment: Text.AlignRight
                                }
                                ActionButton {
                                    labelText: backend && backend.muted ? "Unmute" : "Mute"
                                    onTriggered: backend.toggleMute()
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: root.borderSubtle }

                            // Display Brightness Quick Slider
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 14

                                CyberIcon {
                                    iconName: "display"
                                    width: 22; height: 22
                                }
                                Label {
                                    text: "Display Brightness"
                                    color: root.textMain
                                    font.pixelSize: 14
                                    Layout.preferredWidth: 140
                                }
                                WinSlider {
                                    Layout.fillWidth: true
                                    from: 5; to: 100; stepSize: 1
                                    value: backend ? backend.brightness : 100
                                    onMoved: backend.setBrightness(Math.round(value))
                                }
                                Label {
                                    text: (backend ? backend.brightness : 100) + "%"
                                    color: root.textMuted
                                    font.pixelSize: 13
                                    Layout.preferredWidth: 42
                                    horizontalAlignment: Text.AlignRight
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: root.borderSubtle }

                            // Quick Toggles Row
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 24

                                RowLayout {
                                    spacing: 10
                                    Label { text: "Wi-Fi"; color: root.textMain; font.pixelSize: 14 }
                                    WinSwitch {
                                        checkedState: backend ? backend.wifiEnabled : true
                                        onToggled: function(val) { backend.setWifiEnabled(val) }
                                    }
                                }

                                RowLayout {
                                    spacing: 10
                                    Label { text: "Bluetooth"; color: root.textMain; font.pixelSize: 14 }
                                    WinSwitch {
                                        checkedState: backend ? backend.bluetoothEnabled : false
                                        onToggled: function(val) { backend.setBluetoothEnabled(val) }
                                    }
                                }

                                RowLayout {
                                    spacing: 10
                                    Label { text: "Night Light"; color: root.textMain; font.pixelSize: 14 }
                                    WinSwitch {
                                        checkedState: backend ? backend.nightLightEnabled : false
                                        onToggled: function(val) { backend.setNightLight(val, backend.nightLightTemp) }
                                    }
                                }

                                Item { Layout.fillWidth: true }
                            }
                        }

                        // Recommended Shortcuts (Buttons Aligned Flush Right!)
                        Label {
                            text: "Recommended settings"
                            color: root.textMain
                            font.pixelSize: 16
                            font.bold: true
                        }

                        SettingCard {
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 14
                                CyberIcon { iconName: "display"; width: 24; height: 24 }
                                ColumnLayout {
                                    spacing: 2
                                    Label { text: "Display resolution & scaling"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { text: backend ? (backend.displayName + " • " + backend.currentResolution + " (" + backend.displayScale + "%)") : ""; color: root.textMuted; font.pixelSize: 12 }
                                }
                                Item { Layout.fillWidth: true }
                                ActionButton { labelText: "Configure"; onTriggered: root.currentPage = 1 }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: root.borderSubtle }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 14
                                CyberIcon { iconName: "network"; width: 24; height: 24 }
                                ColumnLayout {
                                    spacing: 2
                                    Label { text: "Wi-Fi & Network connections"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { text: backend ? ("IP: " + backend.ipAddress + " • " + backend.dnsStatus) : ""; color: root.textMuted; font.pixelSize: 12 }
                                }
                                Item { Layout.fillWidth: true }
                                ActionButton { labelText: "Manage"; onTriggered: { root.currentPage = 3; backend.scanWifi() } }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: root.borderSubtle }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 14
                                CyberIcon { iconName: "personalization"; width: 24; height: 24 }
                                ColumnLayout {
                                    spacing: 2
                                    Label { text: "Personalize SourceLess"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { text: "Switch curated system themes and dark wallpapers"; color: root.textMuted; font.pixelSize: 12 }
                                }
                                Item { Layout.fillWidth: true }
                                ActionButton { labelText: "Personalize"; onTriggered: root.currentPage = 4 }
                            }
                        }

                        // System Resources Overview Card
                        SettingCard {
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 24

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 8
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Label { text: "System Storage"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                        Item { Layout.fillWidth: true }
                                        Label { text: backend ? (backend.diskUsedText + " / " + backend.diskTotalText + " (" + backend.diskFreeText + " free)") : ""; color: root.textMuted; font.pixelSize: 12 }
                                    }
                                    WinProgressBar {
                                        percentValue: backend ? backend.diskPercent : 20
                                        barColor: (backend && backend.diskPercent >= 88) ? root.statusRed : ((backend && backend.diskPercent >= 75) ? root.statusAmber : root.brandHighlight)
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 8
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Label { text: "Memory (RAM)"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                        Item { Layout.fillWidth: true }
                                        Label { text: backend ? (backend.ramUsedText + " / " + backend.ramTotalText + " (" + backend.ramPercent + "%)") : ""; color: root.textMuted; font.pixelSize: 12 }
                                    }
                                    WinProgressBar {
                                        percentValue: backend ? backend.ramPercent : 30
                                        barColor: (backend && backend.ramPercent >= 88) ? root.statusRed : ((backend && backend.ramPercent >= 75) ? root.statusAmber : root.brandHighlight)
                                    }
                                }
                            }
                        }

                        Item { height: 24 }
                    }
                }

                // -------------------------------------------------------------
                // PAGE 1: SYSTEM (Display Dropdowns, Sound, Power, Storage, About)
                // -------------------------------------------------------------
                ScrollView {
                    id: systemScroll
                    clip: true
                    contentWidth: availableWidth

                    ColumnLayout {
                        width: parent.width - 64
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 18

                        Item { height: 12 }

                        Label {
                            text: "System"
                            color: root.textMain
                            font.pixelSize: 28
                            font.bold: true
                        }

                        // SOURCELESS OS UPDATE (Windows-Update-style Staging & Mandatory Apply)
                        Label { text: "SourceLess OS Update"; color: root.textMain; font.pixelSize: 16; font.bold: true }

                        SettingCard {
                            id: cardOsUpdate
                            sectionKey: "os-update"

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 14

                                Rectangle {
                                    width: 44
                                    height: 44
                                    radius: 10
                                    color: backend && backend.updatePendingRestart
                                        ? Qt.rgba(0.96, 0.65, 0.14, 0.18)
                                        : (backend && backend.updateStatus === "error"
                                            ? Qt.rgba(0.95, 0.33, 0.43, 0.18)
                                            : Qt.rgba(0.16, 0.76, 0.63, 0.18))
                                    border.color: backend && backend.updatePendingRestart
                                        ? root.statusAmber
                                        : (backend && backend.updateStatus === "error" ? root.statusRed : root.statusGreen)
                                    border.width: 1

                                    CyberIcon {
                                        anchors.centerIn: parent
                                        iconName: "system"
                                        width: 24
                                        height: 24
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 3

                                    Label {
                                        text: backend ? backend.updateHeadline : "You're up to date"
                                        color: root.textMain
                                        font.pixelSize: 15
                                        font.bold: true
                                        wrapMode: Text.WordWrap
                                        Layout.fillWidth: true
                                    }

                                    Label {
                                        text: backend ? (backend.updateDetail + "  •  Build " + backend.osBuildVersion) : ""
                                        color: root.textMuted
                                        font.pixelSize: 12
                                        wrapMode: Text.WordWrap
                                        Layout.fillWidth: true
                                    }
                                }

                                ActionButton {
                                    labelText: backend && backend.updateBusy ? "Checking..." : "Check for updates"
                                    enabledBtn: backend ? !backend.updateBusy : true
                                    primary: !(backend && backend.updatePendingRestart)
                                    onTriggered: if (backend) backend.checkForOsUpdates()
                                }

                                ActionButton {
                                    visible: backend ? backend.updatePendingRestart : false
                                    labelText: "Restart Now"
                                    primary: true
                                    onTriggered: if (backend) backend.rebootForUpdate()
                                }
                            }

                            WinProgressBar {
                                visible: backend ? backend.updateBusy : false
                                percentValue: backend ? backend.updateProgress : 0
                            }

                            Rectangle {
                                visible: backend ? backend.updatePendingRestart : false
                                Layout.fillWidth: true
                                implicitHeight: pendingWarnLbl.implicitHeight + 16
                                radius: 8
                                color: Qt.rgba(0.96, 0.65, 0.14, 0.14)
                                border.color: root.statusAmber
                                border.width: 1

                                Label {
                                    id: pendingWarnLbl
                                    anchors.fill: parent
                                    anchors.margins: 8
                                    text: "Update is staged and verified. It will install automatically on next restart or shutdown."
                                    color: root.textMain
                                    font.pixelSize: 12
                                    font.bold: true
                                    wrapMode: Text.WordWrap
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: root.borderSubtle }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 14

                                ColumnLayout {
                                    spacing: 2
                                    Label { text: "Release Channel"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { text: "Clients receive Stable updates after test validation; Testing receives pre-release builds"; color: root.textMuted; font.pixelSize: 12 }
                                }
                                Item { Layout.fillWidth: true }
                                WinComboBox {
                                    id: updateChannelCombo
                                    implicitWidth: 270
                                    readonly property var channelValues: ["stable", "testing"]
                                    model: ["Stable Channel (Approved Releases)", "Testing Channel (Pre-Release Validation)"]
                                    currentIndex: (backend && backend.updateChannel === "testing") ? 1 : 0
                                    onActivated: function(index) {
                                        if (backend && channelValues[index] !== undefined) {
                                            backend.setUpdateChannel(channelValues[index])
                                        }
                                    }
                                }
                            }
                        }

                        // DISPLAY SECTION (Now with Windows 11 Dropdown Lists!)
                        Label { text: "Display & Graphics"; color: root.textMain; font.pixelSize: 16; font.bold: true }

                        SettingCard {
                            id: cardDisplay
                            sectionKey: "display"
                            // Row 1: Display Brightness
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 14
                                CyberIcon { iconName: "display"; width: 24; height: 24 }
                                ColumnLayout {
                                    spacing: 2
                                    Label { text: "Display brightness"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { text: backend ? ("Adjust screen luminance (" + backend.brightness + "%)") : "Adjust screen luminance"; color: root.textMuted; font.pixelSize: 12 }
                                }
                                Item { Layout.fillWidth: true }
                                WinSlider {
                                    from: 5; to: 100; stepSize: 1
                                    value: backend ? backend.brightness : 100
                                    Layout.preferredWidth: 210
                                    onMoved: backend.setBrightness(Math.round(value))
                                }
                                Label {
                                    text: (backend ? backend.brightness : 100) + "%"
                                    color: root.textMain
                                    font.pixelSize: 13
                                    Layout.preferredWidth: 44
                                    horizontalAlignment: Text.AlignRight
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: root.borderSubtle }

                            // Row 2: Display Resolution Dropdown
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 14
                                CyberIcon { iconName: "display"; width: 24; height: 24 }
                                ColumnLayout {
                                    spacing: 2
                                    Label { text: "Display resolution"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { text: backend ? ("Active monitor: " + backend.displayName + " (" + backend.currentResolution + ")") : ""; color: root.textMuted; font.pixelSize: 12 }
                                }
                                Item { Layout.fillWidth: true }
                                WinComboBox {
                                    id: resCombo
                                    model: backend ? backend.availableResolutions : []
                                    currentIndex: {
                                        if (!backend || !backend.availableResolutions) return 0
                                        const idx = backend.availableResolutions.indexOf(backend.currentResolution)
                                        return idx >= 0 ? idx : 0
                                    }
                                    onActivated: function(index) {
                                        if (backend && backend.availableResolutions[index]) {
                                            backend.setResolution(backend.availableResolutions[index])
                                        }
                                    }
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: root.borderSubtle }

                            // Row 3: Refresh Rate Dropdown
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 14
                                CyberIcon { iconName: "display"; width: 24; height: 24 }
                                ColumnLayout {
                                    spacing: 2
                                    Label { text: "Refresh rate"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { text: "Choose display update frequency (" + (backend ? backend.currentRefreshRate : "60 Hz") + ")"; color: root.textMuted; font.pixelSize: 12 }
                                }
                                Item { Layout.fillWidth: true }
                                WinComboBox {
                                    id: refreshCombo
                                    model: backend ? backend.availableRefreshRates : ["60 Hz"]
                                    currentIndex: {
                                        if (!backend || !backend.availableRefreshRates) return 0
                                        const idx = backend.availableRefreshRates.indexOf(backend.currentRefreshRate)
                                        return idx >= 0 ? idx : 0
                                    }
                                    onActivated: function(index) {
                                        if (backend && backend.availableRefreshRates[index]) {
                                            backend.setRefreshRate(backend.availableRefreshRates[index])
                                        }
                                    }
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: root.borderSubtle }

                            // Row 4: Display Orientation Dropdown
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 14
                                CyberIcon { iconName: "display"; width: 24; height: 24 }
                                ColumnLayout {
                                    spacing: 2
                                    Label { text: "Display orientation"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { text: "Rotate screen layout for landscape or portrait monitors"; color: root.textMuted; font.pixelSize: 12 }
                                }
                                Item { Layout.fillWidth: true }
                                WinComboBox {
                                    id: orientationCombo
                                    readonly property var orientationValues: ["normal", "left", "right", "inverted"]
                                    model: ["Landscape (Normal)", "Portrait Left (90°)", "Portrait Right (270°)", "Landscape Flipped (180°)"]
                                    currentIndex: {
                                        if (!backend) return 0
                                        const idx = orientationValues.indexOf(backend.displayOrientation)
                                        return idx >= 0 ? idx : 0
                                    }
                                    onActivated: function(index) {
                                        if (backend && orientationValues[index] !== undefined) {
                                            backend.setDisplayOrientation(orientationValues[index])
                                        }
                                    }
                                }
                            }

                            // 15-Second Auto-Revert Confirmation Banner
                            Rectangle {
                                visible: backend ? (backend.orientationConfirmSeconds > 0) : false
                                Layout.fillWidth: true
                                implicitHeight: confirmRow.implicitHeight + 20
                                radius: 8
                                color: Qt.rgba(0.96, 0.65, 0.14, 0.14)
                                border.color: root.statusAmber
                                border.width: 1

                                RowLayout {
                                    id: confirmRow
                                    anchors.fill: parent
                                    anchors.margins: 10
                                    spacing: 12

                                    Label {
                                        Layout.fillWidth: true
                                        wrapMode: Text.WordWrap
                                        text: "Keep this display orientation? Reverting automatically in " + (backend ? backend.orientationConfirmSeconds : 15) + "s (or press Esc to revert)"
                                        color: root.textMain
                                        font.pixelSize: 13
                                        font.bold: true
                                    }

                                    ActionButton {
                                        labelText: "Revert Now (Esc)"
                                        danger: true
                                        onTriggered: backend.revertDisplayOrientation()
                                    }

                                    ActionButton {
                                        labelText: "Keep Changes"
                                        primary: true
                                        onTriggered: backend.confirmDisplayOrientation()
                                    }
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: root.borderSubtle }

                            // Row 5: Scale & Layout Dropdown
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 14
                                CyberIcon { iconName: "scale"; width: 24; height: 24 }
                                ColumnLayout {
                                    spacing: 2
                                    Label { text: "Scale & Layout"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { text: "Change the size of text, apps, and other items"; color: root.textMuted; font.pixelSize: 12 }
                                }
                                Item { Layout.fillWidth: true }
                                WinComboBox {
                                    id: scaleCombo
                                    readonly property var scaleValues: [100, 125, 150, 175, 200]
                                    model: ["100% (Recommended)", "125%", "150%", "175%", "200%"]
                                    function nearestScaleIndex(pct) {
                                        var bestIdx = 0
                                        var bestDiff = 9999
                                        for (var i = 0; i < scaleValues.length; i++) {
                                            var diff = Math.abs(scaleValues[i] - pct)
                                            if (diff < bestDiff) {
                                                bestDiff = diff
                                                bestIdx = i
                                            }
                                        }
                                        return bestIdx
                                    }
                                    Component.onCompleted: {
                                        if (backend) currentIndex = nearestScaleIndex(backend.displayScale)
                                    }
                                    Connections {
                                        target: backend
                                        function onDisplayChanged() {
                                            scaleCombo.currentIndex = scaleCombo.nearestScaleIndex(backend.displayScale)
                                        }
                                    }
                                    onActivated: function(index) {
                                        if (backend && scaleValues[index] !== undefined) {
                                            backend.setDisplayScale(scaleValues[index])
                                        }
                                    }
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: root.borderSubtle }

                            // Row 6: Preferred Color Accuracy Dropdown
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 14
                                CyberIcon { iconName: "display"; width: 24; height: 24 }
                                ColumnLayout {
                                    spacing: 2
                                    Label { text: "Preferred color accuracy"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { text: "Balance battery/GPU efficiency against color fidelity"; color: root.textMuted; font.pixelSize: 12 }
                                }
                                Item { Layout.fillWidth: true }
                                WinComboBox {
                                    id: colorAccuracyCombo
                                    readonly property var colorValues: ["preferEfficiency", "preferAccuracy"]
                                    model: ["Prefer efficiency", "Prefer color accuracy"]
                                    currentIndex: {
                                        if (!backend) return 0
                                        const idx = colorValues.indexOf(backend.colorAccuracy)
                                        return idx >= 0 ? idx : 0
                                    }
                                    onActivated: function(index) {
                                        if (backend && colorValues[index] !== undefined) {
                                            backend.setColorAccuracy(colorValues[index])
                                        }
                                    }
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: root.borderSubtle }

                            // Row 7: Night Light
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 14
                                CyberIcon { iconName: "night-light"; width: 24; height: 24 }
                                ColumnLayout {
                                    spacing: 2
                                    Label { text: "Night Light (Eye Comfort)"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { text: "Use warmer colors to help block blue light (" + (backend ? backend.nightLightTemp : 4500) + "K)"; color: root.textMuted; font.pixelSize: 12 }
                                }
                                Item { Layout.fillWidth: true }
                                WinSlider {
                                    from: 2800; to: 6000; stepSize: 100
                                    value: backend ? backend.nightLightTemp : 4500
                                    Layout.preferredWidth: 180
                                    onMoved: backend.setNightLight(true, Math.round(value))
                                }
                                WinSwitch {
                                    checkedState: backend ? backend.nightLightEnabled : false
                                    onToggled: function(val) { backend.setNightLight(val, backend.nightLightTemp) }
                                }
                            }
                        }

                        // SOUND SECTION
                        Label { text: "Sound"; color: root.textMain; font.pixelSize: 16; font.bold: true }

                        SettingCard {
                            id: cardSound
                            sectionKey: "sound"
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 14
                                CyberIcon { iconName: "audio-speakers"; width: 24; height: 24 }
                                ColumnLayout {
                                    Layout.preferredWidth: 240
                                    spacing: 2
                                    Label { text: "Output Volume"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { text: backend ? backend.audioOutputName : "System Audio"; color: root.textMuted; font.pixelSize: 12; elide: Text.ElideRight; Layout.fillWidth: true }
                                }
                                WinSlider {
                                    Layout.fillWidth: true
                                    from: 0; to: 100
                                    value: backend ? backend.volume : 70
                                    onMoved: backend.setVolume(Math.round(value))
                                }
                                Label { text: (backend ? backend.volume : 70) + "%"; color: root.textMain; Layout.preferredWidth: 42; horizontalAlignment: Text.AlignRight }
                                ActionButton { labelText: backend && backend.muted ? "Unmute" : "Mute"; onTriggered: backend.toggleMute() }
                                ActionButton { labelText: "Test"; primary: true; onTriggered: backend.testSound() }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: root.borderSubtle }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 14
                                CyberIcon { iconName: "mic"; width: 24; height: 24 }
                                ColumnLayout {
                                    Layout.preferredWidth: 240
                                    spacing: 2
                                    Label { text: "Microphone Sensitivity"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { text: backend && backend.micMuted ? "Microphone Muted" : "Input Active"; color: backend && backend.micMuted ? root.statusRed : root.textMuted; font.pixelSize: 12 }
                                }
                                WinSlider {
                                    Layout.fillWidth: true
                                    from: 0; to: 100
                                    value: backend ? backend.micVolume : 80
                                    onMoved: backend.setMicVolume(Math.round(value))
                                }
                                Label { text: (backend ? backend.micVolume : 80) + "%"; color: root.textMain; Layout.preferredWidth: 42; horizontalAlignment: Text.AlignRight }
                                ActionButton { labelText: backend && backend.micMuted ? "Unmute Mic" : "Mute Mic"; onTriggered: backend.toggleMicMute() }
                            }
                        }

                        // POWER & STORAGE SECTION
                        Label { text: "Power & Storage"; color: root.textMain; font.pixelSize: 16; font.bold: true }

                        SettingCard {
                            id: cardPower
                            sectionKey: "power"
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 12
                                CyberIcon { iconName: "power"; width: 24; height: 24 }
                                ColumnLayout {
                                    spacing: 2
                                    Label { text: "Power Mode & Energy"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { text: backend ? (backend.batteryState + " (" + backend.batteryPercent + "%)") : ""; color: root.textMuted; font.pixelSize: 12 }
                                }
                                Item { Layout.fillWidth: true }
                                ActionButton {
                                    labelText: "Power Saver"
                                    primary: backend && backend.powerProfile === "power-saver"
                                    onTriggered: backend.setPowerProfile("power-saver")
                                }
                                ActionButton {
                                    labelText: "Balanced"
                                    primary: backend && backend.powerProfile === "balanced"
                                    onTriggered: backend.setPowerProfile("balanced")
                                }
                                ActionButton {
                                    labelText: "Performance"
                                    primary: backend && backend.powerProfile === "performance"
                                    onTriggered: backend.setPowerProfile("performance")
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: root.borderSubtle }

                            // Auto-Lock Screen After
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 12
                                ColumnLayout {
                                    spacing: 2
                                    Label { text: "Auto-Lock Screen After"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { text: "Lock session automatically after keyboard/mouse inactivity"; color: root.textMuted; font.pixelSize: 12 }
                                }
                                Item { Layout.fillWidth: true }
                                WinComboBox {
                                    id: screenLockCombo
                                    readonly property var lockValues: [1, 2, 5, 10, 15, 30, 0]
                                    model: ["1 minute", "2 minutes", "5 minutes", "10 minutes", "15 minutes", "30 minutes", "Never"]
                                    currentIndex: {
                                        if (!backend) return 2
                                        const idx = lockValues.indexOf(backend.screenLockMinutes)
                                        return idx >= 0 ? idx : 2
                                    }
                                    onActivated: function(index) {
                                        if (backend && lockValues[index] !== undefined) {
                                            backend.setScreenLockMinutes(lockValues[index])
                                        }
                                    }
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: root.borderSubtle }

                            // Turn Off Display After
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 12
                                ColumnLayout {
                                    spacing: 2
                                    Label { text: "Turn Off Display After"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { text: "Power down monitor panel when idle"; color: root.textMuted; font.pixelSize: 12 }
                                }
                                Item { Layout.fillWidth: true }
                                WinComboBox {
                                    id: screenOffCombo
                                    readonly property var offValues: [2, 5, 10, 15, 30, 60, 0]
                                    model: ["2 minutes", "5 minutes", "10 minutes", "15 minutes", "30 minutes", "1 hour", "Never"]
                                    currentIndex: {
                                        if (!backend) return 2
                                        const idx = offValues.indexOf(backend.screenOffMinutes)
                                        return idx >= 0 ? idx : 2
                                    }
                                    onActivated: function(index) {
                                        if (backend && offValues[index] !== undefined) {
                                            backend.setScreenOffMinutes(offValues[index])
                                        }
                                    }
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: root.borderSubtle }

                            // Put PC to Sleep After
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 12
                                ColumnLayout {
                                    spacing: 2
                                    Label { text: "Put PC to Sleep After"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { text: "Suspend system to low-power state after inactivity"; color: root.textMuted; font.pixelSize: 12 }
                                }
                                Item { Layout.fillWidth: true }
                                WinComboBox {
                                    id: sleepTimeoutCombo
                                    readonly property var sleepValues: [5, 10, 15, 30, 60, 120, 0]
                                    model: ["5 minutes", "10 minutes", "15 minutes", "30 minutes", "1 hour", "2 hours", "Never"]
                                    currentIndex: {
                                        if (!backend) return 2
                                        const idx = sleepValues.indexOf(backend.sleepTimeoutMinutes)
                                        return idx >= 0 ? idx : 2
                                    }
                                    onActivated: function(index) {
                                        if (backend && sleepValues[index] !== undefined) {
                                            backend.setSleepTimeoutMinutes(sleepValues[index])
                                        }
                                    }
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: root.borderSubtle }

                            // Require Password on Wake
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 12
                                ColumnLayout {
                                    spacing: 2
                                    Label { text: "Require Password on Wake"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { text: "Lock screen immediately when waking from sleep"; color: root.textMuted; font.pixelSize: 12 }
                                }
                                Item { Layout.fillWidth: true }
                                WinSwitch {
                                    checkedState: backend ? backend.lockOnSleep : true
                                    onToggled: function(val) { if (backend) backend.setLockOnSleep(val) }
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: root.borderSubtle }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 12
                                CyberIcon { iconName: "storage"; width: 24; height: 24 }
                                ColumnLayout {
                                    spacing: 2
                                    Label { text: "Storage Sense (" + (backend ? backend.diskUsedText : "") + " used of " + (backend ? backend.diskTotalText : "") + ")"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { text: "Free space available: " + (backend ? backend.diskFreeText : ""); color: root.textMuted; font.pixelSize: 12 }
                                }
                                Item { Layout.fillWidth: true }
                                ActionButton {
                                    labelText: "Clean Temp Cache"
                                    onTriggered: backend.clearUserCache()
                                }
                            }
                        }

                        // HARDWARE, GPU DRIVERS & eGPU DOCK MANAGER
                        Label { text: "Hardware, Drivers & eGPU"; color: root.textMain; font.pixelSize: 16; font.bold: true }

                        SettingCard {
                            id: cardHardware
                            sectionKey: "hardware"

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 14

                                CyberIcon { iconName: "system"; width: 26; height: 26 }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Label {
                                        Layout.fillWidth: true
                                        wrapMode: Text.WordWrap
                                        text: backend ? backend.hardwareHeadline : "Hardware profile ready"
                                        color: root.textMain
                                        font.pixelSize: 14
                                        font.bold: true
                                    }
                                    Label {
                                        Layout.fillWidth: true
                                        wrapMode: Text.WordWrap
                                        text: backend
                                            ? ("Primary GPU: " + backend.primaryGpuName + "  •  Driver: " + backend.activeGpuDriver + "  •  Gaming: " + backend.gamingStackSummary)
                                            : "Automatic driver and Vulkan detection active"
                                        color: root.textMuted
                                        font.pixelSize: 12
                                    }
                                }

                                Rectangle {
                                    radius: 8
                                    implicitHeight: 26
                                    implicitWidth: hwStatusBadge.implicitWidth + 18
                                    color: {
                                        if (!backend || backend.hardwareStatus === "optimal")
                                            return Qt.rgba(root.statusGreen.r, root.statusGreen.g, root.statusGreen.b, 0.18)
                                        if (backend.hardwareStatus === "mok_required")
                                            return Qt.rgba(root.statusAmber.r, root.statusAmber.g, root.statusAmber.b, 0.22)
                                        return Qt.rgba(root.statusAmber.r, root.statusAmber.g, root.statusAmber.b, 0.18)
                                    }
                                    border.width: 1
                                    border.color: (!backend || backend.hardwareStatus === "optimal") ? root.statusGreen : root.statusAmber

                                    Label {
                                        id: hwStatusBadge
                                        anchors.centerIn: parent
                                        text: (!backend || backend.hardwareStatus === "optimal")
                                            ? "Optimal"
                                            : (backend.hardwareStatus === "mok_required" ? "MOK Required" : "Notice")
                                        color: (!backend || backend.hardwareStatus === "optimal") ? root.statusGreen : root.statusAmber
                                        font.pixelSize: 11
                                        font.bold: true
                                    }
                                }
                            }

                            // Conditional Secure Boot MOK enrollment prompt for signed NVIDIA driver
                            Rectangle {
                                visible: backend ? (backend.nvidiaMokRequired || (backend.secureBootEnabled && !backend.nvidiaMokEnrolled)) : false
                                Layout.fillWidth: true
                                implicitHeight: mokBannerLayout.implicitHeight + 22
                                radius: 10
                                color: (backend && backend.nvidiaMokPending)
                                    ? Qt.rgba(root.statusGreen.r, root.statusGreen.g, root.statusGreen.b, 0.14)
                                    : Qt.rgba(root.statusAmber.r, root.statusAmber.g, root.statusAmber.b, 0.14)
                                border.color: (backend && backend.nvidiaMokPending) ? root.statusGreen : root.statusAmber
                                border.width: 1

                                RowLayout {
                                    id: mokBannerLayout
                                    anchors.fill: parent
                                    anchors.margins: 11
                                    spacing: 12

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 3
                                        Label {
                                            Layout.fillWidth: true
                                            wrapMode: Text.WordWrap
                                            text: (backend && backend.nvidiaMokPending)
                                                ? "NVIDIA MOK Key Queued — Restart Required"
                                                : (backend && backend.nvidiaMokRequired
                                                    ? "NVIDIA GPU Detected — One-Time Secure Boot Authorization Required"
                                                    : "Pre-Authorize NVIDIA Driver for Secure Boot (eGPU / Mind Graphics Ready)")
                                            color: (backend && backend.nvidiaMokPending) ? root.statusGreen : root.statusAmber
                                            font.pixelSize: 13
                                            font.bold: true
                                        }
                                        Label {
                                            Layout.fillWidth: true
                                            wrapMode: Text.WordWrap
                                            text: {
                                                if (!backend) return ""
                                                if (backend.nvidiaMokPending)
                                                    return "Restart your PC now. On the blue MOK Manager screen choose 'Enroll MOK' -> 'Continue' -> 'Yes', enter password 'sourceless', and reboot."
                                                if (backend.secureBootEnabled)
                                                    return "Kernel Lockdown keeps your system protected. Click Authorize once so signed NVIDIA open drivers can load (password on blue MOK screen: sourceless)."
                                                return "Secure Boot is currently OFF in UEFI BIOS. Enable Secure Boot in BIOS, then click Authorize NVIDIA (MOK)."
                                            }
                                            color: root.textMain
                                            font.pixelSize: 12
                                        }
                                    }

                                    ActionButton {
                                        labelText: {
                                            if (backend && backend.hwBusy) return "Working..."
                                            if (backend && backend.nvidiaMokPending) return "Restart Now"
                                            return "Authorize NVIDIA (MOK)"
                                        }
                                        primary: true
                                        enabled: backend ? !backend.hwBusy : true
                                        onTriggered: {
                                            if (backend && backend.nvidiaMokPending) backend.rebootForUpdate()
                                            else backend.enrollNvidiaMok()
                                        }
                                    }
                                }
                            }

                            // Conditional missing firmware warning
                            Rectangle {
                                visible: backend ? (backend.missingFirmwareList.length > 0) : false
                                Layout.fillWidth: true
                                implicitHeight: fwWarnCol.implicitHeight + 18
                                radius: 8
                                color: Qt.rgba(root.statusAmber.r, root.statusAmber.g, root.statusAmber.b, 0.12)
                                border.color: Qt.rgba(root.statusAmber.r, root.statusAmber.g, root.statusAmber.b, 0.5)
                                border.width: 1

                                ColumnLayout {
                                    id: fwWarnCol
                                    anchors.fill: parent
                                    anchors.margins: 9
                                    spacing: 4
                                    Label {
                                        text: "Hardware / Firmware Notices"
                                        color: root.statusAmber
                                        font.pixelSize: 12
                                        font.bold: true
                                    }
                                    Repeater {
                                        model: backend ? backend.missingFirmwareList : []
                                        delegate: Label {
                                            Layout.fillWidth: true
                                            wrapMode: Text.WordWrap
                                            text: "• " + modelData
                                            color: root.textMain
                                            font.pixelSize: 11
                                        }
                                    }
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: root.borderSubtle }

                            // GPU Routing Preference (Automatic dGPU forcing for MUX-less / eGPU setups)
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 12
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Label { text: "Graphics Routing Preference"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label {
                                        Layout.fillWidth: true
                                        wrapMode: Text.WordWrap
                                        text: "Automatically route Vulkan, Proton, and 3D games to the dedicated / external GPU whenever connected"
                                        color: root.textMuted
                                        font.pixelSize: 12
                                    }
                                }
                                WinComboBox {
                                    id: gpuRoutingCombo
                                    readonly property var modeValues: ["auto_dgpu", "igpu_powersave"]
                                    model: ["Auto — Prefer Dedicated GPU", "Power Saving — Prefer Integrated GPU"]
                                    currentIndex: (backend && backend.gpuRoutingMode === "igpu_powersave") ? 1 : 0
                                    onActivated: function(index) {
                                        if (backend && modeValues[index] !== undefined) {
                                            backend.setGpuRoutingMode(modeValues[index])
                                        }
                                    }
                                }
                            }

                            Flow {
                                Layout.fillWidth: true
                                spacing: 10

                                ActionButton {
                                    labelText: backend && backend.hwBusy ? "Scanning..." : "Rescan Hardware"
                                    primary: backend ? !backend.nvidiaMokRequired : true
                                    enabled: backend ? !backend.hwBusy : true
                                    onTriggered: backend.rescanHardware()
                                }

                                ActionButton {
                                    visible: backend ? backend.egpuConnected : false
                                    labelText: "Safely Undock eGPU"
                                    danger: true
                                    enabled: backend ? !backend.hwBusy : true
                                    onTriggered: backend.safeEjectEgpu(false)
                                }
                            }

                            // Detected PCI Hardware Summary (GPU / Network / Audio)
                            ColumnLayout {
                                visible: backend ? (backend.hardwareDevices.length > 0) : false
                                Layout.fillWidth: true
                                spacing: 6

                                Rectangle { Layout.fillWidth: true; height: 1; color: root.borderSubtle }

                                Label {
                                    text: "Detected Graphics, Network & Audio Controllers"
                                    color: root.textMuted
                                    font.pixelSize: 12
                                    font.bold: true
                                }

                                Repeater {
                                    model: backend ? backend.hardwareDevices : []
                                    delegate: RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 10
                                        Label {
                                            text: modelData.kind
                                            color: root.brandHighlight
                                            font.pixelSize: 11
                                            font.bold: true
                                            Layout.preferredWidth: 58
                                        }
                                        Label {
                                            Layout.fillWidth: true
                                            text: modelData.name
                                            color: root.textMain
                                            font.pixelSize: 12
                                            elide: Text.ElideRight
                                        }
                                        Label {
                                            text: modelData.driver
                                            color: modelData.driver === "unbound" ? root.statusAmber : root.statusGreen
                                            font.pixelSize: 11
                                            font.bold: true
                                        }
                                    }
                                }
                            }
                        }

                        // ABOUT DEVICE SPECIFICATIONS (Windows 11 About Card)
                        Label { text: "About this PC"; color: root.textMain; font.pixelSize: 16; font.bold: true }

                        SettingCard {
                            id: cardAbout
                            sectionKey: "about"
                            GridLayout {
                                Layout.fillWidth: true
                                columns: 2
                                columnSpacing: 24
                                rowSpacing: 10

                                Label { text: "Device Name (Hostname)"; color: root.textMuted; font.pixelSize: 13 }
                                Label { text: backend ? backend.hostname : ""; color: root.textMain; font.pixelSize: 13; font.bold: true }

                                Label { text: "Active User Account"; color: root.textMuted; font.pixelSize: 13 }
                                Label { text: backend ? (backend.userFullName + " (" + backend.userName + ")") : ""; color: root.textMain; font.pixelSize: 13; font.bold: true }

                                Label { text: "Processor (CPU)"; color: root.textMuted; font.pixelSize: 13 }
                                Label { text: backend ? (backend.cpuModel + " (" + backend.cpuCores + " threads)") : ""; color: root.textMain; font.pixelSize: 13 }

                                Label { text: "Graphics (GPU)"; color: root.textMuted; font.pixelSize: 13 }
                                Label { text: backend ? backend.gpuModel : ""; color: root.textMain; font.pixelSize: 13 }

                                Label { text: "Installed RAM"; color: root.textMuted; font.pixelSize: 13 }
                                Label { text: backend ? (backend.ramTotalText + " (" + backend.ramUsedText + " active)") : ""; color: root.textMain; font.pixelSize: 13 }

                                Label { text: "Operating System"; color: root.textMuted; font.pixelSize: 13 }
                                Label { text: backend ? (backend.osName + " (Immutable OSTree)") : ""; color: root.textMain; font.pixelSize: 13; font.bold: true }

                                Label { text: "Linux Kernel Version"; color: root.textMuted; font.pixelSize: 13 }
                                Label { text: backend ? backend.kernelVersion : ""; color: root.textMain; font.pixelSize: 13 }

                                Label { text: "System Uptime"; color: root.textMuted; font.pixelSize: 13 }
                                Label { text: backend ? backend.uptimeText : ""; color: root.textMain; font.pixelSize: 13 }

                                Label { text: "Enrolled Node HWID"; color: root.textMuted; font.pixelSize: 13 }
                                Label { text: backend ? backend.hwid : ""; color: root.brandHighlight; font.pixelSize: 13; font.bold: true }
                            }
                        }

                        Item { height: 24 }
                    }
                }

                // -------------------------------------------------------------
                // PAGE 2: BLUETOOTH & DEVICES (Bluetooth + Mouse & Touchpad)
                // -------------------------------------------------------------
                ScrollView {
                    id: btScroll
                    clip: true
                    contentWidth: availableWidth

                    ColumnLayout {
                        width: parent.width - 64
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 18

                        Item { height: 12 }

                        Label {
                            text: "Bluetooth & devices"
                            color: root.textMain
                            font.pixelSize: 28
                            font.bold: true
                        }

                        SettingCard {
                            id: cardBluetooth
                            sectionKey: "bluetooth"
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 14
                                CyberIcon { iconName: "bluetooth"; width: 24; height: 24 }
                                ColumnLayout {
                                    spacing: 2
                                    Label { text: "Bluetooth"; color: root.textMain; font.pixelSize: 15; font.bold: true }
                                    Label { text: backend && backend.bluetoothEnabled ? "Discoverable as " + backend.hostname : "Bluetooth is turned off"; color: root.textMuted; font.pixelSize: 12 }
                                }
                                Item { Layout.fillWidth: true }
                                ActionButton {
                                    labelText: "Scan Devices"
                                    primary: true
                                    enabledBtn: backend ? backend.bluetoothEnabled : false
                                    onTriggered: backend.scanBluetooth()
                                }
                                WinSwitch {
                                    checkedState: backend ? backend.bluetoothEnabled : false
                                    onToggled: function(val) { backend.setBluetoothEnabled(val) }
                                }
                            }

                            Repeater {
                                model: backend ? backend.bluetoothDevices : []
                                delegate: ColumnLayout {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    spacing: 8
                                    Rectangle { Layout.fillWidth: true; height: 1; color: root.borderSubtle }
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Label { text: modelData.name; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                        Label { text: "(" + modelData.mac + ")"; color: root.textMuted; font.pixelSize: 12 }
                                        Item { Layout.fillWidth: true }
                                        Label {
                                            text: modelData.connected ? "Connected" : "Paired"
                                            color: modelData.connected ? root.statusGreen : root.textMuted
                                            font.pixelSize: 12
                                        }
                                        ActionButton {
                                            labelText: modelData.connected ? "Disconnect" : "Connect"
                                            primary: !modelData.connected
                                            onTriggered: backend.toggleBluetoothDevice(modelData.mac, !modelData.connected)
                                        }
                                    }
                                }
                            }
                        }

                        // PRINTERS & SCANNERS SECTION
                        Label { text: "Printers & Scanners"; color: root.textMain; font.pixelSize: 16; font.bold: true }

                        SettingCard {
                            id: cardPrinters
                            sectionKey: "printers"

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 14
                                CyberIcon { iconName: "printer"; width: 24; height: 24 }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Label { text: "Printers & Scanners"; color: root.textMain; font.pixelSize: 15; font.bold: true }
                                    Label {
                                        Layout.fillWidth: true
                                        wrapMode: Text.WordWrap
                                        text: {
                                            if (!backend) return "CUPS Print Service"
                                            if (!backend.cupsRunning) return "CUPS spooler stopped • Enable cups.service to manage printers"
                                            return backend.printers.length + " printer(s) configured • Default: " + backend.defaultPrinter + " • Active jobs: " + backend.activePrintJobs
                                        }
                                        color: backend && !backend.cupsRunning ? root.statusAmber : root.textMuted
                                        font.pixelSize: 12
                                    }
                                }
                            }

                            Flow {
                                Layout.fillWidth: true
                                spacing: 8

                                ActionButton {
                                    visible: backend ? (backend.activePrintJobs > 0) : false
                                    labelText: "Clear Queue"
                                    danger: true
                                    onTriggered: backend.cancelAllPrintJobs("")
                                }

                                ActionButton {
                                    labelText: root.addingPrinter ? "Cancel Add" : "Add Network Printer"
                                    primary: !root.addingPrinter
                                    onTriggered: root.addingPrinter = !root.addingPrinter
                                }

                                ActionButton {
                                    labelText: "Refresh"
                                    onTriggered: backend.refreshPrinters()
                                }

                                ActionButton {
                                    labelText: "Advanced Config"
                                    onTriggered: backend.openSystemPrinterConfig()
                                }
                            }

                            // Inline Add Network Printer (IPP / Driverless) form
                            ColumnLayout {
                                visible: root.addingPrinter
                                Layout.fillWidth: true
                                spacing: 10

                                Rectangle { Layout.fillWidth: true; height: 1; color: root.borderSubtle }

                                Label {
                                    text: "Add IPP / Driverless Network Printer"
                                    color: root.textMain
                                    font.pixelSize: 13
                                    font.bold: true
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 10

                                    Rectangle {
                                        Layout.preferredWidth: 190
                                        height: 34
                                        radius: 6
                                        color: root.bgInput
                                        border.color: root.brandHighlight
                                        border.width: 1

                                        TextField {
                                            id: printerNameField
                                            anchors.fill: parent
                                            anchors.leftMargin: 10
                                            anchors.rightMargin: 10
                                            placeholderText: "Name (e.g. Office_HP)"
                                            placeholderTextColor: root.textMuted
                                            color: root.textMain
                                            font.pixelSize: 13
                                            background: Item {}
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        height: 34
                                        radius: 6
                                        color: root.bgInput
                                        border.color: root.brandHighlight
                                        border.width: 1

                                        TextField {
                                            id: printerUriField
                                            anchors.fill: parent
                                            anchors.leftMargin: 10
                                            anchors.rightMargin: 10
                                            placeholderText: "IP or URI (e.g. 192.168.1.50 or ipp://host/ipp/print)"
                                            placeholderTextColor: root.textMuted
                                            color: root.textMain
                                            font.pixelSize: 13
                                            background: Item {}
                                        }
                                    }

                                    ActionButton {
                                        labelText: "Save Printer"
                                        primary: true
                                        onTriggered: {
                                            if (backend) {
                                                backend.addNetworkPrinter(printerNameField.text, printerUriField.text)
                                                if (printerNameField.text.trim() !== "" && printerUriField.text.trim() !== "") {
                                                    printerNameField.text = ""
                                                    printerUriField.text = ""
                                                    root.addingPrinter = false
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            Label {
                                visible: backend ? (backend.printers.length === 0) : true
                                Layout.fillWidth: true
                                wrapMode: Text.WordWrap
                                text: "No printers configured or detected yet. Plug in a USB printer (auto-discovered via CUPS/IPP) or click \"Add Network Printer\" above."
                                color: root.textMuted
                                font.pixelSize: 12
                            }

                            Repeater {
                                model: backend ? backend.printers : []
                                delegate: ColumnLayout {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    spacing: 8

                                    Rectangle { Layout.fillWidth: true; height: 1; color: root.borderSubtle }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 12

                                        CyberIcon { iconName: "printer"; width: 20; height: 20 }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 3

                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 8

                                                Label {
                                                    text: modelData.name
                                                    color: root.textMain
                                                    font.pixelSize: 14
                                                    font.bold: true
                                                }

                                                Rectangle {
                                                    visible: modelData.isDefault
                                                    implicitWidth: defaultBadgeLbl.implicitWidth + 14
                                                    height: 20
                                                    radius: 5
                                                    color: Qt.rgba(0.16, 0.76, 0.63, 0.18)
                                                    border.color: root.statusGreen
                                                    border.width: 1

                                                    Label {
                                                        id: defaultBadgeLbl
                                                        anchors.centerIn: parent
                                                        text: "Default"
                                                        color: root.statusGreen
                                                        font.pixelSize: 11
                                                        font.bold: true
                                                    }
                                                }

                                                Label {
                                                    text: modelData.status + (modelData.jobs > 0 ? (" • " + modelData.jobs + " job(s)") : "")
                                                    color: modelData.status === "Paused / Disabled" ? root.statusAmber : root.textMuted
                                                    font.pixelSize: 12
                                                }
                                            }

                                            Label {
                                                Layout.fillWidth: true
                                                text: modelData.uri
                                                color: root.textMuted
                                                font.pixelSize: 12
                                                elide: Text.ElideMiddle
                                            }
                                        }
                                    }

                                    Flow {
                                        Layout.fillWidth: true
                                        spacing: 8

                                        ActionButton {
                                            visible: !modelData.isDefault
                                            labelText: "Set Default"
                                            onTriggered: backend.setDefaultPrinter(modelData.name)
                                        }

                                        ActionButton {
                                            labelText: "Print Test Page"
                                            primary: true
                                            onTriggered: backend.printTestPage(modelData.name)
                                        }

                                        ActionButton {
                                            visible: modelData.jobs > 0
                                            labelText: "Cancel Jobs"
                                            onTriggered: backend.cancelAllPrintJobs(modelData.name)
                                        }

                                        ActionButton {
                                            labelText: "Remove"
                                            danger: true
                                            onTriggered: backend.removePrinter(modelData.name)
                                        }
                                    }
                                }
                            }
                        }

                        // MOUSE & TOUCHPAD SECTION
                        Label { text: "Mouse & Touchpad"; color: root.textMain; font.pixelSize: 16; font.bold: true }

                        SettingCard {
                            id: cardMouse
                            sectionKey: "mouse"
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 14
                                CyberIcon { iconName: "mouse"; width: 24; height: 24 }
                                ColumnLayout {
                                    Layout.preferredWidth: 220
                                    spacing: 2
                                    Label { text: "Cursor Speed"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { text: "Adjust pointer sensitivity"; color: root.textMuted; font.pixelSize: 12 }
                                }
                                WinSlider {
                                    Layout.fillWidth: true
                                    from: 1; to: 10; stepSize: 1
                                    value: backend ? backend.mouseSpeed : 5
                                    onMoved: backend.setMouseSettings(Math.round(value), backend.naturalScroll, backend.tapToClick, backend.leftHandedMouse)
                                }
                                Label { text: (backend ? backend.mouseSpeed : 5) + " / 10"; color: root.textMain; Layout.preferredWidth: 50; horizontalAlignment: Text.AlignRight }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: root.borderSubtle }

                            RowLayout {
                                Layout.fillWidth: true
                                ColumnLayout {
                                    spacing: 2
                                    Label { text: "Natural Scrolling"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { text: "Content tracks finger movement on touchpad"; color: root.textMuted; font.pixelSize: 12 }
                                }
                                Item { Layout.fillWidth: true }
                                WinSwitch {
                                    checkedState: backend ? backend.naturalScroll : false
                                    onToggled: function(val) { backend.setMouseSettings(backend.mouseSpeed, val, backend.tapToClick, backend.leftHandedMouse) }
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: root.borderSubtle }

                            RowLayout {
                                Layout.fillWidth: true
                                ColumnLayout {
                                    spacing: 2
                                    Label { text: "Tap to Click (Touchpad)"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { text: "Single-finger tap registers as left click"; color: root.textMuted; font.pixelSize: 12 }
                                }
                                Item { Layout.fillWidth: true }
                                WinSwitch {
                                    checkedState: backend ? backend.tapToClick : true
                                    onToggled: function(val) { backend.setMouseSettings(backend.mouseSpeed, backend.naturalScroll, val, backend.leftHandedMouse) }
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: root.borderSubtle }

                            RowLayout {
                                Layout.fillWidth: true
                                ColumnLayout {
                                    spacing: 2
                                    Label { text: "Left-Handed Mouse Mode"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { text: "Swap primary left and right mouse buttons"; color: root.textMuted; font.pixelSize: 12 }
                                }
                                Item { Layout.fillWidth: true }
                                WinSwitch {
                                    checkedState: backend ? backend.leftHandedMouse : false
                                    onToggled: function(val) { backend.setMouseSettings(backend.mouseSpeed, backend.naturalScroll, backend.tapToClick, val) }
                                }
                            }
                        }

                        Item { height: 24 }
                    }
                }

                // -------------------------------------------------------------
                // PAGE 3: NETWORK & INTERNET
                // -------------------------------------------------------------
                ScrollView {
                    id: netScroll
                    clip: true
                    contentWidth: availableWidth

                    ColumnLayout {
                        width: parent.width - 64
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 18

                        Item { height: 12 }

                        Label {
                            text: "Network & internet"
                            color: root.textMain
                            font.pixelSize: 28
                            font.bold: true
                        }

                        // Network Status Banner (Windows 11 Top Card)
                        SettingCard {
                            id: cardNetStatus
                            sectionKey: "net-status"
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 20

                                CyberIcon {
                                    iconName: backend && backend.networkConnected ? "network-connected" : "network-offline"
                                    width: 36; height: 36
                                }

                                ColumnLayout {
                                    spacing: 4
                                    Label {
                                        text: backend && backend.networkConnected ? ("Connected to " + backend.activeNetworkName + " (" + backend.connectionType + ")") : "Not Connected"
                                        color: backend && backend.networkConnected ? root.statusGreen : root.statusRed
                                        font.pixelSize: 16
                                        font.bold: true
                                    }
                                    Label {
                                        text: backend ? ("IPv4 Address: " + backend.ipAddress + "   •   DNS: " + backend.dnsStatus) : ""
                                        color: root.textMuted
                                        font.pixelSize: 13
                                    }
                                }

                                Item { Layout.fillWidth: true }

                                ActionButton {
                                    visible: backend ? backend.networkConnected : false
                                    labelText: "Disconnect"
                                    danger: true
                                    onTriggered: backend.disconnectNetwork()
                                }
                            }
                        }

                        // Wi-Fi Management Card
                        SettingCard {
                            id: cardWifi
                            sectionKey: "wifi"
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 14
                                CyberIcon { iconName: "network"; width: 24; height: 24 }
                                ColumnLayout {
                                    spacing: 2
                                    Label { text: "Wi-Fi"; color: root.textMain; font.pixelSize: 15; font.bold: true }
                                    Label { text: "Connect to available wireless networks"; color: root.textMuted; font.pixelSize: 12 }
                                }
                                Item { Layout.fillWidth: true }
                                ActionButton {
                                    labelText: "Scan Networks"
                                    primary: true
                                    enabledBtn: backend ? backend.wifiEnabled : false
                                    onTriggered: backend.scanWifi()
                                }
                                WinSwitch {
                                    checkedState: backend ? backend.wifiEnabled : true
                                    onToggled: function(val) { backend.setWifiEnabled(val) }
                                }
                            }

                            Repeater {
                                model: backend ? backend.wifiNetworks : []
                                delegate: ColumnLayout {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    spacing: 8

                                    Rectangle { Layout.fillWidth: true; height: 1; color: root.borderSubtle }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 12

                                        CyberIcon {
                                            iconName: "network"
                                            width: 20; height: 20
                                        }

                                        ColumnLayout {
                                            spacing: 1
                                            Label {
                                                text: modelData.ssid
                                                color: root.textMain
                                                font.pixelSize: 14
                                                font.bold: modelData.inUse
                                            }
                                            Label {
                                                text: "Signal: " + modelData.signal + "%  •  Security: " + modelData.security
                                                color: root.textMuted
                                                font.pixelSize: 12
                                            }
                                        }

                                        Item { Layout.fillWidth: true }

                                        Label {
                                            visible: modelData.inUse
                                            text: "Connected"
                                            color: root.statusGreen
                                            font.pixelSize: 13
                                            font.bold: true
                                        }

                                        ActionButton {
                                            visible: !modelData.inUse
                                            labelText: root.selectedWifiSsid === modelData.ssid ? "Cancel" : "Connect"
                                            primary: root.selectedWifiSsid !== modelData.ssid
                                            onTriggered: {
                                                if (modelData.security === "Open") {
                                                    backend.connectWifi(modelData.ssid, "")
                                                } else {
                                                    root.selectedWifiSsid = (root.selectedWifiSsid === modelData.ssid) ? "" : modelData.ssid
                                                }
                                            }
                                        }
                                    }

                                    // Inline Password Input Box when network is selected
                                    RowLayout {
                                        visible: root.selectedWifiSsid === modelData.ssid
                                        Layout.fillWidth: true
                                        spacing: 10

                                        Rectangle {
                                            Layout.fillWidth: true
                                            height: 34
                                            radius: 6
                                            color: root.bgInput
                                            border.color: root.brandHighlight
                                            border.width: 1

                                            TextField {
                                                id: wifiPassInput
                                                anchors.fill: parent
                                                anchors.leftMargin: 10
                                                anchors.rightMargin: 10
                                                placeholderText: "Enter Wi-Fi security key for " + modelData.ssid
                                                placeholderTextColor: root.textMuted
                                                echoMode: TextInput.Password
                                                color: root.textMain
                                                font.pixelSize: 13
                                                background: Item {}
                                                onVisibleChanged: {
                                                    if (visible) {
                                                        text = ""
                                                        forceActiveFocus()
                                                    }
                                                }
                                                onAccepted: {
                                                    backend.connectWifi(modelData.ssid, wifiPassInput.text)
                                                    root.selectedWifiSsid = ""
                                                }
                                            }
                                        }

                                        ActionButton {
                                            labelText: "Join Network"
                                            primary: true
                                            onTriggered: {
                                                backend.connectWifi(modelData.ssid, wifiPassInput.text)
                                                root.selectedWifiSsid = ""
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Item { height: 24 }
                    }
                }

                // -------------------------------------------------------------
                // PAGE 4: PERSONALIZATION (Wallpapers & Glass Effects)
                // -------------------------------------------------------------
                ScrollView {
                    id: personalizationScroll
                    clip: true
                    contentWidth: availableWidth

                    ColumnLayout {
                        width: parent.width - 64
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 18

                        Item { height: 12 }

                        Label {
                            text: "Personalization"
                            color: root.textMain
                            font.pixelSize: 28
                            font.bold: true
                        }

                        Label {
                            text: "Official SourceLess Themes"
                            color: root.textMain
                            font.pixelSize: 16
                            font.bold: true
                        }

                        SettingCard {
                            id: cardThemes
                            sectionKey: "themes"
                            Label {
                                text: "Choose an official SourceLess system theme. Visual effects and window styling automatically adapt to the selected theme."
                                color: root.textMuted
                                font.pixelSize: 13
                                wrapMode: Text.WordWrap
                                Layout.fillWidth: true
                            }

                            Flow {
                                Layout.fillWidth: true
                                spacing: 14

                                Repeater {
                                    model: backend ? backend.themes : []
                                    delegate: Rectangle {
                                        id: themeCard
                                        required property var modelData
                                        width: 232
                                        height: 158
                                        radius: 11
                                        color: root.bgInput
                                        border.color: (modelData.active || themeMouse.containsMouse) ? root.brandHighlight : root.borderSubtle
                                        border.width: (modelData.active || themeMouse.containsMouse) ? 2 : 1
                                        clip: true
                                        scale: themeMouse.pressed ? 0.97 : (themeMouse.containsMouse ? 1.035 : 1.0)
                                        Behavior on scale { NumberAnimation { duration: 170; easing.type: Easing.OutBack } }
                                        Behavior on border.color { ColorAnimation { duration: 150 } }

                                        ColumnLayout {
                                            anchors.fill: parent
                                            spacing: 0

                                            Item {
                                                Layout.fillWidth: true
                                                Layout.fillHeight: true

                                                Image {
                                                    anchors.fill: parent
                                                    visible: modelData.previewUrl !== ""
                                                    source: modelData.previewUrl
                                                    fillMode: Image.PreserveAspectCrop
                                                    asynchronous: true
                                                    sourceSize.width: 360
                                                    sourceSize.height: 200
                                                }

                                                // Stylized fallback preview when theme does not ship a thumbnail image
                                                Rectangle {
                                                    anchors.fill: parent
                                                    visible: modelData.previewUrl === ""
                                                    gradient: Gradient {
                                                        GradientStop { position: 0.0; color: modelData.hasBlur ? "#1B1838" : "#151822" }
                                                        GradientStop { position: 1.0; color: "#0B0D15" }
                                                    }

                                                    Rectangle {
                                                        anchors.centerIn: parent
                                                        width: 148
                                                        height: 62
                                                        radius: 8
                                                        color: modelData.hasBlur ? Qt.rgba(0.38, 0.33, 0.95, 0.24) : Qt.rgba(0.18, 0.20, 0.28, 0.95)
                                                        border.color: modelData.hasBlur ? root.brandHighlight : root.borderSubtle
                                                        border.width: 1

                                                        RowLayout {
                                                            anchors.fill: parent
                                                            anchors.margins: 10
                                                            spacing: 8
                                                            CyberIcon { iconName: "personalization"; width: 22; height: 22 }
                                                            ColumnLayout {
                                                                Layout.fillWidth: true
                                                                spacing: 4
                                                                Rectangle { Layout.fillWidth: true; height: 7; radius: 3; color: Qt.rgba(1, 1, 1, 0.35) }
                                                                Rectangle { width: 56; height: 6; radius: 3; color: Qt.rgba(1, 1, 1, 0.18) }
                                                            }
                                                        }
                                                    }
                                                }

                                                // Active Badge
                                                Rectangle {
                                                    visible: modelData.active
                                                    anchors.top: parent.top
                                                    anchors.right: parent.right
                                                    anchors.margins: 8
                                                    width: activeLbl.implicitWidth + 14
                                                    height: 22
                                                    radius: 11
                                                    color: root.statusGreen

                                                    Label {
                                                        id: activeLbl
                                                        anchors.centerIn: parent
                                                        text: "Active"
                                                        color: "#091014"
                                                        font.pixelSize: 11
                                                        font.bold: true
                                                    }
                                                }
                                            }

                                            Rectangle {
                                                Layout.fillWidth: true
                                                height: 50
                                                color: root.isLightTheme ? Qt.rgba(0.95, 0.97, 1.0, 0.95) : Qt.rgba(0.05, 0.06, 0.10, 0.94)

                                                ColumnLayout {
                                                    anchors.fill: parent
                                                    anchors.leftMargin: 12
                                                    anchors.rightMargin: 12
                                                    anchors.topMargin: 6
                                                    anchors.bottomMargin: 6
                                                    spacing: 2

                                                    RowLayout {
                                                        Layout.fillWidth: true
                                                        spacing: 6

                                                        Label {
                                                            Layout.fillWidth: true
                                                            text: modelData.name
                                                            color: root.textMain
                                                            font.pixelSize: 13
                                                            font.bold: true
                                                            elide: Text.ElideRight
                                                        }

                                                        Repeater {
                                                            model: themeCard.modelData.swatches ? themeCard.modelData.swatches : []
                                                            delegate: Rectangle {
                                                                required property string modelData
                                                                width: 9
                                                                height: 9
                                                                radius: 5
                                                                color: modelData
                                                                border.color: Qt.rgba(1, 1, 1, 0.35)
                                                                border.width: 1
                                                            }
                                                        }
                                                    }

                                                    Label {
                                                        Layout.fillWidth: true
                                                        text: modelData.tag ? (modelData.tag + " • " + modelData.description) : modelData.description
                                                        color: root.textMuted
                                                        font.pixelSize: 11
                                                        elide: Text.ElideRight
                                                    }
                                                }
                                            }
                                        }

                                        MouseArea {
                                            id: themeMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: backend.applyTheme(modelData.id)
                                        }
                                    }
                                }
                            }
                        }

                        Label {
                            text: "Official SourceLess Wallpapers"
                            color: root.textMain
                            font.pixelSize: 16
                            font.bold: true
                        }

                        SettingCard {
                            id: cardWallpaper
                            sectionKey: "wallpaper"
                            Label {
                                text: "Choose an approved system background (custom third-party themes are disabled for security)"
                                color: root.textMuted
                                font.pixelSize: 13
                            }

                            Flow {
                                Layout.fillWidth: true
                                spacing: 14

                                Repeater {
                                    model: backend ? backend.wallpapers : []
                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property bool isWpActive: backend && backend.currentWallpaper === modelData.path
                                        width: 210
                                        height: 145
                                        radius: 11
                                        color: root.bgInput
                                        border.color: (isWpActive || wpMouse.containsMouse) ? root.brandHighlight : root.borderSubtle
                                        border.width: (isWpActive || wpMouse.containsMouse) ? 2 : 1
                                        clip: true
                                        scale: wpMouse.pressed ? 0.97 : (wpMouse.containsMouse ? 1.035 : 1.0)
                                        Behavior on scale { NumberAnimation { duration: 170; easing.type: Easing.OutBack } }

                                        ColumnLayout {
                                            anchors.fill: parent
                                            spacing: 0

                                            Item {
                                                Layout.fillWidth: true
                                                Layout.fillHeight: true

                                                Image {
                                                    anchors.fill: parent
                                                    source: modelData.previewUrl
                                                    fillMode: Image.PreserveAspectCrop
                                                    asynchronous: true
                                                    sourceSize.width: 320
                                                    sourceSize.height: 180
                                                }

                                                Rectangle {
                                                    visible: isWpActive
                                                    anchors.top: parent.top
                                                    anchors.right: parent.right
                                                    anchors.margins: 8
                                                    width: wpActiveLbl.implicitWidth + 14
                                                    height: 20
                                                    radius: 10
                                                    color: root.statusGreen

                                                    Label {
                                                        id: wpActiveLbl
                                                        anchors.centerIn: parent
                                                        text: "Active"
                                                        color: "#091014"
                                                        font.pixelSize: 10
                                                        font.bold: true
                                                    }
                                                }
                                            }

                                            Rectangle {
                                                Layout.fillWidth: true
                                                height: 32
                                                color: root.isLightTheme ? Qt.rgba(0.95, 0.97, 1.0, 0.94) : Qt.rgba(0.06, 0.07, 0.11, 0.92)

                                                Label {
                                                    anchors.centerIn: parent
                                                    text: modelData.name
                                                    color: root.textMain
                                                    font.pixelSize: 13
                                                    font.bold: true
                                                }
                                            }
                                        }

                                        MouseArea {
                                            id: wpMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: backend.applyWallpaper(modelData.path)
                                        }
                                    }
                                }
                            }
                        }

                        Label { text: "Visual Effects & Desktop Layout"; color: root.textMain; font.pixelSize: 16; font.bold: true }

                        SettingCard {
                            id: cardEffects
                            sectionKey: "effects"
                            RowLayout {
                                Layout.fillWidth: true
                                ColumnLayout {
                                    spacing: 2
                                    Label { text: "Smooth Desktop Animations"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { text: "Enable window transitions and workspace animations"; color: root.textMuted; font.pixelSize: 12 }
                                }
                                Item { Layout.fillWidth: true }
                                WinSwitch {
                                    checkedState: backend ? backend.animationsEnabled : true
                                    onToggled: function(val) { backend.setAnimationsEnabled(val) }
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: root.borderSubtle }

                            RowLayout {
                                Layout.fillWidth: true
                                ColumnLayout {
                                    spacing: 2
                                    Label { text: "Reset Taskbar & Desktop Layout"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { text: "Restore the default SourceLess floating dock and start menu configuration"; color: root.textMuted; font.pixelSize: 12 }
                                }
                                Item { Layout.fillWidth: true }
                                ActionButton {
                                    labelText: "Restore Layout"
                                    onTriggered: backend.resetDesktopLayout()
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: root.borderSubtle }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 12
                                ColumnLayout {
                                    spacing: 2
                                    Label { text: "Startup Sound Chime"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { text: "Play the Obsidian Crystal chime automatically after signing in"; color: root.textMuted; font.pixelSize: 12 }
                                }
                                Item { Layout.fillWidth: true }
                                ActionButton {
                                    labelText: "Preview Chime"
                                    onTriggered: backend.previewStartupSound()
                                }
                                WinSwitch {
                                    checkedState: backend ? backend.startupSoundEnabled : true
                                    onToggled: function(val) { backend.setStartupSoundEnabled(val) }
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: root.borderSubtle }

                            RowLayout {
                                Layout.fillWidth: true
                                ColumnLayout {
                                    spacing: 2
                                    Label { text: "SourceLess Welcome Center"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { text: "Launch the interactive tour of security layers, Terminal Sandbox, and themes"; color: root.textMuted; font.pixelSize: 12 }
                                }
                                Item { Layout.fillWidth: true }
                                ActionButton {
                                    labelText: "Open Welcome Tour"
                                    onTriggered: backend.launchWelcomeCenter()
                                }
                            }
                        }

                        Item { height: 24 }
                    }
                }

                // -------------------------------------------------------------
                // PAGE 5: APPS (Sandboxed Flatpak Applications)
                // -------------------------------------------------------------
                ScrollView {
                    id: appsScroll
                    clip: true
                    contentWidth: availableWidth

                    ColumnLayout {
                        width: parent.width - 64
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 18

                        Item { height: 12 }

                        RowLayout {
                            Layout.fillWidth: true
                            Label {
                                text: "Apps"
                                color: root.textMain
                                font.pixelSize: 28
                                font.bold: true
                            }
                            Item { Layout.fillWidth: true }
                            ActionButton {
                                labelText: "Refresh List"
                                onTriggered: backend.refreshApps()
                            }
                            ActionButton {
                                labelText: "Check for Updates"
                                primary: true
                                onTriggered: backend.updateAllApps()
                            }
                        }

                        SettingCard {
                            id: cardApps
                            sectionKey: "apps"
                            Label {
                                text: "Installed Sandboxed Applications (" + (backend ? backend.installedApps.length : 0) + ")"
                                color: root.textMain
                                font.pixelSize: 15
                                font.bold: true
                            }
                            Label {
                                text: "All applications run inside isolated Flatpak containers. Core system apps are protected against removal."
                                color: root.textMuted
                                font.pixelSize: 12
                            }

                            Repeater {
                                model: backend ? backend.installedApps : []
                                delegate: ColumnLayout {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    spacing: 8

                                    Rectangle { Layout.fillWidth: true; height: 1; color: root.borderSubtle }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 12

                                        CyberIcon {
                                            iconName: "apps"
                                            width: 24; height: 24
                                        }

                                        ColumnLayout {
                                            spacing: 1
                                            Label {
                                                text: modelData.name
                                                color: root.textMain
                                                font.pixelSize: 14
                                                font.bold: true
                                            }
                                            Label {
                                                text: modelData.appId + "  •  v" + modelData.version + " (" + modelData.scope + ")"
                                                color: root.textMuted
                                                font.pixelSize: 12
                                            }
                                        }

                                        Item { Layout.fillWidth: true }

                                        ActionButton {
                                            labelText: "Open"
                                            onTriggered: backend.launchApp(modelData.appId)
                                        }

                                        ActionButton {
                                            labelText: modelData.protectedApp ? "System Core" : "Uninstall"
                                            danger: !modelData.protectedApp
                                            enabledBtn: !modelData.protectedApp
                                            onTriggered: backend.uninstallApp(modelData.appId)
                                        }
                                    }
                                }
                            }
                        }

                        Item { height: 24 }
                    }
                }

                // -------------------------------------------------------------
                // PAGE 6: TIME & LANGUAGE
                // -------------------------------------------------------------
                ScrollView {
                    id: timeScroll
                    clip: true
                    contentWidth: availableWidth

                    ColumnLayout {
                        width: parent.width - 64
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 18

                        Item { height: 12 }

                        Label {
                            text: "Time & language"
                            color: root.textMain
                            font.pixelSize: 28
                            font.bold: true
                        }

                        SettingCard {
                            id: cardDateTime
                            sectionKey: "datetime"
                            RowLayout {
                                Layout.fillWidth: true
                                CyberIcon { iconName: "time"; width: 28; height: 28 }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Label {
                                        text: backend ? backend.currentDateTime : ""
                                        color: root.textMain
                                        font.pixelSize: 18
                                        font.bold: true
                                    }
                                    Label {
                                        Layout.fillWidth: true
                                        wrapMode: Text.WordWrap
                                        text: backend ? ("Time zone: " + backend.timezone + "  •  NTP Synchronization: " + (backend.ntpEnabled ? "Active" : "Manual")) : ""
                                        color: root.textMuted
                                        font.pixelSize: 13
                                    }
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: root.borderSubtle }

                            RowLayout {
                                Layout.fillWidth: true
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Label { text: "Automatic date & time (NTP)"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { text: "Synchronize system clock automatically over network time servers"; color: root.textMuted; font.pixelSize: 12; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                                }
                                WinSwitch {
                                    checkedState: backend ? backend.ntpEnabled : true
                                    onToggled: function(val) { backend.setNtpEnabled(val) }
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: root.borderSubtle }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 14
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Label { text: "Time zone"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { text: "Choose your geographic region and daylight saving rules"; color: root.textMuted; font.pixelSize: 12; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                                }
                                WinComboBox {
                                    id: timezoneCombo
                                    Layout.preferredWidth: 250
                                    model: backend ? backend.availableTimezones : ["UTC"]
                                    currentIndex: {
                                        if (!backend || !backend.availableTimezones) return 0
                                        const idx = backend.availableTimezones.indexOf(backend.timezone)
                                        return idx >= 0 ? idx : 0
                                    }
                                    onActivated: function(index) {
                                        if (backend && backend.availableTimezones[index]) {
                                            backend.setTimezone(backend.availableTimezones[index])
                                        }
                                    }
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: root.borderSubtle }

                            RowLayout {
                                Layout.fillWidth: true
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Label { text: "24-hour clock format"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { text: "Display time using 24-hour military notation"; color: root.textMuted; font.pixelSize: 12 }
                                }
                                WinSwitch {
                                    checkedState: backend ? backend.use24Hour : true
                                    onToggled: function(val) { backend.setUse24Hour(val) }
                                }
                            }
                        }

                        Label { text: "Region & Language"; color: root.textMain; font.pixelSize: 16; font.bold: true }

                        SettingCard {
                            id: cardRegion
                            sectionKey: "region"

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 14
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Label { text: "System display language"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { text: "Menus, desktop environment, and KDE application language (re-login to apply everywhere)"; color: root.textMuted; font.pixelSize: 12; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                                }
                                WinComboBox {
                                    id: sysLangCombo
                                    Layout.preferredWidth: 250
                                    readonly property var langValues: ["en_US", "ro_RO", "en_GB", "de_DE", "fr_FR", "es_ES", "it_IT"]
                                    model: ["English (United States)", "Română (România)", "English (United Kingdom)", "Deutsch (Deutschland)", "Français (France)", "Español (España)", "Italiano (Italia)"]
                                    currentIndex: {
                                        if (!backend) return 0
                                        const cur = backend.systemLanguage
                                        const exact = langValues.indexOf(cur)
                                        if (exact >= 0) return exact
                                        for (let i = 0; i < langValues.length; i++) {
                                            if (langValues[i].startsWith(cur + "_")) return i
                                        }
                                        return 0
                                    }
                                    onActivated: function(index) {
                                        if (backend && langValues[index] !== undefined) {
                                            backend.setSystemLanguage(langValues[index])
                                        }
                                    }
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: root.borderSubtle }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 14
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Label { text: "Region & Regional Format"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { text: "Dates, numbers, currency, measurement units, and first day of week"; color: root.textMuted; font.pixelSize: 12; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                                }
                                WinComboBox {
                                    id: regionFormatCombo
                                    Layout.preferredWidth: 250
                                    readonly property var localeValues: ["ro_RO.UTF-8", "en_US.UTF-8", "en_GB.UTF-8", "de_DE.UTF-8", "fr_FR.UTF-8", "es_ES.UTF-8", "it_IT.UTF-8", "C.UTF-8"]
                                    model: ["România (ro_RO.UTF-8)", "United States (en_US.UTF-8)", "United Kingdom (en_GB.UTF-8)", "Deutschland (de_DE.UTF-8)", "France (fr_FR.UTF-8)", "España (es_ES.UTF-8)", "Italia (it_IT.UTF-8)", "POSIX / Neutral (C.UTF-8)"]
                                    currentIndex: {
                                        if (!backend) return 0
                                        const idx = localeValues.indexOf(backend.regionalFormat)
                                        return idx >= 0 ? idx : 1
                                    }
                                    onActivated: function(index) {
                                        if (backend && localeValues[index] !== undefined) {
                                            backend.setRegionalFormat(localeValues[index])
                                        }
                                    }
                                }
                            }
                        }

                        Label { text: "Keyboard Layout"; color: root.textMain; font.pixelSize: 16; font.bold: true }

                        SettingCard {
                            id: cardKeyboard
                            sectionKey: "keyboard"
                            Label {
                                text: "Active keyboard layout: " + (backend ? backend.keyboardLayout.toUpperCase() : "US")
                                color: root.textMain
                                font.pixelSize: 14
                                font.bold: true
                            }
                            Label {
                                text: "Select your preferred keyboard input layout (when dual layout is selected, switch with Alt+Shift)"
                                color: root.textMuted
                                font.pixelSize: 12
                            }

                            Flow {
                                Layout.fillWidth: true
                                spacing: 10

                                Repeater {
                                    model: [
                                        { code: "us", label: "English (US)" },
                                        { code: "ro", label: "Română (Standard)" },
                                        { code: "us,ro", label: "US + Română (Dual)" },
                                        { code: "gb", label: "English (UK)" },
                                        { code: "de", label: "Deutsch (DE)" },
                                        { code: "fr", label: "Français (FR)" },
                                        { code: "es", label: "Español (ES)" },
                                        { code: "it", label: "Italiano (IT)" }
                                    ]
                                    delegate: ActionButton {
                                        required property var modelData
                                        labelText: modelData.label
                                        primary: backend && backend.keyboardLayout === modelData.code
                                        onTriggered: backend.setKeyboardLayout(modelData.code)
                                    }
                                }
                            }
                        }

                        Item { height: 24 }
                    }
                }

                // -------------------------------------------------------------
                // PAGE 7: PRIVACY & SECURITY (Color-Coded Posture + Live Tools)
                // -------------------------------------------------------------
                ScrollView {
                    id: securityScroll
                    clip: true
                    contentWidth: availableWidth

                    ColumnLayout {
                        width: parent.width - 64
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 18

                        Item { height: 12 }

                        RowLayout {
                            Layout.fillWidth: true
                            Label {
                                text: "Privacy & security"
                                color: root.textMain
                                font.pixelSize: 28
                                font.bold: true
                            }
                            Item { Layout.fillWidth: true }
                            ActionButton {
                                labelText: "Refresh Status"
                                onTriggered: backend.refreshSecurity()
                            }
                        }

                        // Top Security Posture Card (Turns RED when Modified / Negative!)
                        SettingCard {
                            id: cardPosture
                            sectionKey: "posture"
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 16

                                Rectangle {
                                    readonly property bool secOk: backend ? backend.overallSecurityOk : true
                                    width: 56
                                    height: 56
                                    radius: 14
                                    color: secOk ? Qt.rgba(0.16, 0.76, 0.63, 0.18) : Qt.rgba(0.95, 0.33, 0.43, 0.20)
                                    border.color: secOk ? root.statusGreen : root.statusRed
                                    border.width: 1

                                    CyberIcon {
                                        anchors.centerIn: parent
                                        iconName: (backend && !backend.overallSecurityOk) ? "security-low" : "security-high"
                                        width: 32; height: 32
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 4
                                    Label {
                                        text: (backend && !backend.overallSecurityOk)
                                              ? ("Security Warning: System State Modified (" + backend.securityScore + "%)")
                                              : ("SourceLess Security Policy is Enforced (" + (backend ? backend.securityScore : 100) + "%)")
                                        color: (backend && !backend.overallSecurityOk) ? root.statusRed : root.statusGreen
                                        font.pixelSize: 17
                                        font.bold: true
                                    }
                                    Label {
                                        text: (backend && !backend.overallSecurityOk)
                                              ? "One or more security seals are unsealed (Sudo / Wheel privilege or Support Terminal active). Review red indicators below."
                                              : "All mandatory lockdown controls, read-only OSTree verification, and YARA malware shields are intact."
                                        color: root.textMuted
                                        font.pixelSize: 13
                                        wrapMode: Text.WordWrap
                                        Layout.fillWidth: true
                                    }
                                }
                            }

                            WinProgressBar {
                                percentValue: backend ? backend.securityScore : 100
                                barColor: (backend && !backend.overallSecurityOk) ? root.statusRed : root.statusGreen
                            }
                        }

                        // Active Protection Layers (Every Negative State is RED!)
                        Label { text: "Active Protection Layers (Real-Time Telemetry)"; color: root.textMain; font.pixelSize: 16; font.bold: true }

                        SettingCard {
                            id: cardTelemetry
                            sectionKey: "telemetry"
                            GridLayout {
                                Layout.fillWidth: true
                                columns: 2
                                columnSpacing: 24
                                rowSpacing: 12

                                Label { text: "System Image & Tamper Seal"; color: root.textMuted; font.pixelSize: 13 }
                                Label {
                                    text: backend ? backend.systemIntegrity : ""
                                    color: (backend && backend.isTampered) ? root.statusRed : root.statusGreen
                                    font.pixelSize: 13; font.bold: true
                                }

                                Label { text: "Interactive Terminal Gate"; color: root.textMuted; font.pixelSize: 13 }
                                Label {
                                    text: (backend && backend.supportSessionActive) ? "UNSEALED (Support Shell Permitted)" : "Locked (Kiosk Policy Enforced)"
                                    color: (backend && backend.supportSessionActive) ? root.statusRed : root.statusGreen
                                    font.pixelSize: 13; font.bold: true
                                }

                                Label { text: "SELinux Access Control"; color: root.textMuted; font.pixelSize: 13 }
                                Label {
                                    text: backend ? backend.selinuxStatus : ""
                                    color: (backend && !backend.selinuxOk) ? root.statusRed : root.statusGreen
                                    font.pixelSize: 13; font.bold: true
                                }

                                Label { text: "Kernel Lockdown Mode"; color: root.textMuted; font.pixelSize: 13 }
                                Label {
                                    text: backend ? backend.lockdownMode : ""
                                    color: (backend && !backend.lockdownOk) ? root.statusRed : root.statusGreen
                                    font.pixelSize: 13; font.bold: true
                                }

                                Label { text: "SourceLess Real-Time YARA Shield"; color: root.textMuted; font.pixelSize: 13 }
                                Label {
                                    text: backend && backend.shieldActive ? "Active (Monitoring ~/Downloads & Autostart)" : "STOPPED (Unprotected)"
                                    color: backend && backend.shieldActive ? root.statusGreen : root.statusRed
                                    font.pixelSize: 13; font.bold: true
                                }

                                Label { text: "Telemetry & Remote Support Agent"; color: root.textMuted; font.pixelSize: 13 }
                                Label {
                                    text: backend && backend.clientActive ? "Connected (Enrolled HWID)" : "Offline / Disconnected"
                                    color: backend && backend.clientActive ? root.statusGreen : root.statusRed
                                    font.pixelSize: 13; font.bold: true
                                }

                                Label { text: "DNS-over-TLS & Malware Filtering"; color: root.textMuted; font.pixelSize: 13 }
                                Label {
                                    text: backend ? backend.dnsStatus : ""
                                    color: root.statusGreen
                                    font.pixelSize: 13; font.bold: true
                                }
                            }
                        }

                        // On-Demand YARA Threat Scanner Card
                        Label { text: "Endpoint Malware & Infostealer Scanner (YARA)"; color: root.textMain; font.pixelSize: 16; font.bold: true }

                        SettingCard {
                            id: cardScanner
                            sectionKey: "scanner"
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 14
                                CyberIcon { iconName: "security-scan"; width: 26; height: 26 }
                                ColumnLayout {
                                    spacing: 2
                                    Label { text: "On-Demand Downloads & Home Threat Scan"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label {
                                        text: backend ? backend.lastScanResult : ""
                                        color: (backend && backend.lastScanResult.startsWith("ALERT:")) ? root.statusRed : root.statusGreen
                                        font.pixelSize: 12
                                        font.bold: true
                                    }
                                }
                                Item { Layout.fillWidth: true }
                                ActionButton {
                                    labelText: "Scan Now"
                                    primary: true
                                    onTriggered: backend.runQuickSecurityScan()
                                }
                            }
                        }

                        // Active Security Events / Findings
                        Label { text: "Security Audit Findings"; color: root.textMain; font.pixelSize: 16; font.bold: true }

                        SettingCard {
                            id: cardAudit
                            sectionKey: "audit"
                            Repeater {
                                model: backend ? backend.securityEvents : []
                                delegate: RowLayout {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    spacing: 10

                                    Rectangle {
                                        width: 8; height: 8; radius: 4
                                        color: modelData.severity === "critical" ? root.statusRed : (modelData.severity === "warning" ? root.statusAmber : root.statusGreen)
                                    }

                                    Label {
                                        Layout.fillWidth: true
                                        text: modelData.title
                                        color: modelData.severity === "critical" ? root.statusRed : root.textMain
                                        font.pixelSize: 13
                                        font.bold: modelData.severity === "critical"
                                    }
                                }
                            }
                        }

                        // Isolated Terminal Sandbox
                        Label { text: "Isolated Terminal Sandbox"; color: root.textMain; font.pixelSize: 16; font.bold: true }

                        SettingCard {
                            id: cardSandbox
                            sectionKey: "sandbox"
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 14
                                CyberIcon { iconName: "terminal"; width: 26; height: 26 }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Label {
                                        text: "Terminal Sandbox (Ubuntu 24.04 CLI)"
                                        color: root.textMain
                                        font.pixelSize: 14
                                        font.bold: true
                                    }
                                    Label {
                                        Layout.fillWidth: true
                                        wrapMode: Text.WordWrap
                                        text: "Isolated Linux terminal for installing tools and running commands safely. Shares only ~/Sandbox and stops automatically when closed (0 MB RAM)."
                                        color: root.textMuted
                                        font.pixelSize: 12
                                    }
                                }
                                RowLayout {
                                    spacing: 8
                                    ActionButton {
                                        labelText: "Open Terminal"
                                        onTriggered: backend.launchTerminalSandbox()
                                    }
                                    ActionButton {
                                        labelText: "~/Sandbox Folder"
                                        onTriggered: backend.openSandboxFolder()
                                    }
                                    ActionButton {
                                        labelText: "Reset Sandbox"
                                        onTriggered: backend.resetTerminalSandbox()
                                    }
                                }
                            }
                        }

                        // Authorized Technical Support
                        Label { text: "Authorized Technical Support"; color: root.textMain; font.pixelSize: 16; font.bold: true }

                        SettingCard {
                            id: cardSupport
                            sectionKey: "support"
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 14
                                CyberIcon { iconName: "terminal"; width: 26; height: 26 }
                                ColumnLayout {
                                    spacing: 2
                                    Label { text: "Emergency Technician Terminal"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { text: "Requires today's cryptographic support authorization key. Unsealing triggers tamper telemetry."; color: root.textMuted; font.pixelSize: 12 }
                                }
                                Item { Layout.fillWidth: true }
                                ActionButton {
                                    labelText: "Authorize Support Shell"
                                    onTriggered: backend.launchEmergencyTerminal()
                                }
                            }
                        }

                        SettingCard {
                            id: cardSafeMode
                            sectionKey: "safemode"
                            property bool confirmSafeModeReboot: false

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 12

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 14
                                    CyberIcon { iconName: "shield"; width: 26; height: 26 }
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 2
                                        Label {
                                            text: backend.safeModeActive ? "Safe Mode & Recovery (Active Session)" : "Safe Mode & System Recovery"
                                            color: backend.safeModeActive ? "#fbbf24" : root.textMain
                                            font.pixelSize: 14
                                            font.bold: true
                                        }
                                        Label {
                                            text: backend.safeModeActive
                                                  ? "Booted with NVIDIA drivers blacklisted and automatic rollback paused. Use recovery tools or reboot normally."
                                                  : "Boot once with proprietary NVIDIA modules blacklisted, default 100% iGPU display fallback, and interactive repair tools."
                                            color: root.textMuted
                                            font.pixelSize: 12
                                            wrapMode: Text.WordWrap
                                            Layout.fillWidth: true
                                        }
                                    }
                                    ActionButton {
                                        labelText: "Open Recovery Tools"
                                        onTriggered: backend.launchSafeModeAssistant()
                                    }
                                    ActionButton {
                                        visible: !cardSafeMode.confirmSafeModeReboot
                                        labelText: backend.safeModeActive ? "Reboot Normally" : "Restart in Safe Mode"
                                        onTriggered: {
                                            if (backend.safeModeActive) {
                                                backend.rebootNormallyFromSafeMode()
                                            } else {
                                                cardSafeMode.confirmSafeModeReboot = true
                                            }
                                        }
                                    }
                                }

                                RowLayout {
                                    visible: cardSafeMode.confirmSafeModeReboot
                                    Layout.fillWidth: true
                                    spacing: 10
                                    Label {
                                        text: "Stage one-shot Safe Mode GRUB entry and reboot immediately?"
                                        color: "#fbbf24"
                                        font.pixelSize: 12
                                        font.bold: true
                                    }
                                    Item { Layout.fillWidth: true }
                                    ActionButton {
                                        labelText: "Cancel"
                                        onTriggered: cardSafeMode.confirmSafeModeReboot = false
                                    }
                                    ActionButton {
                                        labelText: "Confirm Safe Mode Reboot"
                                        onTriggered: {
                                            cardSafeMode.confirmSafeModeReboot = false
                                            backend.rebootIntoSafeMode()
                                        }
                                    }
                                }
                            }
                        }

                        Item { height: 24 }
                    }
                }

                // -------------------------------------------------------------
                // PAGE 8: ACCESSIBILITY (Vision, Pointer, Keyboard, Hearing)
                // -------------------------------------------------------------
                ScrollView {
                    id: accessibilityScroll
                    clip: true
                    contentWidth: availableWidth

                    ColumnLayout {
                        width: parent.width - 64
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 18

                        Item { height: 12 }

                        RowLayout {
                            Layout.fillWidth: true
                            Label {
                                text: "Accessibility"
                                color: root.textMain
                                font.pixelSize: 28
                                font.bold: true
                            }
                            Item { Layout.fillWidth: true }
                            ActionButton {
                                labelText: "Refresh"
                                onTriggered: backend.refreshAccessibility()
                            }
                        }

                        // 1. VISION & DISPLAY ASSISTANCE
                        Label { text: "Vision & Display Assistance"; color: root.textMain; font.pixelSize: 16; font.bold: true }

                        SettingCard {
                            id: cardAccVision
                            sectionKey: "acc-vision"

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 14
                                CyberIcon { iconName: "accessibility"; width: 24; height: 24 }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Label { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: "Screen Magnifier (Zoom)"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: "Magnify the screen (Meta+= / Meta+- shortcuts)"; color: root.textMuted; font.pixelSize: 12 }
                                }
                                ActionButton { implicitWidth: 80; labelText: "Zoom −"; onTriggered: backend.zoomScreen(-1) }
                                ActionButton { implicitWidth: 80; labelText: "100%"; onTriggered: backend.zoomScreen(0) }
                                ActionButton { implicitWidth: 80; labelText: "Zoom +"; primary: true; onTriggered: backend.zoomScreen(1) }
                                WinSwitch {
                                    checkedState: backend ? backend.screenZoomEnabled : false
                                    onToggled: function(val) { backend.setScreenZoomEnabled(val) }
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: root.borderSubtle }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 14
                                CyberIcon { iconName: "display"; width: 24; height: 24 }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Label { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: "Color Blindness Filter"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: "Apply real-time GPU color correction for color vision deficiencies"; color: root.textMuted; font.pixelSize: 12 }
                                }
                                WinComboBox {
                                    id: cbCombo
                                    implicitWidth: 210
                                    model: [
                                        "Off (Normal Vision)",
                                        "Protanopia (Red-Weak)",
                                        "Deuteranopia (Green-Weak)",
                                        "Tritanopia (Blue-Weak)",
                                        "Monochrome (Grayscale)"
                                    ]
                                    currentIndex: backend ? backend.colorBlindnessMode : 0
                                    onActivated: function(index) {
                                        if (backend) backend.setColorBlindnessMode(index)
                                    }
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: root.borderSubtle }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 14
                                CyberIcon { iconName: "night-light"; width: 24; height: 24 }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Label { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: "High Contrast (Invert Colors)"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: "Invert workspace colors across all windows for maximum legibility"; color: root.textMuted; font.pixelSize: 12 }
                                }
                                WinSwitch {
                                    checkedState: backend ? backend.invertScreenEnabled : false
                                    onToggled: function(val) { backend.setInvertScreenEnabled(val) }
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: root.borderSubtle }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 14
                                CyberIcon { iconName: "audio-speakers"; width: 24; height: 24 }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Label { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: "Screen Reader (Orca)"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: "Read menus, windows, and focused controls aloud (Meta+Alt+S)"; color: root.textMuted; font.pixelSize: 12 }
                                }
                                WinSwitch {
                                    checkedState: backend ? backend.screenReaderEnabled : false
                                    onToggled: function(val) { backend.setScreenReaderEnabled(val) }
                                }
                            }
                        }

                        // 2. POINTER & CURSOR AIDS
                        Label { text: "Pointer & Cursor Aids"; color: root.textMain; font.pixelSize: 16; font.bold: true }

                        SettingCard {
                            id: cardAccCursor
                            sectionKey: "acc-cursor"

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 14
                                CyberIcon { iconName: "mouse"; width: 24; height: 24 }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Label { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: "Mouse Pointer Size"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: "Scale cursor size for better visibility (" + (backend ? backend.cursorSize : 24) + " px)"; color: root.textMuted; font.pixelSize: 12 }
                                }
                                WinComboBox {
                                    id: cursorSizeCombo
                                    readonly property var sizes: [24, 32, 36, 48, 64]
                                    model: ["24 px (Default)", "32 px (Medium)", "36 px (Large)", "48 px (Extra Large)", "64 px (Huge)"]
                                    currentIndex: {
                                        if (!backend) return 0
                                        const idx = sizes.indexOf(backend.cursorSize)
                                        return idx >= 0 ? idx : 0
                                    }
                                    onActivated: function(index) {
                                        if (backend && sizes[index] !== undefined) {
                                            backend.setCursorSize(sizes[index])
                                        }
                                    }
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: root.borderSubtle }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 14
                                CyberIcon { iconName: "mouse"; width: 24; height: 24 }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Label { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: "Shake Cursor to Find It"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: "Temporarily enlarge the mouse pointer when shaken back and forth"; color: root.textMuted; font.pixelSize: 12 }
                                }
                                WinSwitch {
                                    checkedState: backend ? backend.shakeCursorEnabled : true
                                    onToggled: function(val) { backend.setShakeCursorEnabled(val) }
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: root.borderSubtle }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 14
                                CyberIcon { iconName: "mouse"; width: 24; height: 24 }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Label { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: "Locate Mouse Pointer (Highlight Ring)"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: "Draw an animated target ring around the cursor when Meta+Ctrl is pressed"; color: root.textMuted; font.pixelSize: 12 }
                                }
                                WinSwitch {
                                    checkedState: backend ? backend.trackMouseEnabled : false
                                    onToggled: function(val) { backend.setTrackMouseEnabled(val) }
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: root.borderSubtle }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 14
                                CyberIcon { iconName: "mouse"; width: 24; height: 24 }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Label { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: "Mouse Keys (NumPad Control)"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: "Move the cursor and click using the numeric keypad (Shift+NumLock)"; color: root.textMuted; font.pixelSize: 12 }
                                }
                                WinSwitch {
                                    checkedState: backend ? backend.mouseKeysEnabled : false
                                    onToggled: function(val) { backend.setMouseKeysEnabled(val) }
                                }
                            }
                        }

                        // 3. KEYBOARD ACCESSIBILITY FILTERS
                        Label { text: "Keyboard Accessibility Filters"; color: root.textMain; font.pixelSize: 16; font.bold: true }

                        SettingCard {
                            id: cardAccKeyboard
                            sectionKey: "acc-keyboard"

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 14
                                CyberIcon { iconName: "accessibility"; width: 24; height: 24 }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Label { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: "Sticky Keys"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: "Press shortcut keys like Ctrl, Alt, or Shift one key at a time"; color: root.textMuted; font.pixelSize: 12 }
                                }
                                WinSwitch {
                                    checkedState: backend ? backend.stickyKeysEnabled : false
                                    onToggled: function(val) { backend.setStickyKeys(val, backend ? backend.stickyKeysLock : true) }
                                }
                            }

                            RowLayout {
                                visible: backend ? backend.stickyKeysEnabled : false
                                Layout.fillWidth: true
                                Layout.leftMargin: 38
                                spacing: 14
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Label { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: "Lock modifier keys when pressed twice"; color: root.textMain; font.pixelSize: 13 }
                                    Label { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: "Keep Ctrl, Alt, or Shift latched until pressed a third time"; color: root.textMuted; font.pixelSize: 11 }
                                }
                                WinSwitch {
                                    checkedState: backend ? backend.stickyKeysLock : true
                                    onToggled: function(val) { backend.setStickyKeys(backend ? backend.stickyKeysEnabled : true, val) }
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: root.borderSubtle }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 14
                                CyberIcon { iconName: "time"; width: 24; height: 24 }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Label { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: "Slow Keys (Acceptance Delay)"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: "Hold a key for " + (backend ? backend.slowKeysDelay : 500) + " ms before it registers to prevent accidental taps"; color: root.textMuted; font.pixelSize: 12 }
                                }
                                WinSlider {
                                    from: 100; to: 2000; stepSize: 50
                                    value: backend ? backend.slowKeysDelay : 500
                                    Layout.preferredWidth: 180
                                    onMoved: backend.setSlowKeys(backend ? backend.slowKeysEnabled : true, Math.round(value))
                                }
                                WinSwitch {
                                    checkedState: backend ? backend.slowKeysEnabled : false
                                    onToggled: function(val) { backend.setSlowKeys(val, backend ? backend.slowKeysDelay : 500) }
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: root.borderSubtle }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 14
                                CyberIcon { iconName: "time"; width: 24; height: 24 }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Label { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: "Bounce Keys (Debounce Filter)"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: "Ignore repeated keystrokes faster than " + (backend ? backend.bounceKeysDelay : 500) + " ms"; color: root.textMuted; font.pixelSize: 12 }
                                }
                                WinSlider {
                                    from: 100; to: 2000; stepSize: 50
                                    value: backend ? backend.bounceKeysDelay : 500
                                    Layout.preferredWidth: 180
                                    onMoved: backend.setBounceKeys(backend ? backend.bounceKeysEnabled : true, Math.round(value))
                                }
                                WinSwitch {
                                    checkedState: backend ? backend.bounceKeysEnabled : false
                                    onToggled: function(val) { backend.setBounceKeys(val, backend ? backend.bounceKeysDelay : 500) }
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: root.borderSubtle }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 14
                                CyberIcon { iconName: "audio-high"; width: 24; height: 24 }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Label { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: "Toggle Keys Audible Cue"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: "Play a tone whenever Caps Lock, Num Lock, or Scroll Lock changes"; color: root.textMuted; font.pixelSize: 12 }
                                }
                                WinSwitch {
                                    checkedState: backend ? backend.toggleKeysBeep : false
                                    onToggled: function(val) { backend.setToggleKeysBeep(val) }
                                }
                            }
                        }

                        // 4. HEARING & SYSTEM BELL ALERTS
                        Label { text: "Hearing & Visual Bell Alerts"; color: root.textMain; font.pixelSize: 16; font.bold: true }

                        SettingCard {
                            id: cardAccBell
                            sectionKey: "acc-bell"

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 14
                                CyberIcon { iconName: "audio-speakers"; width: 24; height: 24 }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Label { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: "Audible System Bell"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: "Enable standard audio bell sounds on desktop alerts and notifications"; color: root.textMuted; font.pixelSize: 12 }
                                }
                                WinSwitch {
                                    checkedState: backend ? backend.systemBellEnabled : false
                                    onToggled: function(val) {
                                        backend.setBellSettings(val, backend ? backend.visibleBellEnabled : false, backend ? backend.visibleBellInvert : true)
                                    }
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: root.borderSubtle }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 14
                                CyberIcon { iconName: "display"; width: 24; height: 24 }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Label { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: "Visual Bell (Flash Screen)"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: "Flash the display visually whenever a system bell notification occurs"; color: root.textMuted; font.pixelSize: 12 }
                                }
                                WinSwitch {
                                    checkedState: backend ? backend.visibleBellEnabled : false
                                    onToggled: function(val) {
                                        backend.setBellSettings(backend ? backend.systemBellEnabled : false, val, backend ? backend.visibleBellInvert : true)
                                    }
                                }
                            }

                            RowLayout {
                                visible: backend ? backend.visibleBellEnabled : false
                                Layout.fillWidth: true
                                Layout.leftMargin: 38
                                spacing: 14
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Label { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: "Invert screen colors during visual flash"; color: root.textMain; font.pixelSize: 13 }
                                    Label { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: "Use full-screen color inversion instead of a color overlay flash"; color: root.textMuted; font.pixelSize: 11 }
                                }
                                WinSwitch {
                                    checkedState: backend ? backend.visibleBellInvert : true
                                    onToggled: function(val) {
                                        backend.setBellSettings(backend ? backend.systemBellEnabled : false, backend ? backend.visibleBellEnabled : true, val)
                                    }
                                }
                            }
                        }

                        Item { height: 24 }
                    }
                }

                // -------------------------------------------------------------
                // PAGE 9: USER ACCOUNT & PROFILE
                // -------------------------------------------------------------
                ScrollView {
                    id: userScroll
                    clip: true
                    contentWidth: availableWidth

                    Connections {
                        target: backend
                        function onSystemInfoChanged() {
                            if (backend) {
                                if (!fullNameInput.activeFocus) fullNameInput.text = backend.userFullName
                                if (!emailInput.activeFocus) emailInput.text = backend.userEmail
                            }
                        }
                    }

                    ColumnLayout {
                        width: parent.width - 64
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 18

                        Item { height: 12 }

                        RowLayout {
                            Layout.fillWidth: true
                            Label {
                                text: "User Account & Profile"
                                color: root.textMain
                                font.pixelSize: 28
                                font.bold: true
                            }
                            Item { Layout.fillWidth: true }
                            ActionButton {
                                labelText: "Refresh"
                                onTriggered: backend.refreshUserProfile()
                            }
                        }

                        Label { text: "Profile Picture, Name & Email"; color: root.textMain; font.pixelSize: 16; font.bold: true }

                        SettingCard {
                            id: cardUserProfile
                            sectionKey: "user-profile"

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 18

                                KirigamiComponents.Avatar {
                                    id: pageAvatarPreview
                                    width: 76
                                    height: 76
                                    Layout.preferredWidth: 76
                                    Layout.preferredHeight: 76
                                    source: (backend && backend.userAvatar !== "") ? backend.userAvatar : kuser.faceIconUrl
                                    name: (backend && backend.userFullName !== "") ? backend.userFullName : kuser.fullName
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 4

                                    Label {
                                        text: (backend && backend.userFullName !== "") ? backend.userFullName : kuser.fullName
                                        color: root.textMain
                                        font.pixelSize: 18
                                        font.bold: true
                                    }

                                    Label {
                                        Layout.fillWidth: true
                                        wrapMode: Text.WordWrap
                                        text: backend
                                            ? (backend.userName + "@" + backend.hostname + (backend.userEmail !== "" ? ("  •  " + backend.userEmail) : "  •  Standard Desktop Account"))
                                            : "User Account"
                                        color: root.textMuted
                                        font.pixelSize: 13
                                    }

                                    Flow {
                                        Layout.fillWidth: true
                                        Layout.topMargin: 6
                                        spacing: 8

                                        ActionButton {
                                            labelText: "Change Picture..."
                                            primary: true
                                            onTriggered: backend.chooseUserAvatar()
                                        }

                                        ActionButton {
                                            labelText: "Reset Picture"
                                            enabledBtn: backend ? (backend.userAvatar !== "") : false
                                            onTriggered: backend.clearUserAvatar()
                                        }
                                    }
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: root.borderSubtle }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 12

                                ColumnLayout {
                                    Layout.preferredWidth: 190
                                    spacing: 2
                                    Label { text: "Full Name"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { text: "Shown at login and desktop"; color: root.textMuted; font.pixelSize: 12 }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    height: 36
                                    radius: 6
                                    color: root.bgInput
                                    border.color: fullNameInput.activeFocus ? root.brandHighlight : root.borderSubtle
                                    border.width: 1

                                    TextField {
                                        id: fullNameInput
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 10
                                        text: backend ? backend.userFullName : ""
                                        placeholderText: "Enter display name"
                                        placeholderTextColor: root.textMuted
                                        color: root.textMain
                                        font.pixelSize: 13
                                        background: Item {}
                                        onAccepted: backend.setUserFullName(text)
                                    }
                                }

                                ActionButton {
                                    labelText: "Save Name"
                                    primary: true
                                    onTriggered: backend.setUserFullName(fullNameInput.text)
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: root.borderSubtle }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 12

                                ColumnLayout {
                                    Layout.preferredWidth: 190
                                    spacing: 2
                                    Label { text: "Email Address"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { text: "Optional account contact info"; color: root.textMuted; font.pixelSize: 12 }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    height: 36
                                    radius: 6
                                    color: root.bgInput
                                    border.color: emailInput.activeFocus ? root.brandHighlight : root.borderSubtle
                                    border.width: 1

                                    TextField {
                                        id: emailInput
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 10
                                        text: backend ? backend.userEmail : ""
                                        placeholderText: "name@example.com"
                                        placeholderTextColor: root.textMuted
                                        color: root.textMain
                                        font.pixelSize: 13
                                        background: Item {}
                                        onAccepted: backend.setUserEmail(text)
                                    }
                                }

                                ActionButton {
                                    labelText: "Save Email"
                                    onTriggered: backend.setUserEmail(emailInput.text)
                                }
                            }
                        }

                        Label { text: "Password & Authentication"; color: root.textMain; font.pixelSize: 16; font.bold: true }

                        SettingCard {
                            id: cardUserPassword
                            sectionKey: "user-password"

                            Label {
                                text: "Change Account Password"
                                color: root.textMain
                                font.pixelSize: 15
                                font.bold: true
                            }
                            Label {
                                Layout.fillWidth: true
                                wrapMode: Text.WordWrap
                                text: "Update the login password for your SourceLess OS user account (" + (backend ? backend.userName : "user") + ")."
                                color: root.textMuted
                                font.pixelSize: 12
                            }

                            GridLayout {
                                Layout.fillWidth: true
                                columns: 2
                                columnSpacing: 14
                                rowSpacing: 10

                                Label { text: "Current Password"; color: root.textMuted; font.pixelSize: 13; Layout.preferredWidth: 190 }
                                Rectangle {
                                    Layout.fillWidth: true
                                    height: 36
                                    radius: 6
                                    color: root.bgInput
                                    border.color: curPassInput.activeFocus ? root.brandHighlight : root.borderSubtle
                                    border.width: 1

                                    TextField {
                                        id: curPassInput
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 10
                                        echoMode: TextInput.Password
                                        placeholderText: "Enter current password"
                                        placeholderTextColor: root.textMuted
                                        color: root.textMain
                                        font.pixelSize: 13
                                        background: Item {}
                                    }
                                }

                                Label { text: "New Password"; color: root.textMuted; font.pixelSize: 13; Layout.preferredWidth: 190 }
                                Rectangle {
                                    Layout.fillWidth: true
                                    height: 36
                                    radius: 6
                                    color: root.bgInput
                                    border.color: newPassInput.activeFocus ? root.brandHighlight : root.borderSubtle
                                    border.width: 1

                                    TextField {
                                        id: newPassInput
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 10
                                        echoMode: TextInput.Password
                                        placeholderText: "Minimum 6 characters"
                                        placeholderTextColor: root.textMuted
                                        color: root.textMain
                                        font.pixelSize: 13
                                        background: Item {}
                                    }
                                }

                                Label { text: "Confirm New Password"; color: root.textMuted; font.pixelSize: 13; Layout.preferredWidth: 190 }
                                Rectangle {
                                    Layout.fillWidth: true
                                    height: 36
                                    radius: 6
                                    color: root.bgInput
                                    border.color: confirmPassInput.activeFocus ? root.brandHighlight : root.borderSubtle
                                    border.width: 1

                                    TextField {
                                        id: confirmPassInput
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 10
                                        echoMode: TextInput.Password
                                        placeholderText: "Re-enter new password"
                                        placeholderTextColor: root.textMuted
                                        color: root.textMain
                                        font.pixelSize: 13
                                        background: Item {}
                                        onAccepted: {
                                            if (backend && backend.changeUserPassword(curPassInput.text, newPassInput.text, confirmPassInput.text)) {
                                                curPassInput.text = ""
                                                newPassInput.text = ""
                                                confirmPassInput.text = ""
                                            }
                                        }
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                Item { Layout.fillWidth: true }
                                ActionButton {
                                    labelText: "Update Password"
                                    primary: true
                                    onTriggered: {
                                        if (backend && backend.changeUserPassword(curPassInput.text, newPassInput.text, confirmPassInput.text)) {
                                            curPassInput.text = ""
                                            newPassInput.text = ""
                                            confirmPassInput.text = ""
                                        }
                                    }
                                }
                            }
                        }

                        Label { text: "Session & Sign-in Controls"; color: root.textMain; font.pixelSize: 16; font.bold: true }

                        SettingCard {
                            id: cardUserSession
                            sectionKey: "user-session"

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 14

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Label { text: "Lock Screen or Sign Out"; color: root.textMain; font.pixelSize: 14; font.bold: true }
                                    Label { text: "Lock your desktop immediately or end your active session"; color: root.textMuted; font.pixelSize: 12; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                                }

                                ActionButton {
                                    labelText: "Lock Screen"
                                    onTriggered: backend.lockScreenSession()
                                }

                                ActionButton {
                                    labelText: "Sign Out"
                                    danger: true
                                    onTriggered: backend.logoutSession()
                                }
                            }
                        }

                        Item { height: 24 }
                    }
                }
                }
                }
            }
        }

        // Continuous 4-Corner Rounded Border Overlay
        Rectangle {
            anchors.fill: parent
            radius: root.windowRadius
            color: "transparent"
            border.color: root.borderSubtle
            border.width: root.windowRadius > 0 ? 1 : 0
        }

        // Edge & Corner System Resize Handles (Active when Windowed)
        MouseArea {
            visible: root.visibility !== Window.Maximized
            anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom
            anchors.topMargin: 12; anchors.bottomMargin: 12
            width: 5
            cursorShape: Qt.SizeHorCursor
            onPressed: root.startSystemResize(Qt.LeftEdge)
        }
        MouseArea {
            visible: root.visibility !== Window.Maximized
            anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: parent.bottom
            anchors.topMargin: 12; anchors.bottomMargin: 12
            width: 5
            cursorShape: Qt.SizeHorCursor
            onPressed: root.startSystemResize(Qt.RightEdge)
        }
        MouseArea {
            visible: root.visibility !== Window.Maximized
            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
            anchors.leftMargin: 12; anchors.rightMargin: 130
            height: 5
            cursorShape: Qt.SizeVerCursor
            onPressed: root.startSystemResize(Qt.TopEdge)
        }
        MouseArea {
            visible: root.visibility !== Window.Maximized
            anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right
            anchors.leftMargin: 12; anchors.rightMargin: 12
            height: 5
            cursorShape: Qt.SizeVerCursor
            onPressed: root.startSystemResize(Qt.BottomEdge)
        }
        MouseArea {
            visible: root.visibility !== Window.Maximized
            anchors.right: parent.right; anchors.bottom: parent.bottom
            width: 14; height: 14
            cursorShape: Qt.SizeFDiagCursor
            onPressed: root.startSystemResize(Qt.RightEdge | Qt.BottomEdge)
        }
        MouseArea {
            visible: root.visibility !== Window.Maximized
            anchors.left: parent.left; anchors.bottom: parent.bottom
            width: 14; height: 14
            cursorShape: Qt.SizeBDiagCursor
            onPressed: root.startSystemResize(Qt.LeftEdge | Qt.BottomEdge)
        }
    }
}
