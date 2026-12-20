import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:iconsax/iconsax.dart';
import 'package:uuid/uuid.dart';
import '../Bloc/Settings/customization.dart';
import '../Bloc/currency/currency_cubit.dart';
import '../Bloc/savings_cubit.dart';
import '../Bloc/transactions/transaction_bloc.dart';
import '../Bloc/transactions/transaction__event.dart';
import '../Database/database_helper.dart' show refreshAccounts;
import '../Database/savings_store.dart';
import '../Model/savings.dart';
import '../Theme/app_type.dart';
import '../Theme/theme.dart';
import '../Theme/motion.dart';
import '../Widgets/Custom/choice_sheet.dart';
import '../Widgets/Custom/custom_button_one.dart';
import '../Widgets/Custom/custom_date_picker.dart';
import '../Widgets/Custom/custom_text_field.dart';
import '../Widgets/Custom/settings_panel.dart';
part 'saving_forms.dart';
part 'saving_history.dart';

const _icons = <String, IconData>{
  'reserve': Icons.savings_outlined,
  'laptop': Icons.laptop_mac_rounded,
  'bike': Icons.two_wheeler_rounded,
  'security': Icons.shield_outlined,
  'home': Icons.home_outlined,
  'travel': Icons.flight_takeoff_rounded,
  'car': Icons.directions_car_outlined,
  'education': Icons.school_outlined,
  'phone': Icons.phone_android,
  'gift': Icons.card_giftcard,
  'health': Icons.favorite_outline,
  'cash': Icons.payments_outlined,
  'bank': Icons.account_balance_outlined,
  'wallet': Icons.account_balance_wallet_outlined,
};
final _date = DateFormat('d MMM yyyy');
String _name(Enum v) => v.name[0].toUpperCase() + v.name.substring(1);
String _money(BuildContext context, int cents) =>
    context.read<CurrencyCubit>().state.moneyFormat().format(cents / 100);
String _next(BuildContext context, Overview data, Goal goal) {
  if (goal.status != GoalStatus.active) return _name(goal.status);
  if (goal.reached) return 'Target reached';
  final plan = data.plan(goal);
  if (plan == null)
    return goal.target == null
        ? 'General savings'
        : '${_money(context, goal.remaining!)} to go';
  final day = plan.due.isBefore(data.today)
      ? 'Overdue'
      : plan.due == data.today
      ? 'Due today'
      : 'Due ${_date.format(plan.due)}';
  return '$day  ·  ${_money(context, plan.amount)}';
}

enum SavingsRoute { accounts, account, goal, archived }

class SavingsNavigation extends InheritedWidget {
  final void Function(Widget, SavingsRoute) open;
  final VoidCallback close;
  const SavingsNavigation({
    super.key,
    required super.child,
    required this.open,
    required this.close,
  });
  static SavingsNavigation? of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<SavingsNavigation>();
  @override
  bool updateShouldNotify(SavingsNavigation oldWidget) => false;
}

void _push(BuildContext context, Widget page) {
  final shell = SavingsNavigation.of(context);
  if (shell != null) {
    shell.open(
      page,
      page is _Detail
          ? (page.account ? SavingsRoute.account : SavingsRoute.goal)
          : page is _Archived
          ? SavingsRoute.archived
          : SavingsRoute.accounts,
    );
    return;
  }
  Navigator.of(context).push(
    PageRouteBuilder<void>(
      transitionDuration: Motion.page(context),
      reverseTransitionDuration: Motion.page(context),
      pageBuilder: (_, __, ___) => page,
      transitionsBuilder: (_, a, __, child) => SlideTransition(
        position: Tween(
          begin: const Offset(1, 0),
          end: Offset.zero,
        ).chain(CurveTween(curve: Motion.ease)).animate(a),
        child: child,
      ),
    ),
  );
}

