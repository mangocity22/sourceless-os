import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import org.kde.kirigami as Kirigami

import org.kde.plasma.plasmoid 2.0

Rectangle {

    radius: 12
    color: main.isDarkTheme ? Qt.rgba(0.04, 0.05, 0.09, 0.76) : Qt.rgba(1, 1, 1, 0.82)
    border.width: 1
    border.color: textField.activeFocus ? Kirigami.Theme.highlightColor : (main.isDarkTheme ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.14))
    Behavior on border.color { ColorAnimation { duration: 150 } }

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
            color: textField.activeFocus ? Kirigami.Theme.highlightColor : main.textColor
        }

        TextField {
            id: textField
            Layout.fillHeight: true
            Layout.fillWidth: true
            font.pointSize: 12
            color: main.textColor
            placeholderText: i18n("Search apps, settings, files...")
            placeholderTextColor: Qt.rgba(main.textColor.r, main.textColor.g, main.textColor.b, 0.58)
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
