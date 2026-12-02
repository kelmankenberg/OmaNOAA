.pragma library

var MAX_RESPONSE_CHARS = 1500000;
var MAX_STATIONS = 1500;
var MAX_FAVORITES = 50;
var STREAM_HOSTS = [
  "icecast.matthewsmithyt.me",
  "icecast.sirenarchive.xyz",
  "radio.weatherusa.net",
  "wxr.gwes-cdn.net",
  "wxradio.org"
];

function boundedText(value, maxLength) {
  if (value === undefined || value === null) return "";
  return String(value).trim().slice(0, maxLength);
}

function safeLabel(value, maxLength) {
  return boundedText(value, maxLength)
    .replace(/</g, "‹")
    .replace(/>/g, "›")
    .replace(/&/g, "＆");
}

function safeStreamUrl(value) {
  var url = boundedText(value, 512);
  var match = /^https:\/\/([a-z0-9.-]+)(?::443)?(?:\/|$)/i.exec(url);
  if (!match) return "";
  var host = match[1].toLowerCase();
  return STREAM_HOSTS.indexOf(host) >= 0 ? url : "";
}

function cleanStation(raw) {
  if (!raw || typeof raw !== "object") return null;
  var callsign = boundedText(raw.callsign, 12).toUpperCase();
  if (raw.latitude === null || raw.latitude === undefined || raw.latitude === ""
      || raw.longitude === null || raw.longitude === undefined || raw.longitude === "") return null;
  var latitude = Number(raw.latitude);
  var longitude = Number(raw.longitude);
  if (!/^[A-Z0-9]{2,8}$/.test(callsign)
      || !isFinite(latitude) || latitude < -90 || latitude > 90
      || !isFinite(longitude) || longitude < -180 || longitude > 180) return null;

  var rawFeeds = Array.isArray(raw.feeds) ? raw.feeds.slice(0, 5) : [];
  var feeds = [];
  for (var i = 0; i < rawFeeds.length; i++) {
    var feed = rawFeeds[i] || {};
    var url = safeStreamUrl(feed.stream_url);
    if (url === "") continue;
    feeds.push({
      label: safeLabel(feed.label || "Stream", 32),
      sourceName: safeLabel(feed.source_name || "Community stream", 64),
      url: url
    });
  }

  return {
    callsign: callsign,
    city: safeLabel(raw.city || raw.tower_site || callsign, 80),
    state: safeLabel(raw.state_name || raw.state_slug || "", 48),
    stateSlug: boundedText(raw.state_slug, 4).toUpperCase(),
    frequency: boundedText(raw.frequency, 16),
    towerSite: safeLabel(raw.tower_site || "", 80),
    wfo: safeLabel(raw.wfo || "", 80),
    status: safeLabel(raw.status || "", 24),
    latitude: latitude,
    longitude: longitude,
    feeds: feeds
  };
}

function cleanDirectory(raw) {
  if (!Array.isArray(raw) || raw.length > MAX_STATIONS) return null;
  var stations = [];
  var seen = {};
  for (var i = 0; i < raw.length; i++) {
    var station = cleanStation(raw[i]);
    if (!station || seen[station.callsign]) continue;
    seen[station.callsign] = true;
    stations.push(station);
  }
  stations.sort(function (a, b) {
    var stateOrder = a.state.localeCompare(b.state);
    if (stateOrder !== 0) return stateOrder;
    var cityOrder = a.city.localeCompare(b.city);
    return cityOrder !== 0 ? cityOrder : a.callsign.localeCompare(b.callsign);
  });
  return stations;
}

function cleanFavorites(raw) {
  if (!Array.isArray(raw)) return [];
  var favorites = [];
  var seen = {};
  for (var i = 0; i < raw.length && favorites.length < MAX_FAVORITES; i++) {
    var callsign = boundedText(raw[i], 12).toUpperCase();
    if (!/^[A-Z0-9]{2,8}$/.test(callsign) || seen[callsign]) continue;
    seen[callsign] = true;
    favorites.push(callsign);
  }
  return favorites;
}

function feedSignature(feeds) {
  return feeds.map(function (feed) { return feed.url; }).sort().join("\n");
}

function nextFeedIndex(feeds, currentIndex, triedUrls) {
  for (var step = 1; step <= feeds.length; step++) {
    var index = (currentIndex + step) % feeds.length;
    if (triedUrls.indexOf(feeds[index].url) < 0) return index;
  }
  return -1;
}

function distanceKm(lat1, lon1, lat2, lon2) {
  var radians = Math.PI / 180;
  var dLat = (lat2 - lat1) * radians;
  var dLon = (lon2 - lon1) * radians;
  var a = Math.sin(dLat / 2) * Math.sin(dLat / 2)
    + Math.cos(lat1 * radians) * Math.cos(lat2 * radians)
    * Math.sin(dLon / 2) * Math.sin(dLon / 2);
  return 6371 * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
}

function nearestFeedStation(stations, latitude, longitude) {
  var nearest = null;
  var nearestDistance = Infinity;
  for (var i = 0; i < stations.length; i++) {
    var station = stations[i];
    if (!station.feeds || station.feeds.length === 0) continue;
    var distance = distanceKm(latitude, longitude, station.latitude, station.longitude);
    if (distance < nearestDistance) {
      nearest = station;
      nearestDistance = distance;
    }
  }
  return nearest ? { station: nearest, distanceKm: nearestDistance } : null;
}

function stateOptions(stations) {
  var seen = {};
  var states = [];
  for (var i = 0; i < stations.length; i++) {
    var state = stations[i].state;
    if (state !== "" && !seen[state]) {
      seen[state] = true;
      states.push(state);
    }
  }
  states.sort(function (a, b) { return a.localeCompare(b); });
  return ["All states"].concat(states);
}
