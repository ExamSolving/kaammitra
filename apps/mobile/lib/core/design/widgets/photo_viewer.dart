import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_photo.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Photos on the whole screen. Swipe for the next one, pinch to zoom.
Future<void> showPhotos(
  BuildContext context, {
  required List<String> paths,
  required int first,
  required String label,
}) => showDialog<void>(
  context: context,
  builder: (BuildContext context) => Dialog.fullscreen(
    child: _PhotoViewer(paths: paths, first: first, label: label),
  ),
);

class _PhotoViewer extends StatefulWidget {
  const _PhotoViewer({
    required this.paths,
    required this.first,
    required this.label,
  });

  final List<String> paths;
  final int first;
  final String label;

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
    final String counter = l10n.photoCounter(_current + 1, widget.paths.length);
    return ColoredBox(
      color: AppColors.onAmber,
      child: SafeArea(
        child: Stack(
          children: <Widget>[
            PageView(
              controller: _pages,
              onPageChanged: (int page) => setState(() => _current = page),
              children: <Widget>[
                for (final String path in widget.paths)
                  InteractiveViewer(
                    maxScale: 4,
                    child: AppPhoto(
                      path: path,
                      semanticLabel: widget.label,
                      fit: BoxFit.contain,
                    ),
                  ),
              ],
            ),
            Align(
              alignment: Alignment.topRight,
              child: IconButton(
                color: AppColors.onBrand,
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
                  ).textTheme.bodyLarge?.copyWith(color: AppColors.onBrand),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
