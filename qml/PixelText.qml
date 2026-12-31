import QtQuick 2.6

Text {
    FontLoader { id: pixel; source: "fonts/PressStart2P-Regular.ttf" }
    color: screen.look.ink
    font.family: pixel.name
    renderType: Text.NativeRendering
    wrapMode: Text.NoWrap
}