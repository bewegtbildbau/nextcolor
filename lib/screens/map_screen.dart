import 'dart:developer';

// import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:nextcolor/config/app_config.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:nextcolor/models/core_mapposition.dart';
import 'package:nextcolor/models/core_location.dart';
import 'package:nextcolor/utils/helper.dart';
import 'package:google_places_flutter/google_places_flutter.dart';
import 'package:google_places_flutter/model/prediction.dart';
import 'package:geocoding/geocoding.dart' as geocoding;
import '../widgets/osm_textfield.dart';
import '../widgets/logo_widget.dart';

class MapScreen extends StatefulWidget {
  final Location location;
  final String buttonText;

  const MapScreen(this.location, this.buttonText, {super.key});

  @override
  State<MapScreen> createState() => _MapScreenController();
}

class _MapScreenController extends State<MapScreen> {
  late GoogleMapController mapController;
  TextEditingController searchController = TextEditingController();

  MapPosition position = MapPosition(0, 0);
  bool positionError = false;
  late Future<MapPosition> _positionFuture;

  Future<MapPosition> getPositionLocation() async {
    if (position.isEmpty) {
      try {
        position = await getPositionFromAddressFromOpenStreetMap(
            "${widget.location.name} ${widget.location.city} ${widget.location.country}");

        // open street map alternativ (was for web)
        // List<geocoding.Location> locations = await geocoding.locationFromAddress(
        //     "${widget.location.name} ${widget.location.city} ${widget.location.country}");
        // searchController.text =
        //     "${widget.location.name} ${widget.location.city} ${widget.location.country}";
        // position =
        //     MapPosition(locations.first.latitude, locations.first.longitude);
      } catch (e) {
        log("getPositionLocation error");
        log(e.toString());
      }
    }
    if (position.isEmpty && !positionError) {
      log("getting current position");
      try {
        MapPosition currentPosition =
            await getPosition().timeout(const Duration(seconds: 6));
        if (mounted) {
          position = currentPosition;
        }
      } catch (e) {
        positionError = true;
      }
    }
    return position;
  }

  setDefaultPosition() {
    // default position is Berlin
    position = MapPosition(52.519828663137545, 13.40518809146842);
  }

  setPosition(AsyncSnapshot<MapPosition> snapshot) {
    position = snapshot.data!;
  }

  setPositionFromPrediction(Prediction prediction) {
    position = MapPosition(
        double.parse(prediction.lat!), double.parse(prediction.lng!));
    mapController.moveCamera(CameraUpdate.newLatLng(position.toLatLng));
    updateState();
  }

  selectPrediction(Prediction prediction) {
    searchController.text = prediction.description!;
    searchController.selection = TextSelection.fromPosition(
        TextPosition(offset: prediction.description!.length));
  }

  setPositionFromPredictionOSM(OSMPrediction prediction) {
    position = MapPosition(prediction.latitude!, prediction.longitude!);
    if (hasGoogleMaps) {
      mapController.moveCamera(CameraUpdate.newLatLng(position.toLatLng));
    }
    updateState();
  }

  selectPredictionOSM(OSMPrediction prediction) {
    searchController.text = prediction.description;
    searchController.selection = TextSelection.fromPosition(
        TextPosition(offset: prediction.description.length));
  }

  setPositionFromMap(LatLng pressedPosition) {
    position = MapPosition(pressedPosition.latitude, pressedPosition.longitude);
    updateState();
  }

  savePosition() async {
    widget.location.mapPosition = position;
    try {
      geocoding.Placemark? place;

      // open street map alternative that was there for web
      // place = await getPlacemarkFromOpenStreetMap(position);

      place = await getPlace(position).timeout(const Duration(seconds: 3));

      if (mounted) {
        widget.location.setFromPlaces(place);
        Navigator.pop(context, widget.location);
      }
    } catch (e) {
      log("savePosition error: $e");
      if (mounted) {
        Navigator.pop(context, widget.location);
      }
    }
  }

  updateState() {
    setState(() {});
  }

  @override
  Widget build(BuildContext context) => _MapScreenView(this);

