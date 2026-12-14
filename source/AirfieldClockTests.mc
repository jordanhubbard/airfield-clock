import Toybox.Application.Storage;
import Toybox.Lang;

(:test)
function nearestMovementAndMissingPosition(logger) {
    return nearestPositionChanged(null, null, 37.0, -122.0) &&
           !nearestPositionChanged(37.0, -122.0, 37.0, -122.0) &&
           !nearestPositionChanged(37.0, -122.0, 37.001, -122.001) &&
           nearestPositionChanged(37.0, -122.0, 37.02, -122.0) &&
           nearestPositionChanged(37.0, -122.0, 36.98, -122.0) &&
           nearestPositionChanged(37.0, -122.0, 37.0, -121.98) &&
           nearestPositionChanged(37.0, -122.0, 37.0, -122.02);
}

(:test)
function nearestSelectsFreshReportingAirfield(logger) {
    var features = [
        {"geometry" => {"coordinates" => [-122.0, 37.0]},
         "properties" => {"id" => "KPAO", "obsTime" => "2026-11-09T15:00:00Z"}},
        {"geometry" => {"coordinates" => [-122.02, 37.02]},
         "properties" => {"id" => "KSQL", "obsTime" => "2026-11-09T18:53:00Z"}},
        {"geometry" => {"coordinates" => [-122.2, 37.2]},
         "properties" => {"id" => "KOAK", "obsTime" => "2026-11-09T18:58:00Z"}},
        {"geometry" => {"coordinates" => [null, 37.0]},
         "properties" => {"id" => "KBAD", "obsTime" => "2026-11-09T18:59:00Z"}},
        {"geometry" => {"coordinates" => [-122.0, 37.0]},
         "properties" => {"id" => "KNOW", "obsTime" => null}}
    ];
    var report = nearestMetar(features, 37.0, -122.0, 1794250800);
    return report != null && (report as Dictionary)["id"].equals("KSQL");
}

(:test)
function nearestRejectsMissingAndStaleWeather(logger) {
    var features = [
        {"geometry" => {"coordinates" => [-122.0, 37.0]},
         "properties" => {"id" => "KPAO", "obsTime" => "2026-11-09T15:00:00Z"}},
        {"geometry" => {"coordinates" => [-122.0, 37.0]},
         "properties" => {"id" => "KSQL", "obsTime" => "2026-11-09T20:00:00Z"}}
    ];
    return nearestMetar(features, 37.0, -122.0, 1794250800) == null &&
           nearestMetar([], 37.0, -122.0, 1794250800) == null;
}

(:test)
function sourceSwitchingPreservesHomeAndChoice(logger) {
    var keys = ["homeAirport", "airport", "airportMode", "airfieldSourceVersion",
                "metar", "metarStatus", "nearbyLat", "nearbyLon",
                "weatherScheduledEpoch", "weatherScheduleVersion"];
    var saved = {};
    for (var i = 0; i < keys.size(); i += 1) {
        var key = keys[i]; saved[key] = Storage.getValue(key); }
    var passed = false;
    try {
        Storage.setValue("homeAirport", "KPAO");
        Storage.setValue("airport", "KPAO");
        Storage.deleteValue("airfieldSourceVersion");
        var app = new AirfieldClockApp();
        app.getInitialView();
        passed = Storage.getValue("airportMode").equals("nearby");
        // A nearby station can be the home airport; editing home must retain Nearest.
        setHomeAirport("KSQL");
        passed = passed && Storage.getValue("airportMode").equals("nearby");
        setAirfieldSource(false);
        passed = passed && Storage.getValue("airport").equals("KSQL") &&
                 Storage.getValue("airportMode").equals("selected");
        app.getInitialView();
        passed = passed && Storage.getValue("airportMode").equals("selected");
        setAirfieldSource(true);
        app.getInitialView();
        passed = passed && Storage.getValue("airportMode").equals("nearby") &&
                 Storage.getValue("homeAirport").equals("KSQL") &&
                 Storage.getValue("metar") == null;
    } catch (e) { passed = false; logger.error(e.toString()); }
    for (var i = 0; i < keys.size(); i += 1) {
        var key = keys[i];
        if (saved[key] == null) { Storage.deleteValue(key); }
        else { Storage.setValue(key, saved[key]); }
    }
    return passed;
}

(:test)
function oldWeatherRequestCannotReplaceNewSelection(logger) {
    var keys = ["airport", "airportMode", "nearbyLat", "nearbyLon"];
    var saved = {};
    for (var i = 0; i < keys.size(); i += 1) {
        var key = keys[i]; saved[key] = Storage.getValue(key); }
    var passed = false;
    try {
        var service = new AirportWeatherService();
        service._nearby = false;
        service._airport = "KPAO";
        Storage.setValue("airportMode", "selected");
        Storage.setValue("airport", "KPAO");
        passed = service.requestIsCurrent();
        Storage.setValue("airport", "KSQL");
        passed = passed && !service.requestIsCurrent();
        Storage.setValue("airportMode", "nearby");
        passed = passed && !service.requestIsCurrent();
        service._nearby = true;
        service._latitude = 37.0;
        service._longitude = -122.0;
        Storage.setValue("nearbyLat", 37.0);
        Storage.setValue("nearbyLon", -122.0);
        passed = passed && service.requestIsCurrent();
        Storage.setValue("nearbyLat", 38.0);
        passed = passed && !service.requestIsCurrent();
    } catch (e) { passed = false; logger.error(e.toString()); }
    for (var i = 0; i < keys.size(); i += 1) {
        var key = keys[i];
        if (saved[key] == null) { Storage.deleteValue(key); }
        else { Storage.setValue(key, saved[key]); }
    }
    return passed;
}
