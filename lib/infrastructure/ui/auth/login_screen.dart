import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/infrastructure/di/providers.dart';
import 'package:hexa/infrastructure/ui/widgets/hexa_app_bar.dart';
import 'package:hexa/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Material 3 Sign In screen allowing returning players (and administrators)
/// to authenticate with email or username and migrate local Guest progress
/// (`UC-013`, `RF-003`, `ADR-0012`).
final class LoginScreen extends ConsumerStatefulWidget {
  static const double _maxContentWidth = 480.0;

  /// Optional navigation callback invoked when the player taps "Create account".
  /// Wired to `RegisterScreen` in the registration flow.
  final VoidCallback? onCreateAccount;

  const LoginScreen({super.key, this.onCreateAccount});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

final class _LoginScreenState extends ConsumerState<LoginScreen> {
  final TextEditingController _identifierController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _didRedirect = false;

  @override
  void initState() {
    super.initState();
    // Handle already-active AuthSession cleanly without creating a duplicate
    // session (`UC-013 A1`).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _didRedirect) {
        return;
      }
      if (ref.read(authControllerProvider).isAuthenticated) {
        _didRedirect = true;
        Navigator.of(context).maybePop();
      }
    });
  }

  @override
  void dispose() {
    _identifierController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    unawaited(ref.read(audioServiceProvider).playSafely(SoundCue.uiTap));
    final succeeded = await ref.read(loginControllerProvider.notifier).submit();
    if (succeeded && mounted && !_didRedirect) {
      _didRedirect = true;
      Navigator.of(context).pop();
    }
  }

  void _handleCreateAccount(AppLocalizations l10n) {
    unawaited(ref.read(audioServiceProvider).playSafely(SoundCue.uiTap));
    final callback = widget.onCreateAccount;
    if (callback != null) {
      callback();
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(l10n.createAccountUnavailableMessage)),
      );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(loginControllerProvider);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    ref.listen<bool>(
      authControllerProvider.select((auth) => auth.isAuthenticated),
      (previous, isAuthenticated) {
        if (isAuthenticated && mounted && !_didRedirect) {
          _didRedirect = true;
          Navigator.of(context).maybePop();
        }
      },
    );

    final identifierErrorText = switch (state.identifierError) {
      IdentifierValidationError.empty => l10n.validationIdentifierRequired,
      null => null,
    };
    final passwordErrorText = switch (state.passwordError) {
      PasswordValidationError.empty => l10n.validationPasswordRequired,
      PasswordValidationError.tooShort => l10n.validationPasswordRequired,
      null => null,
    };
    final failureBannerText = switch (state.failureKind) {
      LoginFailureKind.invalidCredentials => l10n.authInvalidCredentialsError,
      LoginFailureKind.networkUnavailable => l10n.authNetworkUnavailableMessage,
      LoginFailureKind.validationError => l10n.validationIdentifierRequired,
      LoginFailureKind.unexpected => l10n.authUnexpectedError,
      null => null,
    };
    final isConnectivityNotice =
        state.failureKind == LoginFailureKind.networkUnavailable;

    return Scaffold(
      key: const Key('login_screen'),
      appBar: HexaAppBar(
        backButtonKey: const Key('login_back_button'),
        backTooltip: l10n.authBackTooltip,
        onBack: () {
          unawaited(ref.read(audioServiceProvider).playSafely(SoundCue.uiTap));
          Navigator.of(context).maybePop();
        },
        title: Text(l10n.signInTitle),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: LoginScreen._maxContentWidth,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        l10n.signInSubtitle,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 20),
                      if (failureBannerText != null) ...[
                        _AuthNoticeBanner(
                          key: const Key('login_error_banner'),
                          message: failureBannerText,
                          isConnectivityNotice: isConnectivityNotice,
                        ),
                        const SizedBox(height: 16),
                      ],
                      TextField(
                        key: const Key('login_identifier_field'),
                        controller: _identifierController,
                        enabled: !state.isSubmitting,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        autofillHints: const <String>[
                          AutofillHints.username,
                          AutofillHints.email,
                        ],
                        autocorrect: false,
                        decoration: InputDecoration(
                          labelText: l10n.identifierLabel,
                          hintText: l10n.identifierHint,
                          prefixIcon: const Icon(Icons.person_outline_rounded),
                          errorText: identifierErrorText,
                          border: const OutlineInputBorder(),
                        ),
                        onChanged: (value) {
                          ref
                              .read(loginControllerProvider.notifier)
                              .setIdentifier(value);
                        },
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        key: const Key('login_password_field'),
                        controller: _passwordController,
                        enabled: !state.isSubmitting,
                        obscureText: _obscurePassword,
                        enableSuggestions: false,
                        autocorrect: false,
                        textInputAction: TextInputAction.done,
                        autofillHints: const <String>[AutofillHints.password],
                        decoration: InputDecoration(
                          labelText: l10n.passwordLabel,
                          prefixIcon: const Icon(Icons.lock_outline_rounded),
                          errorText: passwordErrorText,
                          border: const OutlineInputBorder(),
                          suffixIcon: IconButton(
                            key: const Key('login_password_visibility_toggle'),
                            tooltip: _obscurePassword
                                ? l10n.showPasswordTooltip
                                : l10n.hidePasswordTooltip,
                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                            onPressed: state.isSubmitting
                                ? null
                                : () {
                                    setState(() {
                                      _obscurePassword = !_obscurePassword;
                                    });
                                  },
                          ),
                        ),
                        onChanged: (value) {
                          ref
                              .read(loginControllerProvider.notifier)
                              .setPassword(value);
                        },
                        onSubmitted: (_) {
                          if (!state.isSubmitting) {
                            unawaited(_submit());
                          }
                        },
                      ),
                      const SizedBox(height: 20),
                      FilledButton(
                        key: const Key('login_submit_button'),
                        onPressed: state.isSubmitting ? null : _submit,
                        child: state.isSubmitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(l10n.signInAction),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        key: const Key('login_continue_as_guest_button'),
                        onPressed: state.isSubmitting
                            ? null
                            : () {
                                unawaited(
                                  ref
                                      .read(audioServiceProvider)
                                      .playSafely(SoundCue.uiTap),
                                );
                                Navigator.of(context).maybePop();
                              },
                        child: Text(l10n.continueAsGuestAction),
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 4,
                        children: [
                          Text(
                            l10n.noAccountPrompt,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                          TextButton(
                            key: const Key('login_create_account_button'),
                            onPressed: state.isSubmitting
                                ? null
                                : () => _handleCreateAccount(l10n),
                            child: Text(l10n.createAccountAction),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

final class _AuthNoticeBanner extends StatelessWidget {
  final String message;
  final bool isConnectivityNotice;

  const _AuthNoticeBanner({
    super.key,
    required this.message,
    required this.isConnectivityNotice,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final background = isConnectivityNotice
        ? colors.secondaryContainer
        : colors.errorContainer;
    final foreground = isConnectivityNotice
        ? colors.onSecondaryContainer
        : colors.onErrorContainer;
    final icon = isConnectivityNotice
        ? Icons.cloud_off_rounded
        : Icons.error_outline_rounded;

    return Material(
      color: background,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: foreground, size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: foreground),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
