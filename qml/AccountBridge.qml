import QtQuick 2.15
import io.thp.pyotherside 1.5

Item {
    id: bridge
    visible: false
    property bool ready: false
    property bool failed: false
    function send(method, args, reply) { worker.call(method, args, reply) }

    Python {
        id: worker
        onError: bridge.failed = true
        Component.onCompleted: {
            addImportPath(modulesDirectory)
            importModule("account", function(ok) {
                if (!ok) { bridge.failed = true; return }
                worker.importModule("signin", function(loaded) {
                    bridge.failed = !loaded
                    bridge.ready = loaded
                })
            })
        }
    }
}
