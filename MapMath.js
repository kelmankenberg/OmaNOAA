.pragma library

var TILE_SIZE = 256;
var MIN_ZOOM = 3;
var MAX_ZOOM = 12;

function clamp(value, minimum, maximum) {
  return Math.max(minimum, Math.min(maximum, value));
}

function wrap(value) {
  return ((value % 1) + 1) % 1;
}

function project(latitude, longitude) {
  var lat = clamp(latitude, -85.05112878, 85.05112878) * Math.PI / 180;
  return {
    x: wrap((longitude + 180) / 360),
    y: clamp((1 - Math.log(Math.tan(lat) + 1 / Math.cos(lat)) / Math.PI) / 2, 0, 1)
  };
}

function centerAfterZoom(centerX, centerY, oldZoom, newZoom, px, py, width, height) {
  var oldSize = TILE_SIZE * Math.pow(2, oldZoom);
  var newSize = TILE_SIZE * Math.pow(2, newZoom);
  return {
    x: wrap(centerX + (px - width / 2) * (1 / oldSize - 1 / newSize)),
    y: clamp(centerY + (py - height / 2) * (1 / oldSize - 1 / newSize), 0, 1)
  };
}

function stationPosition(station, centerX, centerY, zoom, width, height) {
  var point = project(station.latitude, station.longitude);
  var dx = point.x - centerX;
  if (dx > 0.5) dx -= 1;
  if (dx < -0.5) dx += 1;
  var size = TILE_SIZE * Math.pow(2, zoom);
  return { x: width / 2 + dx * size, y: height / 2 + (point.y - centerY) * size };
}
