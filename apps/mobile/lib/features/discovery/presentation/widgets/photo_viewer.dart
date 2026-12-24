import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_photo.dart';
import 'package:kaammitra_mobile/features/discovery/domain/entities/worker_details.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Work photos on the whole screen. Swipe for the next one, pinch to zoom.
Future<void> showPhotos(
  BuildContext context, {
  required List<WorkerPhoto> photos,
  required int first,
}) => showDialog<void>(
  context: context,
  builder: (BuildContext context) => Dialog.fullscreen(
    child: _PhotoViewer(photos: photos, first: first),
  ),
);

class _PhotoViewer extends StatefulWidget {
  const _PhotoViewer({required this.photos, required this.first});

  final List<WorkerPhoto> photos;
  final int first;

  @override
  State<_PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends State<_PhotoViewer> {
  late final PageController _pages = PageController(initialPage: widget.first);
  late int _current = widget.first;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String counter = l10n.photoCounter(
      _current + 1,
      widget.photos.length,
    );
    return ColoredBox(
      color: AppColors.ink,
      child: SafeArea(
        child: Stack(
          children: <Widget>[
            PageView(
              controller: _pages,
              onPageChanged: (int page) => setState(() => _current = page),
              children: <Widget>[
                for (final WorkerPhoto photo in widget.photos)
                  InteractiveViewer(
                    maxScale: 4,
                    child: AppPhoto(
                      path: photo.path,
                      semanticLabel: l10n.photoWork,
                      fit: BoxFit.contain,
                    ),
                  ),
              ],
            ),
            Align(
              alignment: Alignment.topRight,
              child: IconButton(
                color: AppColors.surface,
                icon: const Icon(Icons.close),
                tooltip: l10n.actionClose,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.screen),
                child: Text(
                  counter,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyLarge?.copyWith(color: AppColors.surface),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
