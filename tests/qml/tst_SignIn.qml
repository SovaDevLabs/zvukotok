import QtQuick 2.15
import QtTest 1.2
import "../../qml" as App

Item {
    id: app
    width: 390; height: 800
    // Keep glyphs below a pixel. The native image provider isn't in qmltestrunner.
    readonly property real unit: 0.001
    readonly property color yellow: "#ffff00"
    property string notice
    function notify(message) { notice = message }

    QtObject {
        id: transport
        property bool ready: true
        property bool failed: false
        function send(method, args, reply) {
            suite.calls.push({method:method, args:args, reply:reply})
        }
    }
    QtObject {
        id: accountLoader
        property bool active: false
        readonly property var item: transport
        readonly property int status: Loader.Ready
    }
    QtObject {
        id: web
        property bool active: false
        property string targetPage
    }
    App.Session {
        id: session
        bridge: transport
        onAuthenticated: session.wave("", login.resumeWave)
        onEnded: login.forget()
    }
    property var login
    Component { id: signInFactory; App.SignIn {} }
    SignalSpy { id: wave; target: session; signalName: "waveReady" }

    TestCase {
        id: suite
        name: "SignIn"
        when: windowShown
        property var calls: []
        property var identifiers

        function initTestCase() {
            identifiers = [Qt.application.organization, Qt.application.domain, Qt.application.name]
            Qt.application.organization = "zvukotok-tests"
            Qt.application.domain = "zvukotok.test"
            Qt.application.name = "signin-tests"
        }
        function cleanupTestCase() {
            Qt.application.organization = identifiers[0]
            Qt.application.domain = identifiers[1]
            Qt.application.name = identifiers[2]
        }
        function init() {
            app.login = createTemporaryObject(signInFactory, app)
            verify(!!app.login)
            wait(1)
        }

        function take(method) {
            var request = calls.shift()
            verify(!!request, "Expected " + method)
            compare(request.method, method)
            return request
        }
        function cleanup() {
            if (session.signedIn) session.logout(true)
            if (session.disconnecting) take("signin.logout").reply({ok:true})
            login.forget()
            login.reset()
            web.active = false
            web.targetPage = ""
            accountLoader.active = false
            transport.ready = true
            app.notice = ""
            calls = []
            wave.clear()
        }
        function test_authorize_data() {
            return [{tag:"collection", autoplay:false}, {tag:"wave", autoplay:true}]
        }
        function test_authorize(data) {
            transport.ready = false
            login.open(data.autoplay)
            verify(accountLoader.active && login.visible && login.waiting)
            compare(calls.length, 0)
            transport.ready = true
            login.open(!data.autoplay)
            var start = take("signin.start")
            compare(start.args, [false, true])
            start.reply({ok:true, url:"https://example.invalid/authorize"})
            verify(web.active && !login.unlocking)
            compare(web.targetPage, "https://example.invalid/authorize")
            login.returned("first")
            login.returned("duplicate")
            login.close()
            verify(!web.active && login.exchanging && login.visible)
            var finish = take("signin.finish")
            compare(finish.args, ["first"])
            compare(calls.length, 0)
            finish.reply({ok:true, uid:"12", plus:true})
            verify(!login.visible && session.signedIn && session.plus)
            verify(!login.resumeWave)
            take("account.wave").reply({ok:true, items:[{id:"5"}]})
            take("account.likes").reply({ok:true, ids:["7"], items:[{id:"7"}]})
            verify(session.has({id:"7"}))
            compare(wave.count, 1)
            compare(wave.signalArguments[0][2], data.autoplay)
            compare(calls.length, 0)
        }
        function test_cancelAndRetry() {
            login.open(true)
            var stale = take("signin.start")
            login.close()
            take("signin.cancel").reply({ok:true})
            login.open(false)
            var retry = take("signin.start")
            stale.reply({ok:true, url:"old"})
            verify(login.waiting && !web.active && !login.resumeWave)
            retry.reply({ok:true, url:"new"})
            compare(web.targetPage, "new")
            login.cancelWeb()
            take("signin.cancel").reply({ok:true})
            login.returned("late")
            verify(!login.visible && !web.active && !session.signedIn)
            compare(calls.length, 0)
        }
        function test_savedAccountAndDeniedGrant() {
            login.open(false)
            take("signin.start").reply({ok:true, saved:true})
            verify(login.unlocking && !web.active)
            login.begin(false)
            var retry = take("signin.start")
            compare(retry.args, [false, false])
            retry.reply({ok:true, url:"new"})
            verify(!login.unlocking && web.active)
            login.returned("denied")
            take("signin.finish").reply({ok:false, error:"denied"})
            compare(login.problem, session.message("denied"))
            verify(login.visible && !login.waiting && !session.signedIn)
            login.begin(false)
            take("signin.start").reply({ok:true, url:"again"})
            verify(web.active && !login.problem)
        }
        function test_failedReconnectReturnsToGuest() {
            login.open(false, true)
            var start = take("signin.start")
            compare(start.args, [true, true])
            start.reply({ok:false, error:"network"})
            verify(!login.visible && !web.active && !session.signedIn)
            compare(app.notice, session.message("network"))
        }
        function test_reconnectAfterRestart() {
            login.open(false)
            take("signin.start").reply({ok:true, url:"start"})
            login.returned("first")
            take("signin.finish").reply({ok:true, uid:"12"})
            take("account.wave").reply({ok:true, items:[{id:"5"}]})
            take("account.likes").reply({ok:true, ids:[], items:[]})
            session.uid = ""
            app.login = createTemporaryObject(signInFactory, app)
            tryVerify(function() { return login.visible })
            compare(take("signin.start").args, [true, true])
            login.close()
            take("signin.cancel").reply({ok:true})
            app.login = createTemporaryObject(signInFactory, app)
            wait(10)
            verify(!login.visible)
            compare(calls.length, 0)
        }
    }
}
