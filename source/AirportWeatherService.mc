import Toybox.Application.Storage;
import Toybox.Background;
import Toybox.Communications;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;

(:background)
class AirportWeatherService extends System.ServiceDelegate {
    var _nearby = false;
    var _latitude = null;
    var _longitude = null;
    var _airport = null;

    function initialize() {
        ServiceDelegate.initialize();
    }

    function onTemporalEvent() {
        // Keep a short retry registered even if the phone is disconnected or
        // the request times out. A successful response slows polling below.
        Storage.setValue("metarStatus", "STARTED");
        try {
            Background.registerForTemporalEvent(new Time.Duration(6 * 60));
        } catch (e) {
            // Continue this fetch even if the following retry cannot be set.
        }
        var mode = Storage.getValue("airportMode");
        _nearby = mode instanceof String && mode.equals("nearby");
        var url = "https://aviationweather.gov/api/data/metar";
        var parameters = {"format" => "geojson"};
        if (_nearby) {
            _latitude = Storage.getValue("nearbyLat");
            _longitude = Storage.getValue("nearbyLon");
            if (!(_latitude instanceof Number || _latitude instanceof Float ||
                  _latitude instanceof Double) ||
                !(_longitude instanceof Number || _longitude instanceof Float ||
                  _longitude instanceof Double)) {
                Storage.setValue("metarStatus", "WAIT LOCATION");
                finish();
                return;
            }
            parameters["bbox"] = (_latitude - 0.8).toString() + "," +
                                 (_longitude - 1.1).toString() + "," +
                                 (_latitude + 0.8).toString() + "," +
                                 (_longitude + 1.1).toString();
        } else {
            var airport = Storage.getValue("airport");
            if (!(airport instanceof String) || airport.length() != 4) {
                airport = "KPAO";
            }
            parameters["ids"] = airport;
            _airport = airport;
        }
        Storage.setValue("metarStatus", "FETCHING");
        Storage.setValue("fetchEpoch", Time.now().value());
        var options = {
            :method => Communications.HTTP_REQUEST_METHOD_GET,
            :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON,
            :headers => {"User-Agent" => "AirfieldClock/0.2", "Accept" => "application/json"}
        };
        try {
            Communications.makeWebRequest(url, parameters, options, method(:onWeather));
        } catch (e) {
            Storage.setValue("metarStatus", "REQUEST ERROR");
            finish();
        }
    }

    function onWeather(code as Number, data as Dictionary or String or Null) as Void {
        // A source or location change can happen while the phone fetches data.
        if (!requestIsCurrent()) { finish(); return; }
        if (code != 200) {
            Storage.setValue("metarStatus", "NET " + code.toString());
            finish();
            return;
        }
        if (!(data instanceof Dictionary)) {
            Storage.setValue("metarStatus", "BAD RESPONSE");
            finish();
            return;
        }
        var features = data["features"];
        if (!(features instanceof Array) || features.size() == 0) {
            Storage.setValue("metarStatus", "NO METAR");
            finish();
            return;
        }
        var report = null;
        if (_nearby) {
            report = nearestMetar(features, _latitude, _longitude, Time.now().value());
        } else {
            var target = Storage.getValue("airport");
            if (target == null) { target = "KPAO"; }
            for (var j = 0; j < features.size(); j += 1) {
                var entry = features[j];
                if (!(entry instanceof Dictionary)) { continue; }
                var entryReport = entry["properties"];
                if (entryReport instanceof Dictionary &&
                    entryReport["id"] instanceof String &&
                    entryReport["id"].equals(target)) {
                    report = entryReport;
                    break;
                }
            }
        }
        if (report == null) {
            Storage.setValue("metarStatus", "NO METAR");
            finish();
            return;
        }
        var selected = report as Dictionary;
        var airport = selected["id"];
        var observed = selected["obsTime"];
        var observedEpoch = metarObservationEpoch(observed);
        if (_nearby) { Storage.setValue("airport", airport); }
        Storage.setValue("metar", {
            "airport" => airport,
            "category" => selected["fltcat"],
            "windDir" => selected["wdir"],
            "windSpeed" => selected["wspd"],
            "windGust" => selected["wgst"],
            "temp" => selected["temp"],
            "altim" => selected["altim"],
            "observed" => observed,
            "observedEpoch" => observedEpoch
        });
        Storage.setValue("metarStatus", "OK");
        try {
            Background.registerForTemporalEvent(new Time.Duration(30 * 60));
        } catch (e) {
            // The six-minute retry remains available if registration fails.
        }
        finish();
    }

    function requestIsCurrent() {
        var mode = Storage.getValue("airportMode");
        var nearest = mode instanceof String && mode.equals("nearby");
        if (nearest != _nearby) { return false; }
        if (nearest) {
            return _latitude == Storage.getValue("nearbyLat") &&
                   _longitude == Storage.getValue("nearbyLon");
        }
        var airport = Storage.getValue("airport");
        return airport instanceof String && _airport instanceof String && airport.equals(_airport);
    }

    function finish() {
        Background.exit(true);
    }
}

(:background)
function metarObservationEpoch(observed) {
    if (!(observed instanceof String) || observed.length() < 19) { return null; }
    try {
        return Gregorian.moment({
            :year => observed.substring(0, 4).toNumber(),
            :month => observed.substring(5, 7).toNumber(),
            :day => observed.substring(8, 10).toNumber(),
            :hour => observed.substring(11, 13).toNumber(),
            :minute => observed.substring(14, 16).toNumber(),
            :second => observed.substring(17, 19).toNumber()
        }).value();
    } catch (e) { return null; }
}

(:background)
function nearestMetar(features as Array, latitude, longitude, now) {
    var report = null;
    var best = null;
    var lonScale = Math.cos(latitude * Math.PI / 180.0);
    for (var i = 0; i < features.size(); i += 1) {
        var feature = features[i];
        if (!(feature instanceof Dictionary)) { continue; }
        var geometry = feature["geometry"];
        var candidate = feature["properties"];
        if (!(geometry instanceof Dictionary) || !(candidate instanceof Dictionary)) { continue; }
        var coordinates = geometry["coordinates"];
        if (!(coordinates instanceof Array) || coordinates.size() < 2 ||
            !(candidate["id"] instanceof String) || candidate["id"].length() != 4) { continue; }
        var epoch = metarObservationEpoch(candidate["obsTime"]);
        if (!(epoch instanceof Number) || now - epoch > 2 * 60 * 60 || epoch - now > 10 * 60) { continue; }
        var lon = coordinates[0];
        var lat = coordinates[1];
        if (!(lon instanceof Number || lon instanceof Float || lon instanceof Double) ||
            !(lat instanceof Number || lat instanceof Float || lat instanceof Double)) { continue; }
        var dy = lat - latitude;
        var dx = (lon - longitude) * lonScale;
        var distance = dx * dx + dy * dy;
        if (best == null || distance < best) {
            best = distance;
            report = candidate;
        }
    }
    return report;
}
