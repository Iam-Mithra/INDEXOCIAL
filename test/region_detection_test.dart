import 'package:flutter_test/flutter_test.dart';
import 'package:indexocial/main.dart';

void main() {
  group('resolveQuebecRegionFromCoordinates', () {
    test('resolves major Quebec cities to their administrative regions', () {
      expect(resolveQuebecRegionFromCoordinates(45.5017, -73.5673), '06 - MONTRÉAL');
      expect(resolveQuebecRegionFromCoordinates(45.5699, -73.6920), '13 - LAVAL');
      expect(resolveQuebecRegionFromCoordinates(46.8139, -71.2080), '03 - CAPITALE-NATIONALE');
      expect(resolveQuebecRegionFromCoordinates(45.4042, -71.8929), '05 - ESTRIE');
      expect(resolveQuebecRegionFromCoordinates(45.4765, -75.7013), '07 - OUTAOUAIS');
      expect(resolveQuebecRegionFromCoordinates(48.2366, -79.0231), '08 - ABITIBI-TÉMISCAMINGUE');
      expect(resolveQuebecRegionFromCoordinates(46.3430, -72.5430), '04 - MAURICIE');
      expect(resolveQuebecRegionFromCoordinates(45.8838, -72.4842), '17 - CENTRE-DU-QUÉBEC');
      expect(resolveQuebecRegionFromCoordinates(48.4489, -68.5240), '01 - BAS-SAINT-LAURENT');
      expect(resolveQuebecRegionFromCoordinates(48.8316, -64.4869), '11 - GASPÉSIE–ÎLES-DE-LA-MADELEINE');
      expect(resolveQuebecRegionFromCoordinates(50.2167, -66.3833), '09 - CÔTE-NORD');
      expect(resolveQuebecRegionFromCoordinates(53.0000, -75.0000), '10 - NORD-DU-QUÉBEC');
    });

    test('falls back to provincial region for coordinates outside Quebec', () {
      expect(resolveQuebecRegionFromCoordinates(40.7128, -74.0060), kQuebecRegions.first);
      expect(resolveQuebecRegionFromCoordinates(48.8566, 2.3522), kQuebecRegions.first);
    });
  });
}
