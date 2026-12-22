import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/animations/motion.dart';
import '../../../core/security/input_validator.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../expenses/domain/travel_expense.dart';
import '../../expenses/presentation/expenses_controller.dart';
import '../../notes/presentation/notes_controller.dart';
import 'settings_controller.dart';

/// Settings, Profile & Security Hardening Center (replaces legacy "Coming soon").
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _showPinSetupDialog(BuildContext context, WidgetRef ref) async {
    final pinController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog.adaptive(
        title: const Text('Enable Vault PIN Lock'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'Your PIN is salted and hashed with PBKDF2-HMAC-SHA256 inside hardware-backed storage.',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: pinController,
                obscureText: true,
                keyboardType: TextInputType.number,
                maxLength: 6,
                decoration: const InputDecoration(
                  labelText: '4-6 Digit PIN',
                  prefixIcon: Icon(Icons.pin_outlined),
                ),
                validator: InputValidator.validatePin,
              ),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              if (!(formKey.currentState?.validate() ?? false)) return;
              final err = await ref
                  .read(authControllerProvider.notifier)
                  .enablePinLock(pinController.text);
              if (ctx.mounted) {
                Navigator.of(ctx).pop();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        err ?? 'Vault PIN Lock enabled securely.',
                      ),
                    ),
                  );
                }
              }
            },
            child: const Text('Save PIN'),
          ),
        ],
      ),
    );
    pinController.dispose();
  }

  Future<void> _showPinDisableDialog(BuildContext context, WidgetRef ref) async {
    final pinController = TextEditingController();
    String? errorText;
    var verifying = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog.adaptive(
          title: const Text('Verify Current PIN'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'Enter your current Vault PIN to disable PIN protection.',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: pinController,
                obscureText: true,
                keyboardType: TextInputType.number,
                maxLength: 6,
                decoration: InputDecoration(
                  labelText: 'Current PIN',
                  errorText: errorText,
                  counterText: '',
                  prefixIcon: const Icon(Icons.lock_open_rounded),
                ),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: verifying ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: verifying
                  ? null
                  : () async {
                      setDialogState(() {
                        verifying = true;
                        errorText = null;
                      });
                      final result = await ref
                          .read(authControllerProvider.notifier)
                          .disablePinLockWithVerification(pinController.text);
                      if (!ctx.mounted) return;
                      if (result.isValid) {
                        Navigator.of(ctx).pop();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Vault PIN Lock disabled.'),
                            ),
                          );
                        }
                      } else {
                        setDialogState(() {
                          verifying = false;
                          errorText =
                              result.errorMessage ?? 'Incorrect PIN.';
                        });
                        pinController.clear();
                      }
                    },
              child: const Text('Disable PIN'),
            ),
          ],
        ),
      ),
    );
    pinController.dispose();
  }

  Future<void> _confirmRestoreSampleData(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog.adaptive(
        title: const Text('Restore Sample Trip Data?'),
        content: const Text(
          'This will replace your current travel notes and expenses for this account with the starter Kyoto, Goa, and Alps sample entries.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'Restore Sample',
              style: TextStyle(color: Theme.of(ctx).colorScheme.error),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(notesControllerProvider.notifier).resetDemoNotes();
    await ref.read(expensesControllerProvider.notifier).resetDemoExpenses();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sample travel data restored.')),
      );
    }
  }

  Future<void> _confirmSignOut(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog.adaptive(
        title: const Text('Sign Out of TravelGO?'),
        content: const Text(
          'Your active session will be cleared securely. Your encrypted travel notes and expenses remain safely stored for when you sign back in.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'Sign Out',
              style: TextStyle(color: Theme.of(ctx).colorScheme.error),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(authControllerProvider.notifier).logout();
    }
  }

  Future<void> _showExportSummary(BuildContext context, WidgetRef ref) async {
    final notes = ref.read(notesControllerProvider).notes;
    final expenses = ref.read(expensesControllerProvider);
    final currency = ref.read(settingsControllerProvider).currency;

    final buffer = StringBuffer()
      ..writeln('TravelGO Trip Summary')
      ..writeln('=====================')
      ..writeln('Notes: ${notes.length}')
      ..writeln(
        'Budget Used: ${currency.format(expenses.summary.totalSpent)} / ${currency.format(expenses.summary.budgetLimit)}',
      )
      ..writeln('');
    for (final note in notes.take(5)) {
      buffer.writeln('• [${note.city}] ${note.title} — ${note.subtitle}');
    }
    final summaryText = buffer.toString();

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text('Share Trip Summary', style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Theme.of(ctx).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                summaryText,
                style: const TextStyle(fontFamily: 'Ubuntu', fontSize: 13),
              ),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: summaryText));
                if (ctx.mounted) {
                  Navigator.of(ctx).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Trip summary copied to clipboard.'),
                    ),
                  );
                }
              },
              icon: const Icon(Icons.copy_rounded, size: 18),
              label: const Text('Copy Summary'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authControllerProvider);
    final settings = ref.watch(settingsControllerProvider);
    final user = authState.user;
    final theme = Theme.of(context);
    final isAndroid = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    final bottomClearance = MediaQuery.paddingOf(context).bottom + 116;

    return ListView(
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      padding: EdgeInsets.fromLTRB(18, 12, 18, bottomClearance),
      children: <Widget>[
        StaggeredEntrance(
          index: 0,
          child: TopographicHeroBackdrop(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: <Widget>[
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: Colors.white.withValues(alpha: 0.2),
                    child: Text(
                      user?.initials ?? 'TG',
                      style: const TextStyle(
                        fontFamily: 'Ubuntu',
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          user?.name ?? 'Explorer',
                          style: const TextStyle(
                            fontFamily: 'Ubuntu',
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          user?.email ?? 'explorer@travelgo.app',
                          style: TextStyle(
                            fontFamily: 'Ubuntu',
                            fontSize: 13,
                            color: Colors.white.withValues(alpha: 0.88),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF04262B).withValues(alpha: 0.65),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: AppColors.amberSand.withValues(alpha: 0.65),
                            ),
                          ),
                          child: Text(
                            user?.isDemo == true
                                ? 'Explorer Demo Vault'
                                : 'Verified Encrypted Vault',
                            style: const TextStyle(
                              fontFamily: 'Ubuntu',
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFFFE4A8),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        StaggeredEntrance(
          index: 1,
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      const Icon(
                        Icons.verified_user_rounded,
                        color: AppColors.alpineSage,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Security Hardening Center',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const _SecurityPostureRow(
                    label: 'PBKDF2-HMAC-SHA256 Auth (100k rounds)',
                  ),
                  const _SecurityPostureRow(
                    label: 'Per-User Keystore / Keychain Vault Isolation',
                  ),
                  const _SecurityPostureRow(
                    label: 'Protected Safe Math Parser (No JS Eval)',
                  ),
                  const _SecurityPostureRow(
                    label: 'HTTPS-Only Policy & Cloud Backup Disabled',
                  ),
                  const Divider(height: 22),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: const Icon(Icons.pin_outlined),
                    title: const Text('Vault PIN Lock'),
                    subtitle: Text(
                      authState.hasPinLock
                          ? 'Active • Requires PIN on app launch'
                          : 'Protect travel notes with a salted PIN',
                    ),
                    value: authState.hasPinLock,
                    onChanged: (enabled) async {
                      if (enabled) {
                        await _showPinSetupDialog(context, ref);
                      } else {
                        await _showPinDisableDialog(context, ref);
                      }
                    },
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: const Icon(Icons.privacy_tip_outlined),
                    title: const Text('Privacy Shield'),
                    subtitle: Text(
                      isAndroid
                          ? 'Block screenshots and hide content in recent apps'
                          : 'Hide sensitive travel data when switching apps',
                    ),
                    value: settings.privacyShieldEnabled,
                    onChanged: (enabled) => ref
                        .read(settingsControllerProvider.notifier)
                        .setPrivacyShield(enabled),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        StaggeredEntrance(
          index: 2,
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('Preferences', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 12),
                  Text('Appearance', style: theme.textTheme.labelMedium),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<ThemeMode>(
                      segments: const <ButtonSegment<ThemeMode>>[
                        ButtonSegment<ThemeMode>(
                          value: ThemeMode.light,
                          icon: Icon(Icons.light_mode_outlined, size: 17),
                          label: Text('Light'),
                        ),
                        ButtonSegment<ThemeMode>(
                          value: ThemeMode.dark,
                          icon: Icon(Icons.dark_mode_outlined, size: 17),
                          label: Text('Dark'),
                        ),
                        ButtonSegment<ThemeMode>(
                          value: ThemeMode.system,
                          icon: Icon(Icons.brightness_auto_outlined, size: 17),
                          label: Text('Auto'),
                        ),
                      ],
                      selected: <ThemeMode>{settings.themeMode},
                      onSelectionChanged: (selection) {
                        ref
                            .read(settingsControllerProvider.notifier)
                            .setThemeMode(selection.first);
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text('Preferred Currency', style: theme.textTheme.labelMedium),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: CurrencyOption.values.map((curr) {
                      final selected = curr == settings.currency;
                      return ChoiceChip(
                        label: Text('${curr.symbol} ${curr.code}'),
                        selected: selected,
                        labelStyle: TextStyle(
                          fontFamily: 'Ubuntu',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: selected
                              ? theme.colorScheme.onPrimary
                              : theme.colorScheme.onSurface,
                        ),
                        onSelected: (_) => ref
                            .read(settingsControllerProvider.notifier)
                            .setCurrency(curr),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        StaggeredEntrance(
          index: 3,
          child: Card(
            child: Column(
              children: <Widget>[
                ListTile(
                  leading: const Icon(Icons.ios_share_rounded),
                  title: const Text('Share Trip Summary'),
                  subtitle: const Text('Copy formatted notes & budget overview'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _showExportSummary(context, ref),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.restore_rounded),
                  title: const Text('Restore Sample Trip Data'),
                  subtitle: const Text('Reset starter Kyoto, Goa & Alps entries'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _confirmRestoreSampleData(context, ref),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(
                    Icons.logout_rounded,
                    color: theme.colorScheme.error,
                  ),
                  title: Text(
                    'Sign Out',
                    style: TextStyle(
                      color: theme.colorScheme.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: const Text('Clears active session securely'),
                  onTap: () => _confirmSignOut(context, ref),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Center(
          child: Text(
            'TravelGO v2.0.0 • Flutter Cross-Platform (Android & iOS)',
            style: theme.textTheme.labelSmall,
          ),
        ),
      ],
    );
  }
}

class _SecurityPostureRow extends StatelessWidget {
  const _SecurityPostureRow({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        children: <Widget>[
          const Icon(
            Icons.check_circle_rounded,
            size: 16,
            color: AppColors.alpineSage,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontWeight: FontWeight.w500,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
