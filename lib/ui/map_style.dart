import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

const _esri = 'https://server.arcgisonline.com/ArcGIS/rest/services';
const _package = 'com.adriaanvanwyk.reelcast';

class MapStyle {
  final String id, name, credit;
  final IconData icon;
  final int maxNative;
  final List<String> urls; // Bottom layer first.
  final List<double>? tint; // Colour matrix for the bottom layer.
  const MapStyle(this.id, this.name, this.icon, this.credit, this.maxNative, this.urls, {this.tint});

  bool get darkTiles => id == 'satellite' || id == 'dark';

  /// Sharp tiles on high-density phones for picture layers. Label layers stay full size so text is readable.
  List<Widget> layers(BuildContext context) => [
        for (final (i, u) in urls.indexed)
          TileLayer(
            key: ValueKey(u), urlTemplate: u, userAgentPackageName: _package, maxNativeZoom: maxNative, maxZoom: 19,
            retinaMode: i == 0 && urls.length > 1 && RetinaMode.isHighDensity(context),
            tileBuilder: i == 0 && tint != null ? (context, tile, _) => ColorFiltered(colorFilter: ColorFilter.matrix(tint!), child: tile) : null,
          ),
      ];
}

/// Recolours the grey canvas: near-white land and white roads, soft blue water.
const _cleanTint = <double>[
  2.45, 0, 0, 0, -336, //
  0, 1.2, 0, 0, -37, //
  0, 0, .42, 0, 150, //
  0, 0, 0, 1, 0,
];

const mapStyles = <MapStyle>[
  MapStyle('clean', 'Clean', Icons.map_outlined, 'Esri, HERE, Garmin, © OpenStreetMap contributors', 16,
      ['$_esri/Canvas/World_Light_Gray_Base/MapServer/tile/{z}/{y}/{x}', '$_esri/Canvas/World_Light_Gray_Reference/MapServer/tile/{z}/{y}/{x}'], tint: _cleanTint),
  MapStyle('satellite', 'Satellite', Icons.satellite_alt, 'Esri, Maxar, Earthstar Geographics', 18,
      ['$_esri/World_Imagery/MapServer/tile/{z}/{y}/{x}', '$_esri/Reference/World_Boundaries_and_Places/MapServer/tile/{z}/{y}/{x}']),
  MapStyle('coast', 'Terrain', Icons.terrain, 'Esri, HERE, Garmin, © OpenStreetMap contributors', 18, ['$_esri/World_Topo_Map/MapServer/tile/{z}/{y}/{x}']),
  MapStyle('streets', 'Streets', Icons.signpost_outlined, '© OpenStreetMap contributors', 19, ['https://tile.openstreetmap.org/{z}/{x}/{y}.png']),
  MapStyle('dark', 'Night', Icons.dark_mode_outlined, 'Esri, HERE, Garmin, © OpenStreetMap contributors', 16,
      ['$_esri/Canvas/World_Dark_Gray_Base/MapServer/tile/{z}/{y}/{x}', '$_esri/Canvas/World_Dark_Gray_Reference/MapServer/tile/{z}/{y}/{x}']),
];

/// 'auto' follows the phone: Clean in light mode, Night in dark mode.
MapStyle resolveMapStyle(String id, Brightness b) =>
    mapStyles.where((s) => s.id == id).firstOrNull ?? mapStyles.firstWhere((s) => s.id == (b == Brightness.dark ? 'dark' : 'clean'));

/// Lights, buoys and harbour marks. Transparent overlay.
Widget seaMarksLayer() => TileLayer(urlTemplate: 'https://tiles.openseamap.org/seamark/{z}/{x}/{y}.png', userAgentPackageName: _package, maxNativeZoom: 18, maxZoom: 19);
