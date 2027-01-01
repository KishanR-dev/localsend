import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:localsend_app/util/native/platform_check.dart';
import 'package:refena_flutter/refena_flutter.dart';

const _watchChannel = MethodChannel('org.localsend.localsend_app/localsend');

final watchProvider = Provider<bool>((_) => throw Exception('watchProvider not initialized'), debugLabel: 'watchProvider');

typedef _RotaryListener = void Function(double delta);
final List<_RotaryListener> _rotaryListeners = [];
VoidCallback? _watchNetworkAvailableCallback;
bool _watchChannelInitialized = false;

void _ensureWatchChannelHandler() {
  if (_watchChannelInitialized) return;
  _watchChannelInitialized = true;
  _watchChannel.setMethodCallHandler((call) async {
    switch (call.method) {
      case 'onRotaryScroll':
        final delta = (call.arguments as num?)?.toDouble();
        if (delta != null && delta != 0) {
          for (final listener in List<_RotaryListener>.from(_rotaryListeners)) {
            listener(delta);
          }
        }
        break;
      case 'onWatchNetworkAvailable':
        _watchNetworkAvailableCallback?.call();
        break;
    }
  });
}

/// Registers a callback invoked when Wear OS binds the hotspot Wi-Fi network.
void setWatchNetworkAvailableCallback(VoidCallback? callback) {
  _ensureWatchChannelHandler();
  _watchNetworkAvailableCallback = callback;
}

/// Wraps a scrollable widget's [ScrollController] so Wear OS digital bezel / rotary
/// events scroll it whenever it is visible (`TickerMode.of(context)`).
class WatchRotaryScroll extends StatefulWidget {
  final ScrollController? controller;
  final Widget Function(BuildContext context, ScrollController controller) builder;

  const WatchRotaryScroll({
    this.controller,
    required this.builder,
    super.key,
  });

  @override
  State<WatchRotaryScroll> createState() => _WatchRotaryScrollState();
}

class _WatchRotaryScrollState extends State<WatchRotaryScroll> {
  ScrollController? _ownedController;

  ScrollController get _effectiveController => widget.controller ?? (_ownedController ??= ScrollController());

  @override
  void initState() {
    super.initState();
    _ensureWatchChannelHandler();
    _rotaryListeners.add(_onRotary);
  }

  @override
  void dispose() {
    _rotaryListeners.remove(_onRotary);
    _ownedController?.dispose();
    super.dispose();
  }

  void _onRotary(double delta) {
    if (!mounted || !TickerMode.valuesOf(context).enabled) return;
    final ctrl = _effectiveController;
    if (!ctrl.hasClients) return;
    final pos = ctrl.position;
    final target = (pos.pixels + delta).clamp(pos.minScrollExtent, pos.maxScrollExtent);
    ctrl.jumpTo(target);
  }

  @override
  Widget build(BuildContext context) {
    return widget.builder(context, _effectiveController);
  }
}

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
