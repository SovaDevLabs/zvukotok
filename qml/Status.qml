import QtQuick 2.15
import QtQuick.Controls 2.15

Column {
    id: state
    property bool busy
    property string error
    property string empty: "Здесь пока пусто"
    signal retry()
    spacing: 16
    BusyIndicator { anchors.horizontalCenter: parent.horizontalCenter; running: state.busy; visible: running }
    Txt {
        width: parent.width - 40
        anchors.horizontalCenter: parent.horizontalCenter
        wrapMode: Text.WordWrap
        horizontalAlignment: Text.AlignHCenter
        visible: !state.busy
        color: "#aaffffff"
        text: state.error || state.empty
    }
    Pill {
        anchors.horizontalCenter: parent.horizontalCenter
        text: "Повторить"
        visible: !!state.error && !state.busy
        onClicked: state.retry()
    }
}
