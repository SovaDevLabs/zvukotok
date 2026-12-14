import QtQuick 2.15
import QtQuick.Controls 2.15

Rectangle {
    id: login
    anchors.fill: parent
    color: "#0c0c0e"
    visible: false
    property bool resumeWave: false
    property bool waiting: false
    property bool loaded: false
    property string problem
    property string method: "token"
    property string configured
    property bool saved: false
    property int serial: 0
    readonly property bool unlocking: method === "unlock"
    readonly property bool oauth: method === "oauth"
    readonly property bool saving: !unlocking && remember.checked
    readonly property bool ready: !waiting && loaded && (!saving || phrase.text.length >= 8) &&
                                  (unlocking ? !!phrase.text : oauth ? !!(configured || identifier.text.trim()) : !!token.text.trim())

    function open(forWave) {
        if (session.disconnecting) { app.notify("Подождите завершения выхода"); return }
        resumeWave = !!forWave
        visible = true
        loaded = false
        problem = ""
        accountLoader.active = true
        if (accountLoader.item && accountLoader.item.ready) configure()
    }
    function configure() {
        call("settings", [], function(settings) {
            saved = settings.saved
            configured = settings.client
            method = saved ? "unlock" : configured ? "oauth" : "token"
            loaded = true
        })
    }
    function close() {
        if (waiting) return
        ++serial
        Qt.inputMethod.hide()
        token.text = ""
        phrase.text = ""
        identifier.text = ""
        remember.checked = false
        visible = false
    }
    function call(name, args, done) {
        waiting = true
        problem = ""
        var current = ++serial
        session.bridge.send("signin." + name, args, function(result) {
            if (current !== serial) return
            waiting = false
            if (result && result.ok) done(result)
            else problem = session.message(result && result.error)
        })
    }
    function complete(result) {
        close()
        session.activate(result)
        resumeWave = false
    }
    function proceed() {
        if (!ready) return
        Qt.inputMethod.hide()
        if (oauth) {
            call("begin", [configured || identifier.text.trim()], function(result) {
                web.targetPage = result.url
                web.active = true
            })
        } else if (unlocking) {
            call("unlock", [phrase.text], complete)
            phrase.clear()
        } else {
            call("connect", [token.text.trim(), saving ? phrase.text : ""], complete)
            token.clear()
            phrase.clear()
        }
    }
    function returned(address) {
        web.active = false
        call("finish", [address, saving ? phrase.text : ""], complete)
        phrase.clear()
    }
    function cancelWeb() {
        web.active = false
        session.bridge.send("signin.cancel", [], function() {})
    }
    function failed() {
        waiting = false
        problem = "Не удалось загрузить модуль аккаунта."
    }
    Connections {
        target: accountLoader.item
        function onReadyChanged() { if (login.visible && session.bridge.ready) login.configure() }
        function onFailedChanged() { if (session.bridge.failed) login.failed() }
    }
    MouseArea { anchors.fill: parent }
    Tool { id: closeButton; x: 4; y: 4; icon: "close"; label: "Закрыть"; enabled: !login.waiting; onClicked: login.close() }
    Flickable {
        y: 56; width: parent.width
        height: Math.max(100, parent.height - y - (Qt.inputMethod.visible ? Qt.inputMethod.keyboardRectangle.height / app.unit : 0))
        clip: true; boundsBehavior: Flickable.StopAtBounds
        contentHeight: form.height + 30
        onHeightChanged: if (Qt.inputMethod.visible) contentY = Math.max(0, form.height - height)
        Column {
            id: form; x: 22; width: parent.width - 44; spacing: 16
            Txt { width: parent.width; size: 29; strong: true; text: login.unlocking ? "Открыть профиль" : "Яндекс Музыка" }
            Txt {
                width: parent.width; size: 15; color: "#bebec4"; wrapMode: Text.Wrap
                text: login.unlocking ? "Введите пароль хранилища Звукотока на этом устройстве." :
                      login.oauth ? (login.configured ? "Подтвердите доступ на странице Яндекс ID." :
                      "Для входа через Яндекс ID нужен Client ID приложения с правами на Музыку и адресом возврата https://oauth.yandex.ru/verification_code.") :
                      "Введите личный OAuth-токен с доступом к Музыке. Пароль Яндекса и код из СМС сюда вводить нельзя."
            }
            TextField {
                id: token; visible: login.method === "token" && login.loaded
                width: parent.width; height: 52; leftPadding: 16; font.pixelSize: 16; color: "white"
                rightPadding: 98
                selectByMouse: true; echoMode: TextInput.Password; maximumLength: 2050
                Pill {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.right: parent.right; anchors.rightMargin: 6
                    width: 90; height: 38; fontSize: 14
                    text: token.text ? "Очистить" : "Вставить"
                    onClicked: if (token.text) token.clear(); else token.paste()
                }
                inputMethodHints: Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
                Txt {
                    visible: !token.text && !token.activeFocus
                    x: 16; height: parent.height; width: parent.width - 30
                    text: "OAuth-токен"; size: 15; color: "#acacb0"
                }
                background: Rectangle { radius: 14; color: "#242426" }
                onAccepted: login.proceed()
            }
            TextField {
                id: identifier; visible: login.oauth && !login.configured
                width: parent.width; height: 52; leftPadding: 16; font.pixelSize: 16; color: "white"
                maximumLength: 128; inputMethodHints: Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
                Txt {
                    visible: !identifier.text && !identifier.activeFocus
                    x: 16; height: parent.height; width: parent.width - 30
                    text: "Client ID"; size: 15; color: "#acacb0"
                }
                background: Rectangle { radius: 14; color: "#242426" }
                onAccepted: login.proceed()
            }
            MouseArea {
                id: remember
                visible: !login.unlocking && login.loaded
                property bool checked: false
                width: parent.width; height: 36
                onClicked: checked = !checked
                Accessible.role: Accessible.CheckBox
                Accessible.name: "Запомнить на устройстве"
                Accessible.checked: checked
                Accessible.onPressAction: clicked(null)
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 23; height: width; radius: 7
                    color: remember.checked ? app.yellow : "transparent"
                    border.color: remember.checked ? app.yellow : "#808080"
                    border.width: 1.5
                    Glyph {
                        anchors.centerIn: parent; width: 16; height: width
                        name: "check"; color: "black"; visible: remember.checked
                    }
                }
                Txt { x: 34; height: parent.height; text: "Запомнить на устройстве"; size: 15 }
            }
            TextField {
                id: phrase; visible: login.saving || login.unlocking
                width: parent.width; height: 52; leftPadding: 16; font.pixelSize: 16; color: "white"
                selectByMouse: true; echoMode: TextInput.Password; maximumLength: 256
                inputMethodHints: Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
                Txt {
                    visible: !phrase.text && !phrase.activeFocus
                    x: 16; height: parent.height; width: parent.width - 30
                    text: login.unlocking ? "Пароль хранилища" : "Придумайте пароль от 8 символов"; size: 15; color: "#acacb0"
                }
                background: Rectangle { radius: 14; color: "#242426" }
                onAccepted: login.proceed()
            }
            Txt { visible: !!text; width: parent.width; text: login.problem; size: 14; color: "#ff906f"; wrapMode: Text.Wrap }
            Pill {
                text: login.waiting ? "Подождите…" : login.oauth ? "Войти с Яндекс ID" : login.unlocking ? "Открыть" : "Подключить аккаунт"
                width: parent.width; height: 52; primary: true; enabled: login.ready
                onClicked: login.proceed()
            }
            Pill {
                width: parent.width; flat: true; enabled: !login.waiting
                visible: login.loaded
                text: login.unlocking ? "Забыть сохранённый аккаунт" : login.oauth ? "Войти по токену" : "Войти через Яндекс ID"
                onClicked: {
                    if (login.unlocking) { actions.show("forget"); return }
                    login.problem = ""
                    Qt.inputMethod.hide()
                    token.clear()
                    login.method = login.oauth ? "token" : "oauth"
                }
            }
        }
    }
}
