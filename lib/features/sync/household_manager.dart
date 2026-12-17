import 'dart:math';

/// Helper utilities for household invite codes and sharing links.
class HouseholdManager {
  static const _chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';

  /// Generates a random 6-character uppercase alphanumeric invite code.
  static String generateInviteCode() {
    final rand = Random.secure();
    return List.generate(6, (_) => _chars[rand.nextInt(_chars.length)]).join();
  }

  /// Formats the universal Android App Link for household invitations.
  static String formatInviteLink(String code) {
    return 'https://castironapp.vercel.app/join?code=$code';
  }
}
