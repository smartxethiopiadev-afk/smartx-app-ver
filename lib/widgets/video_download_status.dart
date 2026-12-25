import 'package:material_ui/material_ui.dart';

import '../services/download_service.dart';

/// Small card shown on every screen while videos download: MB received,
/// total MB and the current speed. It never blocks touches.
class VideoDownloadStatus extends StatelessWidget {
  const VideoDownloadStatus({super.key});

  String _mb(int bytes) => (bytes / (1024 * 1024)).toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Map<String, DownloadTaskState>>(
      valueListenable: DownloadService.tasksNotifier,
      builder: (context, tasks, _) {
        final active = tasks.values
            .where((t) =>
                t.type == DownloadType.videoLesson &&
                t.status == DownloadStatus.downloading)
            .toList();
        if (active.isEmpty) return const SizedBox.shrink();

        final task = active.first;
        final int got = task.bytesReceived;
        final int total = task.totalBytes;
        final bool finishing = total > 0 && got >= total;
        final String more = active.length > 1 ? '  (+${active.length - 1})' : '';
        final String info = finishing
            ? 'በማዘጋጀት ላይ... (Processing)  ${_mb(total)} MB'
            : '${_mb(got)}${total > 0 ? ' / ${_mb(total)}' : ''} MB'
                '${task.speedText.isEmpty ? '' : '  •  ${task.speedText}'}';

        return IgnorePointer(
          child: Material(
            color: const Color(0xF20F172A),
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${task.title}$more',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    info,
                    style: const TextStyle(
                        color: Color(0xFF7DD3FC),
                        fontSize: 12,
                        fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  LinearProgressIndicator(
                    value: finishing || total <= 0 ? null : got / total,
                    minHeight: 4,
                    color: const Color(0xFF38BDF8),
                    backgroundColor: Colors.white24,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
