import QtQuick 2.15

Text {
    property int size: 16
    property bool strong: false
    color: "#e6ffffff"
    textFormat: Text.PlainText
    elide: Text.ElideRight
    verticalAlignment: Text.AlignVCenter
    font.pixelSize: size
    font.weight: strong ? Font.Bold : Font.Normal
    font.letterSpacing: strong ? -0.5 : 0
}
