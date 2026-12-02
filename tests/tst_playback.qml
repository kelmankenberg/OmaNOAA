import QtQuick
import QtTest
import ".." as Plugin

TestCase {
  id: testCase
  name: "Playback"

  Plugin.Playback { id: playback }
  SignalSpy { id: started; target: playback; signalName: "startRequested" }
  SignalSpy { id: exhausted; target: playback; signalName: "exhausted" }

  property var station: ({
    callsign: "WXK27",
    feeds: [
      { url: "https://wxradio.org/one" },
      { url: "https://wxradio.org/two" },
      { url: "https://wxradio.org/one" }
    ]
  })

  function init() {
    playback.stop()
    playback.failures = ({})
    playback.deadline.interval = 20000
    started.clear()
    exhausted.clear()
  }

  function cleanup() {
    playback.stop()
  }

  function test_fallback_wraps_and_marks_only_after_all_feeds_fail() {
    playback.start(station, 1)
    compare(started.count, 1)
    compare(playback.url, station.feeds[1].url)
    var firstToken = playback.token
    playback.fail(firstToken)
    compare(started.count, 2)
    compare(playback.url, station.feeds[0].url)
    verify(!playback.unavailable(station))
    playback.fail(firstToken)
    compare(started.count, 2)
    playback.fail(playback.token)
    compare(exhausted.count, 1)
    verify(playback.unavailable(station))
    compare(playback.url, "")
  }

  function test_retry_success_clears_failure_and_stop_ignores_late_errors() {
    playback.start(station, 0)
    playback.fail(playback.token)
    playback.fail(playback.token)
    verify(playback.unavailable(station))
    playback.start(station, 0)
    verify(!playback.unavailable(station))
    var token = playback.token
    playback.succeeded(token)
    verify(playback.connected)
    playback.stop()
    playback.fail(token)
    verify(!playback.unavailable(station))
    compare(exhausted.count, 1)
  }

  function test_timeout_falls_back_and_failure_expires() {
    playback.deadline.interval = 25
    playback.start(station, 0)
    tryCompare(started, "count", 2, 1000)
    tryCompare(exhausted, "count", 1, 1000)
    verify(playback.unavailable(station))
    playback.expireFailures(playback.clock + 600000)
    verify(!playback.unavailable(station))
    compare(Object.keys(playback.failures).length, 0)
  }

  function test_changed_feeds_do_not_inherit_old_failure() {
    playback.start(station, 0)
    playback.fail(playback.token)
    playback.fail(playback.token)
    verify(playback.unavailable(station))
    verify(!playback.unavailable({
      callsign: "WXK27",
      feeds: [{ url: "https://wxradio.org/new" }]
    }))
  }

  function test_connection_phases_and_failure_reasons() {
    compare(playback.phase, "idle")
    playback.start(station, 0)
    compare(playback.phase, "connecting")
    var firstToken = playback.token
    playback.stalled(firstToken)
    compare(playback.phase, "buffering")
    playback.fail(firstToken, "error")
    compare(playback.phase, "connecting")
    compare(playback.previousFailureReason, "error")
    playback.stalled(firstToken)
    compare(playback.phase, "connecting")
    playback.succeeded(playback.token)
    compare(playback.phase, "playing")
    compare(playback.previousFailureReason, "")
    playback.stalled(playback.token)
    compare(playback.phase, "buffering")
    playback.fail(playback.token, "ended")
    compare(playback.phase, "failed")
    compare(playback.failureReason, "ended")
    playback.stop()
    compare(playback.phase, "idle")
    compare(playback.failureReason, "")
  }

  function test_rebuffering_times_out_and_falls_back() {
    playback.deadline.interval = 25
    playback.start(station, 0)
    playback.succeeded(playback.token)
    playback.stalled(playback.token)
    tryCompare(started, "count", 2, 1000)
    compare(playback.phase, "connecting")
    compare(playback.previousFailureReason, "timeout")
    tryCompare(exhausted, "count", 1, 1000)
    compare(playback.phase, "failed")
    compare(playback.failureReason, "timeout")
  }
}
