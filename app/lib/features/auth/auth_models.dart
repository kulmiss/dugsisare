import 'package:flutter/widgets.dart' show StringCharacters;

class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    this.avatarUrl,
    this.gradeId,
    this.region,
  });
  final int id;
  final String name;
  final String email;
  final String? avatarUrl;

  /// The grade saved in the account at sign-in. Null: never picked.
  final int? gradeId;

  /// The region saved in the account at sign-in. Null: never picked.
  final String? region;

  String get firstName => name.trim().split(RegExp(r'\s+')).first;
  String get initials {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    // Whole characters: half of an emoji is not valid text and crashes the screen.
    final first = parts.first.characters.first;
    final last = parts.length > 1 ? parts.last.characters.first : '';
    return (first + last).toUpperCase();
  }

  factory AppUser.fromJson(Map<String, dynamic> j) => AppUser(
    id: j['id'] as int,
    name: j['name'] as String,
    email: j['email'] as String,
    avatarUrl: j['avatar_url'] as String?,
    gradeId: j['grade_id'] as int?,
    region: j['region'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'email': email,
    'avatar_url': avatarUrl,
    'grade_id': gradeId,
    'region': region,
  };
}
