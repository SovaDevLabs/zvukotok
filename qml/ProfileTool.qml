import QtQuick 2.15

Tool {
    id: profile
    readonly property string initial: session.signedIn ? session.name.trim().charAt(0).toUpperCase() : ""
    icon: initial ? "" : "user"
    label: initial ? "Профиль, " + session.name : "Профиль"
    onClicked: app.profile()

    Rectangle {
        visible: !!profile.initial
        width: 32; height: width; radius: width / 2
        anchors.centerIn: parent
        color: "#33000000"
        border.color: "#60ffffff"
        antialiasing: true
        Txt {
            anchors.centerIn: parent
            size: 15; strong: true
            text: profile.initial
        }
    }
}
