import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_photo.dart';
import 'package:material_ui/material_ui.dart';

/// A person: the photo, or the first letters of the name.
class AppAvatar extends StatelessWidget {
  const AppAvatar({
    required this.name,
    this.photoPath,
    this.size = 48,
    this.isRound = false,
    super.key,
  });

  final String name;
  final String? photoPath;
  final double size;
  final bool isRound;

  /// Whole signs, so that vowel marks of Hindi letters stay.
  static String initials(String name) => name
      .trim()
      .split(RegExp(r'\s+'))
      .where((String part) => part.isNotEmpty)
      .take(2)
      .map((String part) => part.characters.first)
      .join()
      .toUpperCase();

  @override
  Widget build(BuildContext context) {
    final BorderRadius radius = BorderRadius.circular(
      isRound ? size : AppRadius.input,
    );
    final ColorScheme colors = Theme.of(context).colorScheme;
    final String letters = initials(name);
    return ClipRRect(
      borderRadius: radius,
      child: SizedBox.square(
        dimension: size,
        child: photoPath != null || letters.isEmpty
            ? AppPhoto(
                path: photoPath,
                semanticLabel: name,
                icon: Icons.person_outline,
              )
            : ColoredBox(
                color: colors.primaryContainer,
                child: Center(
                  child: ExcludeSemantics(
                    child: Text(
                      letters,
                      // The letters are a picture; the name stands beside it.
                      textScaler: TextScaler.noScaling,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontSize: size * 0.36,
                        height: 1.2,
                        color: colors.primary,
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}
