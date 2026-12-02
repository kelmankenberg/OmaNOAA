import QtQuick
import qs.Ui

BarWidget {
  id: root

  readonly property var panelItem: panelLoader.item
  readonly property bool opened: panelItem ? panelItem.opened === true : false

  function injectPanel() {
    if (!panelItem) return
    panelItem.bar = root.bar
    panelItem.settings = root.settings
    panelItem.anchorItem = button
    panelItem.hostWidget = root
  }

  function open() { if (panelItem) panelItem.open() }
  function close() { if (panelItem) panelItem.close() }
  function toggle() { if (panelItem) panelItem.toggle() }
  function closeForPopoutSwitch() {
    if (panelItem) panelItem.closeForPopoutSwitch()
  }
  function stopPlayback() { if (panelItem) panelItem.stopPlayback() }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  onBarChanged: injectPanel()
  onSettingsChanged: injectPanel()

  Loader {
    id: panelLoader
    active: true
    source: Qt.resolvedUrl("Panel.qml")
    visible: false
    onLoaded: Qt.callLater(root.injectPanel)
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.vertical ? "󰖐" : root.panelItem ? root.panelItem.barLabel : "󰖐 NWR"
    tooltipText: root.panelItem ? root.panelItem.barTooltip : "OmaNOAA — NOAA Weather Radio"
    onPressed: function (code) {
      if (code === Qt.LeftButton) root.toggle()
      else if (code === Qt.RightButton) root.stopPlayback()
    }
  }
}
