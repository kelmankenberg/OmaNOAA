import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io as Io
import Quickshell.Services.Pipewire
import QtMultimedia
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model
import "Support.js" as Support

Panel {
  id: root
  moduleName: "kel.omanoaa"
  manageIpc: false

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  Io.FileView {
    id: manifestFile
    path: decodeURIComponent(Qt.resolvedUrl("manifest.json").toString().replace(/^file:\/\//, ""))
    blockLoading: true
  }

  readonly property string pluginVersion: {
    try {
      return Support.manifestVersion(manifestFile.text())
    } catch (error) {
      console.error("OmaNOAA: Could not read plugin version: " + error)
      return ""
    }
  }
  property bool settingsOpen: false
  property string supportErrorKey: ""
  property var anchorItem: null
  property var hostWidget: null
  property var stations: []
  property var selectedStation: null
  property var currentStation: null
  property var favoriteCallsigns: Model.cleanFavorites(setting("favoriteCallsigns", []))
  property var activePlayer: null
  property string currentUrl: ""
  property string searchText: ""
  property string stateFilter: ""
  property string errorKey: ""
  property string locationArea: ""
  property string locationCallsign: ""
  property int locationDistanceMiles: 0
  property bool loading: false
  property bool directoryLoaded: false
  property bool locating: false
  property bool playing: false
  property bool buffering: false
  property bool mapMode: false
  property int selectedFeedIndex: 0
  property int favoriteChoiceIndex: 0
  property int mirrorIndex: 0
  property real volume: {
    var value = Number(setting("volume", 0.8))
    return isFinite(value) ? Math.max(0, Math.min(1, value)) : 0.8
  }
  property string savedCallsign: String(setting("stationCallsign", "")).toUpperCase()
  readonly property var stateChoices: [strings.t("picker.allStates")].concat(Model.stateOptions(stations).slice(1))
  readonly property var favoriteStations: {
    var out = []
    for (var i = 0; i < favoriteCallsigns.length; i++) {
      for (var j = 0; j < stations.length; j++) {
        if (stations[j].callsign === favoriteCallsigns[i]) {
          out.push(stations[j])
          break
        }
      }
    }
    return out
  }
  readonly property var favoriteChoices: favoriteStations.length === 0
    ? [strings.t("favorites.none")]
    : [strings.t("favorites.choose")].concat(favoriteStations.map(function (station) {
      return strings.t("station.name").arg(station.city).arg(station.callsign)
    }))
  readonly property var unavailableCallsigns: {
    var out = {}
    for (var i = 0; i < stations.length; i++) {
      if (playback.unavailable(stations[i])) out[stations[i].callsign] = true
    }
    return out
  }
  readonly property string errorText: errorKey === "" ? "" : strings.t(errorKey)
  readonly property string locationMessage: locationCallsign === "" ? ""
    : strings.t("location.nearest").arg(locationArea).arg(locationCallsign).arg(locationDistanceMiles)
  readonly property string statusText: loading ? strings.t("status.loading")
    : directoryLoaded ? strings.t("status.loaded") : strings.t("status.initial")
  readonly property var filteredStations: {
    var query = searchText.trim().toLowerCase()
    var out = []
    for (var i = 0; i < stations.length; i++) {
      var station = stations[i]
      if (stateFilter !== "" && station.state !== stateFilter) continue
      var haystack = [
        station.callsign, station.city, station.state, station.stateSlug,
        station.frequency, station.towerSite, station.wfo
      ].join(" ").toLowerCase()
      if (query !== "" && haystack.indexOf(query) < 0) continue
      out.push(station)
    }
    return out
  }
  readonly property var selectedFeeds: selectedStation ? selectedStation.feeds : []
  readonly property string playbackStatusText: {
    if (!selectedStation) return ""
    if (selectedFeeds.length === 0) return strings.t("error.noStream")
    if (!playback.station || playback.station.callsign !== selectedStation.callsign) {
      return playback.unavailable(selectedStation)
        ? strings.t("status.failedPreviously") : strings.t("status.unchecked")
    }
    if (playback.phase === "failed") {
      if (playback.failureReason === "timeout") return strings.t("status.failedTimeout")
      if (playback.failureReason === "ended") return strings.t("status.failedEnded")
      return strings.t("status.failedError")
    }
    var feed = playback.station.feeds[playback.feedIndex]
    var name = feed ? feed.label : ""
    if (playback.phase === "connecting") return strings.t("status.connecting").arg(name)
    if (playback.phase === "buffering") return strings.t("status.buffering").arg(name)
    if (playback.phase === "playing") return strings.t("status.playing").arg(selectedStation.callsign)
    return strings.t("status.unchecked")
  }
  readonly property string fallbackStatusText: {
    if (playback.previousFailureReason === "" || playback.phase === "failed"
        || playback.phase === "idle" || playback.phase === "playing") return ""
    if (playback.previousFailureReason === "timeout") return strings.t("status.retryTimeout")
    if (playback.previousFailureReason === "ended") return strings.t("status.retryEnded")
    return strings.t("status.retryError")
  }
  readonly property string barLabel: playing && currentStation
    ? "󰖐 " + currentStation.callsign
    : selectedStation ? "󰖐 " + selectedStation.callsign : "󰖐 NWR"
  readonly property string barTooltip: currentStation && playback.phase === "connecting"
    ? strings.t("bar.connecting").arg(currentStation.callsign)
    : currentStation && playback.phase === "buffering"
      ? strings.t("bar.buffering").arg(currentStation.callsign)
    : currentStation && playback.phase === "failed"
      ? strings.t("bar.failed").arg(currentStation.callsign)
    : playing && currentStation
      ? strings.t("bar.playing").arg(currentStation.city).arg(currentStation.state).arg(currentStation.callsign)
    : selectedStation
      ? strings.t("bar.selected").arg(selectedStation.callsign)
      : strings.t("bar.default")

  function open() {
    controller.show()
    if (!directoryLoaded && !loading) fetchDirectory()
  }

  function close() { controller.hide() }
  function toggle() { if (opened) close(); else open() }
  function closeForPopoutSwitch() { close() }

  onOpenedChanged: if (!opened) settingsOpen = false
  onSettingsOpenChanged: {
    if (settingsOpen) supportErrorKey = ""
  }

  function closeSettings() {
    settingsOpen = false
    settingsButton.forceActiveFocus()
  }

  function openIssue(kind) {
    supportErrorKey = ""
    try {
      if (Qt.openUrlExternally(Support.issueUrl(kind, pluginVersion))) return
      console.error("OmaNOAA: Could not open issue form in the browser")
    } catch (error) {
      console.error("OmaNOAA: Could not prepare issue form: " + error)
    }
    supportErrorKey = "error.openIssue"
  }

  function switchPanel(direction) {
    if (bar && typeof bar.switchPanelFrom === "function")
      return bar.switchPanelFrom(hostWidget || root, direction)
    return false
  }

  function persistSettings() {
    var next = {}
    Object.keys(settings || {}).forEach(function (key) { next[key] = settings[key] })
    next.stationCallsign = selectedStation ? selectedStation.callsign : savedCallsign
    next.volume = volume
    next.favoriteCallsigns = Model.cleanFavorites(favoriteCallsigns)
    if (bar && bar.shell && typeof bar.shell.updateEntryInline === "function")
      bar.shell.updateEntryInline(moduleName, next)
    settings = next
  }

  function isFavorite(station) {
    return !!station && favoriteCallsigns.indexOf(station.callsign) >= 0
  }

  function toggleFavorite(station) {
    if (!station) return
    var next = Model.cleanFavorites(favoriteCallsigns)
    var index = next.indexOf(station.callsign)
    if (index >= 0) next.splice(index, 1)
    else if (next.length >= Model.MAX_FAVORITES) {
      errorKey = "error.favoritesLimit"
      return
    } else next.push(station.callsign)
    favoriteCallsigns = next
    errorKey = ""
    persistSettings()
  }

  function chooseFavorite(index) {
    favoriteChoiceIndex = 0
    if (index <= 0 || index > favoriteStations.length) return
    var station = favoriteStations[index - 1]
    stateFilter = ""
    searchText = station.callsign
    selectStation(station)
    playSelected()
  }

  function selectStation(station) {
    if (!station) return
    if (currentStation && currentStation.callsign !== station.callsign) stopPlayback()
    selectedStation = station
    selectedFeedIndex = 0
    errorKey = ""
    persistSettings()
  }

  function playSelected() {
    if (!selectedStation || selectedFeeds.length === 0) {
      errorKey = "error.noStream"
      return
    }
    var index = Math.max(0, Math.min(selectedFeedIndex, selectedFeeds.length - 1))
    currentStation = selectedStation
    buffering = true
    errorKey = ""
    playback.start(selectedStation, index)
  }

  function stopPlayback() {
    playback.stop()
    currentStation = null
    currentUrl = ""
    playing = false
    buffering = false
  }

  function disposePlayer() {
    var old = activePlayer
    activePlayer = null
    if (!old) return
    old.stop()
    old.destroy()
  }

  function openFeed(url, token) {
    disposePlayer()
    currentUrl = url
    selectedFeedIndex = playback.feedIndex
    buffering = true
    playing = false
    var instance = playerComponent.createObject(root, { attemptToken: token, source: url })
    if (!instance) {
      console.error("OmaNOAA: Unable to create audio player")
      Qt.callLater(function () { playback.fail(token) })
      return
    }
    activePlayer = instance
    instance.play()
  }

  Playback {
    id: playback
    onStartRequested: function (url, token) { root.openFeed(url, token) }
    onStopRequested: root.disposePlayer()
    onExhausted: {
      root.currentUrl = ""
      root.playing = false
      root.buffering = false
    }
  }

  function directoryFailed(messageKey) {
    loading = false
    errorKey = messageKey
  }

  function fetchDirectory() {
    if (loading) return
    loading = true
    errorKey = ""
    var xhr = new XMLHttpRequest()
    xhr.timeout = 15000
    xhr.onreadystatechange = function () {
      if (xhr.readyState !== XMLHttpRequest.DONE) return
      if (xhr.status !== 200 || xhr.responseText.length > Model.MAX_RESPONSE_CHARS) {
        root.directoryFailed("error.directoryFailed")
        return
      }
      try {
        var parsed = JSON.parse(xhr.responseText)
        var cleaned = Model.cleanDirectory(parsed)
        if (!cleaned || cleaned.length === 0) throw new Error("Invalid station directory")
        root.stations = cleaned
        root.directoryLoaded = true
        root.loading = false
        root.errorKey = ""
        if (root.selectedStation) {
          for (var i = 0; i < cleaned.length; i++) {
            if (cleaned[i].callsign === root.selectedStation.callsign) {
              root.selectedStation = cleaned[i]
              return
            }
          }
        }
        for (var j = 0; j < cleaned.length; j++) {
          if (cleaned[j].callsign === root.savedCallsign) {
            root.selectedStation = cleaned[j]
            root.selectedFeedIndex = 0
            break
          }
        }
      } catch (error) {
        root.directoryFailed("error.directoryInvalid")
      }
    }
    xhr.ontimeout = function () { root.directoryFailed("error.directoryTimeout") }
    xhr.onerror = function () { root.directoryFailed("error.directoryUnreachable") }
    try {
      xhr.open("GET", "https://api.wxindex.org/v1/stations/all-known")
      xhr.send()
    } catch (error) {
      directoryFailed("error.directoryStart")
    }
  }

  function findNearestByIp() {
    if (!directoryLoaded || locating) return
    locating = true
    locationArea = ""
    locationCallsign = ""
    errorKey = ""
    var xhr = new XMLHttpRequest()
    xhr.timeout = 12000
    xhr.onreadystatechange = function () {
      if (xhr.readyState !== XMLHttpRequest.DONE) return
      root.locating = false
      if (xhr.status !== 200 || xhr.responseText.length > 16000) {
        root.errorKey = "error.locationFailed"
        return
      }
      try {
        var location = JSON.parse(xhr.responseText)
        var latitude = Number(location.latitude)
        var longitude = Number(location.longitude)
        if (location.success !== true || String(location.country_code || "").toUpperCase() !== "US"
            || !isFinite(latitude) || latitude < 18 || latitude > 72
            || !isFinite(longitude) || longitude < -180 || longitude > -60)
          throw new Error("Unsupported location")
        var nearest = Model.nearestFeedStation(root.stations, latitude, longitude)
        if (!nearest) {
          root.errorKey = "error.noNearbyStream"
          return
        }
        root.selectStation(nearest.station)
        root.stateFilter = ""
        root.locationArea = Model.safeLabel([location.city, location.region_code].filter(function (part) {
          return !!part
        }).join(", "), 100)
        if (root.locationArea === "") root.locationArea = strings.t("location.nearby")
        root.locationCallsign = nearest.station.callsign
        root.locationDistanceMiles = Math.round(nearest.distanceKm * 0.621371)
        root.searchText = nearest.station.callsign
      } catch (error) {
        root.errorKey = "error.locationMismatch"
      }
    }
    xhr.ontimeout = function () {
      root.locating = false
      root.errorKey = "error.locationTimeout"
    }
    xhr.onerror = function () {
      root.locating = false
      root.errorKey = "error.locationUnreachable"
    }
    try {
      xhr.open("GET", "https://ipwho.is/")
      xhr.send()
    } catch (error) {
      locating = false
      errorKey = "error.locationStart"
    }
  }

  function saveVolume(value) {
    volume = Math.max(0, Math.min(1, Number(value)))
    persistSettings()
  }

  MediaDevices { id: mediaDevices }

  readonly property var defaultAudioSink: Pipewire.defaultAudioSink
  readonly property var defaultOutputDevice: {
    var sink = defaultAudioSink
    if (!sink) return null
    var outputs = mediaDevices.audioOutputs
    var nodeName = String(sink.name || "")
    for (var i = 0; nodeName !== "" && i < outputs.length; i++)
      if (String(outputs[i].id || "") === nodeName) return outputs[i]
    var description = String(sink.description || "")
    for (var j = 0; description !== "" && j < outputs.length; j++)
      if (String(outputs[j].description || "") === description) return outputs[j]
    return null
  }
  readonly property string defaultOutputKey: {
    var device = defaultOutputDevice
    return device ? String(device.id || "") + "|" + String(device.description || "") : ""
  }

  Timer {
    id: retargetTimer
    interval: 350
    onTriggered: {
      if ((!playback.pending && !playback.connected) || root.currentUrl === "") return
      playback.stalled(playback.token)
      root.openFeed(root.currentUrl, playback.token)
    }
  }

  onDefaultAudioSinkChanged: retargetTimer.restart()
  onDefaultOutputKeyChanged: retargetTimer.restart()

  Component {
    id: playerComponent
    MediaPlayer {
      id: player
      property int attemptToken: 0
      audioOutput: AudioOutput {
        device: root.defaultOutputDevice !== null
          ? root.defaultOutputDevice
          : mediaDevices.defaultAudioOutput
        volume: root.volume
      }
      function isCurrent() {
        return root.activePlayer === player && playback.token === attemptToken
      }
      function reportFailure(reason) {
        var failedToken = attemptToken
        Qt.callLater(function () {
          if (root.activePlayer === player) playback.fail(failedToken, reason)
        })
      }
      function updatePlayback() {
        if (!isCurrent()) return
        root.playing = playbackState === MediaPlayer.PlayingState
        if (root.playing && (mediaStatus === MediaPlayer.BufferedMedia
            || mediaStatus === MediaPlayer.LoadedMedia)) {
          root.buffering = false
          playback.succeeded(attemptToken)
        }
      }
      onPlaybackStateChanged: updatePlayback()
      onMediaStatusChanged: {
        if (!isCurrent()) return
        if (mediaStatus === MediaPlayer.LoadingMedia || mediaStatus === MediaPlayer.BufferingMedia
            || mediaStatus === MediaPlayer.StalledMedia) {
          root.buffering = true
          if (mediaStatus !== MediaPlayer.LoadingMedia || playback.connected)
            playback.stalled(attemptToken)
        } else if (mediaStatus === MediaPlayer.InvalidMedia || mediaStatus === MediaPlayer.EndOfMedia) {
          reportFailure(mediaStatus === MediaPlayer.EndOfMedia ? "ended" : "error")
        }
        updatePlayback()
      }
      onErrorOccurred: function (error, errorString) {
        if (!isCurrent()) return
        console.warn("OmaNOAA: Stream playback error: " + errorString)
        reportFailure("error")
      }
    }
  }

  KeyboardPanel {
    id: popup
    anchorItem: root.anchorItem
    owner: root.hostWidget || root
    bar: root.bar
    open: root.opened
    focusTarget: keyCatcher
    contentWidth: popup.fittedContentWidth(Style.space(620))
    contentHeight: popup.fittedContentHeight(content.implicitHeight, Style.space(760))

    PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      blocked: root.settingsOpen
      onCloseRequested: root.close()
      onTabRequested: function (direction) { root.switchPanel(direction) }

      Flickable {
        anchors.fill: parent
        enabled: !root.settingsOpen
        contentWidth: width
        contentHeight: content.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height

        Column {
          id: content
          width: parent.width
          spacing: Style.space(12)

          Row {
            width: parent.width
            spacing: Style.space(10)

            Column {
              width: parent.width - headerActions.width - Style.space(10)
              spacing: Style.space(3)

              Text {
                textFormat: Text.PlainText
                text: "OmaNOAA"
                color: Commons.Color.popups.text
                font.pixelSize: Style.font.title
                font.bold: true
              }
              Text {
                width: parent.width
                textFormat: Text.PlainText
                text: root.statusText
                color: Commons.Color.popups.text
                opacity: 0.7
                font.pixelSize: Style.font.caption
                wrapMode: Text.WordWrap
              }
            }

            Row {
              id: headerActions
              spacing: Style.space(6)
              Button {
                id: settingsButton
                objectName: "settingsButton"
                text: "⚙"
                fontSize: Style.font.body
                bordered: true
                focusable: true
                tooltipText: strings.t("settings.title")
                Accessible.name: strings.t("settings.title")
                onClicked: root.settingsOpen = !root.settingsOpen
              }
              Button {
                text: root.loading ? "…" : "↻"
                fontSize: Style.font.body
                bordered: true
                enabled: !root.loading
                tooltipText: strings.t("picker.refresh")
                onClicked: root.fetchDirectory()
              }
              Button {
                text: "✕"
                fontSize: Style.font.body
                bordered: true
                tooltipText: strings.t("picker.close")
                onClicked: root.close()
              }
            }
          }

          Row {
            width: parent.width
            spacing: Style.space(8)

            TextField {
              id: searchField
              width: parent.width * 0.58
              placeholderText: strings.t("picker.search")
              text: root.searchText
              selectByMouse: true
              onTextChanged: root.searchText = text
            }
            ComboBox {
              id: stateSelector
              width: parent.width - searchField.width - Style.space(8)
              model: root.stateChoices
              currentIndex: {
                if (root.stateFilter === "") return 0
                var index = root.stateChoices.indexOf(root.stateFilter)
                return index >= 0 ? index : 0
              }
              onActivated: function (index) {
                root.stateFilter = index === 0 ? "" : root.stateChoices[index]
              }
            }
          }

          ComboBox {
            width: parent.width
            model: root.favoriteChoices
            currentIndex: root.favoriteChoiceIndex
            enabled: root.favoriteStations.length > 0
            onActivated: function (index) { root.chooseFavorite(index) }
          }

          Row {
            spacing: Style.space(8)
            Button {
              text: strings.t("map.list")
              fontSize: Style.font.caption
              bordered: true
              selected: !root.mapMode
              onClicked: root.mapMode = false
            }
            Button {
              text: strings.t("map.map")
              fontSize: Style.font.caption
              bordered: true
              selected: root.mapMode
              onClicked: root.mapMode = true
            }
          }

          Row {
            width: parent.width
            spacing: Style.space(8)

            Button {
              text: root.locating ? strings.t("picker.locating") : strings.t("picker.findNearMe")
              fontSize: Style.font.caption
              bordered: true
              enabled: root.directoryLoaded && !root.locating
              onClicked: root.findNearestByIp()
            }
            Text {
              width: parent.width - Style.space(140)
              textFormat: Text.PlainText
              text: strings.t("picker.privacy")
              color: Commons.Color.popups.text
              opacity: 0.62
              font.pixelSize: Style.font.caption
              wrapMode: Text.WordWrap
            }
          }

          Text {
            visible: root.locationMessage !== ""
            width: parent.width
            textFormat: Text.PlainText
            text: root.locationMessage
            color: Commons.Color.popups.text
            opacity: 0.8
            font.pixelSize: Style.font.caption
            wrapMode: Text.WordWrap
          }

          Text {
            visible: root.errorText !== ""
            width: parent.width
            textFormat: Text.PlainText
            text: root.errorText
            color: Commons.Color.urgent
            font.pixelSize: Style.font.bodySmall
            wrapMode: Text.WordWrap
          }

          Column {
            visible: root.mapMode && root.currentStation !== null
            width: parent.width
            spacing: Style.space(2)

            Text {
              width: parent.width
              textFormat: Text.PlainText
              text: root.currentStation
                ? strings.t("status.mapSummary").arg(root.currentStation.callsign).arg(root.playbackStatusText)
                : ""
              color: playback.phase === "failed" ? Commons.Color.urgent : Commons.Color.popups.text
              font.pixelSize: Style.font.caption
              wrapMode: Text.WordWrap
            }
            Text {
              visible: root.fallbackStatusText !== ""
              width: parent.width
              textFormat: Text.PlainText
              text: root.fallbackStatusText
              color: Commons.Color.popups.text
              opacity: 0.8
              font.pixelSize: Style.font.caption
              wrapMode: Text.WordWrap
            }
          }

          ListView {
            id: stationList
            visible: !root.mapMode
            width: parent.width
            height: Math.min(Style.space(390), Math.max(Style.space(64), contentHeight))
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: root.filteredStations
            spacing: Style.space(4)

            delegate: Rectangle {
              required property var modelData
              width: stationList.width
              height: Style.space(62)
              radius: Style.cornerRadius
              color: root.selectedStation && root.selectedStation.callsign === modelData.callsign
                ? Util.alpha(Commons.Color.accent, 0.18) : Util.alpha(Commons.Color.popups.text, 0.05)

              MouseArea {
                anchors.fill: parent
                onClicked: root.selectStation(modelData)
              }

              Column {
                anchors.left: parent.left
                anchors.leftMargin: Style.space(10)
                anchors.right: playButton.left
                anchors.rightMargin: Style.space(8)
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.space(2)

                Text {
                  width: parent.width
                  textFormat: Text.PlainText
                  text: strings.t("station.name").arg(modelData.city).arg(modelData.callsign)
                  color: Commons.Color.popups.text
                  font.pixelSize: Style.font.bodySmall
                  font.bold: true
                  elide: Text.ElideRight
                }
                Text {
                  width: parent.width
                  textFormat: Text.PlainText
                  text: modelData.state + " · " + modelData.frequency + " MHz"
                    + (modelData.towerSite ? " · " + modelData.towerSite : "")
                    + " · " + (modelData.feeds.length === 0 ? strings.t("station.noStream")
                      : playback.unavailable(modelData) ? strings.t("station.unavailable")
                      : strings.t("station.listed"))
                  color: Commons.Color.popups.text
                  opacity: 0.65
                  font.pixelSize: Style.font.caption
                  elide: Text.ElideRight
                }
              }

              Button {
                id: favoriteButton
                anchors.right: parent.right
                anchors.rightMargin: Style.space(8)
                anchors.verticalCenter: parent.verticalCenter
                text: root.isFavorite(modelData) ? "★" : "☆"
                fontSize: Style.font.caption
                bordered: true
                selected: root.isFavorite(modelData)
                tooltipText: root.isFavorite(modelData)
                  ? strings.t("favorites.remove") : strings.t("favorites.add")
                onClicked: root.toggleFavorite(modelData)
              }

              Button {
                id: playButton
                anchors.right: favoriteButton.left
                anchors.rightMargin: Style.space(4)
                anchors.verticalCenter: parent.verticalCenter
                text: modelData.feeds.length > 0 ? strings.t("picker.play") : strings.t("picker.select")
                fontSize: Style.font.caption
                bordered: true
                onClicked: {
                  root.selectStation(modelData)
                  if (modelData.feeds.length > 0) root.playSelected()
                  else root.errorKey = "error.noStream"
                }
              }
            }
          }

          Text {
            visible: !root.mapMode && root.directoryLoaded && root.filteredStations.length === 0
            width: parent.width
            textFormat: Text.PlainText
            text: strings.t("picker.noMatches")
            color: Commons.Color.popups.text
            opacity: 0.7
            font.pixelSize: Style.font.bodySmall
          }

          Loader {
            width: parent.width
            height: Style.space(420)
            active: root.mapMode && root.opened
            visible: root.mapMode
            sourceComponent: StationMap {
              stations: root.filteredStations
              unavailableCallsigns: root.unavailableCallsigns
              primaryColor: Commons.Color.accent
              mutedColor: Commons.Color.muted
              textColor: Commons.Color.popups.text
              backgroundColor: Commons.Color.background
              noStreamText: strings.t("station.noStream")
              failedText: strings.t("station.unavailable")
              attributionText: strings.t("map.attribution")
              zoomInText: strings.t("map.zoomIn")
              zoomOutText: strings.t("map.zoomOut")
              onStationClicked: function (station) {
                root.selectStation(station)
                root.playSelected()
              }
            }
          }

          Text {
            visible: root.mapMode
            width: parent.width
            textFormat: Text.PlainText
            text: strings.t("map.legend")
            color: Commons.Color.popups.text
            opacity: 0.7
            font.pixelSize: Style.font.caption
            wrapMode: Text.WordWrap
          }

          Rectangle {
            visible: root.selectedStation !== null
            width: parent.width
            height: selectedDetails.implicitHeight + Style.space(18)
            radius: Style.cornerRadius
            color: Util.alpha(Commons.Color.popups.text, 0.06)

            Column {
              id: selectedDetails
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.top: parent.top
              anchors.margins: Style.space(9)
              spacing: Style.space(7)

              Text {
                width: parent.width
                textFormat: Text.PlainText
                text: root.selectedStation
                  ? strings.t("station.default").arg(root.selectedStation.city)
                    .arg(root.selectedStation.callsign).arg(root.selectedStation.frequency)
                  : ""
                color: Commons.Color.popups.text
                font.pixelSize: Style.font.bodySmall
                font.bold: true
                wrapMode: Text.WordWrap
              }

              Row {
                width: parent.width
                spacing: Style.space(7)

                ComboBox {
                  id: feedSelector
                  width: parent.width - playControl.width - volumeSlider.width - Style.space(18)
                  model: root.selectedFeeds.map(function (feed) {
                    return strings.t("picker.feedOption").arg(feed.label).arg(feed.sourceName)
                  })
                  enabled: root.selectedFeeds.length > 0
                  currentIndex: Math.min(root.selectedFeedIndex, Math.max(0, root.selectedFeeds.length - 1))
                  onActivated: function (index) { root.selectedFeedIndex = index }
                }
                Button {
                  id: playControl
                  text: root.playing || root.buffering ? strings.t("picker.stop") : strings.t("picker.play")
                  fontSize: Style.font.caption
                  bordered: true
                  enabled: root.selectedFeeds.length > 0
                  onClicked: root.playing || root.buffering ? root.stopPlayback() : root.playSelected()
                }
                Slider {
                  id: volumeSlider
                  width: Style.space(90)
                  from: 0
                  to: 1
                  value: root.volume
                  onMoved: root.volume = value
                  onPressedChanged: if (!pressed) root.saveVolume(value)
                }
              }

              Text {
                width: parent.width
                textFormat: Text.PlainText
                text: root.playbackStatusText
                color: playback.phase === "failed" ? Commons.Color.urgent : Commons.Color.popups.text
                font.pixelSize: Style.font.caption
                wrapMode: Text.WordWrap
              }
              Text {
                visible: root.fallbackStatusText !== ""
                width: parent.width
                textFormat: Text.PlainText
                text: root.fallbackStatusText
                color: Commons.Color.popups.text
                opacity: 0.8
                font.pixelSize: Style.font.caption
                wrapMode: Text.WordWrap
              }
            }
          }

          Text {
            width: parent.width
            textFormat: Text.PlainText
            text: strings.t("status.safety")
            color: Commons.Color.popups.text
            opacity: 0.62
            font.pixelSize: Style.font.caption
            wrapMode: Text.WordWrap
          }
        }
      }

      SettingsDrawer {
        id: settingsDrawer
        objectName: "settingsDrawer"
        anchors.fill: parent
        opened: root.settingsOpen
        pluginVersion: root.pluginVersion
        errorKey: root.supportErrorKey
        onCloseRequested: root.closeSettings()
        onReportRequested: function (kind) { root.openIssue(kind) }
      }
    }
  }
}
