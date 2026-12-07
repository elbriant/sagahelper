import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sagahelper/components/saga_busy.dart';
import 'package:sagahelper/components/saga_error.dart';
import 'package:sagahelper/components/stories/story_log_sheet.dart';
import 'package:sagahelper/components/stories/story_orientation_scope.dart';
import 'package:sagahelper/components/stories/story_scene_background.dart';
import 'package:sagahelper/components/stories/story_speaker_avatar.dart';
import 'package:sagahelper/components/stories/story_sprite_layer.dart';
import 'package:sagahelper/core/stories/story_path_resolver.dart';
import 'package:sagahelper/core/stories/story_routes.dart';
import 'package:sagahelper/models/stories/story_catalog.dart';
import 'package:sagahelper/models/stories/story_progress.dart';
import 'package:sagahelper/models/stories/story_progress_store.dart';
import 'package:sagahelper/models/stories/story_script.dart';
import 'package:sagahelper/providers/config_provider.dart';
import 'package:sagahelper/providers/server_provider.dart';
import 'package:sagahelper/providers/stories/story_catalog_provider.dart';
import 'package:sagahelper/providers/stories/story_progress_provider.dart';
import 'package:sagahelper/providers/stories/story_raw_provider.dart';
import 'package:sagahelper/providers/stories/story_script_provider.dart';
import 'package:sagahelper/utils/extensions.dart';
import 'package:sagahelper/utils/misc.dart';

enum StoryReaderMode { vertical, horizontal }

class StoryReaderPage extends ConsumerStatefulWidget {
  const StoryReaderPage({super.key, required this.partId});

  final String partId;

  @override
  ConsumerState<StoryReaderPage> createState() => _StoryReaderPageState();
}

class _StoryReaderPageState extends ConsumerState<StoryReaderPage> {
  StoryReaderMode _mode = StoryReaderMode.vertical;
  int _currentLine = 0;
  PageController? _pageController;
  final ScrollController _scrollController = ScrollController();
  final GlobalKey<_VerticalReaderState> _verticalKey =
      GlobalKey<_VerticalReaderState>();
  StoryProgressStore? _progressStore;
  String _serverKey = '';
  Timer? _saveTimer;
  int _totalLines = 0;
  int _resumeLine = 0;

  @override
  void initState() {
    super.initState();
    _serverKey = ref.read(currentServerStateProvider).server.folderLabel;
    try {
      _progressStore = ref.read(storyProgressStoreProvider);
    } catch (_) {
      _progressStore = null;
    }
    final StoryProgress? progress =
        _progressStore?.read(_serverKey, widget.partId);
    _currentLine = progress?.line ?? 0;
    _resumeLine = _currentLine;
  }

