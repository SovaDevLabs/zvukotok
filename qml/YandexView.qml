import QtQuick 2.12
import QtWebEngine 1.10

Item {
    id: page
    property real unit: 1
    readonly property bool loading: browser.loading
    property bool failed: false
    signal dismissed()

    function domain(address) {
        var host = /^https:\/\/((?:[a-z0-9-]+\.)*(?:yandex\.(?:ru|com|by|kz|uz)|ya\.ru))(?::443)?(?:[/?#]|$)/i.exec(String(address))
        return host ? host[1].toLowerCase() : ""
    }

    function openPage(target) {
        if (!domain(target)) {
            failed = true
            return
        }
        failed = false
        browser.url = target
        browser.forceActiveFocus()
    }

    function goBack() {
        if (browser.canGoBack)
            browser.goBack()
        else
            closePage()
    }

    function closePage() {
        browser.audioMuted = true
        browser.stop()
        Qt.inputMethod.hide()
        dismissed()
    }

    Rectangle {
        anchors.fill: parent
        color: "#0c0c0e"
        MouseArea { anchors.fill: parent }
    }

    Item {
        id: bar
        width: parent.width
        height: 48 * page.unit

        Text {
            anchors.verticalCenter: parent.verticalCenter
            x: bar.height
            width: Math.max(0, bar.width - 3 * bar.height)
            textFormat: Text.PlainText
            text: page.domain(browser.url)
            elide: Text.ElideLeft
            horizontalAlignment: Text.AlignHCenter
            color: "#f6f6f6"
            font.pixelSize: 14 * page.unit
        }

        Repeater {
            model: ["Назад", "Обновить", "Закрыть"]
            delegate: MouseArea {
                width: bar.height
                height: bar.height
                x: index === 0 ? 0 : bar.width - (3 - index) * width
                opacity: pressed ? 0.5 : 1
                Accessible.role: Accessible.Button
                Accessible.name: modelData
                Accessible.onPressAction: clicked(null)
                onClicked: {
                    if (index === 0)
                        page.goBack()
                    else if (index === 1)
                        browser.reload()
                    else
                        page.closePage()
                }
                Canvas {
                    anchors.centerIn: parent
                    width: 24 * page.unit
                    height: width
                    onPaint: {
                        var g = getContext("2d")
                        g.reset()
                        g.scale(width / 24, height / 24)
                        g.strokeStyle = "white"
                        g.lineWidth = 2
                        g.lineCap = "round"
                        g.lineJoin = "round"
                        g.beginPath()
                        if (index === 0) {
                            g.moveTo(20, 12)
                            g.lineTo(4, 12)
                            g.moveTo(12, 4)
                            g.lineTo(4, 12)
                            g.lineTo(12, 20)
                        } else if (index === 1) {
                            g.arc(12, 12, 8, 0.25, 5.85)
                            g.moveTo(20, 4)
                            g.lineTo(20, 9)
                            g.lineTo(15, 9)
                        } else {
                            g.moveTo(5, 5)
                            g.lineTo(19, 19)
                            g.moveTo(5, 19)
                            g.lineTo(19, 5)
                        }
                        g.stroke()
                    }
                }
            }
        }

        Rectangle {
            anchors.bottom: parent.bottom
            color: "#ffdd00"
            height: 2 * page.unit
            visible: page.loading
            width: bar.width * browser.loadProgress / 100
        }
    }

    WebEngineView {
        id: browser
        anchors { top: bar.bottom; left: parent.left; right: parent.right; bottom: parent.bottom }
        zoomFactor: page.domain(url) === "music.yandex.ru" ? Math.min(1.6, Math.max(0.35, width / 820)) : page.unit
        backgroundColor: "#0c0c0e"
        visible: !page.failed
        profile: WebEngineProfile {
            httpAcceptLanguage: "ru-RU,ru;q=0.9,en;q=0.6"
            storageName: "YandexMusic"
            offTheRecord: false
            persistentCookiesPolicy: WebEngineProfile.AllowPersistentCookies
            httpCacheMaximumSize: 32 * 1024 * 1024
        }
        userScripts: [
            WebEngineScript {
                name: "Web Crypto UUID compatibility"
                injectionPoint: WebEngineScript.DocumentCreation
                worldId: WebEngineScript.MainWorld
                runOnSubframes: false
                sourceCode: "
                    if (location.origin === 'https://music.yandex.ru' && !crypto.randomUUID) {
                        crypto.randomUUID = function () {
                            const bytes = crypto.getRandomValues(new Uint8Array(16));
                            bytes[6] = (bytes[6] & 15) | 64;
                            bytes[8] = (bytes[8] & 63) | 128;
                            const s = Array.from(bytes, b => b.toString(16).padStart(2, '0')).join('');
                            return [s.slice(0,8),s.slice(8,12),s.slice(12,16),s.slice(16,20),s.slice(20)].join('-');
                        };
                    }"
            }
        ]
        settings.errorPageEnabled: false
        settings.unknownUrlSchemePolicy: WebEngineSettings.DisallowUnknownUrlSchemes
        onNavigationRequested: {
            if (request.isMainFrame && !page.domain(request.url))
                request.action = WebEngineView.IgnoreRequest
        }
        onNewViewRequested: {
            if (request.userInitiated && page.domain(request.requestedUrl))
                page.openPage(request.requestedUrl)
        }
        onLoadingChanged: {
            if (loadRequest.status === WebEngineView.LoadStartedStatus)
                page.failed = false
            else if (loadRequest.status === WebEngineView.LoadFailedStatus)
                page.failed = true
        }
        onRenderProcessTerminated: {
            if (terminationStatus !== WebEngineView.NormalTerminationStatus)
                page.failed = true
        }
        onWindowCloseRequested: page.closePage()
        // Keep messages from the sign-in page out of the application log.
        onJavaScriptConsoleMessage: { return }
    }

    Text {
        anchors.centerIn: parent
        width: parent.width * 0.8
        visible: page.failed
        wrapMode: Text.WordWrap
        horizontalAlignment: Text.AlignHCenter
        color: "white"
        font.pixelSize: 16 * page.unit
        text: "Не удалось открыть страницу. Проверьте подключение и нажмите «Обновить»."
    }
}
