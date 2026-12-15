// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database_provider.dart';
import '../../data/sync_service.dart';
import '../../theme/app_motion.dart';
import 'auth_screen.dart';
import 'auth_service.dart';
import 'household_manager.dart';
import 'invite_link.dart';
import 'sync_config.dart';
import 'sync_onboarding_screen.dart';

class HouseholdScreen extends ConsumerStatefulWidget {
  const HouseholdScreen({super.key});

  @override
  ConsumerState<HouseholdScreen> createState() => _HouseholdScreenState();
}

class _HouseholdScreenState extends ConsumerState<HouseholdScreen> {
  String _inviteCode = HouseholdManager.generateInviteCode();
  bool _isSyncing = false;

  void _generateCode() {
    setState(() {
      _inviteCode = HouseholdManager.generateInviteCode();
    });
    PlatedHaptics.checkboxToggle();
  }

  Future<void> _syncNow() async {
    if (ref.read(authUserProvider) == null) {
      Navigator.of(context)
          .push(MaterialPageRoute(builder: (context) => const AuthScreen()));
      return;
    }
    setState(() => _isSyncing = true);
    PlatedHaptics.checkboxToggle();
    final messenger = ScaffoldMessenger.of(context);
    try {
      final token = await ref.read(authUserProvider.notifier).accessToken();
      await ref
          .read(syncServiceProvider)
          .performSync(
            householdId: ref.read(currentHouseholdIdProvider),
            authToken: token,
            customApiUrl: ref.read(syncConfigProvider),
          );
      messenger.showSnackBar(const SnackBar(content: Text('Sync complete!')));
    } on AuthException catch (e) {
      await ref.read(authUserProvider.notifier).signOut();
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Sync failed: $e')));
    } finally {
      if (mounted) setState(() => _isSyncing = false);
    }
  }

  void _copyInviteLink() {
    final link = HouseholdManager.formatInviteLink(_inviteCode);
    Clipboard.setData(ClipboardData(text: link));
    PlatedHaptics.checkboxToggle();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Invite link copied to clipboard!'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final householdId = ref.watch(currentHouseholdIdProvider);
    final db = ref.watch(databaseProvider);
    final pendingOutboxStream = db.syncOutboxDao.watchPendingCount();
    final syncUrl = ref.watch(syncConfigProvider);
    final authUser = ref.watch(authUserProvider);
    final pendingInviteCode = ref.watch(pendingInviteCodeProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Family Household & Sync')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // Household Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: scheme.primaryContainer,
                      child: Icon(
                        Icons.home_outlined,
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'My Kitchen',
                            style: theme.textTheme.headlineSmall,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Household ID: ${householdId.substring(0, 8)}…',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                const Divider(),
                const SizedBox(height: 16),
                Text(
                  'INVITE FAMILY MEMBERS',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.secondary,
                    letterSpacing: 1.4,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        _inviteCode,
                        style: theme.textTheme.headlineMedium?.copyWith(
                          letterSpacing: 4,
                          fontWeight: FontWeight.bold,
                          color: scheme.primary,
                        ),
                      ),
                      const SizedBox(width: 16),
                      IconButton.filledTonal(
                        onPressed: _generateCode,
                        icon: const Icon(Icons.refresh),
                        tooltip: 'Generate new code',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _copyInviteLink,
                    icon: const Icon(Icons.link),
                    label: const Text('Copy Invite Link'),
                    style: FilledButton.styleFrom(shape: const StadiumBorder()),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Vercel Sync Domain Config Tile
          ListTile(
            leading: CircleAvatar(
              backgroundColor: scheme.tertiaryContainer,
              child: Icon(Icons.cloud_sync, color: scheme.onTertiaryContainer),
            ),
            title: const Text('Vercel Sync Endpoint'),
            subtitle: Text(syncUrl),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: scheme.outlineVariant),
            ),
            tileColor: scheme.surfaceContainerLowest,
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => const SyncOnboardingScreen(),
                ),
              );
            },
          ),

          const SizedBox(height: 24),

          // Plated Account Tile
          ListTile(
            leading: const Icon(Icons.person_outline),
            title: Text(authUser?.email ?? 'Not signed in'),
            subtitle: Text(
              authUser == null
                  ? 'Sign in to sync across devices'
                  : 'Plated account',
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            tileColor: scheme.surfaceContainerLowest,
            trailing: authUser == null
                ? const Icon(Icons.chevron_right)
                : IconButton(
                    icon: const Icon(Icons.logout),
                    tooltip: 'Sign out',
                    onPressed: () async {
                      await ref.read(authUserProvider.notifier).signOut();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Signed out.')),
                        );
                      }
                    },
                  ),
            onTap: authUser == null
                ? () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) => const AuthScreen(),
                      ),
                    );
                  }
                : null,
          ),

          if (pendingInviteCode != null) ...[
            const SizedBox(height: 24),
            ListTile(
              leading: const Icon(Icons.vpn_key_outlined),
              title: Text('Invite code ready: $pendingInviteCode'),
              subtitle: const Text(
                'Received from an invite link and copied to your clipboard',
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              tileColor: scheme.surfaceContainerLowest,
              trailing: IconButton(
                icon: const Icon(Icons.close),
                tooltip: 'Dismiss',
                onPressed: () =>
                    ref.read(pendingInviteCodeProvider.notifier).clear(),
              ),
            ),
          ],

          const SizedBox(height: 24),

          // Sync Status Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Cloud Sync Status',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                StreamBuilder<int>(
                  stream: pendingOutboxStream,
                  builder: (context, snapshot) {
                    final pendingCount = snapshot.data ?? 0;
                    return Row(
                      children: [
                        Icon(
                          pendingCount > 0
                              ? Icons.sync
                              : Icons.cloud_done_outlined,
                          color: pendingCount > 0
                              ? scheme.tertiary
                              : Colors.green,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                pendingCount > 0
                                    ? '$pendingCount pending mutation${pendingCount == 1 ? '' : 's'} in outbox'
                                    : 'All changes synced to cloud',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Last synced: Just now',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        FilledButton.tonal(
                          onPressed: _isSyncing ? null : _syncNow,
                          child: _isSyncing
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Text('Sync Now'),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Members List
          Text('Household Members', style: theme.textTheme.titleLarge),
          const SizedBox(height: 12),
          ListTile(
            leading: const CircleAvatar(child: Text('JD')),
            title: const Text('John Doe (You)'),
            subtitle: const Text('Admin \u00b7 Joined today'),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: scheme.outlineVariant),
            ),
            tileColor: scheme.surfaceContainerLowest,
          ),
        ],
      ),
    );
  }
}
