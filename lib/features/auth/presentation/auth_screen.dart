import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/animations/motion.dart';
import '../../../core/security/input_validator.dart';
import '../../../core/theme/app_theme.dart';
import 'auth_controller.dart';

/// Animated Login & Registration screen with real-time password strength meter,
/// autofill support, local encrypted account vault, and 1-tap Explorer Demo.
class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({
    super.key,
    this.initialRegisterMode = false,
    this.animateLogo = true,
  });

  final bool initialRegisterMode;
  final bool animateLogo;

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  late bool _isRegister;
  bool _obscurePassword = true;

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _isRegister = widget.initialRegisterMode;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    ref.read(authControllerProvider.notifier).clearError();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final notifier = ref.read(authControllerProvider.notifier);
    final bool ok;
    if (_isRegister) {
      ok = await notifier.register(
        name: _nameController.text,
        email: _emailController.text,
        phone: _phoneController.text,
        password: _passwordController.text,
      );
    } else {
      ok = await notifier.login(
        email: _emailController.text,
        password: _passwordController.text,
      );
    }
    if (ok) {
      TextInput.finishAutofillContext();
    }
  }

  Future<void> _showPasswordResetSheet() async {
    final resetEmail = TextEditingController(text: _emailController.text.trim());
    final resetPhone = TextEditingController();
    final newPass = TextEditingController();
    final formKey = GlobalKey<FormState>();
    String? sheetError;
    var submitting = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                4,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      'Recover Vault Password',
                      style: Theme.of(ctx).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Verify your registered email and phone number to set a new strong password.',
                      style: Theme.of(ctx).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: resetEmail,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Registered Email',
                        prefixIcon: Icon(Icons.mail_outline_rounded),
                      ),
                      validator: InputValidator.validateEmail,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: resetPhone,
                      keyboardType: TextInputType.phone,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Registered Phone',
                        prefixIcon: Icon(Icons.phone_outlined),
                      ),
                      validator: InputValidator.validatePhone,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: newPass,
                      obscureText: true,
                      textInputAction: TextInputAction.done,
                      decoration: const InputDecoration(
                        labelText: 'New Strong Password',
                        prefixIcon: Icon(Icons.lock_reset_rounded),
                      ),
                      validator: InputValidator.validateStrongPassword,
                    ),
                    if (sheetError != null) ...<Widget>[
                      const SizedBox(height: 10),
                      Text(
                        sheetError!,
                        style: TextStyle(
                          color: Theme.of(ctx).colorScheme.error,
                          fontSize: 13,
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    FilledButton(
                      onPressed: submitting
                          ? null
                          : () async {
                              if (!(formKey.currentState?.validate() ?? false)) {
                                return;
                              }
                              setSheetState(() {
                                submitting = true;
                                sheetError = null;
                              });
                              final err = await ref
                                  .read(authControllerProvider.notifier)
                                  .resetPassword(
                                    email: resetEmail.text,
                                    phone: resetPhone.text,
                                    newPassword: newPass.text,
                                  );
                              if (!ctx.mounted) return;
                              if (err != null) {
                                setSheetState(() {
                                  submitting = false;
                                  sheetError = err;
                                });
                              } else {
                                Navigator.of(ctx).pop();
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Password updated securely. You can now sign in.',
                                      ),
                                    ),
                                  );
                                }
                              }
                            },
                      child: submitting
                          ? SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Theme.of(ctx).colorScheme.onPrimary,
                              ),
                            )
                          : const Text('Update Password'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    resetEmail.dispose();
    resetPhone.dispose();
    newPass.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final theme = Theme.of(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              StaggeredEntrance(
                index: 0,
                child: TopographicHeroBackdrop(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(22, 24, 22, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            AnimatedCompassLogo(
                              size: 56,
                              animate: widget.animateLogo,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  const Text(
                                    'TravelGO',
                                    style: TextStyle(
                                      fontFamily: 'Ubuntu',
                                      fontSize: 26,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.5,
                                      color: Colors.white,
                                    ),
                                  ),
                                  Text(
                                    'Plan smarter. Spend wisely. Explore freely.',
                                    style: TextStyle(
                                      fontFamily: 'Ubuntu',
                                      fontSize: 13,
                                      color: Colors.white.withValues(alpha: 0.85),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        const Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: <Widget>[
                            _HeroBadge(
                              icon: Icons.verified_user_outlined,
                              label: 'PBKDF2-SHA256',
                            ),
                            _HeroBadge(
                              icon: Icons.key_outlined,
                              label: 'Keystore Encrypted',
                            ),
                            _HeroBadge(
                              icon: Icons.devices_rounded,
                              label: 'Android & iOS',
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              StaggeredEntrance(
                index: 1,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: theme.colorScheme.outline),
                  ),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: _AuthModeTab(
                          label: 'Sign In',
                          selected: !_isRegister,
                          onTap: () {
                            ref.read(authControllerProvider.notifier).clearError();
                            setState(() => _isRegister = false);
                          },
                        ),
                      ),
                      Expanded(
                        child: _AuthModeTab(
                          label: 'Create Account',
                          selected: _isRegister,
                          onTap: () {
                            ref.read(authControllerProvider.notifier).clearError();
                            setState(() => _isRegister = true);
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              StaggeredEntrance(
                index: 2,
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: AutofillGroup(
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Text(
                              _isRegister
                                  ? 'Create your encrypted travel vault'
                                  : 'Welcome back, explorer',
                              style: theme.textTheme.titleLarge,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _isRegister
                                  ? 'Your notes and trip budgets stay secured inside hardware-backed device storage.'
                                  : 'Sign in to access your itineraries, expenses, and saved places.',
                              style: theme.textTheme.bodySmall,
                            ),
                            const SizedBox(height: 18),
                            AnimatedSize(
                              duration: reduceMotion
                                  ? Duration.zero
                                  : const Duration(milliseconds: 260),
                              curve: Curves.easeOutCubic,
                              child: _isRegister
                                  ? Column(
                                      children: <Widget>[
                                        TextFormField(
                                          key: const Key('auth_name_field'),
                                          controller: _nameController,
                                          textInputAction: TextInputAction.next,
                                          autofillHints: const <String>[
                                            AutofillHints.name,
                                          ],
                                          decoration: const InputDecoration(
                                            labelText: 'Full Name',
                                            hintText: 'Aarav Sharma',
                                            prefixIcon:
                                                Icon(Icons.person_outline_rounded),
                                          ),
                                          validator: InputValidator.validateName,
                                        ),
                                        const SizedBox(height: 12),
                                        TextFormField(
                                          key: const Key('auth_phone_field'),
                                          controller: _phoneController,
                                          keyboardType: TextInputType.phone,
                                          textInputAction: TextInputAction.next,
                                          autofillHints: const <String>[
                                            AutofillHints.telephoneNumber,
                                          ],
                                          decoration: const InputDecoration(
                                            labelText: 'Phone Number',
                                            hintText: '+91 98765 43210',
                                            prefixIcon: Icon(Icons.phone_outlined),
                                          ),
                                          validator: InputValidator.validatePhone,
                                        ),
                                        const SizedBox(height: 12),
                                      ],
                                    )
                                  : const SizedBox.shrink(),
                            ),
                            TextFormField(
                              key: const Key('auth_email_field'),
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              autofillHints: const <String>[AutofillHints.email],
                              decoration: const InputDecoration(
                                labelText: 'Email Address',
                                hintText: 'you@example.com',
                                prefixIcon: Icon(Icons.mail_outline_rounded),
                              ),
                              validator: InputValidator.validateEmail,
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              key: const Key('auth_password_field'),
                              controller: _passwordController,
                              obscureText: _obscurePassword,
                              textInputAction: TextInputAction.done,
                              autofillHints: <String>[
                                _isRegister
                                    ? AutofillHints.newPassword
                                    : AutofillHints.password,
                              ],
                              onFieldSubmitted: (_) => _submit(),
                              decoration: InputDecoration(
                                labelText: 'Password',
                                hintText: _isRegister
                                    ? 'Min 10 chars with Aa, 1, @'
                                    : 'Enter your password',
                                prefixIcon: const Icon(Icons.lock_outline_rounded),
                                suffixIcon: IconButton(
                                  tooltip: _obscurePassword
                                      ? 'Show password'
                                      : 'Hide password',
                                  onPressed: () => setState(
                                    () => _obscurePassword = !_obscurePassword,
                                  ),
                                  icon: Icon(
                                    _obscurePassword
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                  ),
                                ),
                              ),
                              validator: _isRegister
                                  ? InputValidator.validateStrongPassword
                                  : InputValidator.validateLoginPassword,
                            ),
                            if (_isRegister) ...<Widget>[
                              const SizedBox(height: 12),
                              ValueListenableBuilder<TextEditingValue>(
                                valueListenable: _passwordController,
                                builder: (_, value, _) {
                                  final strength =
                                      InputValidator.evaluatePasswordStrength(
                                    value.text,
                                  );
                                  return _PasswordStrengthBar(strength: strength);
                                },
                              ),
                            ] else ...<Widget>[
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed: authState.isLoading
                                      ? null
                                      : _showPasswordResetSheet,
                                  child: const Text('Forgot Password?'),
                                ),
                              ),
                            ],
                            if (authState.errorMessage != null) ...<Widget>[
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.error
                                      .withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: theme.colorScheme.error
                                        .withValues(alpha: 0.35),
                                  ),
                                ),
                                child: Row(
                                  children: <Widget>[
                                    Icon(
                                      Icons.shield_outlined,
                                      color: theme.colorScheme.error,
                                      size: 18,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        authState.errorMessage!,
                                        style: TextStyle(
                                          color: theme.colorScheme.error,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            const SizedBox(height: 18),
                            FilledButton(
                              key: const Key('auth_submit_button'),
                              onPressed: authState.isLoading ? null : _submit,
                              child: authState.isLoading
                                  ? SizedBox(
                                      height: 20,
                                      width: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                        color: theme.colorScheme.onPrimary,
                                      ),
                                    )
                                  : Text(
                                      _isRegister
                                          ? 'Create Secure Account'
                                          : 'Sign In',
                                    ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              StaggeredEntrance(
                index: 3,
                child: OutlinedButton.icon(
                  key: const Key('auth_demo_button'),
                  onPressed: authState.isLoading
                      ? null
                      : () =>
                          ref.read(authControllerProvider.notifier).signInDemo(),
                  icon: const Icon(Icons.explore_outlined),
                  label: const Text('Continue with Explorer Demo'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroBadge extends StatelessWidget {
  const _HeroBadge({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 13, color: Colors.white),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'Ubuntu',
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _AuthModeTab extends StatelessWidget {
  const _AuthModeTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: AnimatedContainer(
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            constraints: const BoxConstraints(minHeight: 44),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 8),
            decoration: BoxDecoration(
              color: selected ? theme.colorScheme.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Ubuntu',
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: selected
                    ? theme.colorScheme.onPrimary
                    : theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PasswordStrengthBar extends StatelessWidget {
  const _PasswordStrengthBar({required this.strength});

  final PasswordStrength strength;

  Color _colorForScore(int score) {
    switch (score) {
      case 0:
      case 1:
        return AppColors.crimsonAlert;
      case 2:
        return AppColors.sunsetCoral;
      case 3:
        return AppColors.amberSand;
      default:
        return AppColors.alpineSage;
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeColor = _colorForScore(strength.score);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Row(
                children: List<Widget>.generate(4, (i) {
                  final filled = i < strength.score;
                  return Expanded(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      height: 5,
                      margin: EdgeInsets.only(right: i < 3 ? 5 : 0),
                      decoration: BoxDecoration(
                        color: filled
                            ? activeColor
                            : Theme.of(context).colorScheme.outlineVariant,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  );
                }),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              strength.label,
              style: TextStyle(
                fontFamily: 'Ubuntu',
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: activeColor,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: <Widget>[
            _RuleChip(label: '10+ chars', met: strength.hasMinLength),
            _RuleChip(
              label: 'A-Z & a-z',
              met: strength.hasUppercase && strength.hasLowercase,
            ),
            _RuleChip(label: 'Number', met: strength.hasDigit),
            _RuleChip(label: 'Symbol', met: strength.hasSpecialChar),
          ],
        ),
      ],
    );
  }
}

class _RuleChip extends StatelessWidget {
  const _RuleChip({required this.label, required this.met});

  final String label;
  final bool met;

  @override
  Widget build(BuildContext context) {
    final color = met
        ? AppColors.alpineSage
        : Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(
          met ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
          size: 13,
          color: color,
        ),
        const SizedBox(width: 3),
        Text(
          label,
          style: TextStyle(fontFamily: 'Ubuntu', fontSize: 11, color: color),
        ),
      ],
    );
  }
}

/// Animated Vault PIN lock overlay shown when App Lock is enabled.
class PinLockOverlay extends ConsumerStatefulWidget {
  const PinLockOverlay({super.key});

  @override
  ConsumerState<PinLockOverlay> createState() => _PinLockOverlayState();
}

class _PinLockOverlayState extends ConsumerState<PinLockOverlay> {
  final _pinController = TextEditingController();
  String? _error;
  bool _verifying = false;

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }

  Future<void> _unlock() async {
    if (_verifying) return;
    setState(() {
      _verifying = true;
      _error = null;
    });
    final result = await ref
        .read(authControllerProvider.notifier)
        .unlockWithPin(_pinController.text);
    if (!mounted) return;
    if (!result.isValid) {
      setState(() {
        _verifying = false;
        _error = result.errorMessage ?? 'Incorrect PIN. Please try again.';
      });
      _pinController.clear();
    } else {
      setState(() => _verifying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.all(24),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const AnimatedCompassLogo(size: 64),
                    const SizedBox(height: 16),
                    Text('Vault Locked', style: theme.textTheme.headlineSmall),
                    const SizedBox(height: 6),
                    Text(
                      'Enter your TravelGO PIN to unlock your encrypted travel notes and expenses.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 20),
                    TextField(
                      controller: _pinController,
                      obscureText: true,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 22,
                        letterSpacing: 10,
                        fontWeight: FontWeight.w700,
                      ),
                      decoration: InputDecoration(
                        hintText: '••••',
                        errorText: _error,
                        counterText: '',
                      ),
                      onSubmitted: (_) => _unlock(),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _verifying ? null : _unlock,
                        child: _verifying
                            ? SizedBox(
                                height: 18,
                                width: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: theme.colorScheme.onPrimary,
                                ),
                              )
                            : const Text('Unlock Vault'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () =>
                          ref.read(authControllerProvider.notifier).logout(),
                      child: const Text('Sign Out Instead'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
