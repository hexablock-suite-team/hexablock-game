import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/infrastructure/di/providers.dart';
import 'package:hexa/infrastructure/ui/auth/auth_notice_banner.dart';
import 'package:hexa/infrastructure/ui/auth/login_screen.dart';
import 'package:hexa/infrastructure/ui/widgets/hexa_app_bar.dart';
import 'package:hexa/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Material 3 Create Account screen allowing Guest players to register a new
/// **Account**, establish an **AuthSession** automatically, and migrate local
/// Guest progress (`UC-012`, `RF-002`, `ADR-0012`).
final class RegisterScreen extends ConsumerStatefulWidget {
  static const double _maxContentWidth = 480.0;

  /// Optional navigation callback invoked when the player taps "Sign in".
  /// Defaults to replacing this route with [LoginScreen].
  final VoidCallback? onSignIn;

  const RegisterScreen({super.key, this.onSignIn});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

final class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _didPop = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _didPop) {
        return;
      }
      if (ref.read(authControllerProvider).isAuthenticated) {
        _didPop = true;
        Navigator.of(context).maybePop();
      }
    });
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    unawaited(ref.read(audioServiceProvider).playSafely(SoundCue.uiTap));
    final succeeded = await ref
        .read(registerControllerProvider.notifier)
        .submit();
    if (succeeded && mounted && !_didPop) {
      _didPop = true;
      final l10n = AppLocalizations.of(context)!;
      final messenger = ScaffoldMessenger.of(context);
      final username =
          ref
              .read(registerControllerProvider)
              .authenticatedSession
              ?.account
              .username ??
          _usernameController.text.trim();
      Navigator.of(context).pop();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(l10n.registerSuccessMessage(username))),
        );
    }
  }

  void _handleSignIn() {
    unawaited(ref.read(audioServiceProvider).playSafely(SoundCue.uiTap));
    final callback = widget.onSignIn;
    if (callback != null) {
      callback();
      return;
    }
    Navigator.of(context).pushReplacement<void, void>(
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(registerControllerProvider);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final usernameErrorText = switch (state.usernameError) {
      UsernameValidationError.empty => l10n.validationUsernameRequired,
      null => null,
    };
    final emailErrorText = switch (state.emailError) {
      EmailValidationError.empty => l10n.validationEmailRequired,
      EmailValidationError.invalidFormat => l10n.validationEmailInvalid,
      null => null,
    };
    final passwordErrorText = switch (state.passwordError) {
      PasswordValidationError.empty => l10n.validationPasswordRequired,
      PasswordValidationError.tooShort => l10n.validationPasswordTooShort,
      null => null,
    };
    final failureBannerText = switch (state.failureKind) {
      RegisterFailureKind.duplicateEmail => l10n.authDuplicateEmailError,
      RegisterFailureKind.duplicateUsername => l10n.authDuplicateUsernameError,
      RegisterFailureKind.duplicateAccount => l10n.authDuplicateAccountError,
      RegisterFailureKind.networkUnavailable =>
        l10n.authNetworkUnavailableMessage,
      RegisterFailureKind.validationError => l10n.authRegisterValidationError,
      RegisterFailureKind.unexpected => l10n.authRegisterUnexpectedError,
      null => null,
    };
    final isConnectivityNotice =
        state.failureKind == RegisterFailureKind.networkUnavailable;

    return Scaffold(
      key: const Key('register_screen'),
      appBar: HexaAppBar(
        backButtonKey: const Key('register_back_button'),
        backTooltip: l10n.authBackTooltip,
        onBack: () {
          unawaited(ref.read(audioServiceProvider).playSafely(SoundCue.uiTap));
          Navigator.of(context).maybePop();
        },
        title: Text(l10n.createAccountTitle),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: RegisterScreen._maxContentWidth,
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
                        l10n.createAccountSubtitle,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 20),
                      if (failureBannerText != null) ...[
                        AuthNoticeBanner(
                          key: const Key('register_error_banner'),
                          message: failureBannerText,
                          isConnectivityNotice: isConnectivityNotice,
                        ),
                        const SizedBox(height: 16),
                      ],
                      TextField(
                        key: const Key('register_username_field'),
                        controller: _usernameController,
                        enabled: !state.isSubmitting,
                        textInputAction: TextInputAction.next,
                        autofillHints: const <String>[
                          AutofillHints.newUsername,
                        ],
                        autocorrect: false,
                        decoration: InputDecoration(
                          labelText: l10n.usernameLabel,
                          hintText: l10n.usernameHint,
                          prefixIcon: const Icon(Icons.person_outline_rounded),
                          errorText: usernameErrorText,
                          border: const OutlineInputBorder(),
                        ),
                        onChanged: (value) {
                          ref
                              .read(registerControllerProvider.notifier)
                              .setUsername(value);
                        },
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        key: const Key('register_email_field'),
                        controller: _emailController,
                        enabled: !state.isSubmitting,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        autofillHints: const <String>[AutofillHints.email],
                        autocorrect: false,
                        decoration: InputDecoration(
                          labelText: l10n.emailLabel,
                          hintText: l10n.emailHint,
                          prefixIcon: const Icon(Icons.mail_outline_rounded),
                          errorText: emailErrorText,
                          border: const OutlineInputBorder(),
                        ),
                        onChanged: (value) {
                          ref
                              .read(registerControllerProvider.notifier)
                              .setEmail(value);
                        },
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        key: const Key('register_password_field'),
                        controller: _passwordController,
                        enabled: !state.isSubmitting,
                        obscureText: _obscurePassword,
                        enableSuggestions: false,
                        autocorrect: false,
                        textInputAction: TextInputAction.done,
                        autofillHints: const <String>[
                          AutofillHints.newPassword,
                        ],
                        decoration: InputDecoration(
                          labelText: l10n.passwordLabel,
                          helperText: l10n.passwordRegisterHelper,
                          prefixIcon: const Icon(Icons.lock_outline_rounded),
                          errorText: passwordErrorText,
                          border: const OutlineInputBorder(),
                          suffixIcon: IconButton(
                            key: const Key(
                              'register_password_visibility_toggle',
                            ),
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
                              .read(registerControllerProvider.notifier)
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
                        key: const Key('register_submit_button'),
                        onPressed: state.isSubmitting ? null : _submit,
                        child: state.isSubmitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(l10n.createAccountAction),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        key: const Key('register_continue_as_guest_button'),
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
                            l10n.alreadyHaveAccountPrompt,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                          TextButton(
                            key: const Key('register_sign_in_button'),
                            onPressed: state.isSubmitting
                                ? null
                                : _handleSignIn,
                            child: Text(l10n.signInAction),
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
