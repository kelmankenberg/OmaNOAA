import QtQuick
import QtTest
import ".." as Plugin
import "../MapMath.js" as Geo

Item {
  width: 620
  height: 420

  Plugin.StationMap {
    id: map
    width: 620
    height: 420
    noStreamText: "no online stream"
    failedText: "streams failed on last attempt"
    stations: [{
      callsign: "WXK27", city: "Austin", latitude: 39, longitude: -98,
      feeds: [{ url: "https://wxradio.org/test" }]
    }]
  }
  TestCase {
    name: "StationMap"
    when: windowShown

    SignalSpy { id: selected; target: map; signalName: "stationClicked" }

    function init() {
      selected.clear()
      map.centerX = (82 / 360)
      map.centerY = 0.3822377994261004
      map.zoom = 3
    }

    function test_marker_click_selects_station() {
      compare(map.visibleStations.length, 1)
      var point = map.visibleStations[0]
      mouseClick(map, point.x, point.y)
      compare(selected.count, 1)
      compare(selected.signalArguments[0][0].callsign, "WXK27")
    }

    function test_labels_and_failed_station_markers() {
      var marker = findChild(map, "stationMarker")
      verify(marker !== null)
      verify(!marker.unavailable)
      map.unavailableCallsigns = ({ WXK27: true })
      verify(marker.unavailable)
      map.zoom = 8
      tryVerify(function () {
        var label = findChild(map, "stationLabel")
        return label !== null && label.visible
      })
      var text = findChild(map, "stationLabelText")
      verify(text.text.indexOf("streams failed on last attempt") >= 0)
      map.unavailableCallsigns = ({})
      verify(text.text.indexOf("streams failed on last attempt") < 0)
      map.stations = [{ callsign: "WXK27", city: "Austin", latitude: 39, longitude: -98, feeds: [] }]
      tryVerify(function () {
        var current = findChild(map, "stationLabelText")
        return current !== null && current.text.indexOf("no online stream") >= 0
      })
      map.stations = [{ callsign: "WXK27", city: "Austin", latitude: 39, longitude: -98,
                        feeds: [{ url: "https://wxradio.org/test" }] }]
    }

    function test_drag_and_zoom() {
      var oldX = map.centerX
      mousePress(map, 120, 120)
      mouseMove(map, 180, 120, 20)
      mouseRelease(map, 180, 120)
      verify(map.centerX < oldX)
      var oldZoom = map.zoom
      map.changeZoom(1, map.width / 2, map.height / 2)
      compare(map.zoom, oldZoom + 1)
    }

    function test_wheel_zoom_is_gentle_and_pointer_anchored() {
      var before = Geo.stationPosition(
        { latitude: 39, longitude: -98 }, map.centerX, map.centerY, map.zoom, map.width, map.height)
      mouseWheel(map, 120, 120, 0, 12)
      fuzzyCompare(map.zoom, 3.025, 0.00001)
      mouseWheel(map, 120, 120, 0, 120)
      fuzzyCompare(map.zoom, 3.275, 0.00001)
      var after = Geo.stationPosition(
        { latitude: 39, longitude: -98 }, map.centerX, map.centerY, map.zoom, map.width, map.height)
      var factor = Math.pow(2, map.zoom - 3)
      fuzzyCompare(after.x, 120 + (before.x - 120) * factor, 0.001)
      fuzzyCompare(after.y, 120 + (before.y - 120) * factor, 0.001)
      map.wheelZoom(0, 24, 120, 120)
      fuzzyCompare(map.zoom, 3.375, 0.00001)
    }

    function outlineNear(latitude, longitude) {
      var canvas = findChild(map, "mapOutlines")
      var point = Geo.stationPosition(
        { latitude: latitude, longitude: longitude },
        map.centerX, map.centerY, map.zoom, map.width, map.height)
      var image = grabImage(canvas)
      for (var x = Math.max(0, Math.floor(point.x) - 5); x < Math.min(image.width, point.x + 5); x++)
        for (var y = Math.max(0, Math.floor(point.y) - 5); y < Math.min(image.height, point.y + 5); y++)
          if (image.alpha(x, y) > 0) return true
      return false
    }

    function test_state_border_survives_pan_and_zoom() {
      // The Colorado-Utah border is inland, not a country coastline.
      wait(50)
      verify(outlineNear(38.5, -109.05))
      mousePress(map, 120, 120)
      mouseMove(map, 160, 140, 20)
      mouseRelease(map, 160, 140)
      wait(50)
      verify(outlineNear(38.5, -109.05))
      map.changeZoom(1, map.width / 2, map.height / 2)
      wait(50)
      verify(outlineNear(38.5, -109.05))
    }
  }
}
