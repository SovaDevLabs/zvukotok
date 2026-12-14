import QtQuick 2.15
import Lomiri.Content 1.3

Item {
    id: picker
    property var transfer: null
    property bool copying: false
    property string failure
    signal closed()

    function cancel() {
        if (copying) return
        if (transfer) transfer.state = ContentTransfer.Aborted
        else closed()
    }
    function checkTransfer() {
        if (!transfer || copying) return
        if (transfer.state === ContentTransfer.Charged) {
            var urls = []
            for (var i = 0; i < transfer.items.length; ++i) urls.push(transfer.items[i].url)
            copying = true
            deviceMusic.importFiles(urls)
        } else if (transfer.state === ContentTransfer.Aborted) {
            closed()
        }
    }
    Rectangle {
        anchors.fill: parent; color: "#141414"
        MouseArea { anchors.fill: parent }
        Txt {
            anchors.centerIn: parent
            text: picker.copying ? "Импорт треков…" : "Выберите аудиофайлы"
            size: 18 * app.unit
        }
    }
    ContentPeerPicker {
        visible: !picker.transfer
        handler: ContentHandler.Source
        contentType: ContentType.Music
        headerText: "Добавить музыку"
        onCancelPressed: picker.cancel()
        onPeerSelected: {
            peer.selectionType = ContentTransfer.Multiple
            picker.transfer = peer.request()
            if (picker.transfer) picker.checkTransfer()
            else { app.notify("Не удалось открыть приложение"); picker.closed() }
        }
    }
    Connections {
        target: picker.transfer
        function onStateChanged() { picker.checkTransfer() }
    }
    Connections {
        target: deviceMusic
        function onProblem(message) { picker.failure = message }
        function onImported(count) {
            if (!picker.copying) return
            picker.transfer.finalize()
            picker.closed()
            app.notify(picker.failure || (count ? "Добавлено треков • " + count : "Эти треки уже в коллекции"))
        }
    }
}
