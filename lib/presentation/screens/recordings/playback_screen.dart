import 'dart:io';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../../core/design/app_icons.dart';
import '../../../core/design/tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../domain/models/recording_item.dart';
import '../../widgets/buttons.dart';
import '../../widgets/state_views.dart';
import 'recordings_screen.dart';

class PlaybackScreen extends StatefulWidget {
  const PlaybackScreen({super.key, required this.item});
  final RecordingItem item;

  @override
  State<PlaybackScreen> createState() => _PlaybackScreenState();
}

class _PlaybackScreenState extends State<PlaybackScreen> {
  late final VideoPlayerController _player;
  bool _ready = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _player = VideoPlayerController.file(File(widget.item.videoPath));
    _player.initialize().then((_) {
      if (!mounted) return;
      setState(() => _ready = true);
      _player.play();
    }).catchError((Object _) {
      if (mounted) setState(() => _error = 'This recording could not be played.');
    });
    _player.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final item = widget.item;
    final v = _player.value;

    return Scaffold(
      appBar: AppBar(
        title: Text(item.cameraName, overflow: TextOverflow.ellipsis),
        leading: ClIconButton(
            icon: AppIcons.back,
            label: 'Back',
            onPressed: () => Navigator.pop(context)),
        actions: [
          ClIconButton(
              icon: AppIcons.share,
              label: 'Export',
              onPressed: () => exportRecording(context, item)),
          ClIconButton(
            icon: AppIcons.trash,
            label: 'Delete',
            color: c.error,
            onPressed: () async {
              await deleteRecording(context, item);
              if (context.mounted && !File(item.videoPath).existsSync()) {
                Navigator.pop(context);
              }
            },
          ),
        ],
      ),
      body: _error != null
          ? StateView(
              icon: AppIcons.warning,
              title: "Can't play recording",
              message: _error!,
            )
          : !_ready
              ? const LoadingView()
              : Column(
                  children: [
                    Expanded(
                      child: Center(
                        child: AspectRatio(
                          aspectRatio: v.aspectRatio == 0 ? 16 / 9 : v.aspectRatio,
                          child: VideoPlayer(_player),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                          Space.screenH, 0, Space.screenH, Space.xxl),
                      child: Column(
                        children: [
                          Slider(
                            value: v.position.inMilliseconds
                                .clamp(0, v.duration.inMilliseconds)
                                .toDouble(),
                            max: v.duration.inMilliseconds
                                .clamp(1, 1 << 31)
                                .toDouble(),
                            onChanged: (x) => _player
                                .seekTo(Duration(milliseconds: x.round())),
                          ),
                          Row(
                            children: [
                              Text(formatDuration(v.position),
                                  style: context.text.bodySmall),
                              const Spacer(),
                              Text(formatDuration(v.duration),
                                  style: context.text.bodySmall),
                            ],
                          ),
                          const SizedBox(height: Space.l),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              ClButton(
                                label: v.isPlaying ? 'Pause' : 'Play',
                                icon: v.isPlaying ? AppIcons.stop : AppIcons.play,
                                expand: false,
                                onPressed: () => v.isPlaying
                                    ? _player.pause()
                                    : (v.position >= v.duration
                                        ? _player.seekTo(Duration.zero)
                                            .then((_) => _player.play())
                                        : _player.play()),
                              ),
                            ],
                          ),
                          const SizedBox(height: Space.l),
                          Text(
                              '${formatDateTime(item.startedAt)} · ${formatBytes(item.sizeBytes)}',
                              style: context.text.bodySmall),
                        ],
                      ),
                    ),
                  ],
                ),
    );
  }
}
