import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../Bloc/recurring.dart';
import '../Bloc/currency/currency_cubit.dart';
import '../Bloc/transactions/transaction_bloc.dart';
import '../Bloc/transactions/transaction_event.dart';
import '../Database/database_helper.dart';
import '../Database/recurring_store.dart';
import '../Database/sms_store.dart';
import '../Model/savings.dart';
import '../Theme/app_type.dart';
import '../Theme/motion.dart';
import '../Widgets/Custom/choice_sheet.dart';
import '../Widgets/Custom/custom_button_one.dart';
import '../Widgets/Custom/custom_text_field.dart';
import '../Widgets/Custom/custom_toggle.dart';
import '../Widgets/Custom/settings_panel.dart';
import '../Widgets/Transaction/transaction_controls.dart';
import '../Widgets/Transaction/release_sheet.dart';

part 'sms_entry_forms.dart';

const _modes = {'off': 'Disabled', 'assist': 'Assisted', 'auto': 'Automatic'};
const _notes = {'short': 'Condensed', 'full': 'Full SMS', 'none': 'No notes'};
const _states = {
  'pending': 'Pending review',
  'automatic': 'Automatically recorded',
  'approved': 'Approved',
  'transfer': 'Matched transfers',
  'rejected': 'Rejected',
};
const _privacy =
    'Android grants access to incoming SMS, including personal messages. Insanity filters them on this device and discards unrelated texts. It does not scan old messages, app notifications or bank statements. Full notes can include balances and may appear in exports.';
String _senderLabel(RowData row) => row['suffix'] == ''
    ? row['sender'] as String
    : '${row['sender']} · XX${row['suffix']}';

SmsStore get _store => SmsStore(ledgerDatabase);

Future<void> _form(BuildContext context, Widget child) =>
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      sheetAnimationStyle: Motion.sheet(context),
      builder: (_) => child,
    );

class SmsPermissionHelp extends StatelessWidget {
  const SmsPermissionHelp({
    super.key,
    required this.allowed,
    required this.denied,
    required this.openSettings,
  });
  final bool allowed;
  final bool denied;
  final VoidCallback openSettings;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Padding(
        padding: EdgeInsets.fromLTRB(14, 14, 14, 6),
        child: Row(
          children: [
            SettingsIcon(Icons.warning_amber_rounded),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'Android restrictions and SMS privacy',
                style: AppType.tileTitle,
              ),
            ),
          ],
        ),
      ),
      const Padding(
        padding: EdgeInsets.symmetric(horizontal: 14),
        child: Text(
          'Android may restrict SMS access for apps installed from an APK. This permission can expose private messages and verification codes, even when you only want to track payments. Only grant access if you trust the app and its source.',
          style: AppType.tileSubtitle,
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
        child: Text(
          allowed
              ? 'SMS permission is granted. Disabling SMS Entry stops detection but leaves the Android permission in place.'
              : denied
              ? 'SMS access was not granted. You can still enter transactions manually.'
              : 'SMS access is optional. You can keep using manual entry without granting it.',
          style: AppType.tileSubtitle,
        ),
      ),
      ExpansionTile(
        key: ValueKey((allowed, denied)),
        initiallyExpanded: denied && !allowed,
        title: Text(
          allowed
              ? 'Manage access and restricted settings'
              : 'If Android blocks SMS access',
          style: AppType.tileTitle,
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Stop if someone contacts you unexpectedly, pressures you to change security settings or promises a reward. Verify where the APK came from. Never share a verification code or PIN.',
            style: AppType.tileSubtitle,
          ),
          const SizedBox(height: 10),
          const Text(
            'If Android shows “Restricted settings”',
            style: AppType.tileTitle,
          ),
          const SizedBox(height: 4),
          const Text(
            '1. Open Settings → Apps → Insanity. You may need to select See all apps first.\n2. If you trust this installation, open More (⋮) → Allow restricted settings and follow the prompts.\n3. Return here and choose Assisted to review each detection before recording it.',
            style: AppType.tileSubtitle,
          ),
          const SizedBox(height: 10),
          const Text(
            'Allowing restricted settings and granting SMS permission are separate steps. Menus vary, and the installer may still block access. If the option is missing, you can leave SMS Entry disabled.',
            style: AppType.tileSubtitle,
          ),
          const SizedBox(height: 12),
          const Text('Revoke access', style: AppType.tileTitle),
          const SizedBox(height: 4),
          const Text(
            'Open app info → Permissions → SMS → Don’t allow. This stops access to new messages. Previously saved transactions and notes remain on your device.',
            style: AppType.tileSubtitle,
          ),
          TextButton.icon(
            onPressed: openSettings,
            icon: const Icon(Icons.open_in_new),
            label: const Text('Open app info'),
          ),
        ],
      ),
    ],
  );
}

class SmsEntryPage extends StatefulWidget {
  const SmsEntryPage({super.key});
  @override
  State<SmsEntryPage> createState() => _SmsEntryPageState();
}

