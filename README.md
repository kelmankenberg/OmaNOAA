# OmaNOAA

Browse NOAA Weather Radio stations and listen to available community streams
without leaving your Omarchy bar.

![OmaNOAA showing the station map and version-aware Settings drawer](preview.png)

> **Not an emergency alert system.** Internet streams can be delayed, silent,
> or unavailable. Use a dedicated NOAA Weather Radio receiver for warnings.
> OmaNOAA is a community project and is not affiliated with NOAA or the
> National Weather Service.

## Features

- Search the WeatherIndex transmitter catalog by callsign, city, state,
  frequency, tower site, or Weather Forecast Office.
- Browse a draggable, zoomable map with local country and US state outlines.
  Click a station dot to select it and start an available stream.
- Save favorite stations and start playback directly from the favorites list.
- Choose alternate feeds, with automatic fallback when a feed fails, ends,
  or stalls for 20 seconds.
- See connecting, buffering, playback, retry, and failure status in the picker,
  plus connection state in the bar tooltip.
- Identify stations with no listed feed or an all-feed failure on the last
  attempt. Failure flags expire after ten minutes and never prevent a retry.
- Optionally find the nearest station with a listed stream using approximate
  IP-based location.
- Follow the active Omarchy theme. English strings are included with the
  shell's language fallback mechanism.
- Open the slide-out Settings drawer to report a bug or request a feature,
  with the installed plugin version filled in automatically.

## Requirements

An Omarchy installation with the plugin-capable Quickshell shell and shared
`qs.Ui` / `qs.Commons` components, including `Translations`. Developed and
tested on Omarchy 4.5.0 with Qt 6.12.

Runtime dependencies:

- Quickshell and Qt Quick / Qt Quick Controls, supplied by Omarchy.
- Qt Multimedia (`qt6-multimedia` on Arch) and its audio backend.
- PipeWire and Quickshell's PipeWire integration for default-output selection.
- Internet access for the station directory and audio streams.

There are no Python, Node.js, Qt Location, browser, API-key, or map-tile
dependencies at runtime. The plugin does not install packages or run shell
commands.

## Install

```sh
omarchy plugin add https://github.com/kelmankenberg/OmaNOAA.git --enable
```

The plugin ID is `kel.omanoaa`. To position an already installed copy after
the weather widget:

```sh
omarchy plugin enable kel.omanoaa --after omarchy.weather
```

If you already have the original non-git local copy of OmaNOAA, back up that
plugin directory before replacing it with a git-managed installation. Keep
the same plugin ID to retain the bar's saved station, favorites, and volume.
Do not overwrite your whole `shell.json`.

## Use

Click the **OmaNOAA / NWR** bar button to open the picker. Closing the picker
does not stop audio. Right-click the bar button or use **Stop** to stop it.
On a vertical bar the button uses an icon; its tooltip still shows the station.

Click the **Settings** gear to slide out the settings drawer. **Report a bug**
and **Request a feature** open the matching GitHub issue form in your browser,
prefilled with the version read from the installed plugin's manifest. Review
and submit the form yourself; a GitHub account is required. The same issue
templates are available in the repository and require a plugin version.
Close the drawer with its close button, Escape, or a click outside it.
Opening settings does not stop audio or change the selected station.

Search or choose a state to narrow the station list. Selecting a row saves
the default station; its **Play** button starts audio when a stream is listed.
The dropdown beside Play/Stop selects a feed provider, not a station history.
Use the star to add or remove a favorite; choosing a favorite starts playback.
The volume slider controls this player's output.

### Map and availability

Choose **Map**, drag to pan, and use the wheel or **+ / -** to zoom. Station
labels appear at close zoom. Search and state filters apply to the map too.

| Indicator | Meaning |
| --- | --- |
| Accent-colored dot | At least one public stream is listed; availability is untested. |
| Muted dot | No public stream is listed, or every listed feed failed on the last attempt. |
| Connecting / buffering | The player is opening a feed or waiting for more audio. |
| Trying another feed | The previous feed timed out, ended, or had a playback error. |
| All listed streams failed | The last attempt exhausted the available feeds. You can retry immediately. |

