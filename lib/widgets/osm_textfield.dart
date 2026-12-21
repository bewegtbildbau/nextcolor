import 'dart:async';
import 'dart:convert';
import 'dart:developer';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:nextcolor/widgets/logo_widget.dart';

// from AI

// Data models
class OSMPrediction {
  final String placeId;
  final String description;
  final double? latitude;
  final double? longitude;
  final Map<String, dynamic>? addressDetails;

  OSMPrediction({
    required this.placeId,
    required this.description,
    this.latitude,
    this.longitude,
    this.addressDetails,
  });

  factory OSMPrediction.fromJson(Map<String, dynamic> json) {
    return OSMPrediction(
      placeId: json['place_id']?.toString() ?? '',
      description: json['display_name'] ?? '',
      latitude:
          json['lat'] != null ? double.tryParse(json['lat'].toString()) : null,
      longitude:
          json['lon'] != null ? double.tryParse(json['lon'].toString()) : null,
      addressDetails: json['address'],
    );
  }
}

// Custom AutoComplete TextField Widget
class OSMPlaceAutoCompleteTextField extends StatefulWidget {
  final TextEditingController textEditingController;
  final InputDecoration? inputDecoration;
  final Function(OSMPrediction)? getPlaceDetailWithLatLng;
  final Function(OSMPrediction)? itemClick;
  final Widget Function(BuildContext, int, OSMPrediction)? itemBuilder;
  final Widget? seperatedBuilder;
  final bool isCrossBtnShown;
  final double containerHorizontalPadding;
  final int debounceTime; // milliseconds
  final int maxResults;

  const OSMPlaceAutoCompleteTextField({
    super.key,
    required this.textEditingController,
    this.inputDecoration,
    this.getPlaceDetailWithLatLng,
    this.itemClick,
    this.itemBuilder,
    this.seperatedBuilder,
    this.isCrossBtnShown = true,
    this.containerHorizontalPadding = 10,
    this.debounceTime = 500,
    this.maxResults = 5,
  });

  @override
  State<OSMPlaceAutoCompleteTextField> createState() =>
      _OSMPlaceAutoCompleteTextFieldState();
}

class _OSMPlaceAutoCompleteTextFieldState
    extends State<OSMPlaceAutoCompleteTextField> {
  List<OSMPrediction> _predictions = [];
  bool _isLoading = false;
  Timer? _debounceTimer;
  final LayerLink _layerLink = LayerLink();
  OverlayEntry? _overlayEntry;
  bool _isOverlayVisible = false;

  @override
  void initState() {
    super.initState();
    widget.textEditingController.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _removeOverlay();
    widget.textEditingController.removeListener(_onTextChanged);
    super.dispose();
  }

  void _onTextChanged() {
    final text = widget.textEditingController.text;

    if (text.isEmpty) {
      _removeOverlay();
      return;
    }

    // Cancel previous timer
    _debounceTimer?.cancel();

    // Start new timer
    _debounceTimer = Timer(Duration(milliseconds: widget.debounceTime), () {
      _searchPlaces(text);
    });
  }

  Future<void> _searchPlaces(String query) async {
    log("OSM search places1");
    if (query.length < 2) return;

    setState(() {
      _isLoading = true;
    });

    log("OSM search places2");

    try {
      final encodedQuery = Uri.encodeComponent(query);
      final url = Uri.parse(
        'https://nominatim.openstreetmap.org/search?q=$encodedQuery&format=json&limit=${widget.maxResults}',
      );

      final response = await http.get(
        url,
        headers: {
          'User-Agent': 'Nextcolor/1.0', // Replace with your app name
        },
      );

      log("OSM search places3");

      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        final predictions =
            data.map((item) => OSMPrediction.fromJson(item)).toList();

        log(data.toString());

        setState(() {
          _predictions = predictions;
          _isLoading = false;
        });

        if (predictions.isNotEmpty) {
          _showOverlay();
        } else {
          _removeOverlay();
        }
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
        _predictions = [];
      });
      _removeOverlay();
    }
  }

  void _showOverlay() {
    if (_isOverlayVisible) return;

    _overlayEntry = _createOverlayEntry();
    Overlay.of(context).insert(_overlayEntry!);
    _isOverlayVisible = true;
  }

  void _removeOverlay() {
    if (_overlayEntry != null) {
      _overlayEntry!.remove();
      _overlayEntry = null;
      _isOverlayVisible = false;
    }
  }

  OverlayEntry _createOverlayEntry() {
    RenderBox renderBox = context.findRenderObject() as RenderBox;
    Size size = renderBox.size;

    return OverlayEntry(
      builder: (context) => Positioned(
        width: size.width,
        child: CompositedTransformFollower(
          link: _layerLink,
          showWhenUnlinked: false,
          offset: Offset(0.0, size.height + 5.0),
          child: Material(
            elevation: 4.0,
            borderRadius: BorderRadius.circular(8.0),
            child: Container(
              child: _buildPredictionsList(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPredictionsList() {
    if (_isLoading) {
      return Container(
        height: 90,
        alignment: Alignment.center,
        child: const NextColorLoader(label: "Searching addresses..."),
      );
    }

    if (_predictions.isEmpty) {
      return Container(
        height: 60,
        alignment: Alignment.center,
        child: const Text('No results found'),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      padding:
          EdgeInsets.symmetric(horizontal: widget.containerHorizontalPadding),
      itemCount: _predictions.length,
      separatorBuilder: (context, index) =>
          widget.seperatedBuilder ?? const SizedBox(),
      itemBuilder: (context, index) {
        final prediction = _predictions[index];
        return InkWell(
          onTap: () => _onPredictionTapped(prediction),
          child: widget.itemBuilder?.call(context, index, prediction) ??
              _buildDefaultItem(prediction),
        );
      },
    );
  }

  Widget _buildDefaultItem(OSMPrediction prediction) {
    return Container(
      padding: const EdgeInsets.all(10),
      child: Row(
        children: [
          const Icon(Icons.location_on),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              prediction.description,
              style: const TextStyle(fontSize: 14),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  void _onPredictionTapped(OSMPrediction prediction) {
    widget.textEditingController.text = prediction.description;
    _removeOverlay();

    // Call the callbacks
    widget.itemClick?.call(prediction);

    if (prediction.latitude != null && prediction.longitude != null) {
      widget.getPlaceDetailWithLatLng?.call(prediction);
    }
  }

  @override
  Widget build(BuildContext context) {
    return CompositedTransformTarget(
      link: _layerLink,
      child: TextField(
        controller: widget.textEditingController,
        decoration: widget.inputDecoration?.copyWith(
              suffixIcon: widget.isCrossBtnShown &&
                      widget.textEditingController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        widget.textEditingController.clear();
                        _removeOverlay();
                      },
                    )
                  : null,
            ) ??
            const InputDecoration(),
        onTap: () {
          if (widget.textEditingController.text.isNotEmpty &&
              _predictions.isNotEmpty) {
            _showOverlay();
          }
        },
      ),
    );
  }
}
