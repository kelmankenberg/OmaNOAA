const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const test = require("node:test");
const vm = require("node:vm");

const sourcePath = path.join(__dirname, "..", "Model.js");
const source = fs.readFileSync(sourcePath, "utf8")
  .replace(/^\s*\.pragma library\s*/, "");
const context = {};
vm.runInNewContext(source + `
  this.Model = {
    cleanStation: cleanStation,
    cleanDirectory: cleanDirectory,
    cleanFavorites: cleanFavorites,
    nextFeedIndex: nextFeedIndex,
    nearestFeedStation: nearestFeedStation,
    safeLabel: safeLabel
  };
`, context);
const Model = context.Model;

test("cleans labels and rejects stream URLs outside approved HTTPS hosts", () => {
  const station = Model.cleanStation({
    callsign: "WXK27",
    city: "<img src=x>",
    latitude: 30,
    longitude: -97,
    feeds: [
      { label: "Live", source_name: "WXRadio", stream_url: "https://wxradio.org/TX-WXK27" },
      { label: "Bad", source_name: "Untrusted", stream_url: "https://example.invalid/audio" }
    ]
  });

  assert.equal(station.city, "‹img src=x›");
  assert.equal(station.feeds.length, 1);
  assert.equal(station.feeds[0].url, "https://wxradio.org/TX-WXK27");
});

test("nearest auto-selection skips stations without public feeds", () => {
  const stations = Model.cleanDirectory([
    { callsign: "NOSTRM", city: "Nearby", latitude: 44.9, longitude: -93.2, feeds: [] },
    { callsign: "FAR", city: "Far", latitude: 47, longitude: -93, feeds: [] },
    {
      callsign: "FEED",
      city: "Stream",
      latitude: 45.1,
      longitude: -93.2,
      feeds: [{ stream_url: "https://wxr.gwes-cdn.net/FEED" }]
    }
  ]);
  const nearest = Model.nearestFeedStation(stations, 44.9, -93.2);

  assert.equal(nearest.station.callsign, "FEED");
  assert.ok(nearest.distanceKm > 0);
});

test("rejects incomplete or oversized station catalogs", () => {
  assert.equal(Model.cleanStation({ callsign: "WXK27", latitude: null, longitude: -97 }), null);
  assert.equal(Model.cleanDirectory(new Array(1501).fill({})), null);
  assert.equal(Model.safeLabel("WXK27", 5), "WXK27");
});

test("cleans favorite callsigns and caps the saved list", () => {
  const favorites = Model.cleanFavorites(["wxk27", "<img>", "WXK27", "KEC61", ...Array(60).fill("WNG123")]);

  assert.deepEqual(Array.from(favorites), ["WXK27", "KEC61", "WNG123"]);
  assert.equal(Model.cleanFavorites(Array(60).fill("WNG123")).length, 1);
  assert.equal(Model.cleanFavorites(Array.from({ length: 60 }, (_, i) => `WX${i}`)).length, 50);
});

test("feed fallback wraps and skips already attempted URLs", () => {
  const feeds = [{ url: "a" }, { url: "b" }, { url: "a" }];
  assert.equal(Model.nextFeedIndex(feeds, 1, ["b"]), 2);
  assert.equal(Model.nextFeedIndex(feeds, 2, ["b", "a"]), -1);
});
