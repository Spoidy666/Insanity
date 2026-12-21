import 'package:spring_autumn/Bloc/Settings/customization.dart';
import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';
import 'package:intl/intl.dart';
import '../../Model/transaction_model.dart';
import '../../Theme/app_type.dart';
import '../../Theme/motion.dart';
import '../../Theme/theme.dart';
import 'custom_button_one.dart';

// A dismissed sheet returns null. An explicit "All time" clears the filter.
typedef _Choice = ({DateFilter? filter});

class DateFilterButton extends StatelessWidget {
  const DateFilterButton({
    super.key,
    required this.filter,
    required this.onChanged,
  });
  final DateFilter? filter;
  final ValueChanged<DateFilter?> onChanged;

  @override
  Widget build(BuildContext context) {
    final current = filter;
    return CustomButtonOne(
      type: ButtonType.inline,
      icon: Iconsax.calendar_edit,
      foreground: monochromeOn(Theme.of(context).scaffoldBackgroundColor),
      background: Theme.of(
        context,
      ).colorScheme.onSurface.withValues(alpha: .06),
      trailing: const Icon(Icons.expand_more_rounded, size: 17),
      text: current == null
          ? 'All time'
          : DateFormat(
              current.mode == DateFilterMode.day ? 'd MMM yyyy' : 'MMM yyyy',
            ).format(current.date),
      onLongPress: () => onChanged(null),
      onTap: () async {
        final result = await _open(
          context,
          current?.date ?? DateTime.now(),
          current?.mode ?? DateFilterMode.day,
        );
        if (context.mounted && result != null) onChanged(result.filter);
      },
    );
  }
}

Future<DateTime?> pickTransactionDate(
  BuildContext context,
  DateTime initial,
) async => (await _open(context, initial, null))?.filter?.date;

Future<DateTime?> pickSavingsDeadline(
  BuildContext context,
  DateTime initial,
) async => (await _open(context, initial, null, future: true))?.filter?.date;
Future<DateTime?> pickScheduleStart(
  BuildContext context,
  DateTime initial, {
  String label = 'First date',
}) async => (await _open(
  context,
  initial,
  null,
  future: true,
  futureLabel: label,
))?.filter?.date;
Future<_Choice?> _open(
  BuildContext context,
  DateTime initial,
  DateFilterMode? mode, {
  bool future = false,
  String futureLabel = 'Target date',
}) => showModalBottomSheet<_Choice>(
  context: context,
  useSafeArea: true,
  isScrollControlled: true,
  constraints: const BoxConstraints(maxWidth: 440),
  sheetAnimationStyle: Motion.sheet(context),
  backgroundColor: Theme.of(context).colorScheme.surface,
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(
      top: Radius.circular(context.settings.number(Option.corners)),
    ),
  ),
  builder: (_) => _DateSheet(
    initial: initial,
    mode: mode,
    future: future,
    futureLabel: futureLabel,
  ),
);

class _DateSheet extends StatefulWidget {
  const _DateSheet({
    required this.initial,
    required this.mode,
    required this.future,
    required this.futureLabel,
  });
  final bool future;
  final String futureLabel;
  final DateTime initial;
  final DateFilterMode? mode;
  @override
  State<_DateSheet> createState() => _DateSheetState();
}

class _DateSheetState extends State<_DateSheet> {
  late final first = widget.future
      ? DateUtils.dateOnly(DateTime.now())
      : DateTime(2000);
  late final today = widget.future
      ? DateTime(2200)
      : DateUtils.dateOnly(DateTime.now());
  late DateTime date = DateUtils.dateOnly(
    widget.initial.isBefore(first)
        ? first
        : widget.initial.isAfter(today)
        ? today
        : widget.initial,
  );
  late DateFilterMode mode = widget.mode ?? DateFilterMode.day;
  final form = GlobalKey<FormState>();
  bool typing = false;
  bool get byMonth => mode == DateFilterMode.month;
  bool get filtering => widget.mode != null;

