import QtQuick
import qs.Commons as Commons
import qs.Ui

SlideOut {
  id: root

  property string pluginVersion: ""
  property string errorKey: ""
  signal reportRequested(string kind)

  rightToLeft: Commons.I18n.rightToLeft
  drawerWidth: Commons.Style.space(340)
  animationDuration: Commons.Style.duration(opened ? 180 : 120)
  backgroundColor: Commons.Color.popups.background
  borderColor: Commons.Color.popups.border
  onOpenedChanged: if (opened) Qt.callLater(function () {
    if (root.opened) settingsClose.forceActiveFocus()
  })

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  Flickable {
    anchors.fill: parent
    anchors.margins: Commons.Style.space(16)
    clip: true
    contentWidth: width
    contentHeight: content.implicitHeight
    boundsBehavior: Flickable.StopAtBounds

    Column {
      id: content
      width: parent.width
      spacing: Commons.Style.space(14)

      Row {
        width: parent.width
        spacing: Commons.Style.space(8)
        Text {
          width: parent.width - settingsClose.width - Commons.Style.space(8)
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: strings.t("settings.title")
          color: Commons.Color.popups.text
          font.pixelSize: Commons.Style.font.title
          font.bold: true
          wrapMode: Text.WordWrap
        }
        Button {
          id: settingsClose
          objectName: "settingsClose"
          text: "✕"
          bordered: true
          focusable: true
          tooltipText: strings.t("settings.close")
          Accessible.name: strings.t("settings.close")
          onClicked: root.closeRequested()
        }
      }

      Text {
        objectName: "settingsVersion"
        width: parent.width
        textFormat: Text.PlainText
        text: root.pluginVersion !== ""
          ? strings.t("settings.version").arg(root.pluginVersion)
          : strings.t("settings.versionUnavailable")
        color: Commons.Color.popups.text
        font.pixelSize: Commons.Style.font.bodySmall
        wrapMode: Text.WordWrap
      }
      Button {
        objectName: "reportBugButton"
        width: parent.width
        text: strings.t("settings.reportBug")
        fontSize: Commons.Style.font.bodySmall
        bordered: true
        focusable: true
        enabled: root.pluginVersion !== ""
        onClicked: root.reportRequested("bug")
      }
      Button {
        objectName: "requestFeatureButton"
        width: parent.width
        text: strings.t("settings.requestFeature")
        fontSize: Commons.Style.font.bodySmall
        bordered: true
        focusable: true
        enabled: root.pluginVersion !== ""
        onClicked: root.reportRequested("feature")
      }
      Text {
        width: parent.width
        textFormat: Text.PlainText
        text: strings.t("settings.reportPrivacy")
        color: Commons.Color.popups.text
        opacity: 0.75
        font.pixelSize: Commons.Style.font.caption
        wrapMode: Text.WordWrap
      }
      Text {
        visible: root.errorKey !== ""
        width: parent.width
        textFormat: Text.PlainText
        text: root.errorKey === "" ? "" : strings.t(root.errorKey)
        color: Commons.Color.urgent
        font.pixelSize: Commons.Style.font.caption
        wrapMode: Text.WordWrap
      }
    }
  }
}
