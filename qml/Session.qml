import QtQuick 2.15

Item {
    id: root
    visible: false
    property var bridge
    property string uid
    property string name
    property bool plus: false
    property bool statusUnknown: false
    property bool disconnecting: false
    property int epoch: 0
    property var pendingLikes: ({})
    property bool waveBusy: false
    property bool waveContinuation: false
    property bool waveAutoplay: false
    property int waveSerial: 0
    readonly property bool signedIn: uid !== ""
    readonly property bool cloudLikes: signedIn && !favourites.restricted
    property alias likes: favourites
    property alias playlists: lists
    property alias albums: records
    property alias artists: musicians
    property var history: []
    signal warning(string text)
    signal changedPlaylist(string id)
    signal waveReady(var items, bool continuing, bool autoplay)
    signal ended()
    signal authenticated()

    AccountFeed { id: favourites; owner: root; method: "likes" }
    AccountFeed { id: lists; owner: root; method: "playlists" }
    AccountFeed { id: records; owner: root; method: "albums" }
    AccountFeed { id: musicians; owner: root; method: "artists" }

    function message(error) {
        return ({
            auth: "Яндекс не подтвердил аккаунт. Войдите ещё раз.",
            restricted: "Яндекс Музыка не разрешила приложению эту операцию.",
            denied: "Вход отменён или Яндекс не выдал разрешение.",
            expired: "Время входа истекло. Начните заново.",
            callback: "Не удалось подтвердить ответ Яндекса. Повторите вход.",
            state_missing: "Яндекс не вернул идентификатор запроса. Начните вход заново.",
            invalid_code: "В ответе Яндекса нет действительного кода. Повторите вход.",
            exchange: "Яндекс не принял код входа. Попробуйте войти ещё раз.",
            network: "Нет ответа от Яндекса. Проверьте подключение.",
            client: "Не удалось прочитать настройки входа. Установите приложение заново.",
            scope: "Для этого аккаунта Яндекс не предоставил доступ к Музыке.",
            phrase: "Укажите пароль хранилища из 8 или более символов.",
            storage: "Не удалось открыть хранилище на этом устройстве.",
            unlock: "Не удалось открыть сохранённый аккаунт. Проверьте пароль.",
            token: "Проверьте формат токена. Пароль от Яндекса здесь не нужен.",
            invalid: "Проверьте данные и повторите попытку.",
            conflict: "Плейлист изменился. Обновите его и повторите попытку."
        })[error] || "Яндекс Музыка не предоставила данные. Попробуйте позже."
    }
    function request(method, args, reply) {
        if (!signedIn || !bridge || !bridge.ready) return
        var current = epoch
        bridge.send("account." + method, args, function(result) {
            if (current !== epoch) return
            if (result && result.error === "auth" && method !== "feedback") {
                logout(false)
                warning(message("auth"))
                return
            }
            if (reply) reply(result || {ok:false})
        })
    }
    function activate(result) {
        ++epoch
        name = result.name || "Мой профиль"
        plus = !!result.plus
        statusUnknown = !!result.statusUnknown
        uid = String(result.uid)
        authenticated()
        likes.refresh()
        if (result.saveFailed) warning("Вход выполнен только до закрытия приложения")
    }
    function logout(forget) {
        ++epoch
        disconnecting = true
        ++waveSerial
        waveBusy = false
        uid = ""
        name = ""
        plus = false
        statusUnknown = false
        pendingLikes = {}
        history = []
        likes.clear()
        playlists.clear()
        albums.clear()
        artists.clear()
        bridge.send(forget ? "signin.logout" : "account.logout", [], function(result) {
            root.disconnecting = false
            if (!result || !result.ok) root.warning(root.message("storage"))
        })
        ended()
    }
    function remember(song) {
        history = [song].concat(history.filter(function(t) { return t.id !== song.id })).slice(0, 100)
    }
    function has(track) { return !!track && likes.ids.indexOf(String(track.id)) >= 0 }
    function toggle(track) {
        if (!track || !signedIn || pendingLikes[track.id]) return
        if (!likes.loaded || likes.busy) {
            if (!likes.busy) likes.retry()
            warning("Коллекция обновляется. Повторите через несколько секунд.")
            return
        }
        var add = !has(track)
        pendingLikes[track.id] = true
        request("like", [track.id, add], function(result) {
            delete pendingLikes[track.id]
            if (!result.ok) { warning(message(result.error)); return }
            if (likes.busy || likes.more) {
                likes.refresh()
            } else if (add) {
                likes.ids = [String(track.id)].concat(likes.ids)
                likes.items = [track].concat(likes.items)
            } else {
                likes.ids = likes.ids.filter(function(id) { return id !== String(track.id) })
                likes.items = likes.items.filter(function(t) { return t.id !== track.id })
            }
            warning(add ? "Добавлено в «Мне нравится»" : "Удалено из «Мне нравится»")
        })
    }
    function createList(title, song) {
        request("create_playlist", [title], function(result) {
            if (!result.ok) { warning(message(result.error)); return }
            if (song) edit(result.item.id, song, false)
            else { lists.refresh(); warning("Плейлист создан в Яндекс Музыке") }
        })
    }
    function edit(id, song, remove) {
        request("change_playlist", [id, song.id, song.albumId || "", remove], function(result) {
            lists.refresh()
            changedPlaylist(id)
            warning(result.ok ? (remove ? "Трек убран из плейлиста" : "Добавлено в плейлист") : message(result.error))
        })
    }
    function wave(lastId, autoplay) {
        if (!signedIn) return
        if (waveBusy) {
            if (lastId) return
            if (!waveContinuation) {
                waveAutoplay = waveAutoplay || autoplay
                return
            }
            stopWave()
        }
        waveContinuation = !!lastId
        waveAutoplay = autoplay
        waveBusy = true
        var serial = ++waveSerial
        request("wave", [lastId || ""], function(result) {
            if (serial !== waveSerial) return
            waveBusy = false
            if (result.ok && result.items.length) waveReady(result.items.slice(), !!lastId, waveAutoplay)
            else if (result.error === "restricted") {
                if (waveAutoplay) warning("Яндекс не открыл приложению «Мою волну». Выберите другую подборку.")
            } else warning(result.ok ? "Волна пока не подобрала треки" : message(result.error))
        })
    }
    function stopWave() { ++waveSerial; waveBusy = false }
}