class _SmsEntryPageState extends State<SmsEntryPage>
    with WidgetsBindingObserver {
  bool allowed = false, missed = false, busy = false;
  bool permissionDenied = false;
  String? pendingMode, error;
  RowData? options;
  Map<String, int> counts = {};
  List<RowData> links = [], merchants = [], entries = [];
  String section = 'pending';
  int limit = 20, revision = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    smsRevision.addListener(load);
    load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    smsRevision.removeListener(load);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) load();
  }

  Future<void> load() async {
    final token = ++revision;
    try {
      final ok =
          Platform.isAndroid &&
          await reminders.invokeMethod<bool>('smsAllowed') == true;
      final failed =
          Platform.isAndroid &&
          await reminders.invokeMethod<bool>('smsMissed') == true;
      if (!mounted || revision != token) return;
      final waiting = pendingMode;
      pendingMode = null;
      if (ok && waiting != null) await setMode(waiting);
      final db = ledgerDatabase;
      final settings = (await db.query('sms_options')).single;
      final totals = await db.rawQuery(
        'SELECT state,COUNT(*) n FROM sms_entries GROUP BY state',
      );
      final accounts = await db.query('sms_links', orderBy: 'sender,suffix');
      final names = await db.rawQuery(
        """SELECT m.*, (SELECT GROUP_CONCAT(alias,', ') FROM sms_aliases a WHERE a.merchant=m.merchant) aliases FROM sms_merchants m ORDER BY m.merchant""",
      );
      final items = await db.rawQuery(
        """SELECT e.*,t.title recordedTitle FROM sms_entries e LEFT JOIN transactions t ON e.ledger=t.id WHERE e.state=? ORDER BY e.received DESC LIMIT ?""",
        [section, limit],
      );
      if (!mounted || token != revision) return;
      setState(() {
        allowed = ok;
        if (ok || waiting != null) permissionDenied = !ok;
        missed = failed;
        options = settings;
        error = null;
        counts = {for (final r in totals) r['state'] as String: r['n'] as int};
        links = accounts;
        merchants = names;
        entries = items;
      });
    } catch (_) {
      if (mounted)
        setState(() => error = 'Could not load SMS Entry. Tap to retry.');
    }
  }

  Future<void> setMode(String mode) async {
    if (mode == 'off') {
      await _store.option('mode', 'off');
      await reminders.invokeMethod<void>('smsEnabled', false);
    } else {
      await reminders.invokeMethod<void>('smsEnabled', true);
      await _store.option('mode', mode);
    }
  }

  Future<void> run(Future<void> Function() action) async {
    if (busy) return;
    busy = true;
    try {
      await action();
      if (mounted && pendingMode == null) await load();
    } catch (_) {
      pendingMode = null;
      if (mounted)
        setState(() => error = 'Could not save the change. Tap to reload.');
    } finally {
      busy = false;
    }
  }

  Future<void> configure() async {
    final next = await chooseOption(
      context,
      title: 'Entry mode',
      selected: options?['mode'] as String?,
      choices: _modes,
    );
    if (!mounted || next == null) return;
    if (next == 'off') {
      pendingMode = null;
      return setMode(next);
    }
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        scrollable: true,
        title: Text(_modes[next]!),
        content: Text(
          '$_privacy\n\n${next == "auto" ? "Recognized payments can change your ledger without review. SMS senders can be spoofed. Only link senders you trust." : "Review each detection before it changes your ledger."}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    if (!mounted || yes != true) return;
    if (await reminders.invokeMethod<bool>('smsAllowed') == true) {
      await setMode(next);
    } else {
      pendingMode = next;
      await reminders.invokeMethod<void>('smsPermission');
    }
  }

  Future<void> edit(RowData row, bool mapping) async {
    final cats = await getAllCategories();
    if (!mounted) return;
    final matches =
        mapping || row['currency'] != context.read<CurrencyCubit>().state.code
        ? <RowData>[]
        : await _store.matches(row);
    if (!mounted) return;
    await _form(
      context,
      SmsEditor(
        matches: matches,
        row: row,
        mapping: mapping,
        categories: {
          for (final c in cats) c['id'] as String: c['name'] as String,
        },
      ),
    );
    if (mounted) await load();
  }

  @override
  Widget build(BuildContext context) {
    final settings = options;
    if (error != null)
      return Center(
        child: TextButton(onPressed: load, child: Text(error!)),
      );
    if (settings == null)
      return const Center(child: CircularProgressIndicator());
    final mode = settings['mode'] as String;
    final total = counts[section] ?? 0;
    return RefreshIndicator(
      onRefresh: load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 120),
        children: [
          SettingsPanel(
            children: [
              SettingsRow(
                icon: Icons.sms_outlined,
                title: 'Entry mode',
                value: _modes[mode],
                onTap: () => run(configure),
              ),
              SettingsRow(
                icon: Icons.shield_outlined,
                title: 'SMS permission',
                value: allowed ? 'Granted' : 'Not granted',
                onTap: !allowed ? () => run(configure) : null,
              ),
              SmsPermissionHelp(
                allowed: allowed,
                denied: permissionDenied,
                openSettings: () =>
                    run(() => reminders.invokeMethod<void>('smsAppInfo')),
              ),
              SettingsRow(
                icon: Icons.notes_outlined,
                title: 'Transaction notes',
                value: _notes[settings['notes']],
                onTap: () => run(() async {
                  final v = await chooseOption(
                    context,
                    title: 'Transaction notes',
                    selected: settings['notes'] as String,
                    choices: _notes,
                  );
                  if (v != null) await _store.option('notes', v);
                }),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            mode == 'off'
                ? 'SMS detection is off. Choose Assisted to review each payment first.'
                : !allowed
                ? 'Detection paused. Grant permission to receive new messages.'
                : mode == 'auto'
                ? 'Only recognized payments from linked accounts can post automatically. Check uncertain entries below.'
                : 'Approve individual payments before they affect your balances.',
            style: AppType.tileSubtitle,
          ),
          if (missed)
            TextButton(
              onPressed: () =>
                  run(() => reminders.invokeMethod<void>('smsDismiss')),
              child: const Text(
                'A message could not be processed. Check your ledger. Dismiss',
              ),
            ),
          const SettingsHeading('Detected transactions'),
          SettingsPanel(
            children: [
              SettingsRow(
                title: _states[section]!,
                value: '$total',
                icon: Icons.inbox_outlined,
                onTap: () async {
                  final next = await chooseOption(
                    context,
                    title: 'Detected transactions',
                    selected: section,
                    choices: {
                      for (final s in _states.entries)
                        s.key: '${s.value} (${counts[s.key] ?? 0})',
                    },
                  );
                  if (!mounted || next == null) return;
                  setState(() {
                    section = next;
                    entries = [];
                    limit = 20;
                  });
                  await load();
                },
              ),
            ],
          ),
          if (entries.isEmpty)
            const Padding(
              padding: EdgeInsets.all(14),
              child: Text('No entries here yet.', style: AppType.tileSubtitle),
            ),
          for (final row in entries)
            ListTile(
              title: Text(
                (row['recordedTitle'] ?? row['title']) as String,
                style: AppType.tileTitle,
              ),
              subtitle: Text(
                [
                  '${row['currency']} ${((row['cents'] as int) / 100).toStringAsFixed(2)} · ${DateFormat.yMMMd().format(DateTime.fromMillisecondsSinceEpoch(row['at'] as int))}',
                  _senderLabel(row),
                  if (section == 'pending' && row['reason'] != '')
                    row['reason'] as String,
                  if ((section == 'approved' || section == 'automatic') &&
                      row['ledger'] == null)
                    'Ledger entry removed',
                ].join('\n'),
              ),
              trailing: section == 'pending'
                  ? const Icon(Icons.chevron_right)
                  : null,
              onTap: section == 'pending' ? () => edit(row, false) : null,
            ),
          if (entries.length < total)
            TextButton(
              onPressed: () {
                limit += 20;
                load();
              },
              child: const Text('Show more'),
            ),
          const SettingsHeading('Account identification'),
          SettingsPanel(
            children: [
              for (final link in links)
                ListTile(
                  title: Text(
                    activeAccounts[link['account']] ?? 'Unavailable account',
                  ),
                  subtitle: Text("${link['sender']} · XX${link['suffix']}"),
                  trailing: IconButton(
                    tooltip: 'Remove link',
                    icon: const Icon(Icons.link_off),
                    onPressed: () => run(() async {
                      await ledgerDatabase.delete(
                        'sms_links',
                        where: 'account=? AND sender=? AND suffix=?',
                        whereArgs: [
                          link['account'],
                          link['sender'],
                          link['suffix'],
                        ],
                      );
                    }),
                  ),
                ),
              SettingsRow(
                title: 'Link bank account',
                icon: Icons.add,
                onTap: () async {
                  await _form(context, const SmsLinkSheet());
                  if (mounted) await load();
                },
              ),
            ],
          ),
          const SettingsHeading('Merchant mappings'),
          if (merchants.isEmpty)
            const Text(
              'Merchants appear here after their first detection.',
              style: AppType.tileSubtitle,
            )
          else
            SettingsPanel(
              children: [
                for (final m in merchants)
                  SettingsRow(
                    title: m['merchant'] as String,
                    value: m['title'] as String? ?? 'Suggested title',
                    onTap: () => edit(m, true),
                  ),
              ],
            ),
          const SettingsHeading('Privacy'),
          const Text(_privacy, style: AppType.tileSubtitle),
          const SizedBox(height: 8),
          const Text(
            'Turning detection off stops new processing. To revoke permission, use Android app settings. No bank payment is made by Insanity.',
            style: AppType.tileSubtitle,
          ),
        ],
      ),
    );
  }
}
