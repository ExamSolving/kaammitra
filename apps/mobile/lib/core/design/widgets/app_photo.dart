import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/services/photo_picker.dart';
import 'package:material_ui/material_ui.dart';

/// A public picture from the storage. Shows a quiet symbol while loading and
/// when there is no picture or no internet.
class AppPhoto extends ConsumerWidget {
  const AppPhoto({
    required this.path,
    required this.semanticLabel,
    this.icon = Icons.image_outlined,
    this.fit = BoxFit.cover,
    super.key,
  });

  final String? path;
  final String semanticLabel;
  final IconData icon;
  final BoxFit fit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? path = this.path;
    final Widget placeholder = ColoredBox(
      color: Theme.of(context).colorScheme.primaryContainer,
      child: Center(
        child: Icon(icon, color: Theme.of(context).colorScheme.primary),
      ),
    );
    if (path == null) {
      return Semantics(label: semanticLabel, child: placeholder);
    }
    return Image.network(
      ref.watch(photoUrlProvider)(path),
      fit: fit,
      semanticLabel: semanticLabel,
      errorBuilder: (BuildContext context, Object error, StackTrace? stack) =>
          placeholder,
      loadingBuilder:
          (BuildContext context, Widget child, ImageChunkEvent? progress) =>
              progress == null
              ? child
              : ColoredBox(color: context.palette.canvas),
    );
  }
}
