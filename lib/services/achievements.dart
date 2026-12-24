import 'store.dart';

class Badge {
  final String id, name, how;
  final int have, need;
  const Badge(this.id, this.name, this.how, this.have, this.need);
  bool get earned => have >= need;
}

/// Badges worked out from the trip log, so they need no extra storage and survive a restore.
List<Badge> badgesFor(List<Doc> trips) {
  final catches = [for (final t in trips) ...((t['catches'] as List?) ?? const []).cast<Map>()];
  final species = catches.map((c) => c['speciesId']).where((s) => s != null && s != 'other').toSet().length;
  final spots = trips.map((t) => '${t['spotName']}'.toLowerCase()).toSet().length;
  final released = catches.where((c) => c['released'] == true).length;
  final longest = catches.fold<double>(0, (m, c) {
    final l = double.tryParse('${c['length']}') ?? 0;
    return l > m ? l : m;
  });
  final blanks = trips.where((t) => ((t['catches'] as List?) ?? const []).isEmpty).length;
  return [
    Badge('first', 'First fish', 'Log a catch', catches.length, 1),
    Badge('regular', 'Regular', 'Log 10 trips', trips.length, 10),
    Badge('explorer', 'Explorer', 'Fish 5 different spots', spots, 5),
    Badge('collector', 'Collector', 'Catch 5 species', species, 5),
    Badge('release', 'Good release', 'Release 10 fish', released, 10),
    Badge('seventy', '70 club', 'Land a 70 cm fish', longest.floor(), 70),
    Badge('grit', 'Still smiling', 'Log 3 blank trips', blanks, 3),
    Badge('dex', 'Full Fish-dex', 'Catch all 17 species', species, 17),
  ];
}

/// What makes a catch special compared with the trips logged before it.
({bool newSpecies, bool personalBest}) catchHighlights(List<Doc> earlier, String speciesId, double? length) {
  final same = [for (final t in earlier) ...((t['catches'] as List?) ?? const []).cast<Map>().where((c) => c['speciesId'] == speciesId)];
  final best = same.fold<double>(0, (m, c) {
    final l = double.tryParse('${c['length']}') ?? 0;
    return l > m ? l : m;
  });
  return (newSpecies: same.isEmpty, personalBest: same.isNotEmpty && length != null && length > best);
}
