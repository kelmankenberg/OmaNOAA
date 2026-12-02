import QtQuick
import "MapMath.js" as Geo
import "MapBoundaries.js" as Boundaries

Item {
  id: root

  property var stations: []
  property var unavailableCallsigns: ({})
  property color primaryColor: "#4488dd"
  property color mutedColor: "#777777"
  property color textColor: "#ffffff"
  property color backgroundColor: "#202020"
  property string attributionText: ""
  property string zoomInText: ""
  property string zoomOutText: ""
  property string noStreamText: ""
  property string failedText: ""
  property real centerX: Geo.project(39, -98).x
  property real centerY: Geo.project(39, -98).y
  property real zoom: 3
  readonly property var visibleStations: {
    var out = []
    for (var i = 0; i < stations.length; i++) {
      var position = Geo.stationPosition(stations[i], centerX, centerY, zoom, width, height)
      if (position.x >= -8 && position.x <= width + 8
          && position.y >= -8 && position.y <= height + 8)
        out.push({ station: stations[i], x: position.x, y: position.y })
    }
    return out
  }
  signal stationClicked(var station)

  clip: true

  function changeZoom(delta, x, y) {
    var next = Geo.clamp(zoom + delta, Geo.MIN_ZOOM, Geo.MAX_ZOOM)
    if (next === zoom) return
    var center = Geo.centerAfterZoom(centerX, centerY, zoom, next, x, y, width, height)
    centerX = center.x
    centerY = center.y
    zoom = next
  }

  function wheelZoom(angleDelta, pixelDelta, x, y) {
    var delta = pixelDelta !== 0 ? pixelDelta / 240 : angleDelta / 480
    changeZoom(Geo.clamp(delta, -0.5, 0.5), x, y)
  }

  onCenterXChanged: outlines.requestPaint()
  onCenterYChanged: outlines.requestPaint()
  onZoomChanged: outlines.requestPaint()
  onMutedColorChanged: outlines.requestPaint()

  Rectangle {
    anchors.fill: parent
    color: root.backgroundColor
  }

  Canvas {
    id: outlines
    objectName: "mapOutlines"
    anchors.fill: parent
    onPaint: {
      var ctx = getContext("2d")
      ctx.clearRect(0, 0, width, height)
      var size = Geo.TILE_SIZE * Math.pow(2, root.zoom)
      var left = root.centerX - width / (2 * size)
      var top = root.centerY - height / (2 * size)
      var right = left + width / size
      var bottom = top + height / size
      ctx.strokeStyle = root.mutedColor
      ctx.lineWidth = 1
      ctx.beginPath()
      for (var i = 0; i < Boundaries.paths.length; i++) {
        var path = Boundaries.paths[i]
        if (path[3] < top || path[1] > bottom) continue
        for (var wrap = -1; wrap <= 1; wrap++) {
          if (path[2] + wrap < left || path[0] + wrap > right) continue
          ctx.moveTo((path[4] + wrap - left) * size, (path[5] - top) * size)
          for (var j = 6; j < path.length; j += 2)
            ctx.lineTo((path[j] + wrap - left) * size, (path[j + 1] - top) * size)
        }
      }
      ctx.stroke()
    }
  }

  MouseArea {
    id: dragArea
    anchors.fill: parent
    preventStealing: true
    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
    property real lastX: 0
    property real lastY: 0
    onPressed: function (mouse) { lastX = mouse.x; lastY = mouse.y }
    onPositionChanged: function (mouse) {
      if (!pressed) return
      var size = Geo.TILE_SIZE * Math.pow(2, root.zoom)
      root.centerX = Geo.wrap(root.centerX - (mouse.x - lastX) / size)
      root.centerY = Geo.clamp(root.centerY - (mouse.y - lastY) / size, 0, 1)
      lastX = mouse.x
      lastY = mouse.y
    }
    onWheel: function (wheel) {
      root.wheelZoom(wheel.angleDelta.y, wheel.pixelDelta.y, wheel.x, wheel.y)
      wheel.accepted = true
    }
  }

  Repeater {
    model: root.visibleStations
    Item {
      id: marker
      objectName: "stationMarker"
      required property var modelData
      readonly property var station: modelData.station
      readonly property bool unavailable: station.feeds.length === 0 || !!root.unavailableCallsigns[station.callsign]
      x: modelData.x - width / 2
      y: modelData.y - height / 2
      width: 18
      height: 18
      z: 2

      Rectangle {
        width: 12
        height: 12
        anchors.centerIn: parent
        radius: 6
        color: marker.unavailable ? root.mutedColor : root.primaryColor
        border.color: root.backgroundColor
        border.width: 1
      }

      Rectangle {
        objectName: "stationLabel"
        visible: root.zoom >= 8
        x: marker.x + marker.width + label.width + 10 > root.width
          ? -width - 3 : marker.width + 3
        y: (parent.height - height) / 2
        width: label.implicitWidth + 8
        height: label.implicitHeight + 4
        color: root.backgroundColor
        opacity: 0.94
        radius: 3

        Text {
          id: label
          objectName: "stationLabelText"
          anchors.centerIn: parent
          textFormat: Text.PlainText
          text: marker.station.city + " · " + marker.station.callsign
            + (marker.station.frequency ? " · " + marker.station.frequency + " MHz" : "")
            + (marker.station.feeds.length === 0 ? " · " + root.noStreamText
              : marker.unavailable ? " · " + root.failedText : "")
          color: root.textColor
          font.pixelSize: 11
        }
      }

      MouseArea {
        anchors.fill: parent
        preventStealing: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.stationClicked(marker.station)
      }
    }
  }

  Row {
    z: 3
    anchors.left: parent.left
    anchors.top: parent.top
    anchors.margins: 8
    spacing: 4
    Repeater {
      model: [
        { label: "+", delta: 1, tooltip: root.zoomInText },
        { label: "−", delta: -1, tooltip: root.zoomOutText }
      ]
      Rectangle {
        required property var modelData
        width: 30
        height: 30
        radius: 4
        color: root.backgroundColor
        Text {
          anchors.centerIn: parent
          textFormat: Text.PlainText
          text: modelData.label
          color: root.textColor
          font.pixelSize: 20
        }
        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          Accessible.name: modelData.tooltip
          onClicked: root.changeZoom(modelData.delta, root.width / 2, root.height / 2)
        }
      }
    }
  }

  Rectangle {
    z: 3
    anchors.right: parent.right
    anchors.bottom: parent.bottom
    width: attribution.implicitWidth + 8
    height: attribution.implicitHeight + 4
    color: root.backgroundColor
    opacity: 0.94
    Text {
      id: attribution
      anchors.centerIn: parent
      textFormat: Text.PlainText
      text: root.attributionText
      color: root.textColor
      font.pixelSize: 11
    }
    MouseArea {
      anchors.fill: parent
      cursorShape: Qt.PointingHandCursor
      onClicked: Qt.openUrlExternally("https://www.naturalearthdata.com/")
    }
  }
}
