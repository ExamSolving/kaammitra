import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kaammitra_mobile/core/localization/former_user.dart';
import 'package:kaammitra_mobile/features/support/data/models/support_models.dart';
import 'package:kaammitra_mobile/features/support/domain/entities/report.dart';
import 'package:kaammitra_mobile/features/support/domain/entities/support_ticket.dart';
import 'package:kaammitra_mobile/features/support/presentation/widgets/request_ids.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations_en.dart';

Map<String, Object?> _contract(String path) =>
    jsonDecode(File('../../packages/contracts/$path').readAsStringSync())
        as Map<String, Object?>;
Object? _payload(String name) =>
    _contract('samples/${name}_request.json')['payload'];

void main() {
  test('the rules are the same as in the backend', () {
    final Map<String, Object?> report = _contract('report_rules.json');
    expect(report['maxDetails'], ReportDraft.maxDetails);
    expect(report['minDetailsForOther'], ReportDraft.minDetailsForOther);
    expect(report['reasons'], <String, Object?>{
      for (final ReportTarget target in ReportTarget.values)
        target.name: <String>[
          for (final ReportReason reason in target.reasons) reason.code,
        ],
    });
    final Map<String, Object?> support = _contract('support_rules.json');
    expect(support['categories'], <String>[
      for (final SupportCategory item in SupportCategory.values) item.code,
    ]);
    expect(support['minText'], SupportRules.minText);
    expect(support['maxText'], SupportRules.maxText);
    expect(support['maxOpen'], SupportRules.maxOpen);
    expect(support['daysToAnswer'], SupportRules.daysToAnswer);
  });

  test('requests look exactly like the agreed samples', () {
    expect(
      SupportModels.report(
        const ReportDraft(
          target: ReportTarget.job,
          targetId: 'e_sample',
          reason: ReportReason.noShow,
          details: ' Accepted the job but did not come. ',
          photoIds: <String>['3f1c6a52-8a0e-4d0b-9f42-1b1f0c7d1e90'],
          alsoBlock: true,
        ),
      ),
      _payload('create_report'),
    );
    expect(
      SupportModels.question(
        SupportCategory.workerProfile,
        'My new photo does not appear.',
      ),
      _payload('create_support_ticket'),
    );
    expect(
      SupportModels.reply('t_sample', 'It still does not work.'),
      _payload('reply_support_ticket'),
    );
  });

  test('reads a planned deletion only', () {
    final Map<String, Object?> data = <String, Object?>{
      'status': 'pending',
      'scheduledFor': Timestamp.fromDate(DateTime(2027, 1, 22)),
      'blockedReason': 'open_jobs',
    };
    expect(SupportModels.deletion(data)?.waitsForJobs, isTrue);
    // The person is not told about a report.
    expect(
      SupportModels.deletion(<String, Object?>{
        ...data,
        'blockedReason': 'open_report',
      })?.waitsForJobs,
      isFalse,
    );
    expect(SupportModels.deletion(null), isNull);
    expect(
      SupportModels.deletion(<String, Object?>{...data, 'status': 'cancelled'}),
      isNull,
    );
  });

  test('leaves out a question in a state that it does not know', () {
    final Map<String, Object?> data = <String, Object?>{
      'number': 'KM-1001',
      'category': 'from_the_future',
      'status': 'waiting_user',
      'createdAt': Timestamp.now(),
    };
    expect(SupportModels.ticket('t', data)?.category, SupportCategory.other);
    expect(
      SupportModels.ticket('t', <String, Object?>{...data, 'status': 'new'}),
      isNull,
    );
  });

  test('the same words keep their request ID', () {
    final RequestIds ids = RequestIds();
    final String first = ids.forContent('a');
    expect(ids.forContent('a'), first);
    expect(ids.forContent('b'), isNot(first));
  });

  test('a deleted person has a name for the reader', () {
    final AppLocalizationsEn l10n = AppLocalizationsEn();
    expect(nameOrFormer(l10n, ''), 'Former user');
    expect(nameOrFormer(l10n, 'Anita'), 'Anita');
  });
}
