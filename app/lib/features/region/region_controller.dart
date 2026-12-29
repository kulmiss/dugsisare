import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/settings/synced_choice.dart';
import '../auth/auth_models.dart';

/// Somalia's 18 regions, A to Z, then "Outside Somalia". In the app itself, so the
/// question also works offline. The keys are the same as in backend/app/Support/Regions.php.
const regions = <String, String>{
  'awdal': 'Awdal',
  'bakool': 'Bakool',
  'banaadir': 'Banaadir',
  'bari': 'Bari',
  'bay': 'Bay',
  'galguduud': 'Galguduud',
  'gedo': 'Gedo',
  'hiiraan': 'Hiiraan',
  'lower_juba': 'Lower Juba',
  'lower_shabelle': 'Lower Shabelle',
  'middle_juba': 'Middle Juba',
  'middle_shabelle': 'Middle Shabelle',
  'mudug': 'Mudug',
  'nugaal': 'Nugaal',
  'sanaag': 'Sanaag',
  'sool': 'Sool',
  'togdheer': 'Togdheer',
  'woqooyi_galbeed': 'Woqooyi Galbeed',
  'outside_somalia': 'Outside Somalia',
};

/// The key of the region the student is from, or null before they pick.
class RegionChoiceController extends SyncedChoice<String> {
  @override
  String get key => 'region';
  @override
  String get unsentKey => 'region_unsent';
  @override
  String get path => '/me/region';
  @override
  bool get forgetAtSignOut => true;
  @override
  String? ofUser(AppUser user) => user.region;
}

final regionChoiceProvider = NotifierProvider<RegionChoiceController, String?>(
  RegionChoiceController.new,
);
