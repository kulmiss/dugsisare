import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/content/content_repository.dart';
import '../../core/external/external_actions.dart';
import '../../core/storage/prefs.dart';

/// Asks for a Play Store rating once, after the student has finished 3 quizzes.
/// Google decides if the prompt really shows; we only ask one time.
class RatingPrompt {
  RatingPrompt(this.ref);
  final Ref ref;

  static const _countKey = 'rating_quiz_count';
  static const _askedKey = 'rating_asked';
  static const askAfter = 3;

  Future<void> quizFinished() async {
    if (!ref.read(featuresProvider).ratingPrompt) return;
    final prefs = ref.read(sharedPreferencesProvider);
    if (prefs.getBool(_askedKey) ?? false) return;
    final n = (prefs.getInt(_countKey) ?? 0) + 1;
    await prefs.setInt(_countKey, n);
    if (n >= askAfter) {
      await prefs.setBool(_askedKey, true);
      await ref.read(externalActionsProvider).requestReview();
    }
  }
}

final ratingPromptProvider = Provider(RatingPrompt.new);
