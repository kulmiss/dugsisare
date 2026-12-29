import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/settings/synced_choice.dart';
import '../auth/auth_models.dart';

/// The id of the grade the student picked, or null before they pick.
class GradeChoiceController extends SyncedChoice<int> {
  @override
  String get key => 'grade_id';
  @override
  String get unsentKey => 'grade_unsent';
  @override
  String get path => '/me/grade';
  @override
  int? ofUser(AppUser user) => user.gradeId;
}

final gradeChoiceProvider = NotifierProvider<GradeChoiceController, int?>(
  GradeChoiceController.new,
);
