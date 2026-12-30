import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_photo.dart';
import 'package:kaammitra_mobile/core/design/widgets/feedback.dart';
import 'package:kaammitra_mobile/core/design/widgets/form_texts.dart';
import 'package:kaammitra_mobile/core/design/widgets/notice_parts.dart';
import 'package:kaammitra_mobile/core/design/widgets/page_parts.dart';
import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/core/firebase/backend_client.dart';
import 'package:kaammitra_mobile/core/services/photo_picker.dart';
import 'package:kaammitra_mobile/features/catalogue/application/catalogue_providers.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_category.dart';
import 'package:kaammitra_mobile/features/worker_profile/application/worker_providers.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/work_photo.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/worker_profile.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// A picture that is being sent. It stays here until it has arrived, so that
/// a lost connection never means taking it again.
class _Upload {
  _Upload({required this.image, required this.serviceId});

  final Uint8List image;

  /// Null for the photo of the worker.
  final String? serviceId;

  /// The same for every attempt, so the backend saves the picture only once.
  final String requestId = newRequestId();
  Object? failure;
}

/// The worker's own photo and photos of finished work. Every picture is saved
/// at once, so there is nothing to lose.
class PhotosForm extends ConsumerStatefulWidget {
  const PhotosForm({
    required this.profile,
    required this.isLocked,
    required this.doneLabel,
    required this.onDone,
    super.key,
  });

  final WorkerProfile profile;

  /// While staff check the profile. Work photos can still change.
  final bool isLocked;
  final String doneLabel;
  final VoidCallback onDone;

  @override
  ConsumerState<PhotosForm> createState() => _PhotosFormState();
}

class _PhotosFormState extends ConsumerState<PhotosForm> {
  static const String _own = 'profile';

  _Upload? _upload;
  Object? _failure;
  bool _showErrors = false;

  @override
  void initState() {
    super.initState();
    unawaited(_recover());
  }

  /// See [PhotoPicker.recover].
  Future<void> _recover() async {
    for (final String purpose in <String>[_own, ...widget.profile.serviceIds]) {
      try {
        final Uint8List? image = await ref
            .read(photoPickerProvider)
            .recover(purpose: purpose);
        if (!mounted) {
          return;
        }
        if (image != null) {
          await _send(
            _Upload(image: image, serviceId: purpose == _own ? null : purpose),
          );
          return;
        }
      } on Object {
        // The person sees that the photo is missing and takes it again.
        return;
      }
    }
  }

