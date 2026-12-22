import 'package:flutter/material.dart';
import 'package:localsend_app/config/theme.dart';
import 'package:localsend_app/provider/watch_provider.dart';
import 'package:localsend_app/widget/tv_focus_ring.dart';

class CustomListTile extends StatelessWidget {
  final Widget? icon;
  final Widget title;
  final Widget subTitle;
  final Widget? trailing;
  final EdgeInsets padding;
  final VoidCallback? onTap;

  const CustomListTile({
    this.icon,
    required this.title,
    required this.subTitle,
    this.trailing,
    this.padding = const EdgeInsets.all(15),
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isWatch = isWatchUi(context);
    const borderRadius = BorderRadius.all(Radius.circular(10));
    const shape = RoundedRectangleBorder(borderRadius: borderRadius);
    return Card(
      margin: EdgeInsets.zero,
      shape: shape,
      color: Theme.of(context).colorScheme.secondaryContainerIfDark,
      child: InkWell(
        onTap: onTap,
        borderRadius: borderRadius,
        child: TvFocusRing(
          shape: shape,
          child: Padding(
            padding: padding,
            child: Row(
              children: [
                if (icon != null) ...[
                  icon!,
                  SizedBox(width: isWatch ? 8 : 15),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isWatch)
                        title
                      else
                        FittedBox(
                          child: title,
                        ),
                      const SizedBox(height: 5),
                      subTitle,
                    ],
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