class _Data extends StatelessWidget {
  final Widget Function(Overview) builder;
  const _Data(this.builder);
  @override
  Widget build(BuildContext context) {
    context.watch<CurrencyCubit>();
    context.watchSection(Section.appearance);
    final cubit = context.watch<SavingsCubit>();
    return FutureBuilder<Overview>(
      future: cubit.state,
      builder: (_, s) {
        if (s.hasError)
          return Center(
            child: CustomButtonOne(text: 'Retry savings', onTap: cubit.refresh),
          );
        if (!s.hasData) return const Center(child: CircularProgressIndicator());
        return builder(s.requireData);
      },
    );
  }
}

class SavingsPage extends StatelessWidget {
  const SavingsPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    body: _Data((data) {
      final visible = data.goals
          .where((g) => g.status != GoalStatus.archived)
          .toList();
      final archived = data.goals.length - visible.length;
      final c = Theme.of(context).colorScheme;
      final radius = context.settings.number(Option.corners);
      return ListView.builder(
        key: const PageStorageKey('savings'),
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 164),
        itemCount: visible.length + 2,
        itemBuilder: (_, i) {
          if (i == 0) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(radius),
                    color: c.surfaceContainer,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Total saved',
                              style: AppType.tileTitle,
                            ),
                          ),
                          Icon(Icons.savings_outlined, color: c.tertiary),
                        ],
                      ),
                      const SizedBox(height: 6),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          _money(context, data.reserved),
                          style: const TextStyle(
                            fontSize: 36,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      _bar(data.total > 0 ? data.reserved / data.total : 0),
                      const SizedBox(height: 10),
                      Text(
                        '${_money(context, data.total - data.reserved)} available across accounts',
                        style: AppType.tileSubtitle,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                SettingsPanel(
                  children: [
                    SettingsRow(
                      title: 'Accounts',
                      icon: Icons.account_balance_wallet_outlined,
                      value: null,
                      onTap: () => _push(context, const AccountsPage()),
                    ),
                  ],
                ),
                const SettingsHeading('Savings goals'),
              ],
            );
          }
          if (i <= visible.length) return _GoalCard(visible[i - 1], data);
          return Column(
            children: [
              if (visible.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 22),
                  child: Column(
                    children: [
                      const Text(
                        'Set money aside for a purchase or build a general reserve.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 14),
                      CustomButtonOne(
                        text: 'Create savings',
                        onTap: () => showAddSavingSheet(context),
                      ),
                    ],
                  ),
                ),
              if (archived > 0)
                CustomButtonOne(
                  text: 'Archived ($archived)',
                  type: ButtonType.inline,
                  onTap: () => _push(context, const _Archived()),
                ),
            ],
          );
        },
      );
    }),
  );
}

class _Archived extends StatelessWidget {
  const _Archived();
  @override
  Widget build(BuildContext context) => _screen(
    context,
    'Archived savings',
    _Data(
      (d) => ListView(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 108),
        children: [
          for (final g in d.goals)
            if (g.status == GoalStatus.archived) _GoalCard(g, d),
          if (!d.goals.any((g) => g.status == GoalStatus.archived))
            const Center(child: Text('No archived goals')),
        ],
      ),
    ),
  );
}

