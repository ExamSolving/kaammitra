import 'package:kaammitra_mobile/features/legal/domain/entities/legal_notice.dart';

abstract interface class LegalRepository {
  Future<LegalNotice> getNotice(String id);
}
