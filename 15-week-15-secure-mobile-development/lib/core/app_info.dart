import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'telemetry/telemetry.dart';

/// Versi build yang sedang berjalan. Dipakai di laporan tester agar setiap
/// laporan bisa dicocokkan dengan AAB, commit, dan issue Crashlytics.
class AppInfo {
  const AppInfo({
    required this.version,
    required this.buildNumber,
    required this.platform,
    this.channel = releaseChannel,
  });

  final String version;
  final String buildNumber;

  /// Contoh: `android 14 (UP1A.231005.007)`. Bukan model/ID perangkat.
  final String platform;
  final String channel;

  String get fullVersion => '$version+$buildNumber';

  static const unknown = AppInfo(
    version: '?',
    buildNumber: '?',
    platform: 'tidak diketahui',
  );

  static String describePlatform(String osVersion) =>
      kIsWeb ? 'web' : '${defaultTargetPlatform.name} $osVersion';
}

/// Di-override di `main()` dengan nilai dari package_info_plus.
final appInfoProvider = Provider<AppInfo>((ref) => AppInfo.unknown);