Widget _screen(BuildContext context, String title, Widget body) =>
    SavingsNavigation.of(context) != null
    ? body
    : Scaffold(
        appBar: AppBar(
          title: Text(title),
          leading: IconButton(
            tooltip: 'Back',
            icon: Icon(
              Iconsax.arrow_left_2,
              color: Theme.of(context).colorScheme.onSurface,
            ),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: SafeArea(child: body),
      );
Widget _bar(double value) => Builder(
  builder: (context) {
    final c = Theme.of(context).colorScheme;
    return LinearProgressIndicator(
      value: value.clamp(0.0, 1.0),
      minHeight: 7,
      color: c.tertiary,
      backgroundColor: c.onSurface.withValues(alpha: .10),
      borderRadius: BorderRadius.circular(context.panelRadius),
    );
  },
);

class _GoalCard extends StatelessWidget {
  final Goal goal;
  final Overview data;
  final bool detail;
  const _GoalCard(this.goal, this.data, {this.detail = false});
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final plan = data.plan(goal);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: c.surfaceContainer,
        borderRadius: BorderRadius.circular(context.panelRadius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: detail ? null : () => _push(context, _Detail(goal.id)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    SettingsIcon(_icons[goal.icon]!),
                    const SizedBox(width: 12),
                    Expanded(child: Text(goal.name, style: AppType.heading)),
                    if (!detail) const Icon(Icons.chevron_right_rounded),
                  ],
                ),
                const SizedBox(height: 14),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(_money(context, goal.saved), style: AppType.pageTitle),
                    if (goal.target != null)
                      Text(
                        ' / ${_money(context, goal.target!)}',
                        style: AppType.tileSubtitle.copyWith(
                          color: c.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
                if (goal.target != null) ...[
                  const SizedBox(height: 9),
                  _bar(goal.progress),
                ],
                const SizedBox(height: 10),
                Text(
                  _next(context, data, goal),
                  style: AppType.tileSubtitle.copyWith(
                    color: plan != null && plan.due.isBefore(data.today)
                        ? c.error
                        : c.onSurfaceVariant,
                  ),
                ),
                if (detail && plan != null)
                  Text(
                    '${_name(goal.frequency)}${plan.completion == null ? '' : ' · ${goal.deadline == null ? "Estimated" : "Target"} ${_date.format(plan.completion!)}'}',
                    style: AppType.tileSubtitle,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class AccountsPage extends StatefulWidget {
  const AccountsPage({super.key});
  @override
  State<AccountsPage> createState() => _AccountsPageState();
}

class _AccountsPageState extends State<AccountsPage> {
  String filter = 'All';
  bool matches(Account a) => a.archived
      ? filter == 'Archived'
      : filter == 'All' || filter == a.kind.name;
  @override
  Widget build(BuildContext context) => _screen(
    context,
    'Accounts',
    _Data(
      (data) => ListView(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 108),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(
                context.settings.number(Option.corners),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Total across accounts',
                  style: AppType.tileSubtitle,
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    _money(context, data.total),
                    style: AppType.pageTitle,
                  ),
                ),
                const SizedBox(height: 14),
                _bar(data.total > 0 ? data.reserved / data.total : 0),
                const SizedBox(height: 12),
                for (final item in [
                  ('Available', data.total - data.reserved),
                  ('In savings', data.reserved),
                ])
                  Row(
                    children: [
                      Expanded(child: Text(item.$1)),
                      Flexible(
                        child: FittedBox(
                          child: Text(
                            _money(context, item.$2),
                            style: AppType.tileTitle,
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          ChoiceField<String>(
            title: 'Show accounts',
            value: filter,
            choices: const {
              'All': 'All active accounts',
              'cash': 'Cash',
              'bank': 'Banks',
              'wallet': 'Digital wallets',
              'Archived': 'Archived accounts',
            },
            onChanged: (v) => setState(() => filter = v),
          ),
          const SettingsHeading('Balances'),
          if (!data.accounts.any(matches))
            const Text('No accounts in this group.')
          else
            SettingsPanel(
              children: [
                for (final a in data.accounts.where(matches))
                  SettingsRow(
                    icon: _icons[a.icon],
                    title: a.name,
                    value: _money(context, a.balance),
                    onTap: () => _push(context, _Detail(a.id, account: true)),
                  ),
              ],
            ),
          const SizedBox(height: 16),
          CustomButtonOne(
            text: 'Add account',
            icon: Icons.add,
            onTap: () => _form(context, const _Editor(_Action.account)),
          ),
          const SizedBox(height: 10),
          CustomButtonOne(
            text: 'Transfer',
            type: ButtonType.secondary,
            icon: Icons.swap_horiz_rounded,
            onTap: () => _form(context, _Editor(_Action.transfer, data: data)),
          ),
        ],
      ),
    ),
  );
}
