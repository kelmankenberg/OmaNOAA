const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const test = require("node:test");
const vm = require("node:vm");

const source = fs.readFileSync(path.join(__dirname, "..", "Panel.qml"), "utf8");
const start = source.indexOf("  function chooseFavorite(index) {");
const end = source.indexOf("\n  function selectStation(", start);
assert.ok(start >= 0 && end > start);
const context = {};
vm.runInNewContext(source.slice(start, end), context);

test("choosing a favorite selects and plays it; the placeholder does nothing", () => {
  const station = { callsign: "WXK27" };
  const actions = [];
  context.favoriteStations = [station];
  context.favoriteChoiceIndex = 1;
  context.stateFilter = "Texas";
  context.searchText = "old";
  context.selectStation = selected => actions.push(["select", selected]);
  context.playSelected = () => actions.push(["play"]);

  context.chooseFavorite(1);
  assert.deepEqual(actions, [["select", station], ["play"]]);
  assert.equal(context.favoriteChoiceIndex, 0);
  assert.equal(context.stateFilter, "");
  assert.equal(context.searchText, "WXK27");

  actions.length = 0;
  context.chooseFavorite(0);
  assert.deepEqual(actions, []);
});
