import QtQuick 2.15
import io.thp.pyotherside 1.5

Item {
    id: root
    property bool ready: false
    signal failed()
    function lookup(id, done) { python.call("streams.resolve", [String(id)], done) }

    Python {
        id: python
        onError: root.failed()
        Component.onCompleted: {
            addImportPath(modulesDirectory)
            importModule("streams", function(ok) {
                if (ok) root.ready = true
                else root.failed()
            })
        }
    }
}
