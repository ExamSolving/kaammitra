import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/features/reviews/domain/entities/review.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';

String tagText(AppLocalizations l10n, ReviewTag tag) => switch (tag) {
  ReviewTag.onTime => l10n.tagOnTime,
  ReviewTag.goodWork => l10n.tagGoodWork,
  ReviewTag.fairPrice => l10n.tagFairPrice,
  ReviewTag.friendly => l10n.tagFriendly,
  ReviewTag.late => l10n.tagLate,
  ReviewTag.poorWork => l10n.tagPoorWork,
  ReviewTag.highPrice => l10n.tagHighPrice,
  ReviewTag.unfriendly => l10n.tagUnfriendly,
};

/// What each number of stars means.
String starsText(AppLocalizations l10n, int stars) => switch (stars) {
  1 => l10n.stars1,
  2 => l10n.stars2,
  3 => l10n.stars3,
  4 => l10n.stars4,
  _ => l10n.stars5,
};

String removeText(AppLocalizations l10n, RemoveReason? reason) =>
    switch (reason) {
      RemoveReason.abusive => l10n.reviewRemovedAbusive,
      RemoveReason.privateDetails => l10n.reviewRemovedPrivate,
      RemoveReason.notGenuine => l10n.reviewRemovedNotGenuine,
      RemoveReason.notAboutWork => l10n.reviewRemovedNotAbout,
      RemoveReason.other || null => l10n.reviewRemovedOther,
    };

String reviewFailureMessage(AppLocalizations l10n, Object error) =>
    switch (error) {
      ConflictFailure() || DataFailure() => l10n.reviewTooLate,
      InvalidInputFailure() => l10n.reviewWordsRefused,
      _ => failureMessage(l10n, error),
    };
