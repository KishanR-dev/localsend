import 'package:flutter/material.dart';
import 'package:localsend_app/provider/watch_provider.dart';
import 'package:localsend_app/util/device_type_ext.dart';
import 'package:localsend_app/widget/custom_progress_bar.dart';
import 'package:localsend_app/widget/device_bage.dart';
import 'package:localsend_app/widget/list_tile/custom_list_tile.dart';
import 'package:localsend_isolates/model/device.dart';

class DeviceListTile extends StatelessWidget {
  final Device device;
  final bool isFavorite;

  /// If not null, this name is used instead of [Device.alias].
  /// This is the case when the device is marked as favorite.
  final String? nameOverride;

  final String? info;
  final double? progress;
  final VoidCallback? onTap;
  final VoidCallback? onDetailsTap;

  const DeviceListTile({
    required this.device,
    this.isFavorite = false,
    this.nameOverride,
    this.info,
    this.progress,
    this.onTap,
    this.onDetailsTap,
  });

  @override
  Widget build(BuildContext context) {
    final isWatch = isWatchUi(context);
    final badgeColor = Color.lerp(Theme.of(context).colorScheme.secondaryContainer, Colors.white, 0.3)!;
    return CustomListTile(
      padding: isWatch ? const EdgeInsets.symmetric(horizontal: 10, vertical: 8) : const EdgeInsets.all(15),
      icon: Icon(device.deviceType.icon, size: isWatch ? 26 : 46),
      title: Row(
        mainAxisSize: isWatch ? MainAxisSize.max : MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              nameOverride ?? device.alias,
              style: TextStyle(fontSize: isWatch ? 15 : 20),
              maxLines: isWatch ? 1 : null,
              overflow: isWatch ? TextOverflow.ellipsis : null,
            ),
          ),
          if (isFavorite) ...[
            const SizedBox(width: 5),
            const Icon(Icons.check_circle, size: 16),
          ],
        ],
      ),
      trailing: onDetailsTap != null
          ? IconButton(
              icon: Icon(Icons.info_outline, size: isWatch ? 18 : 24),
              visualDensity: isWatch ? VisualDensity.compact : VisualDensity.standard,
              padding: isWatch ? EdgeInsets.zero : null,
              constraints: isWatch ? const BoxConstraints() : null,
              onPressed: onDetailsTap,
            )
          : null,
      subTitle: Wrap(
        runSpacing: 10,
        spacing: 10,
        children: [
          if (info != null)
            Text(info!, style: const TextStyle(color: Colors.grey))
          else if (progress != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: CustomProgressBar(progress: progress!),
            )
          else ...[
            if (device.ip != null)
              DeviceBadge(
                backgroundColor: badgeColor,
                foregroundColor: Theme.of(context).colorScheme.onSecondaryContainer,
                label: device.https ? 'HTTPS' : 'HTTP',
              )
            else
              DeviceBadge(
                backgroundColor: badgeColor,
                foregroundColor: Theme.of(context).colorScheme.onSecondaryContainer,
                label: 'WebRTC',
              ),
            if (device.deviceModel != null)
              DeviceBadge(
                backgroundColor: badgeColor,
                foregroundColor: Theme.of(context).colorScheme.onSecondaryContainer,
                label: device.deviceModel!,
              ),
          ],
        ],
      ),
      onTap: onTap,
    );
  }
}
