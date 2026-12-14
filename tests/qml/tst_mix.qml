import QtQuick 2.15
import QtTest 1.2
import "../../qml" as App

TestCase {
    name: "Mix"
    App.Mix { id: mix }

    function test_noLocalFilesOrUnavailableSeeds() {
        var local = {id:"local-1", localUrl:"file:///example.wav"}
        var unavailable = {id:"4", available:false}
        compare(mix.seed([local, unavailable], ""), null)
        compare(mix.seed([local, {id:"2"}, {id:"3"}], "2").id, "3")
    }
    function test_skipPlayedAndRepeatedTracks() {
        var candidates = [{id:"1"}, {id:"2"}, {id:"3"}, {id:"3"}, {id:"4", available:false}]
        var selected = mix.fresh(candidates, [{id:"1"}], "2")
        compare(selected.length, 1)
        compare(selected[0].id, "3")
    }
    function test_boundBatch() {
        var list = []
        for (var n = 0; n < 100; ++n) list.push({id:String(n)})
        compare(mix.fresh(list, [], "").length, 20)
        compare(list.length, 100)
    }
}
