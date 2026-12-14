# Airfield Clock for Garmin D2 watches

Airfield Clock is a Connect IQ watch face with central digital local time, UTC, airport METAR conditions, and a fixed compass-style perimeter. Nearest is the default airfield source. You can switch to your saved Home Airfield (initially KPAO) in the watch face settings.

**Confirmed working on both physical watches:** Garmin D2 Air X15 (`venu445mm`, 454 × 454) and [D2 Mach 1](https://developer.garmin.com/connect-iq/device-reference/d2mach1/) (`d2mach1`, 416 × 416). Text and drawing geometry scale together for each display. Use the binary built for your watch; device `.PRG` files are not interchangeable. See Development status below for verification limits.

## Download and install on the watch

1. For the D2 Air X15, download **`AIRFLD.PRG`** from the [latest GitHub release](https://github.com/jordanhubbard/airfield-clock/releases/latest). For the D2 Mach 1, build from source with `./scripts/build.sh d2mach1` and use **`bin/d2mach1/AIRFLD.PRG`**. The `.iq` package is for Connect IQ Store submission; use the `.PRG` file for USB installation.
2. Connect your watch to your computer with a data-capable USB cable. On macOS, use an MTP file manager such as OpenMTP to open the watch's internal storage.
3. Open **`GARMIN/Apps`** on the watch and copy `AIRFLD.PRG` directly into that folder. If an older `AIRFLD.PRG` is present, replace it. Do not put the file in `GARMIN` itself or in the `Apps/DATA`, `Apps/SETTINGS`, or `Apps/TEMP` subfolders.
4. Wait for the copy to finish, then disconnect the watch. The watch should report that Airfield Clock was installed. Select **Airfield Clock** from the watch-face list.

This is a sideloaded build, not a Connect IQ Store listing. The [Garmin sideloading guide](https://developer.garmin.com/connect-iq/connect-iq-basics/your-first-app/) also specifies `GARMIN/APPS` for device `.PRG` files.

## Airport and weather

On the D2 Air X15, start at the Airfield Clock time screen and swipe right to left. Open **Watch Face**, scroll to the **Airfield Clock** preview, tap that preview, swipe right to left again, then select **Customize**. The menu title is **Airfield Clock**. This is the watch face's own menu, not the watch's general Settings app.

On the D2 Mach 1, [hold **MENU**](https://www8.garmin.com/manuals/webhelp/GUID-85E8D94D-E009-4EDD-A980-C9EE59C1F323/EN-GB/GUID-A4EA51C3-D0B2-48E3-807A-768C6F07D7BA.html), select **Watch Face**, select Airfield Clock, then choose **Customize** to open the same settings. Use **UP/DOWN** and **START** to navigate and select.

Choose:

- **Airfield → Home Airfield / Nearest** selects the weather source. **Nearest** finds the closest station with a METAR no more than two hours old in the surrounding search area (±0.8° latitude, ±1.1° longitude), using Garmin Weather’s cached observation location. **Home Airfield** uses your saved ICAO. The setting persists across restarts. This update defaults to Nearest once, preserving your saved home ICAO; choose Home Airfield to restore a fixed airport.
- **Set home ICAO** to change the default from KPAO to a four-character ICAO identifier.
- **Show another ICAO** for a temporary airport without changing home.
- **METAR units** to select either **hPa / °C** or **inHg / °F**. This changes only the displayed pressure and temperature; the saved METAR remains in the API's original units.

Nearest uses a cached weather location, so it can lag travel or be unavailable. The face shows `NEAREST / SEARCHING` and `METAR WAIT LOCATION` while waiting for a location; it does not silently substitute the home airport. Choose Home Airfield or a manual ICAO when needed. The header shows `NEAREST / <ICAO>` or `HOME / <ICAO>` once selected.

The face asks the [Aviation Weather Center API](https://aviationweather.gov/data/api/) for METAR data in a Connect IQ background service. It schedules a repeating six-minute event after installation or an airport change. A failed or timed-out fetch keeps that six-minute retry; a successful fetch switches to a 30-minute interval. If an initial event is missed, the face re-registers it when active and shows `METAR TIMER RETRY`. A phone connection with a working Garmin Connect/Connect IQ network path is needed for weather downloads. `METAR NET -104` means the Bluetooth connection to the phone was unavailable to Connect IQ when the request ran. On iPhone, open Garmin Connect and leave it running in the background; the watch may show a phone connection even when the app cannot relay a request. A report older than two hours is hidden. The bottom line shows the UTC observation time or a status such as `METAR WAIT LOCATION`, `METAR FETCHING`, `METAR TIMEOUT`, `METAR NET <code>`, or `METAR NO METAR`.

The wind bearing is the direction **from** which the reported wind blows. The perimeter is a fixed north-up reference; Connect IQ watch faces cannot read the compass sensor, so it is not a live heading indicator. Garmin Pilot flight-plan and avionics data are not exposed through a documented public Connect IQ interface for this face. Weather shown here is supplemental and should not be used for flight decisions.

## Build from source

### Dependencies

- [Garmin Connect IQ SDK Manager](https://developer.garmin.com/connect-iq/sdk/) and **Connect IQ SDK 9.3.0** (the version used for this build). Install both the **Venu 4 45 mm / D2 Air X15** and **D2 Mach 1** device definitions through SDK Manager. A newer compatible SDK may work but has not been verified here.
- A personal **4096-bit RSA Garmin developer signing key**. Generate one with the Garmin Monkey C extension's **Generate a Developer Key** command, as described in [Garmin's setup guide](https://developer.garmin.com/connect-iq/connect-iq-basics/getting-started/). Keep this private key outside the repository. Preserve it if you intend to sign future updates with the same identity.
- Java 17 or later, available as `java` on your command path (required by the SDK compiler).
- Bash for the included build script. The Garmin SDK supplies `monkeyc`; no third-party Monkey C libraries are used.

On macOS, SDK Manager's active SDK is discovered from `~/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg`. On other systems, set `GARMIN_SDK_HOME` to the SDK directory (the directory containing `bin/monkeyc`).

```bash
export GARMIN_DEVELOPER_KEY=/absolute/path/to/your/developer_key.der
./scripts/build.sh             # D2 Air X15
./scripts/build.sh d2mach1     # D2 Mach 1
```

On systems without the macOS SDK Manager path, set `GARMIN_SDK_HOME=/absolute/path/to/connectiq-sdk` before running the script.

The signed D2 Air X15 build is written to `bin/AIRFLD.PRG`; the D2 Mach 1 build is written to `bin/d2mach1/AIRFLD.PRG`. Separate output paths prevent one device build from overwriting the other. The script uses `monkey.jungle` and `manifest.xml` and builds a release binary. `bin/` and developer keys are ignored by Git. To build an optional Connect IQ Store package, run:

```bash
"$GARMIN_SDK_HOME/bin/monkeyc" -f monkey.jungle -o bin/AirfieldClock.iq \
  -y "$GARMIN_DEVELOPER_KEY" -e -r -w
```

The `.iq` file is **not** the USB installation file. Store publication requires Garmin's separate submission and review process.

## Development status

The owner confirmed Airfield Clock working on both the physical **D2 Air X15** and **D2 Mach 1** on November 9, 2026, after USB installation and regression testing. The new Home Airfield / Nearest configuration is a subsequent change. Five simulator tests pass on each model, covering current reporting-station selection, missing/stale weather, persistent source switching, movement detection, and rejecting responses for an obsolete selection. Live nearest-airfield METAR retrieval and the configuration screens were also checked in the simulator. Updated physical-watch regression testing is still pending.

SDK 9.3.0 release builds and a combined Connect IQ export now compile for both `venu445mm` and `d2mach1`. The D2 Mach 1 simulator has been checked with fetched KPAO METAR data, the airport settings menu, and both active and always-on displays; the D2 Air X15 active and always-on displays were also rechecked. The Mach 1 uses Roboto Condensed when Roboto Regular is unavailable. The scale and movement calculations avoid `Math.min` and `Math.abs`, which require API 6.0.3 and fail on the Mach 1's Connect IQ 5.x runtime. The always-on display separates local time and UTC and omits the compass ring. The D2 Mach 1 binary has been copied to a physical watch over USB MTP and read back with an identical SHA-256; the owner confirmed the watch face working on the physical D2 Mach 1 on November 9, 2026.

The SDK 9.3.0 release build compiles for `venu445mm`. In the simulator, the background service retrieved a KPAO METAR and the face displayed VFR, wind, temperature, pressure, and observation time. The Aviation Weather Center also responds to nearby-airport queries. An earlier physical build exposed two bugs: the initial timer could remain at `METAR WAIT FETCH`, and selecting **Set home ICAO** could save the menu ID `home-enter` as an airport, causing `METAR NET 400`. The current source uses a repeating initial timer, rejects invalid airport codes, repairs any previously saved invalid airport to the home airport (KPAO by default), and compares returned station IDs by value. On a physical D2 Air X15, KPAO METAR conditions appeared after Garmin Connect was opened on the paired iPhone. The compass ring is already drawn nearly to the edge of the 454-pixel active display; the remaining dark band in a photo is the watch's physical bezel.

## Configuration regression tests

The tests in `source/AirfieldClockTests.mc` use Garmin’s simulator test framework and are excluded from normal release builds. With the SDK simulator running, compile and run them for each target:

```bash
# Repeat with target=venu445mm for the D2 Air X15.
target=d2mach1
"$GARMIN_SDK_HOME/bin/monkeyc" -f monkey.jungle -o bin/AirfieldClock-tests.prg \
  -d "$target" -y "$GARMIN_DEVELOPER_KEY" -t -w
"$GARMIN_SDK_HOME/bin/monkeydo" bin/AirfieldClock-tests.prg "$target" -t
```

SDK 9.3.0 returned exit status 1 even when its final summary was `PASSED (passed=5, failed=0, errors=0)` on both targets. Check the complete summary and test count; the runner's exit status alone does not establish a pass.
