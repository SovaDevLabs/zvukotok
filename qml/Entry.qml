import QtQuick 2.15

Rectangle {
    id: row
    property var record: ({})
    property bool active: false
    property bool hasMenu: false
    property string hint: ""
    property string symbol: "note"
    property string prefix: ""
    property int artSize: 48
    signal chosen()
    signal options()
    height: artSize + 16
    color: area.pressed ? "#14ffffff" : "transparent"
    Txt {
        visible: !!row.prefix
        text: row.prefix
        width: 36; x: 4; height: parent.height
        color: row.active ? "#ffff00" : "#80ffffff"
        horizontalAlignment: Text.AlignHCenter
        size: 13
    }
    Art {
        id: art
        x: row.prefix ? 44 : 16
        width: row.artSize; height: width
        anchors.verticalCenter: parent.verticalCenter
        url: row.record.cover || ""
        radius: row.record.type === "artist" ? width / 2 : 6
        symbol: row.symbol
    }
    Column {
        x: art.x + art.width + 12
        width: parent.width - x - 52
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2
        Row {
            spacing: 6
            Txt {
                text: row.record.title || ""
                width: Math.min(implicitWidth, parent.parent.width - (row.record.explicit ? 19 : 0))
                color: row.active ? "#ffff00" : "#e6ffffff"
            }
            Txt { text: "Ⓔ"; color: "#80ffffff"; size: 12; visible: !!row.record.explicit }
        }
        Txt {
            width: parent.width
            text: row.hint || row.record.subtitle || ""
            color: "#99ffffff"; size: 14
            visible: !!text
        }
    }
    MouseArea {
        id: area; anchors.fill: parent
        onClicked: row.chosen()
        onPressAndHold: if (row.hasMenu) row.options()
        Accessible.role: Accessible.Button
        Accessible.name: (row.record.title || "") + " " + (row.record.subtitle || "")
        Accessible.onPressAction: row.chosen()
    }
    Tool {
        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
        icon: row.hasMenu ? "more" : "chevron"
        label: row.hasMenu ? "Действия" : "Открыть"
        tint: "#80ffffff"; iconSize: 21
        onClicked: row.hasMenu ? row.options() : row.chosen()
    }
}
