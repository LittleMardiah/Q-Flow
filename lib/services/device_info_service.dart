import 'dart:io' show Platform;

import 'package:device_info_plus/device_info_plus.dart';

class DeviceInfoService {
  DeviceInfoService._();

  static String? _cachedTier;

  static const String tierT1 = 'T1';
  static const String tierT2 = 'T2';
  static const String tierT3 = 'T3';

  static Future<String> detectDeviceTier() async {
    if (_cachedTier != null) {
      return _cachedTier!;
    }

    final DeviceInfoPlugin plugin = DeviceInfoPlugin();

    try {
      if (Platform.isAndroid) {
        final AndroidDeviceInfo info = await plugin.androidInfo;
        _cachedTier = _detectAndroidTier(info);
      } else if (Platform.isIOS) {
        final IosDeviceInfo info = await plugin.iosInfo;
        _cachedTier = _detectIosTier(info);
      } else {
        _cachedTier = tierT3;
      }
    } catch (_) {
      _cachedTier = tierT3;
    }

    return _cachedTier!;
  }

  static String _detectAndroidTier(AndroidDeviceInfo info) {
    final String model = info.model.toLowerCase();
    final String manufacturer = info.manufacturer.toLowerCase();
    final List<String> abis = info.supportedAbis
        .map((a) => a.toLowerCase())
        .toList();

    final String combined = '$manufacturer $model'.toLowerCase();

    final bool isT1 = _matchesAny(combined, <String>[
      'snapdragon 8',
      '8 gen 1',
      '8 gen 2',
      '8 gen 3',
      '8 elite',
      '888',
      '870',
      '865',
      '855',
      'pixel 6',
      'pixel 7',
      'pixel 8',
      'pixel 9',
      's21',
      's22',
      's23',
      's24',
      's25',
      'oneplus 8',
      'oneplus 9',
      'oneplus 10',
      'oneplus 11',
      'dimensity 9000',
      'dimensity 9200',
      'dimensity 9300',
      'tensor',
    ]);

    if (isT1) {
      return tierT1;
    }

    final bool isT2 = _matchesAny(combined, <String>[
      'snapdragon 7',
      '760',
      '750',
      '780',
      '778',
      '695',
      '690',
      '680',
      'snapdragon 6',
      'dimensity 800',
      'dimensity 700',
      'dimensity 6',
      'pixel 5',
      's20',
      'a72',
      'a73',
    ]);

    if (isT2) {
      return tierT2;
    }

    final bool isHelio = abis.isNotEmpty
        ? abis.contains('armeabi-v7a')
        : combined.contains('helio');

    if (isHelio ||
        _matchesAny(combined, <String>[
          'helio',
          'snapdragon 4',
          '425',
          '435',
          '450',
          '460',
          '480',
          '632',
          '665',
          '662',
          'unisoc',
          'sc98',
          'exynos 7',
          'exynos 8',
        ])) {
      return tierT3;
    }

    return tierT3;
  }

  static String _detectIosTier(IosDeviceInfo info) {
    final String machine = info.utsname.machine.toLowerCase();

    if (_matchesAny(machine, <String>[
      'iphone14,',
      'iphone15,',
      'iphone16,',
      'iphone17,',
    ])) {
      return tierT1;
    }

    if (_matchesAny(machine, <String>['iphone13,', 'iphone12,'])) {
      return tierT2;
    }

    return tierT3;
  }

  static bool _matchesAny(String value, List<String> needles) {
    for (final String needle in needles) {
      if (value.contains(needle)) {
        return true;
      }
    }
    return false;
  }
}
