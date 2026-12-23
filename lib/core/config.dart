import 'package:latlong2/latlong.dart';

/// Default map centre when location is unavailable: Gqeberha beachfront.
const defaultCenter = LatLng(-33.985, 25.62);
const defaultZoom = 11.0;
const spotSearchRadiusM = 25000;
const forecastDays = 14;

/// Weather models — the same global models Windy shows.
const weatherModels = <String, String>{
  'best_match': 'Best match (auto blend)',
  'ecmwf_ifs025': 'ECMWF IFS (Windy default)',
  'gfs_seamless': 'GFS (NOAA)',
  'icon_seamless': 'ICON (DWD)',
};

const userAgent = 'ReelCast/1.0 (fishing forecast app)';
