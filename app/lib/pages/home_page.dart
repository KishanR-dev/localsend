import 'dart:async';
import 'dart:io';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/material.dart';
import 'package:localsend_app/config/init.dart';
import 'package:localsend_app/config/theme.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/pages/home_page_controller.dart';
import 'package:localsend_app/pages/tabs/receive_tab.dart';
import 'package:localsend_app/pages/tabs/send_tab.dart';
import 'package:localsend_app/pages/tabs/settings_tab.dart';
import 'package:localsend_app/provider/local_ip_provider.dart';
import 'package:localsend_app/provider/network/scan_facade.dart';
import 'package:localsend_app/provider/selection/selected_sending_files_provider.dart';
import 'package:localsend_app/provider/tv_provider.dart';
import 'package:localsend_app/provider/watch_provider.dart';
import 'package:localsend_app/util/native/cross_file_converters.dart';
import 'package:localsend_app/widget/responsive_builder.dart';
import 'package:localsend_app/widget/tv_focus_ring.dart';
import 'package:localsend_app/widget/tv_side_menu_focus.dart';
import 'package:refena_flutter/refena_flutter.dart';

enum HomeTab {
  receive(Icons.wifi),
  send(Icons.send),
  settings(Icons.settings);

  const HomeTab(this.icon);

  final IconData icon;

  String get label {
    switch (this) {
      case HomeTab.receive:
        return t.receiveTab.title;
      case HomeTab.send:
        return t.sendTab.title;
      case HomeTab.settings:
        return t.settingsTab.title;
    }
  }
}

class HomePage extends StatefulWidget {
  final HomeTab initialTab;

  /// It is important for the initializing step
  /// because the first init clears the cache
  final bool appStart;

