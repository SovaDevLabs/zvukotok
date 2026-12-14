import QtQuick 2.15
import QtQuick.Controls 2.15
import Qt.labs.settings 1.1

Rectangle {
    id: login
    anchors.fill: parent
    color: "#0c0c0e"
    visible: false
    property bool resumeWave: false
    property bool restoring: false
    property bool exchanging: false
    property bool unlocking: false
    property bool waiting: false
    property string problem
    property int serial: 0

    // Only the preference is persisted. Yandex handles sign-in in its own browser profile.
    Settings {
        id: preferences
        category: "yandexId"
    }
    Component.onCompleted: Qt.callLater(function() {
        if (String(preferences.value("reconnect", false)) === "true" && !login.visible && !session.signedIn)
            login.open(false, true)
    })

    function open(forWave, restore) {
        if (session.disconnecting) { app.notify("Подождите завершения выхода"); return }
        if (login.visible || session.signedIn) return
        resumeWave = !!forWave
        restoring = !!restore
        unlocking = false
        visible = true
        waiting = true
        problem = ""
        accountLoader.active = true
        if (accountLoader.item && accountLoader.item.ready) begin(true)
        else if (accountLoader.status === Loader.Error || (accountLoader.item && accountLoader.item.failed)) failed()
    }
    function begin(useSaved) {
        unlocking = false
        phrase.clear()
        if (!session.bridge || !session.bridge.ready) { failed(); return }
        call("start", [restoring, useSaved], function(result) {
            if (result.saved) {
                unlocking = true
                return
            }
            web.targetPage = result.url
            web.active = true
        })
    }
    function reset() {
        ++serial
        Qt.inputMethod.hide()
        phrase.clear()
        waiting = false
        restoring = false
        unlocking = false
        exchanging = false
        visible = false
    }
    function forget() {
        preferences.setValue("reconnect", false)
        preferences.sync()
    }
    function close() {
        if (exchanging) return
        if (restoring) forget()
        if (session.bridge && session.bridge.ready)
            session.bridge.send("signin.cancel", [], function() {})
        reset()
    }
    function call(name, args, done) {
        waiting = true
        problem = ""
        var current = ++serial
        session.bridge.send("signin." + name, args, function(result) {
            if (current !== serial) return
            waiting = false
            exchanging = false
            if (result && result.ok) {
                done(result)
                return
            }
            problem = session.message(result && result.error)
            if (restoring) {
                if (!result || result.error !== "network") forget()
                reset()
                app.notify(problem)
            }
        })
    }
    function complete(result) {
        preferences.setValue("reconnect", !unlocking)
        preferences.sync()
        reset()
        session.activate(result)
        resumeWave = false
    }
    function unlock() {
        if (!unlocking || waiting || !phrase.text.length) return
        Qt.inputMethod.hide()
        exchanging = true
        call("unlock", [phrase.text], complete)
        phrase.clear()
    }
    function returned(address) {
        if (!web.active || exchanging || !visible) return
        web.active = false
        exchanging = true
        call("finish", [address], complete)
    }
    function cancelWeb() {
        web.active = false
        web.targetPage = ""
        close()
    }
    function failed() {
        ++serial
        waiting = false
        exchanging = false
        problem = "Не удалось загрузить модуль аккаунта."
    }
    Connections {
        target: accountLoader.item
        function onReadyChanged() { if (login.visible && accountLoader.item.ready) login.begin(true) }
        function onFailedChanged() { if (accountLoader.item.failed) login.failed() }
    }

    MouseArea { anchors.fill: parent }
    Tool {
        x: 4; y: 4; icon: "close"; label: "Закрыть"
        enabled: !login.exchanging; onClicked: login.close()
    }
    Flickable {
        y: 56; width: parent.width
        height: Math.max(100, parent.height - y - (Qt.inputMethod.visible ? Qt.inputMethod.keyboardRectangle.height / app.unit : 0))
        clip: true; boundsBehavior: Flickable.StopAtBounds
        contentHeight: form.height + 30
        onHeightChanged: if (Qt.inputMethod.visible) contentY = Math.max(0, form.height - height)
        Column {
            id: form; x: 22; width: parent.width - 44; spacing: 16
            y: login.unlocking ? 0 : Math.max(0, (parent.parent.height - height) * 0.34)
            Glyph { anchors.horizontalCenter: parent.horizontalCenter; name: "wave"; width: 52; height: width; color: app.yellow }
            Txt {
                width: parent.width; size: 25; strong: true; horizontalAlignment: Text.AlignHCenter
                text: login.unlocking ? "Сохранённый аккаунт" : login.problem ? "Не удалось войти" :
                      login.exchanging ? "Подключаем Музыку" : "Вход с Яндекс ID"
            }
            BusyIndicator { anchors.horizontalCenter: parent.horizontalCenter; running: login.visible && !web.active && login.waiting; visible: running }
            Txt {
                visible: !!text; width: parent.width; size: 15; color: "#bebec4"
                horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap
                text: login.problem || (login.unlocking ? "Введите пароль хранилища Звукотока или войдите через Яндекс ID." : "")
            }
            TextField {
                id: phrase; visible: login.unlocking
                width: parent.width; height: 52; leftPadding: 16; font.pixelSize: 16; color: "white"
                echoMode: TextInput.Password; maximumLength: 256
                inputMethodHints: Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
                background: Rectangle { radius: 14; color: "#242426" }
                onAccepted: login.unlock()
            }
            Pill {
                text: "Открыть"; width: parent.width; height: 52; primary: true
                visible: login.unlocking; enabled: !login.waiting && !!phrase.text
                onClicked: login.unlock()
            }
            Pill {
                visible: login.unlocking || !!login.problem
                width: parent.width; height: 52; primary: !login.unlocking; enabled: !login.waiting
                text: "Войти с Яндекс ID"
                onClicked: { login.restoring = false; login.begin(false) }
            }
            Pill {
                width: parent.width; flat: true; enabled: !login.waiting; visible: login.unlocking
                text: "Забыть сохранённый аккаунт"; onClicked: actions.show("forget")
            }
        }
    }
}
