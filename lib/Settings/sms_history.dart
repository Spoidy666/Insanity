part of 'sms_entry_page.dart';

const _retention = {
  7: '7 days',
  30: '30 days',
  90: '90 days',
  180: '180 days',
  0: 'Forever',
};
const _clearLabels = {
  SmsClear.processed: 'Clear all processed history',
  SmsClear.rejected: 'Clear rejected history',
  SmsClear.removed: 'Clear entries with deleted transactions',
};

Future<bool> _confirmSms(
  BuildContext context,
  String title,
  String message,
  String action,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        scrollable: true,
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

extension _HistoryActions on _SmsEntryPageState {
  Future<void> clearHistory(SmsClear scope, {String? id}) => run(() async {
    final title = id == null
        ? _clearLabels[scope]!
        : 'Delete this history entry';
    if (await _confirmSms(
      context,
      '$title?',
      'This permanently removes the selected detection history. Pending reviews, saved transactions, notes and mappings stay intact. Duplicate checks keep limited identifiers for 30 days.',
      'Delete',
    )) {
      await _store.clear(scope, id: id);
    }
  });

  Future<void> chooseRetention() => run(() async {
    final next = await chooseOption<int>(
      context,
      title: 'Keep processed history for',
      choices: _retention,
      selected: days,
    );
    if (!mounted || next == null || next == days) return;
    if (next > 0 &&
        (days == 0 || next < days) &&
        !await _confirmSms(
          context,
          'Remove older history?',
          'Processed entries older than $next days will be deleted now and during future cleanups. Pending reviews and ledger transactions stay intact.',
          'Apply',
        )) {
      return;
    }
    await _store.prune(days: next);
  });

  Widget historyPanel() {
    final size = bytes < 1024
        ? '$bytes B'
        : bytes < 1048576
        ? '${(bytes / 1024).toStringAsFixed(1)} KB'
        : '${(bytes / 1048576).toStringAsFixed(1)} MB';
    return SettingsPanel(
      children: [
        SettingsRow(
          icon: Icons.storage_rounded,
          title: 'Estimated history size',
          value: size,
        ),
        SettingsRow(
          icon: Icons.schedule_rounded,
          title: 'Keep processed history for',
          value: _retention[days],
          onTap: chooseRetention,
        ),
        ExpansionTile(
          title: const Text('Clear history'),
          leading: const SettingsIcon(Icons.delete_outline_rounded),
          children: [
            for (final scope in SmsClear.values)
              SettingsRow(
                title: _clearLabels[scope]!,
                danger: true,
                onTap: () => clearHistory(scope),
              ),
          ],
        ),
        const Padding(
          padding: EdgeInsets.all(14),
          child: Text(
            'Cleanup runs when the database opens or a payment SMS arrives. Pending reviews are kept. The estimate excludes ledger notes, database overhead and the 30-day duplicate check records.',
            style: AppType.tileSubtitle,
          ),
        ),
      ],
    );
  }

  List<Widget> bankGroups() {
    final groups = <(String, String, String), List<String>>{};
    for (final link in links) {
      final sender = link['sender'] as String;
      final key = (
        smsSenderGroup(sender),
        link['suffix'] as String,
        link['account'] as String,
      );
      (groups[key] ??= []).add(sender);
    }
    return [
      for (final group in groups.entries)
        _BankSenders(
          key: ValueKey(group.key),
          group: group.key.$1,
          suffix: group.key.$2,
          account: group.key.$3,
          senders: group.value,
          run: run,
        ),
    ];
  }
}

class _BankSenders extends StatelessWidget {
  const _BankSenders({
    super.key,
    required this.group,
    required this.suffix,
    required this.account,
    required this.senders,
    required this.run,
  });
  final String group, suffix, account;
  final List<String> senders;
  final Future<void> Function(Future<void> Function()) run;

  @override
  Widget build(BuildContext context) {
    final eligible = group.startsWith('**-');
    final shared = eligible && senders.contains(group);
    final exact = senders.where((s) => !eligible || s != group).toList();
    final bank = eligible ? group.substring(3) : group;
    return ExpansionTile(
      title: Text(activeAccounts[account] ?? 'Unavailable account'),
      subtitle: Text(
        '$bank  /  XX$suffix\n${shared ? "All two-letter prefixes" : "${exact.length} linked sender${exact.length == 1 ? "" : "s"}"}',
      ),
      children: [
        if (eligible)
          CustomToggle(
            title: const Text('Match sender prefixes'),
            subtitle: Text(
              'Accept any two-letter prefix for $bank and XX$suffix.',
            ),
            value: shared,
            onChanged: (v) => run(() async {
              if (v &&
                  !await _confirmSms(
                    context,
                    'Trust other $bank prefixes?',
                    'Any two-letter prefix ending in -$bank with account XX$suffix can match this account. SMS senders can be spoofed. Only enable this if you recognise the bank and account.',
                    'Allow prefixes',
                  )) {
                return;
              }
              await _store.setGroup(group, suffix, account, v);
            }),
          ),
        for (final sender in exact)
          ListTile(
            title: Text(sender),
            trailing: IconButton(
              tooltip: 'Remove link',
              icon: const Icon(Icons.link_off),
              onPressed: () => run(() async {
                if (shared &&
                    !await _confirmSms(
                      context,
                      'Remove exact link?',
                      'Prefix matching still includes $sender. Turn off prefix matching to allow only exact links.',
                      'Remove',
                    )) {
                  return;
                }
                await ledgerDatabase.delete(
                  'sms_links',
                  where: 'account=? AND sender=? AND suffix=?',
                  whereArgs: [account, sender, suffix],
                );
              }),
            ),
          ),
      ],
    );
  }
}
