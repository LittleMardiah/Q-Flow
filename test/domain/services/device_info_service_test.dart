import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/services/device_info_service.dart';

/// Unit test DeviceInfoService.
///
/// Pada host (Windows/Linux), `Platform.isAndroid` dan `Platform.isIOS`
/// selalu `false`, sehingga `detectDeviceTier()` mengambil cabang fallback
/// -> `T3`. Ini sekaligus menguji jalur "platform unknown" tanpa perlu
/// mem-mock DeviceInfoPlugin (plugin tidak pernah dipanggil di cabang ini).
void main() {
  group('DeviceInfoService.detectDeviceTier (platform unknown)', () {
    test('returns T3 on non-mobile host platform', () async {
      final String tier = await DeviceInfoService.detectDeviceTier();
      expect(tier, DeviceInfoService.tierT3);
    });

    test('constant T3 equals fallback string', () {
      expect(DeviceInfoService.tierT3, 'T3');
    });

    test('tier constants are distinct', () {
      expect(DeviceInfoService.tierT1, 'T1');
      expect(DeviceInfoService.tierT2, 'T2');
      expect(DeviceInfoService.tierT3, 'T3');
      expect(
        <String>{
          DeviceInfoService.tierT1,
          DeviceInfoService.tierT2,
          DeviceInfoService.tierT3,
        }.length,
        3,
      );
    });

    test('repeated calls stay consistent (static cache)', () async {
      final String first = await DeviceInfoService.detectDeviceTier();
      final String second = await DeviceInfoService.detectDeviceTier();
      expect(first, DeviceInfoService.tierT3);
      expect(second, first);
    });
  });
}
