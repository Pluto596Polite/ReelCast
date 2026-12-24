import 'models.dart';

/// Openly licensed photos from Wikimedia Commons, cropped and resized, bundled for offline use.
/// Only photos confirmed to show the place are listed; other spots get a satellite close-up.
class SpotPhoto {
  final String file, caption, by, license, licenseUrl, page;
  const SpotPhoto(this.file, this.caption, this.by, this.license, this.licenseUrl, this.page);
  String get asset => 'assets/spots/$file';
}

const _photos = <String, List<SpotPhoto>>{
  'seed-sharkrock': [
    SpotPhoto('sharkrock-1.jpg', 'The pier from Marine Drive', 'Nick-D', 'CC BY-SA 4.0', 'https://creativecommons.org/licenses/by-sa/4.0',
        'https://commons.wikimedia.org/wiki/File:Shark_Rock_Pier_February_2025.jpg'),
    SpotPhoto('sharkrock-2.jpg', 'Pylons and surf', 'South African Tourism', 'CC BY 2.0', 'https://creativecommons.org/licenses/by/2.0',
        'https://commons.wikimedia.org/wiki/File:Shark_Rock_Pier,_Hobie_Beach,_Port_Elizabeth,_Eastern_Cape_(6253236454).jpg'),
    SpotPhoto('sharkrock-3.jpg', 'Hobie Beach beside the pier', 'South African Tourism', 'CC BY 2.0', 'https://creativecommons.org/licenses/by/2.0',
        'https://commons.wikimedia.org/wiki/File:Hobie_Beach,_Eastern_Cape,_South_Africa_(6253236270).jpg'),
  ],
  'seed-gamtoos': [
    SpotPhoto('gamtoos-1.jpg', 'The river about 5 km above the mouth', 'NJR ZA', 'CC BY-SA 3.0', 'https://creativecommons.org/licenses/by-sa/3.0',
        'https://commons.wikimedia.org/wiki/File:South_Africa-Eastern_Cape-Gamtoos_River01.jpg'),
  ],
  'seed-boesmans': [
    SpotPhoto('boesmans-1.jpg', 'The river at Boesmansriviermond', 'Graham Maclachlan', 'CC BY-SA 3.0', 'https://creativecommons.org/licenses/by-sa/3.0',
        'https://commons.wikimedia.org/wiki/File:Graham_Maclachlan_-_View_from_Oom_Pietie.,_Boesmansriviermond.jpg'),
  ],
  'seed-sundays': [
    SpotPhoto('sundays-1.jpg', 'Dunes on the lower river', 'dconvertini', 'CC BY-SA 2.0', 'https://creativecommons.org/licenses/by-sa/2.0',
        'https://commons.wikimedia.org/wiki/File:Sundays_River,_South_Africa8.jpg'),
    SpotPhoto('sundays-2.jpg', 'On the lower Sundays River', 'dconvertini', 'CC BY-SA 2.0', 'https://creativecommons.org/licenses/by-sa/2.0',
        'https://commons.wikimedia.org/wiki/File:Sundays_River,_South_Africa4.jpg'),
  ],
  'seed-sardinia': [
    SpotPhoto('sardinia-1.jpg', 'Rocks near the Sacramento cannon', 'Thermofan', 'CC BY-SA 4.0', 'https://creativecommons.org/licenses/by-sa/4.0',
        'https://commons.wikimedia.org/wiki/File:Sea_Near_Sacramento_Cannon_Monument.jpg'),
  ],
};

/// Photos of a spot. Spots saved to My spots keep their original's photos.
List<SpotPhoto> photosOf(Spot s) => _photos[s.id.replaceFirst('my-', '')] ?? const [];
