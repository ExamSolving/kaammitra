import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/feedback.dart';
import 'package:kaammitra_mobile/core/design/widgets/form_texts.dart';
import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/core/firebase/backend_client.dart';
import 'package:kaammitra_mobile/core/services/photo_picker.dart';
import 'package:kaammitra_mobile/features/jobs/application/job_providers.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/enquiry_draft.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// A picture of the problem. It is sent at once, while the customer goes on
/// filling in the form.
class EnquiryPhoto {
  EnquiryPhoto(this.image);

  final Uint8List image;

  /// The same for every attempt, so the backend saves the picture only once.
  final String requestId = newRequestId();

  /// Null until it has arrived.
  String? id;
  Object? failure;

  bool get isSending => id == null && failure == null;
}

class EnquiryPhotos extends ConsumerStatefulWidget {
  const EnquiryPhotos({
    required this.photos,
    required this.onChanged,
    this.note,
    super.key,
  });

  /// Belongs to the form and is changed here.
  final List<EnquiryPhoto> photos;
  final VoidCallback onChanged;

  /// Why a photo helps, when it is not about a repair.
  final String? note;

  @override
  ConsumerState<EnquiryPhotos> createState() => _EnquiryPhotosState();
}

class _EnquiryPhotosState extends ConsumerState<EnquiryPhotos> {
  static const String _purpose = 'enquiry';

  Object? _failure;

  @override
  void initState() {
    super.initState();
    unawaited(_recover());
  }

  /// See [PhotoPicker.recover].
  Future<void> _recover() async {
    try {
      final Uint8List? image = await ref
          .read(photoPickerProvider)
          .recover(purpose: _purpose);
      if (image != null && mounted) {
        await _add(image);
      }
    } on Object {
      // The customer sees that the photo is missing and takes it again.
    }
  }

  Future<void> _pick() async {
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
          .pick(source, purpose: _purpose);
      if (image != null && mounted) {
        await _add(image);
      }
    } on Object catch (error) {
      if (mounted) {
        setState(() => _failure = error);
      }
    }
  }

  Future<void> _add(Uint8List image) {
    final EnquiryPhoto photo = EnquiryPhoto(image);
    widget.photos.add(photo);
    return _send(photo);
  }

  Future<void> _send(EnquiryPhoto photo) async {
    photo.failure = null;
    widget.onChanged();
    try {
      photo.id = await ref
          .read(jobRepositoryProvider)
          .savePhoto(photo.image, requestId: photo.requestId);
    } on Object catch (error) {
      photo.failure = error;
    }
    if (mounted) {
      widget.onChanged();
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final Object? failure = _failure;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SectionLabel(
          l10n.enquiryPhotos(EnquiryRules.maxPhotos),
          note: widget.note ?? l10n.enquiryPhotosNote,
        ),
        for (final EnquiryPhoto photo in widget.photos)
          _PhotoRow(
            key: ObjectKey(photo),
            photo: photo,
            onRetry: () => unawaited(_send(photo)),
            onRemove: () {
              widget.photos.remove(photo);
              widget.onChanged();
            },
          ),
        if (widget.photos.length < EnquiryRules.maxPhotos)
          AppButton(
            label: l10n.photoSourceTitle,
            kind: AppButtonKind.secondary,
            icon: Icons.add_a_photo_outlined,
            onPressed: () => unawaited(_pick()),
          ),
        if (failure != null) FieldError(failureMessage(l10n, failure)),
      ],
    );
  }
}

class _PhotoRow extends StatelessWidget {
  const _PhotoRow({
    required this.photo,
    required this.onRetry,
    required this.onRemove,
    super.key,
  });

  final EnquiryPhoto photo;
  final VoidCallback onRetry;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final Object? failure = photo.failure;
    // Trying the same unusable picture again cannot help.
    final bool isUnusable = failure is InvalidInputFailure;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        children: <Widget>[
          PhotoPreview(photo: photo),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: failure != null
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      FieldError(
                        isUnusable
                            ? l10n.photoUnusable
                            : failureMessage(l10n, failure),
                      ),
                      if (!isUnusable)
                        AppButton(
                          label: l10n.actionRetry,
                          kind: AppButtonKind.text,
                          isExpanded: false,
                          onPressed: onRetry,
                        ),
                    ],
                  )
                : photo.isSending
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(l10n.photoSending),
                      const SizedBox(height: AppSpacing.xs),
                      const LinearProgressIndicator(),
                    ],
                  )
                : Align(
                    alignment: Alignment.centerLeft,
                    child: Icon(
                      Icons.check_circle,
                      color: context.palette.success,
                    ),
                  ),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline),
            tooltip: l10n.photoDelete,
            onPressed: onRemove,
          ),
        ],
      ),
    );
  }
}

class PhotoPreview extends StatelessWidget {
  const PhotoPreview({required this.photo, super.key});

  final EnquiryPhoto photo;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(AppRadius.input),
    child: Image.memory(
      photo.image,
      width: 64,
      height: 64,
      fit: BoxFit.cover,
      semanticLabel: AppLocalizations.of(context).enquiryPhoto,
      errorBuilder: (BuildContext context, Object error, StackTrace? stack) =>
          const SizedBox.square(dimension: 64),
    ),
  );
}
