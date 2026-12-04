import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.workspace.calendar as PlasmaCalendar

PlasmoidItem {
    id: root

    // Use native Plasma 6 NoBackground hint without mutating containment properties
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground

    // Compact taskbar representation (theme-adaptive time and date inside hover spring pill)
    compactRepresentation: Item {
        id: compactRoot
        Layout.minimumWidth: timeColumn.implicitWidth + 24
        Layout.preferredWidth: timeColumn.implicitWidth + 24
        Layout.fillHeight: true

        scale: clockMouse.pressed ? 0.95 : (clockMouse.containsMouse ? 1.04 : 1.0)
        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

        Rectangle {
            anchors.fill: parent
            anchors.topMargin: 4
            anchors.bottomMargin: 4
            radius: 10
            color: (clockMouse.containsMouse || root.expanded)
                ? Qt.rgba(Kirigami.Theme.highlightColor.r, Kirigami.Theme.highlightColor.g, Kirigami.Theme.highlightColor.b, 0.22)
                : "transparent"
            border.width: (clockMouse.containsMouse || root.expanded) ? 1 : 0
            border.color: Qt.rgba(Kirigami.Theme.highlightColor.r, Kirigami.Theme.highlightColor.g, Kirigami.Theme.highlightColor.b, 0.55)

            Behavior on color {
                ColorAnimation { duration: 130 }
            }
        }

        Timer {
            interval: 1000
            running: true
            repeat: true
            triggeredOnStart: true
            onTriggered: {
                var d = new Date();
                timeLabel.text = Qt.formatTime(d, "hh:mm");
                dateLabel.text = Qt.formatDate(d, "dd.MM.yyyy");
                fullDateLabel.text = Qt.formatDate(d, "dddd, dd MMMM yyyy");
            }
        }

        ColumnLayout {
            id: timeColumn
            anchors.centerIn: parent
            spacing: 1

            Text {
                id: timeLabel
                text: Qt.formatTime(new Date(), "hh:mm")
                color: Kirigami.Theme.textColor
                font.pixelSize: 14
                font.bold: true
                Layout.alignment: Qt.AlignHCenter
            }

            Text {
                id: dateLabel
                text: Qt.formatDate(new Date(), "dd.MM.yyyy")
                color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.72)
                font.pixelSize: 11
                Layout.alignment: Qt.AlignHCenter
            }
        }

        MouseArea {
            id: clockMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.expanded = !root.expanded
        }
    }

    // Popup calendar representation with crisp theme-adaptive header
    fullRepresentation: Item {
        Layout.preferredWidth: 348
        Layout.preferredHeight: 392
        implicitWidth: 348
        implicitHeight: 392

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 8

            Rectangle {
                Layout.fillWidth: true
                height: 36
                radius: 8
                color: Qt.rgba(Kirigami.Theme.highlightColor.r, Kirigami.Theme.highlightColor.g, Kirigami.Theme.highlightColor.b, 0.16)
                border.width: 1
                border.color: Qt.rgba(Kirigami.Theme.highlightColor.r, Kirigami.Theme.highlightColor.g, Kirigami.Theme.highlightColor.b, 0.38)

                Text {
                    id: fullDateLabel
                    anchors.centerIn: parent
                    text: Qt.formatDate(new Date(), "dddd, dd MMMM yyyy")
                    color: Kirigami.Theme.textColor
                    font.pixelSize: 13
                    font.bold: true
                }
            }

            PlasmaCalendar.MonthView {
                Layout.fillWidth: true
                Layout.fillHeight: true
            }
        }
    }
}
