import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kaammitra_mobile/core/utils/geo.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/person_name.dart';
import 'package:kaammitra_mobile/features/customer_profile/data/models/address_model.dart';
import 'package:kaammitra_mobile/features/customer_profile/domain/entities/address.dart';

import '../../helpers/fakes.dart';

void main() {
  test('a deleted slot is used again, and a sixth address has none', () {
    expect(freeAddressSlot(<Address>[]), '1');
    expect(freeAddressSlot(<Address>[testAddress('1'), testAddress('3')]), '2');
    expect(freeAddressSlot(Address.slots.map(testAddress).toList()), isNull);
  });

  test('there is a main address whenever an address exists', () {
    final List<Address> addresses = <Address>[
      testAddress('2'),
      testAddress('4'),
    ];
    expect(mainAddress(addresses, '4')?.id, '4');
    expect(mainAddress(addresses, '1')?.id, '2');
    expect(mainAddress(addresses, null)?.id, '2');
    expect(mainAddress(<Address>[], '1'), isNull);
  });

  test('wrong fields are named', () {
    Set<AddressField> check({
      String line1 = 'House 12',
      String landmark = '',
      String? areaId = 'padrauna',
      String pincode = '274304',
    }) => addressProblems(
      line1: line1,
      landmark: landmark,
      areaId: areaId,
      pincode: pincode,
    );
    expect(check(), isEmpty);
    expect(check(line1: '  a '), <AddressField>{AddressField.line1});
    expect(check(landmark: 'x' * 81), <AddressField>{AddressField.landmark});
    expect(check(areaId: null), <AddressField>{AddressField.area});
    for (final String wrong in <String>['', '27430', '074304', '2743041']) {
      expect(check(pincode: wrong), <AddressField>{
        AddressField.pincode,
      }, reason: wrong);
    }
  });

  test('an address survives saving and loading', () {
    const Address address = Address(
      id: '1',
      label: AddressLabel.work,
      line1: 'Shop 4',
      landmark: 'Near the tank',
      areaId: 'up_kushinagar_padrauna_padrauna_town',
      pincode: '274304',
      position: GeoPosition(26.9, 83.97),
    );
    final Map<String, Object?> data = AddressModel.toMap(address);
    expect(data['geo'], isA<GeoPoint>());
    expect(AddressModel.fromMap('1', data), address);
  });

  test('the saved fields are exactly those that the rules accept', () {
    final String rules = File(
      '../../firebase/firestore.rules',
    ).readAsStringSync();
    final Match list = RegExp(
      r'function isAddress[\s\S]*?hasOnly\(\[([^\]]*)\]\)',
    ).firstMatch(rules)!;
    final Set<String> allowed = RegExp(
      r"'(\w+)'",
    ).allMatches(list[1]!).map((Match match) => match[1]!).toSet();
    expect(<String>{
      ...AddressModel.toMap(testAddress('1')).keys,
      'updatedAt',
    }, allowed);
  });

  test('names have letters of any script and no phone numbers', () {
    for (final String name in <String>['Anita', 'अनीता गुप्ता', "D'Souza"]) {
      expect(isPersonName(name), isTrue, reason: name);
    }
    for (final String name in <String>['A', 'Call 98000', 'a.com/x', '']) {
      expect(isPersonName(name), isFalse, reason: name);
    }
  });
}
