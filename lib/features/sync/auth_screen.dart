// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../theme/app_motion.dart';
import 'auth_service.dart';
import 'google_auth.dart';

/// Email/password sign-in and sign-up for Neon Auth (Managed Better Auth).
class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _isSignUp = false;
  bool _isSubmitting = false;
  String? _socialProvider;
  String? _error;
  String? _info;

  bool get _busy => _isSubmitting || _socialProvider != null;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final name = _nameController.text.trim();

    String? validationError;
    if (_isSignUp && name.isEmpty) {
      validationError = 'Please enter your name.';
    } else if (!email.contains('@') || email.length < 5) {
      validationError = 'Please enter a valid email address.';
    } else if (password.length < 8) {
      validationError = 'Password must be at least 8 characters.';
    }
    if (validationError != null) {
      setState(() => _error = validationError);
      return;
    }

    setState(() {
      _isSubmitting = true;
      _error = null;
      _info = null;
    });
    CastironHaptics.checkboxToggle();
    try {
      final notifier = ref.read(authUserProvider.notifier);
      if (_isSignUp) {
        await notifier.signUp(name, email, password);
      } else {
        await notifier.signIn(email, password);
      }
      // Success closes this screen via the authUserProvider listener.
    } on AuthException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = 'Could not reach the sign-in server. $e');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _signInWithGoogle() async {
    setState(() {
      _socialProvider = 'google';
      _error = null;
      _info = null;
    });
    CastironHaptics.checkboxToggle();
    try {
      final idToken = await ref.read(googleIdTokenServiceProvider).getIdToken();
      await ref
          .read(authUserProvider.notifier)
          .signInWithIdToken('google', idToken);
      // Success closes this screen via the authUserProvider listener.
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = 'Google sign-in failed. $e');
    } finally {
      if (mounted) setState(() => _socialProvider = null);
    }
  }

  Future<void> _signInWithDiscord() async {
    setState(() {
      _socialProvider = 'discord';
      _error = null;
      _info = null;
    });
    CastironHaptics.checkboxToggle();
    try {
      final url = await ref
          .read(authUserProvider.notifier)
          .socialAuthorizationUrl('discord');
      final launched = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.inAppBrowserView,
      );
      if (!mounted) return;
      setState(() {
        _info = launched
            ? 'Complete Discord sign-in in the browser — you will '
                  'return to Castiron automatically.'
            : null;
        _error = launched ? null : 'Could not open the Discord sign-in page.';
      });
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = 'Discord sign-in failed. $e');
    } finally {
      if (mounted) setState(() => _socialProvider = null);
    }
  }

  Widget _socialButton({
    required String label,
    required String letter,
    required bool busy,
    required VoidCallback? onPressed,
  }) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(vertical: 12),
      ),
      icon: busy
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : CircleAvatar(
              radius: 10,
              child: Text(letter, style: const TextStyle(fontSize: 11)),
            ),
      label: Text(label),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Close automatically once any sign-in method (email, Google, or the
    // Discord deep-link callback) has populated the user.
    ref.listen<AuthUser?>(authUserProvider, (previous, next) {
      if (next != null && mounted) Navigator.of(context).pop();
    });

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    InputDecoration fieldDecoration(String label, IconData icon) {
      return InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        filled: true,
        fillColor: scheme.surfaceContainerLowest,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(_isSignUp ? 'Create Account' : 'Sign In')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _isSignUp ? 'Join Your Kitchen' : 'Welcome Back',
                    style: theme.textTheme.headlineLarge?.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Sign in with your Castiron account to sync recipes '
                    'across your family\'s devices.',
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 32),
                  if (_isSignUp) ...[
                    TextField(
                      controller: _nameController,
                      decoration: fieldDecoration('Name', Icons.person_outline),
                      textInputAction: TextInputAction.next,
                    ),
                    const SizedBox(height: 16),
                  ],
                  TextField(
                    controller: _emailController,
                    decoration: fieldDecoration('Email', Icons.mail_outline),
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _passwordController,
                    decoration: fieldDecoration('Password', Icons.lock_outline),
                    obscureText: true,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _submit(),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _busy ? null : _submit,
                      style: FilledButton.styleFrom(
                        shape: const StadiumBorder(),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: _isSubmitting
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(_isSignUp ? 'Create Account' : 'Sign In'),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      const Expanded(child: Divider()),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Text(
                          'or continue with',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      const Expanded(child: Divider()),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _socialButton(
                          label: 'Google',
                          letter: 'G',
                          busy: _socialProvider == 'google',
                          onPressed: _busy ? null : _signInWithGoogle,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _socialButton(
                          label: 'Discord',
                          letter: 'D',
                          busy: _socialProvider == 'discord',
                          onPressed: _busy ? null : _signInWithDiscord,
                        ),
                      ),
                    ],
                  ),
                  if (_info != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _info!,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Center(
                    child: TextButton(
                      onPressed: _busy
                          ? null
                          : () => setState(() {
                              _isSignUp = !_isSignUp;
                              _error = null;
                              _info = null;
                            }),
                      child: Text(
                        _isSignUp
                            ? 'Already have an account? Sign In'
                            : 'New here? Create an account',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
