/// Authentication boundary for the Resource Manager.
///
/// IMPORTANT: Do not implement fake admin access. Real authentication must be
/// connected to the verified Supabase Edge Function flow after the staging
/// ADMIN_PROFILE_ID configuration issue is resolved.
abstract class AuthRepository {
  Future<bool> isAuthenticated();
  Future<void> signOut();
  String get statusLabel;
}
