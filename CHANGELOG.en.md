# Release Changelog

**English** · [简体中文](CHANGELOG.md) · [Back to Project Home](README.en.md)

For release packages, checksums, and full release assets, see [GitHub Releases](https://github.com/xmz28/CarWithin/releases).

## What’s new in 1.0.24

- Merged YadaFlow iOS 1.0.3 Yadea features: 4.3/5/6/7-inch instrument profiles, display-area cropping with dynamic calibration, M Power / Navigation / F1 ride dashboards, AMap navigation and MapKit snapshots, CoreMotion sensors, handlebar key mapping, community themes, bundled fonts and home preview artwork.
- Added dashboard overlay during CarPlay and standalone Yadea dashboard casting; Yadea output settings now include Dashboard Preview & Startup Animation and Play Startup Animation entries.
- Preserved the existing Yadea transport, BLE telemetry and CSV, BLE + Wi-Fi capture, wallpaper upload, ReplayKit mirroring, channel lookup, pre-operation hints, 2-second watchdog and double-confirm cleanup.
- Fixed dashboard frames with no deadline never sending, native Navigation layout being cropped twice, cross-thread cache resets, standalone dashboard mode validation and preview playback state restoration.

## What’s new in 1.0.23

- Merged upstream CarWithin-main 1.1.3 (59 commits): experimental profiles for CFMOTO 450MT / 450NK / 675NK / 800NK Advanced, Wuyang Honda NWF150, GK STORR500 and Voge DS625X.
- Improved Ninebot first-frame/decoder recovery, ZEEHO discovery and memory handling, and reduced browser video copies; fixed the 2025 Benelli 552X canvas and keepalive/frame replies for several dashboards.
- Local CarPlay on iOS 16 reports the startup stage that timed out and retries keyframe requests; fixed the Yadea telemetry watchdog not being cancelled after control verification.
- Existing profile IDs stay unchanged and new upstream profiles use 70–72; Yadea projection, BLE telemetry, mirroring, wallpaper, channel lookup and cleanup confirmations are preserved.

## What’s new in 1.0.22

- Merged upstream CarWithin-main 1.1.2 (65 commits): vehicle preset import with declarative protocols, Debug Mode, and experimental profiles for the Wuyang Honda NWT150 Pro and CFMOTO 450MT / 450NK / 675NK / 800NK Advanced.
- Fixed NWG150 reconnect loops, Voge 250RR frame backlog and artifacts, and the CFMOTO 800MT-X portrait layout; fixed stale primary data after a YanYang BMS auxiliary read timeout.
- Added Settings → Vehicle Presets for importing `.cwprofile` files from local storage, GitHub links, or QR codes; the Logs page now has Debug Mode for viewing, exporting, and clearing stored logs.
- TAILG 7-inch keeps persisted ID 61, CFMOTO 800MT-X and Voge 250RR keep 63/64, and new upstream profiles use 65–69 so saved selections are not overwritten.
- Kept the local Yadea projection, BLE telemetry, channel lookup, pre-operation hints, and cleanup confirmations.

> Versions 1.0.21–1.0.5 are this repository’s history; 1.1.x tracks upstream.

## What’s new in 1.0.21

- Merged upstream CarWithin-main: CarLink direct output, CFMOTO 800MT-X and VOGE 250RR experimental profiles, plus iOS 16 startup timing and instrument auto-start improvements.
- Fixed the system overlay left on the local preview after closing Picture in Picture; slimmed the EasyConn dependency and added the CarLink build configuration.
- TAILG 7-inch keeps persisted ID 61; CFMOTO 800MT-X and VOGE 250RR use 63/64 and CarLink direct uses 201 to avoid collisions with existing saved profiles.
- Merged the upstream Start Local CarPlay and Stop CarPlay Shortcuts actions. They can run from a Wi-Fi trigger, open the app, and use the currently selected output profile.
- Yadea projection, channel lookup, pre-operation hints, telemetry export and cleanup remain unchanged.

## What’s new in 1.0.20

- Stopping CarPlay now disconnects Yadea vehicle BLE immediately and disables telemetry parsing and BLE/Wi-Fi capture writes; a 2-second watchdog covers control-connection loss.
- The telemetry page exports telemetry CSV and BLE + Wi-Fi capture JSONL from two separate rows, and clears them separately.
- Diagnostics & Labs › Logs now includes Clear diagnostic log.
- The telemetry CSV, raw capture and diagnostic log cleanup actions require a second confirmation.
- Removed the duplicate Yadea card connection-settings entry; use Output Settings instead.

## What’s new in 1.0.19

- Merged 29 upstream CarWithin-main 1.0.11 commits: TAILG 7-inch, Zontes 150D, and ZEEHO AE3 / AE3i presets plus the Benelli 552X / EasyConn legacy video path.
- Corrected the AE5i Pro and generic 2024 Benelli 552X canvases; improved Ninebot 5/7-inch reconnects, Shouqu connection-loss handling, and CFMoto/ZEEHO 6.2-inch recovery auto-start.
- Live Activities are off by default on new installations; existing preferences are retained.
- TAILG 7-inch now uses its own persisted ID 61; an upstream saved value of 54 migrates when the TAILG address is present.
- Yadea projection, frame-rate/quality/scale controls, BLE + Wi-Fi capture, and all existing vehicle presets are retained.

## What’s new in 1.0.18

- Removed the Start/Stop CarWithin Projection Shortcuts actions and the lock-screen auto-start settings page; use the in-app “Auto-start CarPlay / start when joining dashboard Wi-Fi” controls instead. The related Keychain background-read changes were reverted.
- Yadea teardown now ignores an `0xF1` rejection of `0x11 NAV_END` and keeps waiting for the `0x13` stop acknowledgement.
- With Yadea auto-reconnect disabled, the status now points to Retry Dashboard; the congestion log reports the actual preset values.
- High quality now targets the 80 KiB protocol limit; English translations were added for the new settings copy.
- Ninebot 7-inch reconnect timeouts now use the shared constant, with a comment for conversation rollover.

## What’s new in 1.0.17

- Merged upstream CarWithin-main: Ninebot 5/7-inch reconnect and KCP conversation recovery, optional Bluetooth frame logging, ZEEHO AE5i/AE5i Pro 1024×484 full-screen canvas fix, and Android battery settings/BMS record updates.
- Yadea adds target frame rate (Auto/6–20 FPS), quality/anti-stutter presets, picture scale, vertical position, and auto-reconnect settings.
- Yadea now defaults to aspect-fill; use scale/position to avoid the dashboard status bar and yellow P indicator.
- Added Start/Stop CarWithin Projection Shortcuts actions that can start from the lock screen; the MFi identity Keychain item is readable after first unlock (removed in 1.0.18).
- BLE vehicle telemetry and BLE + Wi-Fi capture are merged into one analysis switch, off by default; existing settings migrate automatically.
- Yadea now sends `0x11 NAV_END` before the `0x13` stop command.

## What’s new in 1.0.16

- Synced upstream 1.0.10: ZXMOTO 820R, ZEEHO AE6, Wuyang Honda NWG150, Haojue UFR150, handlebar keys/volume control, BMS scan ordering and ANT channel updates, and KOVE 450RR reconnect recovery.
- Added a unified BLE + Wi-Fi protocol capture: `CaptureLogger` persists records, `CaptureRecord` defines the JSONL format, `BLEHooks` taps GATT callbacks, and `WiFiHooks` taps TCP 8888 / UDP 8889.
- BLE records advertisements, services/characteristics, every write and notification; Wi-Fi records complete TCP control frames, JPEG sequence/length, and the first UDP datagram header. Authentication keys remain redacted.
- Export `CarWithin-yadea-capture-*.jsonl` from Yadea telemetry or Output settings for Python decoding and completing the BMS/control protocol.
- BLE telemetry and BLE + Wi-Fi protocol capture are now independent analysis switches, off by default; when off, CarWithin does not auto-connect vehicle BLE, parse or record telemetry, or write capture files, and normal Wi-Fi projection is unaffected (merged into one switch in 1.0.17).

## What’s new in 1.0.15

- Merged upstream CarWithin 1.0.9: Ninebot auto-start/reconnect, browser reconnect, more dashboard auto-start profiles, KOVE 800X Hard, Shouqu 5-inch JPEG, projection shortcuts and Live Activity, and ANT reconnection.
- Yadea adds Full screen (keep native speed ring / P): CarPlay fills the whole 800×480 frame instead of reserving a 48 px top / 72 px bottom safe area. The dashboard’s own yellow P and speed ring can remain on top.
- The Yadea display-area page adds a dedicated preset to switch between full screen and the safe-area inset.

## What’s new in 1.0.14

- The Yadea BLE telemetry page now has a Raw BLE Capture section: it records advertisements, service/characteristics, every write and notification, including frames the app cannot parse.
- Export a TXT protocol-analysis capture. Authentication keys are redacted; other raw frames are preserved so the Yadea BMS, temperature/capacity/cell and control protocols can be completed.
- Keeps the latest 20,000 frames and can be cleared at any time; existing telemetry CSV is unaffected.

## What’s new in 1.0.9

- **Ninebot auto-start and reconnect:** Once auto-start is enabled, return to the vehicle, connect your iPhone to the dashboard Wi-Fi, and open CarWithin to start CarPlay automatically. Pair the vehicle first if it requires Bluetooth wake-up. Automatic recovery after returning to the vehicle was tested on 4.3-inch and 5-inch dashboards. The 4.3-inch, 5-inch, and 7-inch profiles save paired vehicles separately and select them automatically after pairing.
- The browser receiver retries unresponsive connections and requests fresh video on reconnect. Repeated background reconnects were tested.
- **Dashboard auto-start:** Available on supported ZEEHO, CFMOTO, and Ninebot models, plus 4.3-inch Tailing and Shouqu dashboards. Turn it on in Connection Settings or Diagnostics & Experiments. It is off by default.
- Added a KOVE 800X Hard profile with 592×800 portrait H.264 output. The contributor confirmed projection on a vehicle with the public iOS release.
- Updated Shouqu recovery and experimental profiles. Vehicle testing is still pending.
- Improved first-frame recovery and ANT data reconnection. First-frame compatibility passed on a newer iPhone. Older iPhones and ANT hardware still need testing.

## What’s new in 1.0.13

- Fix exiting fullscreen from landscape occasionally leaving the app stuck in the wrong orientation; exiting now restores the orientation from before fullscreen.
- Yadea BLE telemetry now feeds the battery card: enable Battery & BMS display to show vehicle charge, voltage, current and power; temperature, capacity and cells the bike does not report remain `--`.
- The Yadea battery card is shown only in telemetry and BMS preview by default and is no longer overlaid on fullscreen CarPlay or the instrument picture; enable it under Output settings → Yadea → Smoothness and convenience if needed.
- Fix raw current 0 being parsed as -1000 A and -77800 W.

## What’s new in 1.0.12

- Fullscreen mode adds touch lock/unlock: while locked, touches are not forwarded to CarPlay; tap the screen or the lock button to unlock and avoid accidental input while driving.
- Fullscreen mode adds a landscape/portrait switch. It rotates the fullscreen view; the CarPlay output size stays as negotiated when the session started.

## What’s new in 1.0.11

- Yadea projection now backs off on UDP congestion: when the Wi-Fi send buffer is busy it temporarily drops to 5 FPS and a 56 KiB frame budget, then returns to normal after the link recovers.
- Starting Yadea projection reconnects the last used vehicle over BLE by default, as a background keep-alive and telemetry channel; turn it off under Output settings → Yadea → Smoothness and convenience.
- Keeps the 1.0.10 audio-session watchdog and continuous Yadea reconnect.

## What’s new in 1.0.10

- Fix Yadea projection stopping after a few minutes on the lock screen: the background keep-alive now plays a 20 Hz tone at one LSB and checks the audio session every 2 seconds, reactivating it immediately if the session was deactivated.
- Yadea reconnection no longer gives up after 3 minutes; it keeps retrying with backoff until you stop projection.
- The keep-alive logs the audio-session state once a minute so diagnostics can distinguish app suspension from dashboard disconnection.

## What’s new in 1.0.9

- **Yadea 5/6/7-inch displays (experimental):** TCP 8888 / UDP 8889 projection with negotiated resolution, reconnect, auto-start, lock-screen recovery and BMS card overlay.
- **Yadea BLE telemetry:** scan the vehicle, derive the hotspot password, read charge level, speed, voltage, current, temperature, range and odometer, and export CSV.
- **Yadea screen mirroring:** send AMap/Baidu e-bike navigation to the dashboard with ReplayKit, plus a safe-area preset.
- **Yadea wallpaper upload:** retained with its own protocol module.
- Yadea projection, BLE telemetry and ReplayKit mirroring are ported from [`korzhao/CarWithin`](https://github.com/korzhao/CarWithin) branch `main` at `56da6a343cc3617339a135ab5642edbcfdf73a88`.

## What’s new in 1.0.8

- Shouqu 4.3-inch resends static JPEG frames. Experimental 5-inch and 6.2-inch profiles are available. The 6.2-inch profile accepts 1024×512 or 1024×544 as reported by the dashboard. Sustained projection still needs vehicle testing.
- Reduced frame scheduling delay on Ninebot 4.3-inch, verified on a vehicle.
- Fixed an early disconnect on dashboards using the ZEEHO AE4i Pro+ preset. Added ZEEHO AE5i Pro, Honda NS150GX (2025), Cyclone RT150E, ten experimental dashboard presets contributed by Leon, and a separate KOVE 450RR Isle of Man II H.264 preset.
- Renamed the vehicle settings page and updated contributor credits.

## What’s new in 1.0.7

- Fixed the KOVE 625X dashboard handshake. Projection was confirmed on one bike.
- Ninebot 4.3-inch adds BLE pairing and auto-wake. Video starts after a valid dashboard heartbeat and stops if contact is lost.
- Set per-output margins in Settings → Display → CarPlay display area.
- Added experimental dashboard profiles for Honda NS150LA, NS125LA ABS with the 5-inch TFT, and 2025/2026 ZXMOTO 500RR.
- BMS cards add large-value and draggable layouts and remaining/total capacity. Added read-only Dianling support and Xiaoha battery-level broadcasts.
- Fixed a case where Picture in Picture could not reopen after being closed.

Contributors reported successful projection on both Honda models. Long-running Ninebot black screens, ZXMOTO variants, and the new BMS devices still require hardware follow-up.

## What’s new in 1.0.6

- Added support for Shouqu 480×208 instrument projection.
- Added a ZEEHO AE4i Pro+ profile and improved CFMOTO dimension negotiation, connection retries and encoder recovery.
- Expanded optional BMS cards and access for multiple battery brands. New models still require hardware validation.
- Added more motorcycle instrument profiles and improved connection diagnostics.

The Shouqu report covers the tested instrument only. Other models, firmware, lock-screen behavior and extended use need separate testing.

## What is new in 1.0.5

- Added output profiles for ZEEHO SE+ 5/5.5-inch, AE2 Pro 5-inch, and CFMOTO 5/6.2-inch dashboards, with a reorganized output menu.
- Added optional ANT BMS telemetry and battery cards, disabled by default.
- Added English app and browser-receiver interfaces; some new dashboard messages still fall back to Chinese.
- Improved saved Wi-Fi passwords, CarLife discovery and AirPlay recovery, and added supporter and contributor views.
- Added Feedback & Suggestions between Diagnostics and experiments and About.

The maintainer checked existing functionality for regressions. The new ZEEHO, CFMOTO and ANT BMS paths still need corresponding hardware testing by the maintainer; builds and simulated protocol tests do not establish compatibility with every model.

## 1.1.3 Updates

- Added seven experimental dashboard presets for the CFMOTO 450MT, 450NK, 675NK and 800NK Advanced, Wuyang Honda NWF150 smart armrest edition, GK STORR500 and 2026 Voge DS625X.
- Improved Ninebot video startup and decoder recovery, ZEEHO discovery and memory handling, and reduced video buffer copies during browser streaming.
- Updated keepalives or frame replies for the QJMotor 600RS, Zontes 368G, CFMOTO 500SR and Haojue UFR150 VVL. Corrected the 2025 Benelli 552X display area.
- Local CarPlay on iOS 16 now identifies the startup stage that timed out and retries keyframe requests when only video configuration arrives.

### Dashboard setup and recovery

- The four new CFMOTO presets require a MotoPlay dashboard that provides a Wi-Fi hotspot. Open the dashboard connection page while parked, join its Wi-Fi, stop casting in the official app and start CarPlay. The 800NK Advanced reserves space at the top. Touch and handlebar controls still need testing.
- The portrait canvases are 600×726 for the NWF150 and 480×624 for the STORR500. The 2026 DS625X responds to clock synchronization requests. Compatibility varies by model year and firmware.
- The 2025 Benelli 552X now uses 800×368 for the source, capture reply and encoder. Other years retain their previous settings.
- Ninebot retains a recovery keyframe during decoder interruptions. ZEEHO supports Bonjour discovery and saves confirmed addresses. The app releases rebuildable rendering caches on memory warnings.
- On iOS 16, cases where the system never requests a video stream still require investigation on the affected device.

## 1.1.2 Updates

- Added an experimental preset for the 2025 Wuyang Honda NWT150 Pro 7-inch dashboard.
- Fixed reconnect loops on the NWG150, improved frame pacing on the Voge 250RR, and adjusted the CFMOTO 800MT-X portrait layout.
- Added Debug Mode for viewing, exporting, and clearing diagnostic logs. Fixed stale primary data after an auxiliary read times out on YanYang BMS.

## 1.1.1 Updates

- **Importable vehicle presets:** Import `.cwprofile` packages from files, GitHub links, or QR codes under Settings → Vehicle Presets, with single or grouped menus, swipe-to-delete, and automatic GitHub Release update checks.
- **Declarative protocol engine:** Describe bounded TCP/UDP control handshakes, heartbeats, length-framed replies, UDP video packetization (H.264 or JPEG), and an independent CarPlay source canvas. See the [vehicle preset specification](docs/vehicle-presets.md).
- Verified on-vehicle video output with a declarative preset on a Ninebot 5-inch dashboard. Reconnection, extended sessions, and other models and display sizes still need testing.

## 1.1.0 Updates

- Start or stop CarPlay directly from Shortcuts. Fixed the overlay left behind when closing Picture in Picture.
- Added experimental CFMOTO 800MT-X, Voge 250RR, and direct CarLink output. Expanded dashboard auto-start.
- Improved CarPlay startup and ANT reconnection, and reduced the download size.

## What’s new in iOS 1.0.11

- Added experimental presets for TAILG 7-inch, Zontes 150D, and ZEEHO AE3 / AE3i 5-inch dashboards.
- Corrected the initial canvas for ZEEHO AE5i Pro and the generic 2024 Benelli 552X preset.
- Improved reconnects for Ninebot 5- and 7-inch dashboards, handling of Shouqu connection loss, and auto-start after CFMoto and ZEEHO 6.2-inch recovery timeouts.
- Live Activities are off by default on new installations. Existing preferences are retained.

See [source builds and MFi identity](SOURCE-BUILD.md#ios) for development.

## What’s new in iOS 1.0.10

- Added ZXMOTO 820R and ZEEHO AE6 Pro, plus experimental presets for Wuyang Honda NWG150 and Haojue UFR150 VVL. The two experimental presets still need extended vehicle testing.
- Improved reconnection on KOVE 450RR Isle of Man II (H.264), ZEEHO 6.2-inch, and CFMOTO 5- and 6.2-inch dashboards.
- Added Shortcuts and Live Activities, independent BMS display options, and customizable volume-button controls.
- Stabilized the order of Bluetooth scan results and extended support for legacy ANT battery telemetry.

## What’s new in 1.0.9

- **Ninebot auto-start and reconnect:** Once auto-start is enabled, return to the vehicle, connect your iPhone to the dashboard Wi-Fi, and open CarWithin to start CarPlay automatically. Pair the vehicle first if it requires Bluetooth wake-up. Automatic recovery after returning to the vehicle was tested on 4.3-inch and 5-inch dashboards. The 4.3-inch, 5-inch, and 7-inch profiles save paired vehicles separately and select them automatically after pairing.
- The browser receiver retries unresponsive connections and requests fresh video on reconnect. Repeated background reconnects were tested.
- **Dashboard auto-start:** Available on supported ZEEHO, CFMOTO, and Ninebot models, plus 4.3-inch Tailing and Shouqu dashboards. Turn it on in Connection Settings or Diagnostics & Experiments. It is off by default.
- Added a KOVE 800X Hard profile with 592×800 portrait H.264 output. The contributor confirmed projection on a vehicle with the public iOS release.
- Updated Shouqu recovery and experimental profiles. Vehicle testing is still pending.
- Improved first-frame recovery and ANT data reconnection. First-frame compatibility passed on a newer iPhone. Older iPhones and ANT hardware still need testing.

## What’s new in 1.0.8

- Shouqu 4.3-inch resends static JPEG frames. Experimental 5-inch and 6.2-inch profiles are available. The 6.2-inch profile accepts 1024×512 or 1024×544 as reported by the dashboard. Sustained projection still needs vehicle testing.
- Reduced frame scheduling delay on Ninebot 4.3-inch, verified on a vehicle.
- Fixed an early disconnect on dashboards using the ZEEHO AE4i Pro+ preset. Added ZEEHO AE5i Pro, Honda NS150GX (2025), Cyclone RT150E, ten experimental dashboard presets contributed by Leon, and a separate KOVE 450RR Isle of Man II H.264 preset.
- Renamed the vehicle settings page and updated contributor credits.

## What’s new in 1.0.7

- Fixed the KOVE 625X dashboard handshake. Projection was confirmed on one bike.
- Ninebot 4.3-inch adds BLE pairing and auto-wake. Video starts after a valid dashboard heartbeat and stops if contact is lost.
- Set per-output margins in Settings → Display → CarPlay display area.
- Added experimental dashboard profiles for Honda NS150LA, NS125LA ABS with the 5-inch TFT, and 2025/2026 ZXMOTO 500RR.
- BMS cards add large-value and draggable layouts and remaining/total capacity. Added read-only Dianling support and Xiaoha battery-level broadcasts.
- Fixed a case where Picture in Picture could not reopen after being closed.

Contributors reported successful projection on both Honda models. Long-running Ninebot black screens, ZXMOTO variants, and the new BMS devices still require hardware follow-up.

## What’s new in 1.0.6

- Added support for Shouqu 480×208 instrument projection.
- Added a ZEEHO AE4i Pro+ profile and improved CFMOTO dimension negotiation, connection retries and encoder recovery.
- Expanded optional BMS cards and access for multiple battery brands. New models still require hardware validation.
- Added more motorcycle instrument profiles and improved connection diagnostics.

The Shouqu report covers the tested instrument only. Other models, firmware, lock-screen behavior and extended use need separate testing.

## What is new in 1.0.5

- Added output profiles for ZEEHO SE+ 5/5.5-inch, AE2 Pro 5-inch, and CFMOTO 5/6.2-inch dashboards, with a reorganized output menu.
- Added optional ANT BMS telemetry and battery cards, disabled by default.
- Added English app and browser-receiver interfaces; some new dashboard messages still fall back to Chinese.
- Improved saved Wi-Fi passwords, CarLife discovery and AirPlay recovery, and added supporter and contributor views.
- Added Feedback & Suggestions between Diagnostics and experiments and About.

The maintainer checked existing functionality for regressions. The new ZEEHO, CFMOTO and ANT BMS paths still need corresponding hardware testing by the maintainer; builds and simulated protocol tests do not establish compatibility with every model.
