const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const test = require("node:test");
const vm = require("node:vm");

const source = fs.readFileSync(path.join(__dirname, "..", "MapMath.js"), "utf8")
  .replace(/^\s*\.pragma library\s*/, "");
const context = {};
vm.runInNewContext(source + "\nthis.geo = { project, stationPosition, centerAfterZoom };", context);
const geo = context.geo;

test("projects the US and keeps the pointer's location fixed while zooming", () => {
  const center = geo.project(39, -98);
  const station = { latitude: 39, longitude: -98 };
  const before = geo.stationPosition(station, center.x, center.y, 3, 620, 420);
  assert.ok(Math.abs(before.x - 310) < 0.001);
  assert.ok(Math.abs(before.y - 210) < 0.001);
  const after = geo.centerAfterZoom(center.x, center.y, 3, 3.25, 400, 270, 620, 420);
  const anchored = geo.centerAfterZoom(after.x, after.y, 3.25, 3, 400, 270, 620, 420);
  assert.ok(Math.abs(anchored.x - center.x) < 1e-10);
  assert.ok(Math.abs(anchored.y - center.y) < 1e-10);
});

test("positions stations across the antimeridian", () => {
  const dot = geo.stationPosition({ latitude: 0, longitude: -179 }, 0.99, 0.5, 3, 620, 420);
  assert.ok(dot.x > 310 && dot.x < 350);
});
