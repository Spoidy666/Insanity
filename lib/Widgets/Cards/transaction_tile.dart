import 'package:spring_autumn/Widgets/Custom/category_badge.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../Bloc/Settings/customization.dart';
import '../../Theme/app_type.dart';
import '../../Theme/theme.dart';
import '../../Model/transaction_model.dart';
import '../Transaction/transaction_details_dialog.dart';

TransactionModel transactionFromRow(Map<String, Object?> row) =>
    TransactionModel(
      id: row['id'] as String,
      accountId: row['account_id'] as String?,
      title: row['title'] as String,
      categoryId: row['category_id'] as String,
      notes: row['notes'] as String?,
      amount: (row['amount'] as num).toDouble(),
      type: Type.values.byName(row['type'] as String),
      method: Method.values.byName(row['method'] as String),
      transactionTimestamp: row['transaction_timestamp'] as int,
      createdAt: row['created_at'] as int,
    );

class TransactionTile extends StatelessWidget {
  const TransactionTile({
    super.key,
    required this.transaction,
    required this.categoryName,
    this.iconKey,
    required this.formatter,
    this.first = true,
    this.last = true,
    this.selected = false,
    this.onTap,
    this.onLongPress,
    this.options = const Customization(),
  });
  final Map<String, Object?> transaction;
  final String categoryName;
  final String? iconKey;
  final NumberFormat formatter;
  final bool first, last, selected;
  final VoidCallback? onTap, onLongPress;
  final Customization options;

  static final _date = DateFormat('d MMM yyyy');
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final p = options;
    final amount = (transaction['amount'] as num).toDouble();
    final expense = transaction['type'] == 'expense';
    final method = (transaction['method'] as String).toUpperCase();
    final payment = method == 'UPI'
        ? method
        : method[0] + method.substring(1).toLowerCase();
    String date() => _date.format(
      DateTime.fromMillisecondsSinceEpoch(
        transaction['transaction_timestamp'] as int,
      ),
    );
    final subtitle = switch (p[Option.subtitle]) {
      'Category' => categoryName,
      'Payment method' => payment,
      'Date' => date(),
      'Date + method' => '${date()} · $payment',
      'None' => '',
      _ => '$categoryName · $payment',
    };
    final minimal = p[Option.style] == 'Minimal';
    final single = p[Option.style] == 'Individual';
    final radius = Radius.circular(p.number(Option.radius));
    final gap = p.number(Option.spacing);
    final sign = p.enabled(Option.signs) ? (expense ? '−' : '+') : '';
    final compact = p[Option.size] == 'Compact';
    final icon = p.enabled(Option.icons) || selected;
    final bodyColor = minimal ? c.surface : c.surfaceContainer;
    return Card(
      color: selected
          ? Color.alphaBlend(c.tertiary.withValues(alpha: .14), bodyColor)
          : bodyColor,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: p.tileMargin(last),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: first || single || gap > 0 ? radius : Radius.zero,
          bottom: last || single || gap > 0 ? radius : Radius.zero,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: !last && !single && p.enabled(Option.dividers)
              ? Border(
                  bottom: BorderSide(color: c.onSurface.withValues(alpha: .08)),
                )
              : null,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: p.tileHeight),
          child: ListTile(
            minTileHeight: p.tileHeight,
            minVerticalPadding: compact ? 4 : 6,
            titleAlignment: ListTileTitleAlignment.center,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12),
            horizontalTitleGap: 10,
            minLeadingWidth: 0,
            leading: icon
                ? CategoryBadge(
                    iconKey: iconKey,
                    name: categoryName,
                    options: p,
                    selected: selected,
                    size: compact ? 34 : 42,
                  )
                : null,
            titleTextStyle: AppType.tileTitle.copyWith(color: c.onSurface),
            subtitleTextStyle: AppType.tileSubtitle.copyWith(
              color: c.onSurfaceVariant,
            ),
            title: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  transaction['title'] as String,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.tileTitle.copyWith(
                    color: c.onSurface,
                    height: 1.25,
                  ),
                ),
                if (subtitle.isNotEmpty) ...[
                  SizedBox(height: compact ? 2 : 4),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.tileSubtitle.copyWith(
                      color: c.onSurfaceVariant,
                      height: 1.25,
                    ),
                  ),
                ],
              ],
            ),
            trailing: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width * .38,
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '$sign${formatter.format(amount)}',
                  style: AppType.tileTitle.copyWith(
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: p[Option.amounts] == 'Monochrome'
                        ? c.onSurface
                        : expense
                        ? c.tileDebt
                        : c.tileGain,
                  ),
                ),
              ),
            ),
            onLongPress: onLongPress,
            onTap:
                onTap ??
                () => showTransactionDetailsDialog(
                  context,
                  transaction: transactionFromRow(transaction),
                  agreement: transaction['agreement'] as String?,
                  categoryName: categoryName,
                ),
          ),
        ),
      ),
    );
  }
}
