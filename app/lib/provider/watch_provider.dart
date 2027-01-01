import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:localsend_app/util/native/platform_check.dart';
import 'package:refena_flutter/refena_flutter.dart';

const _watchChannel = MethodChannel('org.localsend.localsend_app/localsend');

final watchProvider = Provider<bool>((_) => throw Exception('watchProvider not initialized'), debugLabel: 'watchProvider');

/// Returns true if this device is a Wear OS smartwatch.
Future<bool> checkIfWatch() async {
  if (checkPlatform([TargetPlatform.android])) {
    final deviceInfo = DeviceInfoPlugin();
    final androidInfo = await deviceInfo.androidInfo;
    return androidInfo.systemFeatures.contains('android.hardware.type.watch');
  }
  return false;
}

/// Returns a block reason (e.g. `'power_save'`) if Wear OS cannot use Wi-Fi right now.
Future<String?> getWatchWifiBlockReason() async {
  if (!checkPlatform([TargetPlatform.android])) return null;
  try {
    return await _watchChannel.invokeMethod<String>('getWatchWifiBlockReason');
  } catch (_) {
    return null;
  }
}

/// Re-checks Wear OS Wi-Fi availability and triggers the hotspot bridge if unblocked.
Future<String?> retryWatchHotspot() async {
  if (!checkPlatform([TargetPlatform.android])) return null;
  try {
    return await _watchChannel.invokeMethod<String>('retryWatchHotspot');
  } catch (_) {
    return null;
  }
}

/// Opens Wear OS Wi-Fi settings so the user can toggle Wi-Fi on.
Future<void> openWatchWifiSettings() async {
  if (!checkPlatform([TargetPlatform.android])) return;
  try {
    await _watchChannel.invokeMethod<void>('openWatchWifiSettings');
  } catch (_) {}
}

/// Returns true when the app should render the compact, round-screen Watch UI.
bool isWatchUi(BuildContext context) {
  final isWatchDevice = context.ref.read(watchProvider);
  if (isWatchDevice) {
    return true;
  }
  return MediaQuery.sizeOf(context).shortestSide < 300;
}