These indicators describe **internet feeds**, not whether the radio
transmitter is on air. Streams are not probed in the background. Temporary
failure flags are session-local and last up to ten minutes. Map borders are
simplified outlines rather than street-level geography.

### Find near me

**Find near me** is optional and runs only when clicked. It asks `ipwho.is`
for approximate city-level location based on the public IP, then selects the
nearest station with a listed stream. It does not start playback.

Location can be inaccurate, especially with a VPN. The nearest streamed
station may not cover your county, and a listed stream may be offline.
Confirm the station's coverage independently.

## Network access and saved settings

| Destination | When / purpose |
| --- | --- |
| `api.wxindex.org` | Loads the public station catalog on first opening and manual refresh. |
| `ipwho.is` | Optional approximate IP location, only after clicking Find near me. |
| Community stream providers below | Audio connection when playback is requested, including alternate-feed fallback. |
| `github.com` | Opens the selected public feedback form in your browser only when Report a bug or Request a feature is clicked. |

Approved initial stream hosts are `wxradio.org`, `radio.weatherusa.net`,
`wxr.gwes-cdn.net`, `icecast.matthewsmithyt.me`, and
`icecast.sirenarchive.xyz`. Only HTTPS catalog URLs on this allowlist are
accepted. Media redirects and delivery are handled by Qt Multimedia.
Contacted providers receive the connection's public IP and normal request
metadata. Clicking map attribution opens Natural Earth's website in your
browser.

Map outlines are bundled: browsing the map makes no map-provider requests.
There is no periodic catalog refresh, background geolocation, stream
availability polling, or plugin analytics.

The selected callsign, favorites, and volume are saved in the plugin's entry
in `~/.config/omarchy/shell.json`. Approximate location and temporary stream
failure flags are not persisted.

## Update, disable, or remove

For a git-managed installation:

```sh
omarchy plugin update kel.omanoaa --yes
```

Disable the widget without deleting its files:

```sh
omarchy plugin disable kel.omanoaa
```

Remove the installed plugin:

```sh
omarchy plugin remove kel.omanoaa
```

These are Omarchy-managed operations. The plugin itself does not install
services, change keybindings, or modify other applications' configuration.

## Development

From a checkout of this repository, validate its manifest:

```sh
omarchy plugin validate .
```

Node.js is needed only for JavaScript tests. Qt 6's `qmltestrunner` and
`qmllint` are needed for QML checks (`qt6-declarative` on Arch):

```sh
node --test tests/*.test.js
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
  /usr/lib/qt6/bin/qmltestrunner -input tests
qmllint Playback.qml StationMap.qml SlideOut.qml
```

Use the Qt **6** runner, not a Qt 5 `qmltestrunner` on `PATH`. The tests
cover playback state, feed fallback, timeout/recovery, map markers, and
pan/zoom behavior, settings drawer interaction, and version-prefilled
feedback links without contacting stream providers.

Report problems through [GitHub issues](https://github.com/kelmankenberg/OmaNOAA/issues),
including your Omarchy version, station callsign, chosen provider, and
displayed status. Do not include private location or other sensitive data.

## License and credits

Plugin source: [MIT](LICENSE), copyright 2026 kelmankenberg.

Station inventory and feed metadata:
[WeatherIndex](https://wxindex.org/api/). Audio comes from independent
community relay operators, not official NOAA internet streams. Listing a
feed does not imply ownership or a guarantee of availability.

Bundled state outlines derive from Natural Earth via
[datasets/geo-admin1-us](https://github.com/datasets/geo-admin1-us),
whose data is dedicated to the public domain under the
[PDDL](https://opendatacommons.org/licenses/pddl/1-0/).
Country outlines come from
[Natural Earth](https://github.com/nvkelso/natural-earth-vector).
Natural Earth's original data is public domain. See
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) for source details.

The preview uses actual plugin components and public station data in a
staged session; no live feed availability or emergency service is implied.
