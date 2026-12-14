import QtQuick 2.15

QtObject {
    function seed(list, avoid) {
        var pool = list.filter(function(song) {
            return song && !song.localUrl && song.available !== false && song.id !== avoid
        })
        return pool.length ? pool[Math.floor(Math.random() * Math.min(20, pool.length))] : null
    }
    function fresh(candidates, previous, seedId) {
        var seen = {}
        previous.forEach(function(track) { seen[track.id] = true })
        seen[seedId] = true
        var batch = []
        for (var i = 0; i < candidates.length && batch.length < 20; ++i) {
            var song = candidates[i]
            if (!song || !song.id || seen[song.id] || song.available === false) continue
            seen[song.id] = true
            batch.push(song)
        }
        return batch
    }
}