  void submit() {
    if (typing) {
      if (!form.currentState!.validate()) return;
      form.currentState!.save();
    }
    Navigator.pop<_Choice>(context, (
      filter: DateFilter(
        byMonth ? DateTime(date.year, date.month) : date,
        mode,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final accent = c.tertiary;
    final ink = monochromeOn(accent);
    final title = byMonth
        ? DateFormat.yMMMM().format(date)
        : DateFormat('EEE, d MMM yyyy').format(date);
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: c.onSurface.withValues(alpha: .2),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.future
                              ? widget.futureLabel
                              : filtering
                              ? 'Filter by date'
                              : 'Transaction date',
                          style: theme.textTheme.bodySmall,
                        ),
                        Text(title, style: AppType.pageTitle),
                      ],
                    ),
                  ),
                  if (!byMonth)
                    IconButton(
                      tooltip: typing ? 'Show calendar' : 'Enter date',
                      icon: Icon(typing ? Iconsax.calendar_1 : Iconsax.edit_2),
                      onPressed: () => setState(() => typing = !typing),
                    ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (filtering)
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: c.surfaceContainer,
                    borderRadius: BorderRadius.circular(context.panelRadius),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Row(
                      children: [
                        for (final option in DateFilterMode.values)
                          Expanded(
                            child: Semantics(
                              selected: mode == option,
                              child: CustomButtonOne(
                                type: ButtonType.segment,
                                selected: mode == option,
                                text: option == DateFilterMode.day
                                    ? 'Day'
                                    : 'Month',
                                onTap: () => setState(() {
                                  mode = option;
                                  typing = false;
                                }),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              if (typing)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 22),
                  child: Form(
                    key: form,
                    child: InputDatePickerFormField(
                      firstDate: first,
                      lastDate: today,
                      initialDate: date,
                      autofocus: true,
                      onDateSaved: (value) => date = value,
                      onDateSubmitted: (value) {
                        date = value;
                        submit();
                      },
                    ),
                  ),
                )
              else if (byMonth)
                _months(c)
              else
                Theme(
                  data: theme.copyWith(
                    colorScheme: c.copyWith(primary: accent, onPrimary: ink),
                    datePickerTheme: DatePickerThemeData(
                      weekdayStyle: AppType.tileSubtitle,
                      dayStyle: AppType.tileTitle,
                      dayShape: WidgetStatePropertyAll(
                        RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            context.panelRadius,
                          ),
                        ),
                      ),
                      todayBorder: BorderSide(color: accent),
                    ),
                  ),
                  child: CalendarDatePicker(
                    initialDate: date,
                    firstDate: first,
                    lastDate: today,
                    onDateChanged: (value) => setState(() => date = value),
                  ),
                ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: CustomButtonOne(
                      type: ButtonType.secondary,
                      text: filtering ? 'All time' : 'Cancel',
                      onTap: () => Navigator.pop<_Choice>(
                        context,
                        filtering ? (filter: null) : null,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: CustomButtonOne(
                      text: filtering ? 'Apply' : 'Select',
                      background: accent,
                      onTap: submit,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _months(ColorScheme c) {
    void year(int next) => setState(
      () => date = DateTime(
        next,
        next == today.year && date.month > today.month
            ? today.month
            : date.month,
      ),
    );
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              tooltip: 'Previous year',
              onPressed: date.year > first.year
                  ? () => year(date.year - 1)
                  : null,
              icon: const Icon(Icons.chevron_left),
            ),
            Text('${date.year}', style: AppType.heading),
            IconButton(
              tooltip: 'Next year',
              onPressed: date.year < today.year
                  ? () => year(date.year + 1)
                  : null,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        for (int row = 0; row < 4; row++)
          Row(
            children: [
              for (int month = row * 3 + 1; month <= row * 3 + 3; month++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(3),
                    child: Semantics(
                      selected: date.month == month,
                      child: CustomButtonOne(
                        text: DateFormat.MMM().format(
                          DateTime(date.year, month),
                        ),
                        type: date.month == month
                            ? ButtonType.normal
                            : ButtonType.secondary,
                        background: date.month == month
                            ? c.tertiary
                            : c.surfaceContainer,
                        onTap: DateTime(date.year, month).isAfter(today)
                            ? null
                            : () => setState(
                                () => date = DateTime(date.year, month),
                              ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}
