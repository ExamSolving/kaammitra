import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:kaammitra_mobile/core/firebase/backend_error_mapper.dart';
import 'package:kaammitra_mobile/core/firebase/confirm_write.dart';
import 'package:kaammitra_mobile/core/utils/save_status.dart';
import 'package:kaammitra_mobile/features/customer_profile/data/models/address_model.dart';
import 'package:kaammitra_mobile/features/customer_profile/domain/entities/address.dart';
import 'package:kaammitra_mobile/features/customer_profile/domain/repositories/address_repository.dart';

class FirestoreAddressRepository implements AddressRepository {
  const FirestoreAddressRepository(this._firestore);

  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> _user(String uid) =>
      _firestore.doc('users/$uid');

  DocumentReference<Map<String, dynamic>> _address(String uid, String id) =>
      _user(uid).collection('addresses').doc(id);

  @override
  Stream<List<Address>> watch(String uid) => _user(uid)
      .collection('addresses')
      .snapshots()
      .map(
        (QuerySnapshot<Map<String, dynamic>> result) => <Address>[
          // Firestore sorts by ID, so the order never jumps.
          for (final QueryDocumentSnapshot<Map<String, dynamic>> document
              in result.docs)
            AddressModel.fromMap(document.id, document.data()),
        ],
      )
      .handleError(
        (Object error) => throw error is FirebaseException
            ? mapBackendError(status: error.code)
            : error,
      );

  @override
  Future<SaveStatus> save(String uid, Address address, {required bool isMain}) {
    final WriteBatch batch = _firestore.batch()
      ..set(_address(uid, address.id), <String, Object?>{
        ...AddressModel.toMap(address),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    if (isMain) {
      _setMain(batch, uid, address.id);
    }
    return confirmWrite(batch.commit());
  }

  @override
  Future<SaveStatus> setMain(String uid, String addressId) {
    final WriteBatch batch = _firestore.batch();
    _setMain(batch, uid, addressId);
    return confirmWrite(batch.commit());
  }

  @override
  Future<SaveStatus> delete(
    String uid,
    String addressId, {
    required String? nextMainId,
  }) {
    final WriteBatch batch = _firestore.batch()
      ..delete(_address(uid, addressId));
    _setMain(batch, uid, nextMainId);
    return confirmWrite(batch.commit());
  }

  void _setMain(WriteBatch batch, String uid, String? addressId) =>
      batch.update(_user(uid), <String, Object?>{
        'defaultAddressId': addressId,
        'updatedAt': FieldValue.serverTimestamp(),
      });
}
