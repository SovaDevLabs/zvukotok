import QtQuick 2.15

Item {
    id: discover
    Bar { id: bar; title: "Что послушать"; back: false }
    TrackList {
        y: bar.height; width: parent.width; height: parent.height - y
        origin: "Чарт"; numbered: true; model: chart.items; feed: chart
        header: Column {
            width: discover.width
            spacing: 20
            Row {
                width: parent.width
                Repeater {
                    model: ["Тренды", "Книги", "Детям", "Подкасты"]
                    MouseArea {
                        width: discover.width / 4; height: 92
                        Mood {
                            width: 65; height: 89; anchors.horizontalCenter: parent.horizontalCenter
                            variant: [0,1,3,5][index]; y: 8
                        }
                        Txt {
                            anchors.horizontalCenter: parent.horizontalCenter; y: 64
                            text: modelData; size: 15
                        }
                        onClicked: {
                            if (index === 0) app.local("chart", "Чарт")
                            else app.search(["", "Аудиокнига", "Детские песни", "Подкаст"][index])
                        }
                    }
                }
            }
            Row {
                width: parent.width
                Repeater {
                    model: ["Мне нравится", "История"]
                    MouseArea {
                        width: discover.width / 2; height: 62
                        property var songs: index === 0 ? app.favourites : app.history
                        Art {
                            x: 16; width: 54; height: 54; anchors.verticalCenter: parent.verticalCenter
                            url: songs.length ? songs[0].cover : ""; symbol: index === 0 ? "liked" : "history"
                        }
                        Column {
                            x: 80; width: parent.width - x - 4; anchors.verticalCenter: parent.verticalCenter
                            Txt { text: modelData; wrapMode: Text.WordWrap; width: parent.width; size: 16 }
                            Txt { text: index === 0 && session.cloudLikes ? session.likes.ids.length : songs.length; color: "#80ffffff"; size: 14 }
                        }
                        onClicked: app.local(index === 0 ? (session.cloudLikes ? "cloudLikes" : "likes") : "history", modelData)
                    }
                }
            }
            Txt { x: 16; text: "Чарт"; strong: true; size: 26; height: 42 }
        }
    }
}
