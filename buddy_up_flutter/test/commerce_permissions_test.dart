import 'package:buddy_up_flutter/features/marketplace/utils/commerce_permissions.dart';
import 'package:flutter_test/flutter_test.dart';

/// The client-side mirror of the backend's publishing gates.
///
/// The matrix in `backend/apps/marketplace/creator_gates.py` is re-derived here,
/// because a client that offers a button the server refuses is a worse bug than
/// one that hides a button the server would have accepted. These tests exist so
/// the two stay in step: if the backend widens or narrows a rule, the row that
/// changes should fail here first.
void main() {
  CommercePermissions profile({
    String role = 'user',
    String verificationStatus = 'none',
    Set<String> gyms = const {},
    Set<String> verifiedGyms = const {},
    Set<String> staffedGyms = const {},
    List<MyShopRole> shops = const [],
    bool approvedOrganiser = false,
  }) {
    return CommercePermissions(
      role: role,
      verificationStatus: verificationStatus,
      ownedGymHandles: gyms,
      verifiedGymHandles: verifiedGyms,
      gymsWithPractitioner: staffedGyms,
      myShops: shops,
      hasApprovedOrganiserApplication: approvedOrganiser,
    );
  }

  group('meal plans', () {
    test('a verified practitioner may', () {
      expect(
          profile(role: 'practitioner', verificationStatus: 'practitioner')
              .canCreateMealPlan,
          isTrue);
    });

    test('a verified trainer may not', () {
      // Nutrition authority belongs to practitioners; a trainer certificate is
      // a different credential.
      expect(profile(role: 'trainer', verificationStatus: 'trainer').canCreateMealPlan,
          isFalse);
    });

    test('a gym owner with a staffed verified gym may, and needs no shop', () {
      final owner = profile(
        gyms: {'iron-foundry'},
        verifiedGyms: {'iron-foundry'},
        staffedGyms: {'iron-foundry'},
      );
      expect(owner.canCreateMealPlan, isTrue);
      expect(owner.publishesUnderAShop, isFalse,
          reason: 'running a gym is not the same as owning a shop');
      expect(owner.mealPlanGymCta, isNull);
    });

    test('a verified gym with no practitioner is told to invite one', () {
      final owner = profile(gyms: {'iron-foundry'}, verifiedGyms: {'iron-foundry'});
      expect(owner.canCreateMealPlan, isFalse);
      expect(owner.mealPlanGymCta, 'Invite a practitioner');
    });

    test('an unverified gym is told to verify first', () {
      final owner = profile(gyms: {'iron-foundry'});
      expect(owner.canCreateMealPlan, isFalse);
      expect(owner.mealPlanGymCta, 'Verify your gym');
    });

    test('a plain gym member may not', () {
      expect(kGymOwnerMembershipRoles, isNot(contains('member')));
      final member = profile();
      expect(member.runsAGym, isFalse);
      expect(member.canCreateMealPlan, isFalse);
    });

    test('an unverified practitioner may not', () {
      // `role` was client-declared at registration, so a role with no matching
      // verification status is an unproven claim.
      for (final status in ['none', 'email', 'id', 'shop', 'gym', 'trainer']) {
        expect(
            profile(role: 'practitioner', verificationStatus: status)
                .canCreateMealPlan,
            isFalse,
            reason: 'verification_status=$status does not certify practitioner');
      }
    });

    test('a plain user may not', () {
      expect(profile().canCreateMealPlan, isFalse);
      expect(CommercePermissions.none.canCreateMealPlan, isFalse);
    });

    test('a verified distributor alone does not grant meal-plan authority', () {
      expect(
          profile(role: 'distributor', verificationStatus: 'distributor')
              .canCreateMealPlan,
          isFalse);
    });
  });

  group('programmes', () {
    test('verified professionals may', () {
      for (final role in kProgrammeRoles) {
        expect(profile(role: role, verificationStatus: role).canCreateProgramme,
            isTrue,
            reason: role);
      }
    });

    test('an unverified professional may not', () {
      expect(profile(role: 'trainer').canCreateProgramme, isFalse);
    });

    test('a verified gym owner may', () {
      expect(
          profile(gyms: {'iron-foundry'}, verifiedGyms: {'iron-foundry'})
              .canCreateProgramme,
          isTrue);
    });

    test('an unverified gym owner may not', () {
      expect(profile(gyms: {'iron-foundry'}).canCreateProgramme, isFalse);
    });

    test('a plain user may not', () {
      expect(profile().canCreateProgramme, isFalse);
    });
  });

  group('products', () {
    test('a shop owner may', () {
      final owner = profile(shops: const [MyShopRole(handle: 'iron-goods', role: 'owner')]);
      expect(owner.canCreateProduct, isTrue);
    });

    test('a shop manager may', () {
      final manager =
          profile(shops: const [MyShopRole(handle: 'iron-goods', role: 'manager')]);
      expect(manager.canCreateProduct, isTrue);
    });

    test('shop staff may not', () {
      final staff = profile(shops: const [MyShopRole(handle: 'iron-goods', role: 'staff')]);
      expect(staff.publishesUnderAShop, isFalse);
      expect(staff.canCreateProduct, isFalse);
    });

    test('a verified distributor without a shop may not', () {
      expect(
          profile(role: 'distributor', verificationStatus: 'distributor')
              .canCreateProduct,
          isFalse);
    });

    test('a plain user may not', () {
      expect(profile().canCreateProduct, isFalse);
    });

    test('an unrecognised shop membership is not a publisher', () {
      final odd = profile(shops: const [MyShopRole(handle: 'iron-goods', role: 'viewer')]);
      expect(odd.canCreateProduct, isFalse);
    });
  });

  group('events', () {
    test('an approved organiser may', () {
      expect(profile(approvedOrganiser: true).canCreateEvent, isTrue);
    });

    test('a shop owner without an organiser application may not', () {
      final owner = profile(shops: const [MyShopRole(handle: 'iron-goods', role: 'owner')]);
      expect(owner.canCreateEvent, isFalse);
    });

    test('a plain user may not', () {
      expect(profile().canCreateEvent, isFalse);
    });
  });

  group('unknown signals close the gate, never open it', () {
    test('a role this build has never heard of is not verified', () {
      expect(isVerifiedRole('nutritionist', 'nutritionist'), isFalse);
      expect(
          profile(role: 'nutritionist', verificationStatus: 'nutritionist')
              .canCreateMealPlan,
          isFalse);
    });

    test('a blank role is not a verified role', () {
      expect(isVerifiedRole('', ''), isFalse);
      expect(isVerifiedRole(null, null), isFalse);
      expect(isVerifiedRole('trainer', ''), isFalse);
    });

    test('whitespace is trimmed rather than compared literally', () {
      expect(isVerifiedRole(' trainer ', ' trainer '), isTrue);
    });

    test('an empty gym-handle set is not a gym', () {
      expect(profile(gyms: {'', '  '}).runsAGym, isFalse);
    });
  });

  group('parsing shops/my/', () {
    Map<String, dynamic> shop(String handle, String role) =>
        {'id': 's-$handle', 'handle': handle, 'my_role': role};

    test('every membership comes back, staff included', () {
      final roles = parseMyShopRoles({
        'data': [shop('iron-goods', 'owner'), shop('rival', 'staff')],
      });
      expect(roles.map((r) => r.role), ['owner', 'staff']);
    });

    test('a row with no my_role is dropped, never defaulted to owner', () {
      final roles = parseMyShopRoles({
        'data': [
          {'id': 's1', 'handle': 'iron-goods'},
          shop('rival', 'manager'),
        ],
      });
      expect(roles.map((r) => r.handle), ['rival']);
    });

    test('a bare array body is accepted as well as the envelope', () {
      expect(parseMyShopRoles([shop('iron-goods', 'owner')]), hasLength(1));
    });

    test('a missing, null or non-list body yields nothing', () {
      for (final body in [null, {}, {'data': null}, {'data': 'nope'}, 7]) {
        expect(parseMyShopRoles(body), isEmpty, reason: 'body=$body');
      }
    });

    test('a role of whitespace is treated as absent', () {
      expect(parseMyShopRoles({'data': [shop('iron-goods', '   ')]}), isEmpty);
    });
  });
}
