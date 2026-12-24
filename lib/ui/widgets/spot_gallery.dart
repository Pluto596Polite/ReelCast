import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/models.dart';
import '../../data/spot_photos.dart';
import '../map_style.dart';
import '../theme.dart';
import 'scene.dart';

/// What the place looks like: real photos where openly licensed ones exist, then a satellite close-up.
class SpotGallery extends StatelessWidget {
  final Spot spot;
  const SpotGallery(this.spot, {super.key});

  @override
  Widget build(BuildContext context) {
    final photos = photosOf(spot);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: Text('What it looks like', style: context.tt.titleLarge)),
        TextButton(onPressed: () => _open('https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(spot.custom ? '${spot.lat},${spot.lng}' : '${spot.name}, Eastern Cape')}'), child: const Text('More photos')),
      ]),
      LayoutBuilder(builder: (context, c) {
        final width = photos.isEmpty ? c.maxWidth : c.maxWidth * .84;
        return SizedBox(
          height: 206,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            for (final p in photos) Padding(padding: const EdgeInsets.only(right: 10), child: SizedBox(width: width, child: _photo(context, p))),
            SizedBox(width: width, child: _satellite(context)),
          ]),
        );
      }),
    ]);
  }

  static void _open(String url) => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

  Widget _frame(BuildContext context, {required Widget picture, required String caption, required Widget credit, required VoidCallback onTap}) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Semantics(
            button: true, label: caption,
            child: GestureDetector(
              onTap: onTap,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Stack(fit: StackFit.expand, children: [
                  picture,
                  const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.center, end: Alignment.bottomCenter, colors: [Color(0x00042048), Color(0xCC042048)]))),
                  Positioned(left: 12, right: 12, bottom: 10, child: Text(caption, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
                ]),
              ),
            ),
          ),
        ),
        SizedBox(height: 26, child: Align(alignment: Alignment.centerLeft, child: credit)),
      ]);

  Widget _photo(BuildContext context, SpotPhoto p) {
    final style = TextStyle(fontSize: 11.5, color: context.muted, decoration: TextDecoration.underline);
    return _frame(
      context, caption: p.caption,
      picture: Image.asset(p.asset, fit: BoxFit.cover, errorBuilder: (_, _, _) => SpotScene(spot.habitat)),
      onTap: () => _full(context, Image.asset(p.asset)),
      credit: Row(children: [
        Flexible(child: GestureDetector(onTap: () => _open(p.page), child: Text('Photo: ${p.by}', maxLines: 1, overflow: TextOverflow.ellipsis, style: style))),
        const SizedBox(width: 6),
        GestureDetector(onTap: () => _open(p.licenseUrl), child: Text(p.license, style: style)),
        Text('  cropped', style: TextStyle(fontSize: 11.5, color: context.muted)),
      ]),
    );
  }

  Widget _satellite(BuildContext context) {
    final sat = mapStyles.firstWhere((s) => s.id == 'satellite');
    Widget map({required bool interactive}) => FlutterMap(
          options: MapOptions(
            initialCenter: spot.pos, initialZoom: 16, maxZoom: 18.5, minZoom: 13,
            interactionOptions: InteractionOptions(flags: interactive ? InteractiveFlag.drag | InteractiveFlag.pinchZoom | InteractiveFlag.doubleTapZoom : InteractiveFlag.none),
          ),
          children: [sat.layers(context).first, MarkerLayer(markers: [Marker(point: spot.pos, width: 34, height: 34, alignment: Alignment.topCenter, child: const Icon(Icons.location_on, color: Colors.white, size: 34, shadows: [Shadow(blurRadius: 6)]))])],
        );
    return _frame(
      context, caption: 'From above',
      picture: IgnorePointer(child: map(interactive: false)),
      onTap: () => _full(context, map(interactive: true), zoomable: false),
      credit: Text('Satellite: ${sat.credit}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: context.muted)),
    );
  }

  static void _full(BuildContext context, Widget child, {bool zoomable = true}) => showDialog<void>(
        context: context,
        builder: (ctx) => Dialog.fullscreen(
          backgroundColor: Colors.black,
          child: Stack(children: [
            Positioned.fill(child: zoomable ? InteractiveViewer(maxScale: 4, child: Center(child: child)) : child),
            Positioned(top: 12, right: 12, child: SafeArea(child: IconButton.filled(tooltip: 'Close', onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close)))),
          ]),
        ),
      );
}
