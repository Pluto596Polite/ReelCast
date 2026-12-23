// Real photos for the species guide, from community-verified iNaturalist observations.
// All were cropped and resized; galjoen was also rotated. Bundled so they work offline.

class FishPhoto {
  final String by, license;
  final int observation;
  const FishPhoto(this.by, this.license, this.observation);

  String get page => 'https://www.inaturalist.org/observations/$observation';
  String get licenseUrl => switch (license) {
        'CC BY 4.0' => 'https://creativecommons.org/licenses/by/4.0/',
        'CC BY-SA 4.0' => 'https://creativecommons.org/licenses/by-sa/4.0/',
        _ => 'https://creativecommons.org/publicdomain/zero/1.0/',
      };
}

/// Keyed by species id; the image is `assets/fish/<id>.jpg`.
const fishPhotos = <String, FishPhoto>{
  'kob': FishPhoto('James H', 'CC BY 4.0', 340890475),
  'elf': FishPhoto('Martin Scheuch', 'CC BY 4.0', 229097655),
  'galjoen': FishPhoto('Shaun Swanepoel', 'CC BY 4.0', 218591985),
  'blacktail': FishPhoto('Robert Taylor', 'CC BY 4.0', 9457085),
  'zebra': FishPhoto('Georgina Jones', 'CC BY-SA 4.0', 343617146),
  'steenbras': FishPhoto('Dave Richardson', 'CC BY 4.0', 107466485),
  'grunter': FishPhoto('Henry de Lange', 'CC BY 4.0', 384571349),
  'leervis': FishPhoto('Shaun Swanepoel', 'CC BY 4.0', 61028376),
  'stumpnose': FishPhoto('Henry de Lange', 'CC BY 4.0', 259348371),
  'strepie': FishPhoto('Falk Viczian Solarboot-Projekte gGmbH', 'CC BY 4.0', 105164651),
  'bronze': FishPhoto('Peter Southwood', 'CC BY-SA 4.0', 11020226),
  'pinky': FishPhoto('douglaseustonbrown', 'CC BY-SA 4.0', 10917356),
  'harder': FishPhoto('Michael Silberbauer', 'CC BY 4.0', 105951014),
  'bass': FishPhoto('Joshua Johnson', 'CC BY 4.0', 321523671),
  'carp': FishPhoto('Quinn', 'CC BY 4.0', 248242693),
  'kurper': FishPhoto('Steve Wells', 'CC0', 6412816),
  'barbel': FishPhoto('Andrew Deacon', 'CC0', 78056714),
};
