const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const test = require("node:test");
const vm = require("node:vm");

const source = fs.readFileSync(path.join(__dirname, "..", "Support.js"), "utf8")
  .replace(/^\s*\.pragma library\s*/, "");
const support = {};
vm.runInNewContext(source, support);

test("both feedback links prefill the manifest version in the matching issue form", () => {
  const manifest = fs.readFileSync(path.join(__dirname, "..", "manifest.json"), "utf8");
  const version = support.manifestVersion(manifest);
  for (const [kind, template] of [["bug", "bug_report.yml"], ["feature", "feature_request.yml"]]) {
    const url = new URL(support.issueUrl(kind, version));
    assert.equal(url.origin + url.pathname, "https://github.com/kelmankenberg/OmaNOAA/issues/new");
    assert.deepEqual([...url.searchParams.keys()].sort(), ["plugin_version", "template"]);
    assert.equal(url.searchParams.get("template"), template);
    assert.equal(url.searchParams.get("plugin_version"), JSON.parse(manifest).version);
    const form = fs.readFileSync(path.join(__dirname, "..", ".github", "ISSUE_TEMPLATE", template), "utf8");
    assert.match(form, /id: plugin_version[\s\S]*?validations:\s*\n\s+required: true/);
  }
});

test("version loading and links preserve prerelease and build metadata", () => {
  const version = support.manifestVersion('{"version":"2.3.4-beta.1+build.5"}');
  const url = new URL(support.issueUrl("bug", version));
  assert.equal(url.searchParams.get("plugin_version"), "2.3.4-beta.1+build.5");
});

test("invalid manifests and unsupported report types fail rather than submit an unknown version", () => {
  for (const text of ["{", "{}", '{"version":null}', '{"version":"unknown"}'])
    assert.throws(() => support.manifestVersion(text));
  assert.throws(() => support.issueUrl("other", "1.1.0"), /Unknown issue type/);
  assert.throws(() => support.issueUrl("bug", ""), /plugin version/);
});