  void _onVisibleLine(int index) {
    if (_mode != StoryReaderMode.vertical) return;
    _setLine(index, _totalLines);
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    _writeProgress(_currentLine, _totalLines);
    _pageController?.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _writeProgress(int line, int total) {
    final StoryProgressStore? store = _progressStore;
    if (store == null || total <= 0) return;
    unawaited(
      store.save(
        _serverKey,
        widget.partId,
        StoryProgress(
          line: line.clamp(0, total - 1).toInt(),
          total: total,
          updatedAt: DateTime.now().toUtc(),
          completed: line >= total - 1,
        ),
      ),
    );
  }

  void _scheduleSave(int line, int total) {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 500), () {
      _writeProgress(line, total);
    });
  }

  void _setLine(int line, int total, {bool jumpPage = false}) {
    final int clamped = total <= 0 ? 0 : line.clamp(0, total - 1).toInt();
    if (clamped == _currentLine) return;
    setState(() => _currentLine = clamped);
    _scheduleSave(clamped, total);
    if (jumpPage && _pageController?.hasClients == true) {
      _pageController!.jumpToPage(clamped);
    }
  }

  void _startOver() {
    _saveTimer?.cancel();
    final Future<void> clearFuture =
        _progressStore?.clear(_serverKey, widget.partId) ??
            Future<void>.value();
    unawaited(clearFuture);
    setState(() {
      _currentLine = 0;
      _resumeLine = 0;
    });
    if (_pageController?.hasClients == true) {
      _pageController!.jumpToPage(0);
    }
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
  }

  void _toggleMode() {
    final StoryReaderMode next = _mode == StoryReaderMode.vertical
        ? StoryReaderMode.horizontal
        : StoryReaderMode.vertical;
    final int line = _currentLine;
    setState(() => _mode = next);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (next == StoryReaderMode.horizontal &&
          _pageController?.hasClients == true) {
        _pageController!.jumpToPage(line);
      } else if (_scrollController.hasClients) {
        _verticalKey.currentState?.scrollToLine(line);
      }
    });
  }

  void _jumpToLine(int index, int total) {
    _setLine(index, total, jumpPage: true);
    if (_mode == StoryReaderMode.vertical) {
      _verticalKey.currentState?.scrollToLine(index);
    }
  }

  void _openLog(StoryScript? script) {
    if (script == null) return;
    showStoryLogSheet(
      context: context,
      script: script,
      currentIndex: _currentLine,
      onJump: (int index) => _jumpToLine(index, script.lines.length),
    );
  }

  Future<void> _retryStory(StoryPart? part) async {
    final StoryPart? target = part;
    if (target != null) {
      try {
        final Server server = ref.read(currentServerStateProvider).server;
        final ServerNotifier notifier =
            ref.read(serverProvider(server).notifier);
        await notifier.forceDownloadFiles(
          files: storyFileCandidates(target.storyTxt),
        );
      } catch (_) {
        // El provider de abajo mostrará el error y permitirá reintentar.
      }
    } else {
      ref.invalidate(storyCatalogDownloadProvider);
      ref.invalidate(storyCatalogProvider);
    }
    ref.invalidate(storyRawProvider(widget.partId));
    ref.invalidate(storyScriptProvider(widget.partId));
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<StoryScript> scriptAsync =
        ref.watch(storyScriptProvider(widget.partId));
    final AsyncValue<StoryCatalog> catalogAsync =
        ref.watch(storyCatalogProvider);
    final StoryPart? part = catalogAsync.asData?.value.partById[widget.partId];

    final bool horizontal = _mode == StoryReaderMode.horizontal;
    final bool immersive = horizontal &&
        scriptAsync.hasValue &&
        (scriptAsync.value?.lines.isNotEmpty ?? false);
    return StoryOrientationScope(
      child: Scaffold(
        appBar: immersive
            ? null
            : AppBar(
                title: Text(part?.name ?? widget.partId),
                leading: IconButton(
                  onPressed: () => goBackOr(context, kStoriesRoute),
                  icon: const Icon(Icons.arrow_back),
                ),
                actions: <Widget>[
                  IconButton(
                    tooltip: horizontal ? 'Vertical mode' : 'Horizontal mode',
                    onPressed: _toggleMode,
                    icon: Icon(
                      horizontal
                          ? Icons.view_agenda_outlined
                          : Icons.view_carousel_outlined,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Log',
                    onPressed: () => _openLog(scriptAsync.asData?.value),
                    icon: const Icon(Icons.article_outlined),
                  ),
                  PopupMenuButton<String>(
                    onSelected: (String value) {
                      if (value == 'restart') _startOver();
                    },
                    itemBuilder: (BuildContext context) =>
                        const <PopupMenuEntry<String>>[
                      PopupMenuItem<String>(
                        value: 'restart',
                        child: Text('Start over'),
                      ),
                    ],
                  ),
                ],
              ),
        body: scriptAsync.when(
          loading: () => const SagaBusy(message: 'Downloading story...'),
          error: (Object error, StackTrace stackTrace) => SagaError(
            error: error,
            message: error is Exception ? 'Could not load this story.' : null,
            onRetry: () => _retryStory(part),
          ),
          data: (StoryScript script) {
            _totalLines = script.lines.length;
            if (script.lines.isEmpty) {
              return SagaError(
                message: 'Could not read this story file.',
                onRetry: () => _retryStory(part),
              );
            }
            final int current =
                _currentLine.clamp(0, script.lines.length - 1).toInt();
            if (current != _currentLine) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) setState(() => _currentLine = current);
              });
            }
            _pageController ??= PageController(initialPage: current);
            final Widget reader = _mode == StoryReaderMode.vertical
                ? _VerticalReader(
                    key: _verticalKey,
                    script: script,
                    currentLine: current,
                    resumeLine: _resumeLine,
                    scrollController: _scrollController,
                    onLineTap: (int index) =>
                        _setLine(index, script.lines.length),
                    onVisibleLine: _onVisibleLine,
                  )
                : _HorizontalReader(
                    script: script,
                    controller: _pageController!,
                    currentLine: current,
                    onPageChanged: (int index) =>
                        _setLine(index, script.lines.length),
                    onPrevious: () => _setLine(
                      current - 1,
                      script.lines.length,
                      jumpPage: true,
                    ),
                    onNext: () => _setLine(
                      current + 1,
                      script.lines.length,
                      jumpPage: true,
                    ),
                    onOpenLog: () => _openLog(script),
                  );
            if (_mode == StoryReaderMode.vertical) return reader;
            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: SystemUiOverlayStyle.light,
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  reader,
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: IgnorePointer(
                      child: Container(
                        height: MediaQuery.paddingOf(context).top + 64.0,
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: <Color>[
                              Color(0x99000000),
                              Color(0x00000000),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  _HorizontalTopControls(
                    onBack: () => goBackOr(context, kStoriesRoute),
                    onToggleMode: _toggleMode,
                    onLog: () => _openLog(script),
                    onRestart: _startOver,
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _VerticalReader extends StatefulWidget {
  const _VerticalReader({
    super.key,
    required this.script,
    required this.currentLine,
    required this.resumeLine,
    required this.scrollController,
    required this.onLineTap,
    required this.onVisibleLine,
  });

  final StoryScript script;
  final int currentLine;
  final int resumeLine;
  final ScrollController scrollController;
  final ValueChanged<int> onLineTap;
  final ValueChanged<int> onVisibleLine;

  @override
  State<_VerticalReader> createState() => _VerticalReaderState();
}

class _VerticalReaderState extends State<_VerticalReader> {
  final GlobalKey _viewportKey = GlobalKey();
  final Map<int, GlobalKey> _lineKeys = <int, GlobalKey>{};
  int? _lastReported;
  bool _reportScheduled = false;

  bool _onScroll(ScrollNotification notification) {
    if (notification is ScrollUpdateNotification ||
        notification is ScrollEndNotification) {
      _scheduleReport();
    }
    return false;
  }

  void scrollToLine(int index) {
    final BuildContext? built = _lineKeys[index]?.currentContext;
    if (built != null) {
      unawaited(
        Scrollable.ensureVisible(
          built,
          alignment: 0.5,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        ),
      );
      return;
    }
    final ScrollController controller = widget.scrollController;
    if (!controller.hasClients) return;
    final int total = widget.script.lines.length;
    if (total <= 1) {
      controller.jumpTo(0);
      return;
    }
    final double estimate =
        controller.position.maxScrollExtent * index / (total - 1);
    controller.jumpTo(estimate.clamp(0.0, controller.position.maxScrollExtent));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final BuildContext? target = _lineKeys[index]?.currentContext;
      if (target == null) return;
      unawaited(
        Scrollable.ensureVisible(
          target,
          alignment: 0.5,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        ),
      );
    });
  }

  void _scheduleReport() {
    if (_reportScheduled) return;
    _reportScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _reportScheduled = false;
      _reportVisibleLine();
    });
  }

  void _reportVisibleLine() {
    if (!mounted) return;
    final RenderBox? viewport =
        _viewportKey.currentContext?.findRenderObject() as RenderBox?;
    if (viewport == null) return;
    final double top = viewport.localToGlobal(Offset.zero).dy;
    final double center = top + viewport.size.height / 2;
    int? best;
    double bestDistance = double.infinity;
    for (final MapEntry<int, GlobalKey> entry in _lineKeys.entries) {
      final RenderBox? box =
          entry.value.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.attached) continue;
      final double lineCenter =
          box.localToGlobal(Offset(0, box.size.height / 2)).dy;
      final double distance = (lineCenter - center).abs();
      if (distance < bestDistance) {
        bestDistance = distance;
        best = entry.key;
      }
    }
    if (best == null || best == _lastReported) return;
    _lastReported = best;
    widget.onVisibleLine(best);
  }

  @override
  Widget build(BuildContext context) {
    final bool hasResume = widget.resumeLine > 0;
    return NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: Container(
        key: _viewportKey,
        child: ListView.builder(
          controller: widget.scrollController,
          padding: const EdgeInsets.fromLTRB(16.0, 8.0, 16.0, 32.0),
          itemCount: widget.script.lines.length + (hasResume ? 1 : 0),
          itemBuilder: (BuildContext context, int rawIndex) {
            if (hasResume && rawIndex == 0) {
              return Card(
                margin: const EdgeInsets.only(bottom: 8.0),
                child: ListTile(
                  leading: const Icon(Icons.bookmark_outline),
                  title: Text('Resume at line ${widget.resumeLine + 1}'),
                  trailing: TextButton(
                    onPressed: () => scrollToLine(widget.resumeLine),
                    child: const Text('Go'),
                  ),
                ),
              );
            }
            final int index = hasResume ? rawIndex - 1 : rawIndex;
            final StoryLine line = widget.script.lines[index];
            return KeyedSubtree(
              key: _lineKeys.putIfAbsent(index, GlobalKey.new),
              child: _LineTile(
                line: line,
                index: index,
                selected: index == widget.currentLine,
                onTap: () => widget.onLineTap(index),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _LineTile extends ConsumerWidget {
  const _LineTile({
    required this.line,
    required this.index,
    required this.selected,
    required this.onTap,
  });

  final StoryLine line;
  final int index;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final String? nickname =
        ref.watch(configProvider.select((p) => p.nickname));
    final String speaker = (line.speaker ?? '').nicknameParser(
      nickname: nickname,
    );
    final String text = line.text.nicknameParser(nickname: nickname);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10.0),
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 3.0),
        padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 8.0),
        decoration: BoxDecoration(
          color:
              selected ? colors.primaryContainer.withValues(alpha: 0.45) : null,
          borderRadius: BorderRadius.circular(10.0),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (speaker.isNotEmpty) ...<Widget>[
              StorySpeakerAvatar(line: line),
              const SizedBox(width: 8.0),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (speaker.isNotEmpty)
                    Text(
                      speaker,
                      style: TextStyle(
                        color: colors.primary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  if (text.isNotEmpty)
                    Text(
                      text,
                      style: TextStyle(
                        fontStyle: line.isNarration || line.isSubtitle
                            ? FontStyle.italic
                            : FontStyle.normal,
                      ),
                    ),
                  if (line.isChoice) ...<Widget>[
                    const SizedBox(height: 6.0),
                    Wrap(
                      spacing: 8.0,
                      runSpacing: 6.0,
                      children: line.choices
                          .map(
                            (String choice) => _StoryChoice(
                              text: choice.nicknameParser(nickname: nickname),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HorizontalTopControls extends StatelessWidget {
  const _HorizontalTopControls({
    required this.onBack,
    required this.onToggleMode,
    required this.onLog,
    required this.onRestart,
  });

  final VoidCallback onBack;
  final VoidCallback onToggleMode;
  final VoidCallback onLog;
  final VoidCallback onRestart;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: const EdgeInsets.only(top: 8.0),
          child: Material(
            color: Colors.black.withValues(alpha: 0.58),
            borderRadius: BorderRadius.circular(24.0),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4.0),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  IconButton(
                    tooltip: 'Back',
                    onPressed: onBack,
                    color: Colors.white,
                    icon: const Icon(Icons.arrow_back),
                  ),
                  IconButton(
                    tooltip: 'Vertical mode',
                    onPressed: onToggleMode,
                    color: Colors.white,
                    icon: const Icon(Icons.view_agenda_outlined),
                  ),
                  IconButton(
                    tooltip: 'Log',
                    onPressed: onLog,
                    color: Colors.white,
                    icon: const Icon(Icons.article_outlined),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'More',
                    iconColor: Colors.white,
                    onSelected: (String value) {
                      if (value == 'restart') onRestart();
                    },
                    itemBuilder: (BuildContext context) =>
                        const <PopupMenuEntry<String>>[
                      PopupMenuItem<String>(
                        value: 'restart',
                        child: Text('Start over'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StoryChoice extends StatelessWidget {
  const _StoryChoice({required this.text, this.onDark = false});

  final String text;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
      decoration: BoxDecoration(
        color: onDark
            ? Colors.white.withValues(alpha: 0.12)
            : colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10.0),
        border: Border.all(
          color: onDark
              ? Colors.white.withValues(alpha: 0.35)
              : colors.outlineVariant,
        ),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: onDark ? Colors.white : colors.onSurface,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _HorizontalReader extends StatelessWidget {
  const _HorizontalReader({
    required this.script,
    required this.controller,
    required this.currentLine,
    required this.onPageChanged,
    required this.onPrevious,
    required this.onNext,
    required this.onOpenLog,
  });

  final StoryScript script;
  final PageController controller;
  final int currentLine;
  final ValueChanged<int> onPageChanged;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onOpenLog;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        LinearProgressIndicator(
          value: (currentLine + 1) / script.lines.length,
          minHeight: 2.0,
        ),
        Expanded(
          child: PageView.builder(
            controller: controller,
            itemCount: script.lines.length,
            onPageChanged: onPageChanged,
            itemBuilder: (BuildContext context, int index) {
              final StoryLine line = script.lines[index];
              return Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  StorySceneBackground(line: line),
                  StorySpriteLayer(line: line),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: _DialogueBox(
                      line: line,
                      current: index + 1,
                      total: script.lines.length,
                      onPrevious: index > 0 ? onPrevious : null,
                      onNext: index < script.lines.length - 1 ? onNext : null,
                      onOpenLog: onOpenLog,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _DialogueBox extends ConsumerWidget {
  const _DialogueBox({
    required this.line,
    required this.current,
    required this.total,
    required this.onPrevious,
    required this.onNext,
    required this.onOpenLog,
  });

  final StoryLine line;
  final int current;
  final int total;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final VoidCallback onOpenLog;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? nickname =
        ref.watch(configProvider.select((p) => p.nickname));
    final String speaker =
        (line.speaker ?? (line.isSubtitle ? 'Subtitle' : 'Narration'))
            .nicknameParser(nickname: nickname);
    final String text = line.text.nicknameParser(nickname: nickname);
    return Container(
      constraints: BoxConstraints(
        maxWidth: 980.0,
        maxHeight: MediaQuery.sizeOf(context).height * 0.62,
      ),
      margin: const EdgeInsets.fromLTRB(8.0, 0, 8.0, 12.0),
      padding: const EdgeInsets.fromLTRB(14.0, 10.0, 14.0, 10.0),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.68),
        borderRadius: BorderRadius.circular(14.0),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    speaker,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text(
                  '$current / $total',
                  style: const TextStyle(color: Colors.white70, fontSize: 12.0),
                ),
              ],
            ),
            const SizedBox(height: 4.0),
            if (text.isNotEmpty)
              Text(
                text,
                style: TextStyle(
                  color: Colors.white,
                  fontStyle: line.isNarration || line.isSubtitle
                      ? FontStyle.italic
                      : FontStyle.normal,
                ),
              ),
            if (line.isChoice) ...<Widget>[
              const SizedBox(height: 6.0),
              Wrap(
                spacing: 8.0,
                runSpacing: 6.0,
                children: line.choices
                    .map(
                      (String choice) => _StoryChoice(
                        text: choice.nicknameParser(nickname: nickname),
                        onDark: true,
                      ),
                    )
                    .toList(),
              ),
            ],
            const SizedBox(height: 4.0),
            Row(
              children: <Widget>[
                IconButton(
                  onPressed: onPrevious,
                  color: Colors.white,
                  icon: const Icon(Icons.chevron_left),
                ),
                IconButton(
                  onPressed: onOpenLog,
                  color: Colors.white,
                  icon: const Icon(Icons.article_outlined),
                ),
                const Spacer(),
                IconButton(
                  onPressed: onNext,
                  color: Colors.white,
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
