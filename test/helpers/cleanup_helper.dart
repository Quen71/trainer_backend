import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Helper class for cleaning up test data after each test.
///
/// Removes all data created by a user to avoid interference between tests.
class CleanupHelper {
  CleanupHelper._();

  /// Cleans up all data for a specific user.
  ///
  /// Deletes in order:
  /// 1. Session logs (they outlive their programs, so are deleted on their own)
  /// 2. Programs (cascades to sessions and planned exercises)
  /// 3. Versions of the Objectif de la semaine, with their placed sessions
  /// 4. Jokers
  /// 5. Subscription limit monitoring events
  ///
  /// - [supabase]: Supabase client instance
  /// - [userId]: UUID of the user to clean up
  static Future<void> cleanupUserData(
    SupabaseClient supabase,
    String userId,
  ) async {
    try {
      // Session logs outlive their programs (ON DELETE SET NULL): delete them
      // all, including those whose session is already gone.
      await supabase.from('session_logs').delete().eq('user_id', userId);

      // Delete programs (cascades to sessions and exercises)
      await supabase.from('programs').delete().eq('user_id', userId);

      // The Objectif de la semaine outlives its sessions.
      await supabase
          .from('weekly_goal_versions')
          .delete()
          .eq('user_id', userId);

      await supabase.from('jokers').delete().eq('user_id', userId);

      // Delete monitoring events
      await supabase
          .from('subscription_limit_events')
          .delete()
          .eq('user_id', userId);
    } catch (e) {
      // Ignore cleanup errors (may be called even if no data exists).
      debugPrint('Warning: Cleanup error for user $userId: $e');
    }
  }

  /// Cleans up user data and signs out.
  ///
  /// Convenience method that combines cleanup and signOut.
  static Future<void> cleanupAndSignOut(
    SupabaseClient supabase,
    String userId,
  ) async {
    await cleanupUserData(supabase, userId);
    await supabase.auth.signOut();
  }
}