  const HomePage({
    required this.initialTab,
    required this.appStart,
    super.key,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with Refena, WidgetsBindingObserver {
  bool _dragAndDropIndicator = false;
  String? _watchWifiBlockReason;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_refreshWatchWifiStatus());

    ensureRef((ref) async {
      setWatchNetworkAvailableCallback(() {
        unawaited(() async {
          await ref.redux(localIpProvider).dispatchAsync(FetchLocalIpAction());
          final ips = ref.read(localIpProvider).localIps;
          if (ips.isNotEmpty) {
            await ref.global.dispatchAsync(StartSmartScan());
          }
        }());
      });
      ref.redux(homePageControllerProvider).dispatch(ChangeTabAction(widget.initialTab));
      await postInit(context, ref, widget.appStart);
    });
  }

  @override
  void dispose() {
    setWatchNetworkAvailableCallback(null);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshWatchWifiStatus());
    }
  }

  Future<void> _refreshWatchWifiStatus() async {
    final reason = await getWatchWifiBlockReason();
    if (mounted && reason != _watchWifiBlockReason) {
      setState(() {
        _watchWifiBlockReason = reason;
      });
    }
  }

  Future<void> _retryWatchHotspot() async {
    final reason = await retryWatchHotspot();
    if (mounted) {
      setState(() {
        _watchWifiBlockReason = reason;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    Translations.of(context); // rebuild on locale change
    final vm = context.watch(homePageControllerProvider);

    return DropTarget(
      onDragEntered: (_) {
        setState(() {
          _dragAndDropIndicator = true;
        });
      },
      onDragExited: (_) {
        setState(() {
          _dragAndDropIndicator = false;
        });
      },
      onDragDone: (event) async {
        // the drop may contain a mix of files and directories
        final droppedDirectories = event.files.where((file) => Directory(file.path).existsSync()).toList();
        final droppedFiles = event.files.where((file) => !Directory(file.path).existsSync()).toList();

        for (final directory in droppedDirectories) {
          await ref.redux(selectedSendingFilesProvider).dispatchAsync(AddDirectoryAction(directory.path));
        }

        if (droppedFiles.isNotEmpty) {
          await ref
              .redux(selectedSendingFilesProvider)
              .dispatchAsync(
                AddFilesAction(
                  files: droppedFiles,
                  converter: CrossFileConverters.convertXFile,
                ),
              );
        }
        vm.changeTab(HomeTab.send);
      },
      child: ResponsiveBuilder(
        builder: (sizingInformation) {
          final isWatch = isWatchUi(context);
          return Scaffold(
            body: TvSideMenuFocus(
              selectedIndex: vm.currentTab.index,
              menu: (sizingInformation.isMobile || isWatch)
                  ? null
                  : NavigationRail(
                      selectedIndex: vm.currentTab.index,
                      onDestinationSelected: (index) => vm.changeTab(HomeTab.values[index]),
                      extended: sizingInformation.isDesktop,
                      backgroundColor: Theme.of(context).cardColorWithElevation,
                      leading: sizingInformation.isDesktop
                          ? const Column(
                              children: [
                                SizedBox(height: 20),
                                Text(
                                  'LocalSend',
                                  style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold),
                                  textAlign: TextAlign.center,
                                ),
                                SizedBox(height: 20),
                              ],
                            )
                          : null,
                      destinations: HomeTab.values.map((tab) {
                        return NavigationRailDestination(
                          // The initial tab, not the current one: the tab is only set after the first frame.
                          icon: _RailIcon(icon: tab.icon, autofocus: tab == widget.initialTab),
                          label: Text(tab.label),
                        );
                      }).toList(),
                    ),
              page: SafeArea(
                left: sizingInformation.isMobile,
                child: Column(
                  children: [
                    if (isWatch)
                      Padding(
                        padding: const EdgeInsets.only(top: 10, bottom: 4, left: 26, right: 26),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: HomeTab.values.map((tab) {
                            final selected = vm.currentTab == tab;
                            return InkWell(
                              borderRadius: BorderRadius.circular(18),
                              onTap: () => vm.changeTab(tab),
                              child: Container(
                                constraints: const BoxConstraints(minWidth: 46, minHeight: 38),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                decoration: BoxDecoration(
                                  color: selected ? Theme.of(context).colorScheme.primaryContainer : Colors.transparent,
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                child: Icon(
                                  tab.icon,
                                  size: 22,
                                  color: selected ? Theme.of(context).colorScheme.onPrimaryContainer : null,
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    if (isWatch && _watchWifiBlockReason != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 2),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: Colors.amber.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.amber.withValues(alpha: 0.6)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _watchWifiBlockReason == 'power_save' ? Icons.battery_saver : Icons.wifi_off,
                                size: 14,
                                color: Colors.amber,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  _watchWifiBlockReason == 'power_save' ? 'Power saving blocks Wi-Fi' : 'Turn on Watch Wi-Fi',
                                  style: const TextStyle(fontSize: 11),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 6),
                              InkWell(
                                onTap: _watchWifiBlockReason == 'wifi_off' ? () => unawaited(openWatchWifiSettings()) : _retryWatchHotspot,
                                child: Text(
                                  _watchWifiBlockReason == 'wifi_off' ? 'Settings' : 'Retry',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: Theme.of(context).colorScheme.primary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    Expanded(
                      child: Stack(
                        children: [
                          PageView(
                            controller: vm.controller,
                            physics: isWatch ? const BouncingScrollPhysics() : const NeverScrollableScrollPhysics(),
                            onPageChanged: isWatch ? (index) => vm.changeTab(HomeTab.values[index]) : null,
                            children: const [
                              ReceiveTab(),
                              SendTab(),
                              SettingsTab(),
                            ],
                          ),
                          if (_dragAndDropIndicator)
                            Container(
                              width: double.infinity,
                              decoration: BoxDecoration(
                                color: Theme.of(context).scaffoldBackgroundColor,
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(Icons.file_download, size: 128),
                                  const SizedBox(height: 30),
                                  Text(t.sendTab.placeItems, style: Theme.of(context).textTheme.titleLarge),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            bottomNavigationBar: (sizingInformation.isMobile && !isWatch)
                ? NavigationBar(
                    selectedIndex: vm.currentTab.index,
                    onDestinationSelected: (index) => vm.changeTab(HomeTab.values[index]),
                    destinations: HomeTab.values.map((tab) {
                      return NavigationDestination(icon: Icon(tab.icon), label: tab.label);
                    }).toList(),
                  )
                : null,
          );
        },
      ),
    );
  }
}

/// [NavigationRail] has no focus style, so on TV the icon draws the ring around the indicator it is centered in.
class _RailIcon extends StatefulWidget {
  final IconData icon;

  /// On TV, focuses this item when the page opens with nothing focused, so that the first key press starts from the menu.
  /// Otherwise the first Down goes to the topmost control, such as the History button of the Receive tab.
  final bool autofocus;

  const _RailIcon({required this.icon, required this.autofocus});

  @override
  State<_RailIcon> createState() => _RailIconState();
}

class _RailIconState extends State<_RailIcon> {
  bool _didAutofocus = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.autofocus && !_didAutofocus && context.ref.read(tvProvider)) {
      _didAutofocus = true;
      // The destination's ink well owns the focus node; like Focus.autofocus, this only applies if nothing else has focus.
      FocusScope.of(context).autofocus(Focus.of(context));
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      // The size of the Material 3 rail indicator, which is laid out the same size around the icon anyway.
      width: 56,
      height: 32,
      child: TvFocusRing(
        shape: const StadiumBorder(),
        child: Center(child: Icon(widget.icon)),
      ),
    );
  }
}
