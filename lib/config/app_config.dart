/// Build-time configuration, passed with `--dart-define` or
/// `--dart-define-from-file=config/dart_defines.json` (see README).
///
/// Without any defines the app builds in local mode: no account, no server,
/// everything is stored on the device.
library;

/// `local` (default) or `firebase`.
const String backendName =
    String.fromEnvironment('BACKEND', defaultValue: 'local');

/// True for the Firebase build: accounts, cloud sync and shared data.
const bool useFirebase = backendName == 'firebase';

/// Google Places API key for the gym search. Optional: without it the app
/// does not suggest nearby gyms from Google.
const String googlePlacesApiKey = String.fromEnvironment('PLACES_API_KEY');

const bool hasGooglePlaces = googlePlacesApiKey != '';

/// Google Maps SDK key. The Android build reads the same value from
/// `config/dart_defines.json` into the manifest. Without it the location
/// screen shows no map; positions can still be found with the search.
const String googleMapsApiKey = String.fromEnvironment('MAPS_API_KEY');

const bool hasGoogleMaps = googleMapsApiKey != '';
