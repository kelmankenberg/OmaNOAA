import QtQuick

FocusScope {
  id: root

  property bool opened: false
  property bool rightToLeft: false
  property real drawerWidth: width
  property int animationDuration: 0
  property color backgroundColor: "#202020"
  property color borderColor: "#777777"
  property real reveal: opened ? 1 : 0
  default property alias content: body.data

  signal closeRequested()

  visible: opened || reveal > 0
  enabled: opened
  clip: true
  Keys.onEscapePressed: function (event) {
    closeRequested()
    event.accepted = true
  }

  Behavior on reveal {
    NumberAnimation {
      duration: root.animationDuration
      easing.type: Easing.OutCubic
    }
  }

  Rectangle {
    anchors.fill: parent
    color: "#000000"
    opacity: 0.35 * root.reveal
  }

  MouseArea {
    anchors.fill: parent
    onClicked: root.closeRequested()
  }

  Rectangle {
    id: body
    objectName: "drawerBody"
    width: Math.min(root.drawerWidth, root.width)
    height: parent.height
    x: root.rightToLeft ? -width * (1 - root.reveal) : root.width - width * root.reveal
    color: root.backgroundColor
    border.color: root.borderColor
    border.width: 1

    MouseArea {
      anchors.fill: parent
    }
  }
}