  Future<void> _add({required String? serviceId}) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final PhotoSource? source = await showOptionSheet<PhotoSource>(
      context,
      title: l10n.photoSourceTitle,
      options: <SheetOption<PhotoSource>>[
        SheetOption<PhotoSource>(
          value: PhotoSource.camera,
          label: l10n.photoCamera,
          icon: Icons.photo_camera_outlined,
        ),
        SheetOption<PhotoSource>(
          value: PhotoSource.gallery,
          label: l10n.photoGallery,
          icon: Icons.photo_library_outlined,
        ),
      ],
    );
    if (source == null || !mounted) {
      return;
    }
    setState(() => _failure = null);
    try {
      final Uint8List? image = await ref
          .read(photoPickerProvider)
          .pick(source, purpose: serviceId ?? _own);
      if (image != null && mounted) {
        await _send(_Upload(image: image, serviceId: serviceId));
      }
    } on Object catch (error) {
      if (mounted) {
        setState(() => _failure = error);
      }
    }
  }

  Future<void> _addWorkPhoto() async {
    final List<String> own = widget.profile.serviceIds;
    if (own.length < 2) {
      await _add(serviceId: own.firstOrNull);
      return;
    }
    final String language = Localizations.localeOf(context).languageCode;
    final List<ServiceCategory> services =
        ref.read(activeServicesProvider).value ?? const <ServiceCategory>[];
    final String? serviceId = await showOptionSheet<String>(
      context,
      title: AppLocalizations.of(context).photoServiceTitle,
      options: <SheetOption<String>>[
        for (final ServiceCategory service in services)
          if (own.contains(service.id))
            SheetOption<String>(
              value: service.id,
              label: service.name.resolve(language),
            ),
      ],
    );
    if (serviceId != null && mounted) {
      await _add(serviceId: serviceId);
    }
  }

  Future<void> _send(_Upload upload) async {
    setState(() {
      _upload = upload;
      upload.failure = null;
    });
    try {
      final String? serviceId = upload.serviceId;
      final bool isPending;
      if (serviceId == null) {
        isPending = await ref
            .read(workerRepositoryProvider)
            .saveProfilePhoto(upload.image, requestId: upload.requestId);
      } else {
        isPending = false;
        await ref
            .read(workerRepositoryProvider)
            .addWorkPhoto(
              upload.image,
              serviceId: serviceId,
              requestId: upload.requestId,
            );
      }
      if (mounted) {
        setState(() => _upload = null);
        final AppLocalizations l10n = AppLocalizations.of(context);
        showNotice(context, isPending ? l10n.workerPending : l10n.saveDone);
      }
    } on Object catch (error) {
      if (mounted) {
        setState(() => upload.failure = error);
      }
    }
  }

  Future<void> _delete(WorkPhoto photo) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool isConfirmed = await showConfirmDialog(
      context,
      title: l10n.photoDeleteTitle,
      body: l10n.photoDeleteBody,
      confirmLabel: l10n.actionDelete,
      isDestructive: true,
    );
    if (!isConfirmed || !mounted) {
      return;
    }
    try {
      await ref.read(workerRepositoryProvider).deleteWorkPhoto(photo.id);
    } on Object catch (error) {
      if (mounted) {
        showNotice(context, failureMessage(l10n, error));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final int limit = ref.watch(entryLimitsProvider).photos;
    // What customers see now. The rest waits for the payment.
    final int shown = ref.watch(ownLimitsProvider).photos;
    final AppLocalizations l10n = AppLocalizations.of(context);
    final List<WorkPhoto> photos =
        ref.watch(ownPhotosProvider).value ?? const <WorkPhoto>[];
    final _Upload? upload = _upload;
    final Object? failure = _failure;
    final bool isSending = upload != null && upload.failure == null;
    final bool hasOwnPhoto = widget.profile.photoPath != null;

    return PageBody(
      bottom: AppButton(
        label: widget.doneLabel,
        onPressed: isSending
            ? null
            : () {
                if (hasOwnPhoto) {
                  widget.onDone();
                } else {
                  setState(() => _showErrors = true);
                }
              },
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen,
          AppSpacing.xs,
          AppSpacing.screen,
          AppSpacing.lg,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            FormSection(
              title: l10n.photoOwnTitle,
              note: widget.isLocked ? l10n.workerLocked : l10n.photoOwnNote,
              children: <Widget>[
                Center(
                  child: ClipOval(
                    child: SizedBox.square(
                      dimension: 120,
                      child: AppPhoto(
                        path: widget.profile.photoPath,
                        semanticLabel: l10n.photoOwnTitle,
                        icon: Icons.person_outline,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                if (!widget.isLocked)
                  AppButton(
                    label: hasOwnPhoto ? l10n.photoOwnChange : l10n.photoOwnAdd,
                    kind: AppButtonKind.secondary,
                    icon: Icons.photo_camera_outlined,
                    onPressed: upload == null
                        ? () => unawaited(_add(serviceId: null))
                        : null,
                  ),
                if (_showErrors && !hasOwnPhoto) FieldError(l10n.photoOwnError),
              ],
            ),
            FormSection(
              title: l10n.photoWorkTitle(photos.length, limit),
              note: l10n.photoWorkNote,
              children: <Widget>[
                if (photos.length > shown)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: NoticeBox(
                      icon: Icons.visibility_off_outlined,
                      tone: NoticeTone.warning,
                      message:
                          '${l10n.planHiddenPhotos(photos.length - shown)} '
                          '${photos.length > limit ? l10n.planHiddenBody : '${l10n.planAfterPaying}.'}',
                    ),
                  ),
                if (photos.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: GridView.count(
                      crossAxisCount: 3,
                      mainAxisSpacing: AppSpacing.sm,
                      crossAxisSpacing: AppSpacing.sm,
                      shrinkWrap: true,
                      padding: EdgeInsets.zero,
                      physics: const NeverScrollableScrollPhysics(),
                      children: <Widget>[
                        for (final WorkPhoto photo in photos)
                          _WorkPhotoTile(
                            photo: photo,
                            onDelete: () => unawaited(_delete(photo)),
                          ),
                      ],
                    ),
                  ),
                if (photos.length < limit &&
                    widget.profile.serviceIds.isNotEmpty)
                  AppButton(
                    label: l10n.photoWorkAdd,
                    kind: AppButtonKind.secondary,
                    icon: Icons.add_a_photo_outlined,
                    onPressed: upload == null
                        ? () => unawaited(_addWorkPhoto())
                        : null,
                  ),
                if (upload != null)
                  _UploadCard(
                    upload: upload,
                    onRetry: () => unawaited(_send(upload)),
                    onCancel: () => setState(() => _upload = null),
                  ),
                if (failure != null)
                  FieldError(
                    failure is InvalidInputFailure
                        ? l10n.photoUnusable
                        : failureMessage(l10n, failure),
                  ),
              ],
            ),
            NoticeBox(
              icon: Icons.lock_outline,
              tone: NoticeTone.neutral,
              message: l10n.photoPrivacy,
            ),
          ],
        ),
      ),
    );
  }
}

class _UploadCard extends StatelessWidget {
  const _UploadCard({
    required this.upload,
    required this.onRetry,
    required this.onCancel,
  });

  final _Upload upload;
  final VoidCallback onRetry;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final Object? failure = upload.failure;
    // Trying the same unusable picture again cannot help.
    final bool canRetry = failure is! InvalidInputFailure;

    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.input),
                child: Image.memory(
                  upload.image,
                  width: 64,
                  height: 64,
                  fit: BoxFit.cover,
                  excludeFromSemantics: true,
                  errorBuilder:
                      (BuildContext context, Object error, StackTrace? stack) =>
                          const SizedBox.square(dimension: 64),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: failure == null
                    ? Text(l10n.photoSending)
                    : FieldError(
                        canRetry
                            ? failureMessage(l10n, failure)
                            : l10n.photoUnusable,
                      ),
              ),
            ],
          ),
          if (failure == null)
            const Padding(
              padding: EdgeInsets.only(top: AppSpacing.sm),
              child: LinearProgressIndicator(),
            )
          else
            Wrap(
              children: <Widget>[
                if (canRetry)
                  AppButton(
                    label: l10n.actionRetry,
                    kind: AppButtonKind.text,
                    isExpanded: false,
                    onPressed: onRetry,
                  ),
                AppButton(
                  label: l10n.actionRemove,
                  kind: AppButtonKind.text,
                  isExpanded: false,
                  onPressed: onCancel,
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _WorkPhotoTile extends StatelessWidget {
  const _WorkPhotoTile({required this.photo, required this.onDelete});

  final WorkPhoto photo;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.input),
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          AppPhoto(
            path: photo.thumbPath,
            semanticLabel: photo.isHidden
                ? '${l10n.photoWork}, ${l10n.planHiddenItem}'
                : l10n.photoWork,
          ),
          if (photo.isHidden)
            ColoredBox(
              color: context.palette.surface.withValues(alpha: 0.72),
              child: Center(
                child: Icon(
                  Icons.visibility_off_outlined,
                  color: context.palette.inkMuted,
                ),
              ),
            ),
          Align(
            alignment: Alignment.topRight,
            child: IconButton(
              style: IconButton.styleFrom(
                backgroundColor: context.palette.surface,
                foregroundColor: context.palette.error,
              ),
              icon: const Icon(Icons.delete_outline),
              tooltip: l10n.photoDelete,
              onPressed: onDelete,
            ),
          ),
        ],
      ),
    );
  }
}