  @override
  void initState() {
    position = widget.location.mapPosition;
    _positionFuture = getPositionLocation();
    super.initState();
  }
}

class _MapScreenView extends StatelessWidget {
  final _MapScreenController state;

  const _MapScreenView(this.state);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: const Text("Location"),
      ),
      body: FutureBuilder(
          future: state._positionFuture,
          builder: (BuildContext context, AsyncSnapshot<MapPosition> snapshot) {
            if (snapshot.hasError) {
              state.setDefaultPosition();
            }
            if (snapshot.hasData) {
              if (state.position.isEmpty) state.setPosition(snapshot);
              return Padding(
                padding: const EdgeInsets.only(
                    top: 20.0, left: 20.0, right: 20.0, bottom: 80.0),
                child: Column(
                  children: [
                    if (!hasGooglePlaces)
                      OSMPlaceAutoCompleteTextField(
                        textEditingController: state.searchController,
                        inputDecoration: const InputDecoration(
                          hintText: "search ...",
                        ),
                        getPlaceDetailWithLatLng: (OSMPrediction prediction) {
                          state.setPositionFromPredictionOSM(prediction);
                        },
                        itemClick: (OSMPrediction prediction) {
                          state.selectPredictionOSM(prediction);
                        },
                        itemBuilder:
                            (context, index, OSMPrediction prediction) {
                          return Container(
                            padding: const EdgeInsets.all(10),
                            child: Row(
                              children: [
                                const Icon(Icons.location_on),
                                const SizedBox(width: 7),
                                Expanded(child: Text(prediction.description)),
                              ],
                            ),
                          );
                        },
                        seperatedBuilder: const Divider(),
                        isCrossBtnShown: true,
                        containerHorizontalPadding: 10,
                      )
                    else
                      GooglePlaceAutoCompleteTextField(
                        textEditingController: state.searchController,
                        googleAPIKey: googlePlacesApiKey,
                        inputDecoration: const InputDecoration(
                          hintText: "search ...",
                        ),
                        isLatLngRequired: true,
                        getPlaceDetailWithLatLng: (Prediction prediction) {
                          state.setPositionFromPrediction(prediction);
                        },
                        itemClick: (Prediction prediction) {
                          state.selectPrediction(prediction);
                        },
                        itemBuilder: (context, index, Prediction prediction) {
                          return Container(
                            padding: const EdgeInsets.all(10),
                            child: Row(
                              children: [
                                const Icon(Icons.location_on),
                                const SizedBox(
                                  width: 7,
                                ),
                                Expanded(
                                    child: Text(prediction.description ?? ""))
                              ],
                            ),
                          );
                        },
                        seperatedBuilder: const Divider(),
                        isCrossBtnShown: true,
                        containerHorizontalPadding: 10,
                      ),
                    const SizedBox(
                      height: 8,
                    ),
                    if (!hasGoogleMaps)
                      Expanded(
                        child: Center(
                          child: Text(
                            "No map in this build.\n"
                            "Search above to set the position.\n\n"
                            "${state.position.latitude.toStringAsFixed(5)}, "
                            "${state.position.longitude.toStringAsFixed(5)}",
                            textAlign: TextAlign.center,
                          ),
                        ),
                      )
                    else
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: GoogleMap(
                            onMapCreated: (controller) {
                              state.mapController = controller;
                            },
                            initialCameraPosition: CameraPosition(
                              target: state.position.toLatLng,
                              zoom: 11.0,
                            ),
                            onLongPress: (pressedPosition) {
                              state.setPositionFromMap(pressedPosition);
                            },
                            markers: {
                              Marker(
                                markerId: MarkerId(state.widget.location.name),
                                position: state.position.toLatLng,
                              )
                            },
                          ),
                        ),
                      ),
                  ],
                ),
              );
            } else {
              return const Center(
                child: NextColorLoader(size: 30, label: "Loading map..."),
              );
            }
          }),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => state.savePosition(),
        icon: const Icon(Icons.place_rounded),
        label: Text(state.widget.buttonText),
      ),
    );
  }
}
