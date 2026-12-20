import 'package:spring_autumn/Widgets/Custom/custom_date_picker.dart';
import 'package:spring_autumn/Theme/motion.dart';
import 'package:flutter/material.dart';
import 'package:spring_autumn/Widgets/Graphs/chart_panel.dart';
import 'package:spring_autumn/Widgets/modern_type_tab.dart';
import 'package:spring_autumn/Widgets/Graphs/line_chart.dart';
import 'package:spring_autumn/Model/transaction_model.dart';
import 'package:spring_autumn/Widgets/Custom/custom_scroll_physics.dart';

class VisualRepresentationPage extends StatefulWidget {
  const VisualRepresentationPage({super.key});

  @override
  State<VisualRepresentationPage> createState() =>
      _VisualRepresentationPageState();
}

class _VisualRepresentationPageState extends State<VisualRepresentationPage> {
  Type selectedType = Type.expense;
  late final PageController _pageController;

  DateFilter? selectedFilter;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: selectedType.index);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          const SizedBox(height: 8),
          TypeToggleTab(
            selected: selectedType,
            onChanged: (type) {
              setState(() => selectedType = type);
              if (MediaQuery.disableAnimationsOf(context)) {
                _pageController.jumpToPage(type.index);
                return;
              }
              _pageController.animateToPage(
                type.index,
                duration: Motion.page(context),
                curve: Curves.easeInOutCubic,
              );
            },
          ),

          const SizedBox(height: 8),

          DateFilterButton(
            filter: selectedFilter,
            onChanged: (filter) => setState(() => selectedFilter = filter),
          ),

          const SizedBox(height: 12),
          Expanded(
            child: PageView(
              controller: _pageController,
              onPageChanged: (index) {
                setState(() => selectedType = Type.values[index]);
              },
              children: [
                ChartsSection(type: Type.income, dateFilter: selectedFilter),
                ChartsSection(type: Type.expense, dateFilter: selectedFilter),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class ChartsSection extends StatelessWidget {
  final Type type;
  final DateFilter? dateFilter;

  const ChartsSection({
    super.key,
    required this.type,
    required this.dateFilter,
  });

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      physics: const BouncingScrollPhysicsModified(),
      key: PageStorageKey(type),
      itemCount: 3,
      itemBuilder: (context, index) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: switch (index) {
          0 => ChartPanel(type: type, filter: dateFilter, bars: false),
          1 => ChartPanel(type: type, filter: dateFilter, bars: true),
          _ => ExpenseLineChartCard(type: type, filter: dateFilter),
        },
      ),
    );
  }
}
