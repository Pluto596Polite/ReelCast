import 'package:latlong2/latlong.dart';

import 'models.dart';

/// Shore stretches near Gqeberha where fishing is prohibited. Simplified boxes: signs and beacons
/// on site and the official regulations take priority.
const _zones = [
  // Sardinia Bay MPA: Bushy Park beacon to the beacon near Schoenmakerskop.
  (s: -34.10, n: -34.02, w: 25.450, e: 25.5257, why: 'Sardinia Bay Marine Protected Area: no fishing.'),
  // Addo Elephant National Park MPA (R.777 of 2019).
  (s: -33.74, n: -33.712, w: 25.8468, e: 25.8583, why: 'Sundays River mouth restricted zone (Addo MPA): no fishing.'),
  (s: -33.90, n: -33.68, w: 25.9558, e: 26.1667, why: 'Sundays inshore restricted zone (Addo MPA): no fishing.'),
];

/// Why fishing is not allowed at a spot, or null when no known closure applies.
String? noFishingReason(Spot s) {
  for (final z in _zones) {
    if (s.lat >= z.s && s.lat <= z.n && s.lng >= z.w && s.lng <= z.e) return z.why;
  }
  return null;
}

/// Outlines to shade on the map. The inshore restricted strip near Woody Cape hugs 38 km of coast,
/// so a box would mislead; it is covered by [noFishingReason] only.
final noFishingAreas = [
  (
    name: 'Sardinia Bay MPA',
    outline: const [LatLng(-34.0290, 25.4500), LatLng(-34.0335, 25.4850), LatLng(-34.0335, 25.5257), LatLng(-34.0600, 25.5257), LatLng(-34.0560, 25.4500)],
  ),
  (
    name: 'Sundays River mouth',
    outline: const [LatLng(-33.7120, 25.8468), LatLng(-33.7120, 25.8583), LatLng(-33.7240, 25.8583), LatLng(-33.7262, 25.8468)],
  ),
];
