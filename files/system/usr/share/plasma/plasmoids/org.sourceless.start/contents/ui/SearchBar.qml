import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import org.kde.kirigami as Kirigami

import org.kde.plasma.plasmoid 2.0

Rectangle {

    radius: 12
    color: Qt.rgba(0.04, 0.05, 0.09, 0.80)
    border.width: 1
    border.color: textField.activeFocus ? Qt.rgba(0.376, 0.329, 0.949, 0.85) : Qt.rgba(1, 1, 1, 0.12)

    property alias textField: textField

    RowLayout {
        anchors.fill: parent
        spacing: 0
        Kirigami.Icon {
            id: searchIcon
            Layout.preferredWidth: 21
            Layout.preferredHeight: 21
            Layout.margins: 10
            source: Qt.resolvedUrl('icons/feather/search.svg')
            isMask: true
            color: textField.activeFocus ? "#A7FF52" : main.textColor
        }

        TextField {
            id: textField
            Layout.fillHeight: true
            Layout.fillWidth: true
            font.pointSize: 12

            placeholderText: i18n("Search apps, settings, files...")
            background: Rectangle{
                color: "transparent"
            }
            focus: true
            onTextChanged: {
                textField.forceActiveFocus(Qt.ShortcutFocusReason)
                runnerModel.query = text;   
            }

            Keys.onPressed: event => {
                if (event.key == Qt.Key_Escape) {
                    event.accepted = true;
                    if (searching) {
                        clear();
                    } else {
                        root.toggle()
                    }
                }
            }
        }
    }
}