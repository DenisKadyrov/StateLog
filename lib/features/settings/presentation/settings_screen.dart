import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/db/database_provider.dart';
import '../../../core/security/security_service.dart';
import '../../daily/data/daily_repository.dart';
import '../../events/data/event_repository.dart';
import '../../reports/application/report_controller.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pinEnabled = ref.watch(pinEnabledProvider);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Text('Настройки', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 4),
        Text(
          'Локальные данные, ручной экспорт, без аккаунта и аналитики.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 16),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.tune),
          title: const Text('Параметры дня'),
          subtitle: const Text('Состав, значения и порядок списка'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.go('/settings/parameters'),
        ),
        const Divider(),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Приватность',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                const _StatusLine(
                  icon: Icons.cloud_off_outlined,
                  text: 'Облака нет',
                ),
                const _StatusLine(
                  icon: Icons.person_off_outlined,
                  text: 'Регистрации нет',
                ),
                const _StatusLine(
                  icon: Icons.analytics_outlined,
                  text: 'Аналитики нет',
                ),
                const _StatusLine(
                  icon: Icons.lock_outline,
                  text: 'SQLite шифруется локальным ключом',
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: pinEnabled.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) =>
                  Text('Не удалось открыть настройки защиты: $error'),
              data: (enabled) => _SecuritySettings(pinEnabled: enabled),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Напоминание',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  value: false,
                  onChanged: null,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Один раз в день'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Данные', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => _confirmDelete(context, ref),
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Удалить все данные'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удалить данные?'),
        content: const Text(
          'Это удалит ежедневные записи, события и теги с устройства.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    await ref.read(appDatabaseProvider).deleteAllData();
    ref.invalidate(dailyEntriesProvider);
    ref.invalidate(todayEntryProvider);
    ref.invalidate(eventsProvider);
    ref.invalidate(periodReportProvider);

    if (!context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Данные удалены')));
  }
}

class _SecuritySettings extends ConsumerStatefulWidget {
  const _SecuritySettings({required this.pinEnabled});

  final bool pinEnabled;

  @override
  ConsumerState<_SecuritySettings> createState() => _SecuritySettingsState();
}

class _SecuritySettingsState extends ConsumerState<_SecuritySettings> {
  final pinController = TextEditingController();
  bool biometricEnabled = false;
  bool canUseBiometrics = false;

  @override
  void initState() {
    super.initState();
    _loadBiometrics();
  }

  @override
  void dispose() {
    pinController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Защита входа', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 12),
        TextField(
          controller: pinController,
          obscureText: true,
          keyboardType: TextInputType.number,
          maxLength: 12,
          decoration: InputDecoration(
            labelText: widget.pinEnabled ? 'Новый PIN' : 'PIN',
            counterText: '',
            prefixIcon: const Icon(Icons.pin_outlined),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: _savePin,
                icon: const Icon(Icons.lock_outline),
                label: Text(widget.pinEnabled ? 'Обновить' : 'Включить'),
              ),
            ),
            if (widget.pinEnabled) ...[
              const SizedBox(width: 8),
              IconButton.outlined(
                tooltip: 'Отключить PIN',
                onPressed: _clearPin,
                icon: const Icon(Icons.lock_open_outlined),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        SwitchListTile(
          value: biometricEnabled,
          onChanged:
              canUseBiometrics && widget.pinEnabled ? _setBiometric : null,
          contentPadding: EdgeInsets.zero,
          title: const Text('Биометрия'),
          subtitle: Text(
            canUseBiometrics
                ? 'После PIN можно включить fingerprint/Face ID.'
                : 'Недоступно на устройстве.',
          ),
        ),
      ],
    );
  }

  Future<void> _loadBiometrics() async {
    final service = ref.read(securityServiceProvider);
    final available = await service.canUseBiometrics();
    final enabled = await service.isBiometricEnabled();
    if (!mounted) return;
    setState(() {
      canUseBiometrics = available;
      biometricEnabled = enabled;
    });
  }

  Future<void> _savePin() async {
    final pin = pinController.text.trim();
    if (pin.length < 4) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('PIN должен быть минимум 4 цифры')),
      );
      return;
    }

    await ref.read(securityServiceProvider).setPin(pin);
    pinController.clear();
    ref.invalidate(pinEnabledProvider);
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('PIN сохранён')));
  }

  Future<void> _clearPin() async {
    await ref.read(securityServiceProvider).clearPin();
    ref.invalidate(pinEnabledProvider);
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('PIN отключён')));
  }

  Future<void> _setBiometric(bool value) async {
    await ref.read(securityServiceProvider).setBiometricEnabled(value);
    setState(() => biometricEnabled = value);
  }
}

class _StatusLine extends StatelessWidget {
  const _StatusLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(icon, size: 18),
          const SizedBox(width: 8),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}
