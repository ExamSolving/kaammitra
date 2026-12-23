import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/app/providers/app_preferences_controller.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_text_field.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/feedback.dart';
import 'package:kaammitra_mobile/core/design/widgets/job_slip.dart';
import 'package:kaammitra_mobile/core/design/widgets/offline_banner.dart';
import 'package:kaammitra_mobile/core/design/widgets/skeleton.dart';
import 'package:kaammitra_mobile/core/design/widgets/trust_labels.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/core/firebase/backend_client.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Shows every component for design review. Debug builds only, so its sample
/// text is not translated. The people and jobs here are invented.
class GalleryScreen extends ConsumerStatefulWidget {
  const GalleryScreen({super.key});

  @override
  ConsumerState<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends ConsumerState<GalleryScreen> {
  JobSlipStatus _status = JobSlipStatus.waiting;
  bool _isLoading = false;
  bool _isCalling = false;

  void _nextStatus() {
    setState(() {
      _status = JobSlipStatus
          .values[(_status.index + 1) % JobSlipStatus.values.length];
    });
  }

  Future<void> _openDialog() async {
    final bool confirmed = await showConfirmDialog(
      context,
      title: 'Cancel this job?',
      body: 'Ramesh will be told. You can send a new enquiry later.',
      confirmLabel: 'Cancel job',
      isDestructive: true,
    );
    if (mounted) {
      showNotice(context, confirmed ? 'Job cancelled' : 'Nothing changed');
    }
  }

  Future<void> _openSheet() async {
    final String? reason = await showOptionSheet<String>(
      context,
      title: 'Why are you cancelling?',
      options: const <SheetOption<String>>[
        SheetOption<String>(
          value: 'time',
          label: 'The time does not suit me',
          icon: Icons.schedule,
        ),
        SheetOption<String>(
          value: 'found',
          label: 'I found someone else',
          icon: Icons.person_outline,
        ),
      ],
    );
    if (mounted && reason != null) {
      showNotice(context, 'Chosen: $reason');
    }
  }

  /// Until login exists (M03), a working backend answers "Please sign in".
  Future<void> _callBackend() async {
    setState(() => _isCalling = true);
    String message;
    try {
      await ref
          .read(backendClientProvider)
          .call('coreCheck', payload: <String, Object?>{'message': 'Namaste'});
      message = 'The backend answered';
    } on Object catch (error) {
      message = mounted
          ? failureMessage(AppLocalizations.of(context), error)
          : '';
    }
    if (mounted) {
      setState(() => _isCalling = false);
      showNotice(context, message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool isHindi = Localizations.localeOf(context).languageCode == 'hi';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Component gallery'),
        actions: <Widget>[
          AppButton(
            label: isHindi ? 'English' : 'हिन्दी',
            kind: AppButtonKind.text,
            isExpanded: false,
            onPressed: () => ref
                .read(appPreferencesProvider.notifier)
                .setLanguage(isHindi ? 'en' : 'hi'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.screen),
        children: <Widget>[
          _Section(
            title: 'Brand',
            children: <Widget>[
              const Center(child: BrandLogo()),
              BrandHero(title: l10n.homeHeroTitle, body: l10n.tagline),
            ],
          ),
          _Section(
            title: 'Job slip (tap the button to change status)',
            children: <Widget>[
              JobSlip(
                number: 'KM-1042',
                status: _status,
                service: isHindi ? 'इलेक्ट्रीशियन' : 'Electrician',
                person: isHindi ? 'रमेश कुमार' : 'Ramesh Kumar',
                timeText: isHindi ? '11 फ़रवरी, सुबह' : '11 Feb, morning',
                actionLabel: 'Next status',
                onAction: _nextStatus,
              ),
            ],
          ),
          _Section(
            title: 'Buttons',
            children: <Widget>[
              AppButton(
                label: _isLoading ? 'Sending' : 'Primary (tap to load)',
                isLoading: _isLoading,
                onPressed: () async {
                  setState(() => _isLoading = true);
                  await Future<void>.delayed(const Duration(seconds: 2));
                  if (mounted) {
                    setState(() => _isLoading = false);
                  }
                },
              ),
              AppButton(
                label: 'Secondary',
                kind: AppButtonKind.secondary,
                icon: Icons.call_outlined,
                onPressed: () => showNotice(context, 'Saved'),
              ),
              AppButton(
                label: 'Text',
                kind: AppButtonKind.text,
                onPressed: () => showNotice(context, 'Saved'),
              ),
              AppButton(
                label: 'Destructive (opens a dialog)',
                kind: AppButtonKind.destructive,
                onPressed: _openDialog,
              ),
              const AppButton(label: 'Disabled', onPressed: null),
              AppButton(
                label: 'Open a bottom sheet',
                kind: AppButtonKind.secondary,
                onPressed: _openSheet,
              ),
            ],
          ),
          const _Section(
            title: 'Inputs',
            children: <Widget>[
              AppTextField(
                label: 'Your name',
                hint: 'Anita Gupta',
                helper: 'Workers will see your first name',
              ),
              AppTextField(
                label: 'PIN code',
                error: 'Enter a 6-digit PIN code',
                keyboardType: TextInputType.number,
              ),
              AppTextField(label: 'Not available', isEnabled: false),
            ],
          ),
          const _Section(
            title: 'Card and trust labels',
            children: <Widget>[
              AppCard(
                child: Wrap(
                  spacing: AppSpacing.screen,
                  runSpacing: AppSpacing.sm,
                  children: <Widget>[
                    VerifiedBadge(),
                    RatingLabel(rating: 4.6, count: 14),
                    RatingLabel(rating: 0, count: 0),
                    SponsoredLabel(),
                  ],
                ),
              ),
            ],
          ),
          const _Section(
            title: 'Loading and offline',
            children: <Widget>[
              SkeletonGroup(child: Skeleton(height: 72)),
              OfflineBanner(),
            ],
          ),
          _Section(
            title: 'Backend',
            children: <Widget>[
              Text(
                'Works only with the local emulator. The answer "Please sign '
                'in" means the app reached the backend.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              AppButton(
                label: 'Call the backend',
                kind: AppButtonKind.secondary,
                isLoading: _isCalling,
                onPressed: _callBackend,
              ),
            ],
          ),
          _Section(
            title: 'Crash report',
            children: <Widget>[
              Text(
                'Sends a test error to Firebase Crashlytics. Close and open '
                'the app afterwards so that it is delivered.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              AppButton(
                label: 'Send a test error',
                kind: AppButtonKind.secondary,
                onPressed: () =>
                    throw StateError('Test error from the gallery'),
              ),
            ],
          ),
          Text(l10n.tagline, style: Theme.of(context).textTheme.titleMedium),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          for (final Widget child in children) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            child,
          ],
        ],
      ),
    );
  }
}
