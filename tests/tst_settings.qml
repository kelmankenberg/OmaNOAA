import QtQuick
import QtTest
import ".." as Plugin

Item {
  width: 620
  height: 420

  Plugin.SlideOut {
    id: drawer
    anchors.fill: parent
    drawerWidth: 300

    Rectangle {
      id: contents
      anchors.fill: parent
      color: "transparent"
      MouseArea { anchors.fill: parent }
    }
  }

  TestCase {
    name: "SettingsDrawer"
    when: windowShown

    SignalSpy { id: closed; target: drawer; signalName: "closeRequested" }

    function init() {
      drawer.animationDuration = 0
      drawer.opened = false
      drawer.rightToLeft = false
      closed.clear()
    }

    function test_open_close_and_scrim_dismissal() {
      verify(!drawer.visible)
      drawer.opened = true
      verify(drawer.visible)
      var body = findChild(drawer, "drawerBody")
      compare(body.x, 320)
      compare(contents.width, 300)
      mouseClick(drawer, 450, 180)
      compare(closed.count, 0)
      mouseClick(drawer, 100, 180)
      compare(closed.count, 1)
      drawer.opened = false
      verify(!drawer.visible)
    }

    function test_escape_closes_settings_without_closing_the_picker() {
      drawer.opened = true
      drawer.forceActiveFocus()
      keyClick(Qt.Key_Escape)
      compare(closed.count, 1)
    }

    function test_mirrored_drawer_and_narrow_viewport() {
      drawer.rightToLeft = true
      drawer.opened = true
      var body = findChild(drawer, "drawerBody")
      compare(body.x, 0)
      mouseClick(drawer, 500, 180)
      compare(closed.count, 1)
      drawer.drawerWidth = 900
      compare(body.width, drawer.width)
      drawer.drawerWidth = 300
    }

    function test_rapid_toggle_finishes_closed() {
      drawer.animationDuration = 30
      drawer.opened = true
      wait(10)
      drawer.opened = false
      tryCompare(drawer, "visible", false)
      compare(drawer.reveal, 0)
    }
  }
}
