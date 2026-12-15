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
import 'household_service.dart';
import 'invite_link.dart';
import 'sync_config.dart';
import 'sync_onboarding_screen.dart';

class HouseholdScreen extends ConsumerStatefulWidget {
  const HouseholdScreen({super.key});

  @override
  ConsumerState<HouseholdScreen> createState() => _HouseholdScreenState();
}

class _HouseholdScreenState extends ConsumerState<HouseholdScreen> {
  String? _inviteCode;
  String? _inviteLink;
  bool _isSyncing = false;
  bool _isGeneratingCode = false;
  bool _isJoining = false;
  String? _joinError;
  final TextEditingController _joinController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ref.read(authUserProvider) != null) {
        _generateCode();
      }
    });
  }

  @override
  void dispose() {
    _joinController.dispose();
    super.dispose();
  }

  String _syncBaseUrl() {
    final url = ref.read(syncConfigProvider);
    return url.endsWith('/api/sync')
        ? url.substring(0, url.length - '/api/sync'.length)
        : url;
  }

  /// Asks the server for a fresh invite code for the current household.
  /// Falls back to the sign-in screen when signed out.
  Future<void> _generateCode() async {
    if (_isGeneratingCode) return;
    if (ref.read(authUserProvider) == null) {
      Navigator.of(context)
          .push(MaterialPageRoute(builder: (context) => const AuthScreen()));
      return;
    }
    setState(() => _isGeneratingCode = true);
    PlatedHaptics.checkboxToggle();
    final messenger = ScaffoldMessenger.of(context);
    try {
      final token = await ref.read(authUserProvider.notifier).accessToken();
      final invite = await ref
          .read(householdServiceProvider)
          .createInvite(
            accessToken: token,
            householdId: ref.read(currentHouseholdIdProvider),
            syncBaseUrl: _syncBaseUrl(),
          );
      if (!mounted) return;
      setState(() {
        _inviteCode = invite.code;
        _inviteLink = invite.joinUrl.isNotEmpty
            ? invite.joinUrl
            : HouseholdManager.formatInviteLink(invite.code);
      });
    } on AuthException catch (e) {
      await ref.read(authUserProvider.notifier).signOut();
      if (mounted) messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } on HouseholdException catch (e) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              e.message.contains('Not a member')
                  ? 'You are not a member of this household yet. '
                        'Enter an invite code in the Join section below '
                        'to join.'
                  : 'Could not create an invite code: ${e.message}',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text('Could not create an invite code: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isGeneratingCode = false);
    }
  }

  /// Redeems the typed invite code, switches to the joined household,
  /// and runs a full sync (lastSyncAt reset to 0).
  Future<void> _joinHousehold() async {
    if (_isJoining) return;
    final code = _joinController.text.trim().toUpperCase();
    if (!RegExp(r'^[A-Z0-9]{6}$').hasMatch(code)) {
      setState(() => _joinError = 'Enter the 6-character invite code.');
      return;
    }
    if (ref.read(authUserProvider) == null) {
      Navigator.of(context)
          .push(MaterialPageRoute(builder: (context) => const AuthScreen()));
      return;
    }
    setState(() {
      _isJoining = true;
      _joinError = null;
    });
    PlatedHaptics.checkboxToggle();
    final messenger = ScaffoldMessenger.of(context);
    try {
      final token = await ref.read(authUserProvider.notifier).accessToken();
      final householdId = await ref
          .read(householdServiceProvider)
          .joinHousehold(
            accessToken: token,
            code: code,
            syncBaseUrl: _syncBaseUrl(),
          );
      await ref
          .read(currentHouseholdIdProvider.notifier)
          .setHouseholdId(householdId);
      ref.read(pendingInviteCodeProvider.notifier).clear();
      _joinController.clear();
      messenger.showSnackBar(
        const SnackBar(content: Text('Joined household. Syncing recipes…')),
      );
      try {
        final syncService = ref.read(syncServiceProvider);
        syncService.setLastSyncAt(0);
        await syncService.performSync(
          householdId: householdId,
          authToken: token,
          customApiUrl: ref.read(syncConfigProvider),
        );
        if (mounted) {
          messenger.showSnackBar(
            const SnackBar(content: Text('Household joined and synced!')),
          );
        }
      } catch (e) {
        if (mounted) {
          messenger.showSnackBar(
            SnackBar(
              content: Text('Joined household, but initial sync failed: $e'),
            ),
          );
        }
      }
    } on AuthException catch (e) {
      await ref.read(authUserProvider.notifier).signOut();
      if (mounted) setState(() => _joinError = e.message);
    } on HouseholdException catch (e) {
      if (mounted) setState(() => _joinError = e.message);
    } catch (e) {
      if (mounted) {
        setState(() => _joinError = 'Could not join household: $e');
      }
    } finally {
      if (mounted) setState(() => _isJoining = false);
    }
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
    final code = _inviteCode;
    final link =
        _inviteLink ??
        (code == null ? null : HouseholdManager.formatInviteLink(code));
    if (link == null) {
      _generateCode();
      return;
    }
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
    // Once sign-in completes (e.g. returning from AuthScreen), mint a code.
    ref.listen<AuthUser?>(authUserProvider, (previous, next) {
      if (next != null && _inviteCode == null && !_isGeneratingCode) {
        _generateCode();
      }
    });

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
                        _inviteCode ??
                            (authUser == null
                                ? 'Sign in needed'
                                : 'Tap refresh to create a code'),
                        style: theme.textTheme.headlineMedium?.copyWith(
                          letterSpacing: _inviteCode == null ? 0 : 4,
                          fontSize: _inviteCode == null ? 18 : null,
                          fontWeight: FontWeight.bold,
                          color: scheme.primary,
                        ),
                      ),
                      const SizedBox(width: 16),
                      IconButton.filledTonal(
                        onPressed: _isGeneratingCode ? null : _generateCode,
                        icon: _isGeneratingCode
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.refresh),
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

          // Join Household Section
          Text(
            'JOIN A HOUSEHOLD',
            style: theme.textTheme.labelLarge?.copyWith(
              color: scheme.onSurfaceVariant,
              letterSpacing: 1.2,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _joinController,
            decoration: InputDecoration(
              labelText: 'Invite code',
              hintText: 'ABC123',
              prefixIcon: const Icon(Icons.vpn_key_outlined),
              filled: true,
              fillColor: scheme.surfaceContainerLowest,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            textCapitalization: TextCapitalization.characters,
            onSubmitted: (_) => _joinHousehold(),
          ),
          if (_joinError != null) ...[
            const SizedBox(height: 8),
            Text(
              _joinError!,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.error,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _isJoining ? null : _joinHousehold,
              icon: _isJoining
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.group_add_outlined),
              label: const Text('Join Household'),
              style: OutlinedButton.styleFrom(
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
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
              onTap: () => _joinController.text = pendingInviteCode,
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
