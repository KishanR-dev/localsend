import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/provider/watch_provider.dart';
import 'package:localsend_isolates/util/file_size_helper.dart';
import 'package:path/path.dart' as p;
import 'package:permission_handler/permission_handler.dart';

/// In-app file and folder browser for Wear OS devices that lack a system DocumentsUI picker.
class WatchFileBrowserPage extends StatefulWidget {
  final bool pickFolder;

  const WatchFileBrowserPage({
    this.pickFolder = false,
    super.key,
  });

  @override
  State<WatchFileBrowserPage> createState() => _WatchFileBrowserPageState();
}

class _WatchFileBrowserPageState extends State<WatchFileBrowserPage> {
  static const String _rootPath = '/storage/emulated/0';

  String _currentPath = _rootPath;
  List<FileSystemEntity> _entries = [];
  final Set<String> _selectedPaths = {};
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_initAndLoad());
  }

  Future<void> _initAndLoad() async {
    try {
      await [
        Permission.storage,
        Permission.photos,
        Permission.videos,
        Permission.audio,
      ].request();
    } catch (_) {}

    if (!Directory(_currentPath).existsSync()) {
      final sdcard = Directory('/sdcard');
      if (sdcard.existsSync()) {
        _currentPath = sdcard.path;
      }
    }
    await _loadDirectory(_currentPath);
  }

  Future<void> _loadDirectory(String path) async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final dir = Directory(path);
      final entities = await dir.list(followLinks: false).toList();
      final visible = entities.where((e) => !p.basename(e.path).startsWith('.')).toList();
      visible.sort((a, b) {
        final aIsDir = a is Directory;
        final bIsDir = b is Directory;
        if (aIsDir != bIsDir) {
          return aIsDir ? -1 : 1;
        }
        return p.basename(a.path).toLowerCase().compareTo(p.basename(b.path).toLowerCase());
      });

      if (mounted) {
        setState(() {
          _currentPath = path;
          _entries = visible;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = e.toString();
        });
      }
    }
  }

  void _goUp() {
    final parent = p.dirname(_currentPath);
    if (parent != _currentPath && _currentPath != _rootPath && _currentPath != '/sdcard') {
      unawaited(_loadDirectory(parent));
    } else {
      Navigator.of(context).pop(null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final folderName = p.basename(_currentPath).isEmpty ? 'Storage' : p.basename(_currentPath);

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back, size: 20),
                    visualDensity: VisualDensity.compact,
                    onPressed: _goUp,
                  ),
                  Expanded(
                    child: Text(
                      folderName,
                      style: theme.textTheme.titleSmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(width: 32),
                ],
              ),
              if (_loading)
                const Expanded(child: Center(child: CircularProgressIndicator()))
              else if (_error != null)
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.folder_off, size: 28),
                          const SizedBox(height: 6),
                          Text(
                            _error!,
                            style: theme.textTheme.bodySmall,
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              else if (_entries.isEmpty)
                Expanded(
                  child: Center(
                    child: Text(
                      'Empty',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                )
              else
                Expanded(
                  child: WatchRotaryScroll(
                    builder: (context, scrollController) => ListView.builder(
                      controller: scrollController,
                      padding: const EdgeInsets.only(top: 4, bottom: 24),
                      itemCount: _entries.length,
                      itemBuilder: (context, index) {
                        final entity = _entries[index];
                        final isDir = entity is Directory;
                        final name = p.basename(entity.path);
                        final isSelected = _selectedPaths.contains(entity.path);

                        String? subtitle;
                        if (!isDir && entity is File) {
                          try {
                            subtitle = entity.lengthSync().asReadableFileSize;
                          } catch (_) {}
                        }

                        return ListTile(
                          dense: true,
                          visualDensity: VisualDensity.compact,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                          leading: Icon(
                            isDir ? Icons.folder : Icons.insert_drive_file,
                            size: 20,
                            color: isDir ? theme.colorScheme.primary : null,
                          ),
                          title: Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall,
                          ),
                          subtitle: subtitle != null ? Text(subtitle, style: theme.textTheme.labelSmall) : null,
                          trailing: !isDir && !widget.pickFolder
                              ? Icon(
                                  isSelected ? Icons.check_circle : Icons.radio_button_unchecked,
                                  size: 18,
                                  color: isSelected ? theme.colorScheme.primary : null,
                                )
                              : null,
                          onTap: () {
                            if (isDir) {
                              unawaited(_loadDirectory(entity.path));
                            } else if (!widget.pickFolder) {
                              setState(() {
                                if (isSelected) {
                                  _selectedPaths.remove(entity.path);
                                } else {
                                  _selectedPaths.add(entity.path);
                                }
                              });
                            }
                          },
                        );
                      },
                    ),
                  ),
                ),
              if (widget.pickFolder)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(_currentPath),
                    child: Text(t.general.confirm, style: const TextStyle(fontSize: 12)),
                  ),
                )
              else if (_selectedPaths.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(_selectedPaths.toList()),
                    child: Text('${t.general.confirm} (${_selectedPaths.length})', style: const TextStyle(fontSize: 12)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
