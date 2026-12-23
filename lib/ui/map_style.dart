import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

const _esri = 'https://server.arcgisonline.com/ArcGIS/rest/services';
const _package = 'com.adriaanvanwyk.reelcast';

class MapStyle {
  final String id, name, credit;
  final IconData icon;
  final int maxNative;
  final List<String> urls; // Bottom layer first.
  const MapStyle(this.id, this.name, this.icon, this.credit, this.maxNative, this.urls);

  bool get darkTiles => id == 'satellite' || id == 'dark';

  List<Widget> layers() => [
        for (final u in urls) TileLayer(key: ValueKey(u), urlTemplate: u, userAgentPackageName: _package, maxNativeZoom: maxNative, maxZoom: 19),
      ];
}

const mapStyles = <MapStyle>[
  MapStyle('coast', 'Coast', Icons.terrain, 'Esri, HERE, Garmin, © OpenStreetMap contributors', 18, ['$_esri/World_Topo_Map/MapServer/tile/{z}/{y}/{x}']),
  MapStyle('satellite', 'Satellite', Icons.satellite_alt, 'Esri, Maxar, Earthstar Geographics', 18,
      ['$_esri/World_Imagery/MapServer/tile/{z}/{y}/{x}', '$_esri/Reference/World_Boundaries_and_Places/MapServer/tile/{z}/{y}/{x}']),
  MapStyle('streets', 'Streets', Icons.signpost_outlined, '© OpenStreetMap contributors', 19, ['https://tile.openstreetmap.org/{z}/{x}/{y}.png']),
  MapStyle('dark', 'Night', Icons.dark_mode_outlined, 'Esri, HERE, Garmin, © OpenStreetMap contributors', 16,
      ['$_esri/Canvas/World_Dark_Gray_Base/MapServer/tile/{z}/{y}/{x}', '$_esri/Canvas/World_Dark_Gray_Reference/MapServer/tile/{z}/{y}/{x}']),
];

/// 'auto' follows the phone: Coast by day theme, Night in dark mode.
MapStyle resolveMapStyle(String id, Brightness b) =>
    mapStyles.where((s) => s.id == id).firstOrNull ?? mapStyles.firstWhere((s) => s.id == (b == Brightness.dark ? 'dark' : 'coast'));

/// Lights, buoys and harbour marks. Transparent overlay.
Widget seaMarksLayer() => TileLayer(urlTemplate: 'https://tiles.openseamap.org/seamark/{z}/{x}/{y}.png', userAgentPackageName: _package, maxNativeZoom: 18, maxZoom: 19);
