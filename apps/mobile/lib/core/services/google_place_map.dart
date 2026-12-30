import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:kaammitra_mobile/core/utils/geo.dart';

Widget googlePlaceMap({
  required GeoPosition place,
  required bool showsOwnPosition,
  required bool isDark,
}) => GooglePlaceMap(
  place: place,
  showsOwnPosition: showsOwnPosition,
  isDark: isDark,
);

class GooglePlaceMap extends StatefulWidget {
  const GooglePlaceMap({
    required this.place,
    required this.showsOwnPosition,
    required this.isDark,
    super.key,
  });

  final GeoPosition place;
  final bool showsOwnPosition;
  final bool isDark;

  @override
  State<GooglePlaceMap> createState() => _GooglePlaceMapState();
}

class _GooglePlaceMapState extends State<GooglePlaceMap> {
  static const double _zoom = 16;
  static const String _dark = '''
[
  {"elementType":"geometry","stylers":[{"color":"#141d36"}]},
  {"elementType":"labels.text.fill","stylers":[{"color":"#9fb0d0"}]},
  {"elementType":"labels.text.stroke","stylers":[{"color":"#0b1226"}]},
  {"featureType":"road","elementType":"geometry","stylers":[{"color":"#2a3a5e"}]},
  {"featureType":"road.highway","elementType":"geometry","stylers":[{"color":"#3b5080"}]},
  {"featureType":"water","elementType":"geometry","stylers":[{"color":"#0a1730"}]}
]''';

  GoogleMapController? _map;

  LatLng get _place => LatLng(widget.place.latitude, widget.place.longitude);

  @override
  void didUpdateWidget(GooglePlaceMap before) {
    super.didUpdateWidget(before);
    if (before.place != widget.place) {
      unawaited(_map?.animateCamera(CameraUpdate.newLatLng(_place)));
    }
  }

  @override
  Widget build(BuildContext context) => GoogleMap(
    initialCameraPosition: CameraPosition(target: _place, zoom: _zoom),
    onMapCreated: (GoogleMapController map) => _map = map,
    style: widget.isDark ? _dark : null,
    myLocationEnabled: widget.showsOwnPosition,
    myLocationButtonEnabled: widget.showsOwnPosition,
    mapToolbarEnabled: false,
    zoomControlsEnabled: false,
    markers: <Marker>{
      Marker(
        markerId: const MarkerId('customer'),
        position: _place,
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange),
      ),
    },
  );
}
