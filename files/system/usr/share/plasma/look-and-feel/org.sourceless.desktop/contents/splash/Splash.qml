import QtQuick
import QtQuick.Layouts

Item {
    id: root
    anchors.fill: parent

    // Frame sequence configuration (125 frames: 000 to 124)
    property int totalFrames: 125
    property int currentFrame: 0

    function getFrameName(index) {
        if (index < 10) return "00" + index;
        if (index < 100) return "0" + index;
        return "" + index;
    }

    // Deep obsidian atmospheric backdrop
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#05070E" }
            GradientStop { position: 0.5; color: "#080C18" }
            GradientStop { position: 1.0; color: "#04060B" }
        }
    }

    // Subtle breathing cyber halo rings
    Rectangle {
        id: outerGlowRing
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -42
        width: 280
        height: 280
        radius: 140
        color: Qt.rgba(0.376, 0.329, 0.949, 0.12)
        border.width: 1
        border.color: Qt.rgba(0.451, 0.408, 0.969, 0.25)

        SequentialAnimation on scale {
            loops: Animation.Infinite
            NumberAnimation { from: 0.94; to: 1.06; duration: 1800; easing.type: Easing.InOutSine }
            NumberAnimation { from: 1.06; to: 0.94; duration: 1800; easing.type: Easing.InOutSine }
        }
    }

    Rectangle {
        anchors.centerIn: outerGlowRing
        width: 210
        height: 210
        radius: 105
        color: Qt.rgba(0.655, 1.0, 0.322, 0.07)
        border.width: 1
        border.color: Qt.rgba(0.165, 0.765, 0.635, 0.22)
    }

    // Centered SourceLess emblem
    Image {
        id: mainLogo
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -64
        width: 152
        height: 152
        sourceSize.width: 152
        sourceSize.height: 152
        source: "images/logo.png"
        smooth: true
        fillMode: Image.PreserveAspectFit
    }

    Text {
        id: brandTitle
        anchors.top: mainLogo.bottom
        anchors.topMargin: 22
        anchors.horizontalCenter: parent.horizontalCenter
        text: "SOURCELESS OS"
        color: "#E8ECFF"
        font.pixelSize: 22
        font.bold: true
        font.letterSpacing: 5
    }

    Text {
        id: brandSubtitle
        anchors.top: brandTitle.bottom
        anchors.topMargin: 6
        anchors.horizontalCenter: parent.horizontalCenter
        text: "INITIALIZING SECURE WORKSPACE"
        color: "#949BC0"
        font.pixelSize: 11
        font.bold: true
        font.letterSpacing: 2.2
    }

    // ~30 FPS animation timer (33ms per frame)
    Timer {
        interval: 33
        running: true
        repeat: true
        onTriggered: {
            root.currentFrame = (root.currentFrame + 1) % root.totalFrames
        }
    }

    // Animated loading spinner below branding text
    Image {
        id: loaderSequence
        anchors.top: brandSubtitle.bottom
        anchors.topMargin: 26
        anchors.horizontalCenter: parent.horizontalCenter
        width: 34
        height: 34
        sourceSize.width: 34
        sourceSize.height: 34
        smooth: true
        fillMode: Image.PreserveAspectFit
        source: "images/frame_" + root.getFrameName(root.currentFrame) + ".png"
    }

    // Bottom cyber accent hairline
    Rectangle {
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 36
        anchors.horizontalCenter: parent.horizontalCenter
        width: 160
        height: 3
        radius: 2
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#A7FF52" }
            GradientStop { position: 1.0; color: "#6054F2" }
        }
    }
}
