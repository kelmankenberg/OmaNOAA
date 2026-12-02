import QtQuick
import "Model.js" as Model

QtObject {
  id: root

  property var station: null
  property string url: ""
  property int feedIndex: -1
  property int token: 0
  property bool pending: false
  property bool connected: false
  property string phase: "idle"
  property string failureReason: ""
  property string previousFailureReason: ""
  property var triedUrls: []
  property var failures: ({})
  property double clock: Date.now()

  signal startRequested(string url, int token)
  signal stopRequested()
  signal exhausted()

  property Timer deadline: Timer {
    interval: 20000
    onTriggered: root.fail(root.token, "timeout")
  }
  property Timer expiry: Timer {
    interval: 60000
    repeat: true
    running: Object.keys(root.failures).length > 0
    onTriggered: root.expireFailures(Date.now())
  }

  function unavailable(candidate) {
    if (!candidate || !candidate.feeds || candidate.feeds.length === 0) return false
    var entry = failures[candidate.callsign]
    return !!entry && entry.signature === Model.feedSignature(candidate.feeds)
      && clock - entry.time < 600000
  }

  function clearFailure(callsign) {
    if (!failures[callsign]) return
    var next = Object.assign({}, failures)
    delete next[callsign]
    failures = next
  }

  function expireFailures(now) {
    clock = now
    var next = {}
    Object.keys(failures).forEach(function (callsign) {
      if (now - failures[callsign].time < 600000) next[callsign] = failures[callsign]
    })
    failures = next
  }

  function start(candidate, index) {
    stop()
    if (!candidate || !candidate.feeds || candidate.feeds.length === 0) return
    station = candidate
    triedUrls = []
    clearFailure(candidate.callsign)
    attempt(Math.max(0, Math.min(Number(index) || 0, candidate.feeds.length - 1)))
  }

  function attempt(index) {
    var feed = station.feeds[index]
    feedIndex = index
    url = feed.url
    triedUrls = triedUrls.concat([url])
    token++
    pending = true
    connected = false
    phase = "connecting"
    deadline.restart()
    startRequested(url, token)
  }

  function fail(attemptToken, reason) {
    if (!station || attemptToken !== token || (!pending && !connected)) return
    failureReason = reason === "timeout" || reason === "ended" ? reason : "error"
    deadline.stop()
    pending = false
    connected = false
    var nextIndex = Model.nextFeedIndex(station.feeds, feedIndex, triedUrls)
    if (nextIndex >= 0) {
      previousFailureReason = failureReason
      attempt(nextIndex)
      return
    }
    var next = Object.assign({}, failures)
    clock = Date.now()
    next[station.callsign] = { signature: Model.feedSignature(station.feeds), time: clock }
    failures = next
    token++
    url = ""
    phase = "failed"
    stopRequested()
    exhausted()
  }

  function succeeded(attemptToken) {
    if (!station || attemptToken !== token || (!pending && !connected)) return
    pending = false
    connected = true
    phase = "playing"
    previousFailureReason = ""
    deadline.stop()
    clearFailure(station.callsign)
  }

  function stalled(attemptToken) {
    if (!station || attemptToken !== token || (!pending && !connected)) return
    if (phase === "buffering") return
    if (connected) deadline.restart()
    phase = "buffering"
  }

  function stop() {
    deadline.stop()
    token++
    pending = false
    connected = false
    phase = "idle"
    failureReason = ""
    previousFailureReason = ""
    station = null
    url = ""
    feedIndex = -1
    triedUrls = []
    stopRequested()
  }
}
