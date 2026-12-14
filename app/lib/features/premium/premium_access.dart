import 'package:flutter_riverpod/flutter_riverpod.dart';

/// True when the student has Premium right now (server-checked, kept for offline use).
/// Phase 4 replaces this with the signed status from the server.
final premiumActiveProvider = Provider<bool>((ref) => false);
