import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../Bloc/recurring.dart';
import '../Theme/theme.dart';

class SmsReviewCount extends InheritedWidget {
  const SmsReviewCount({super.key, required this.count, required super.child});
  final int count;

  static int of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SmsReviewCount>()?.count ?? 0;

  @override
  bool updateShouldNotify(SmsReviewCount oldWidget) => count != oldWidget.count;
}

/// The same marker sits over the centred gear in the toolbar and drawer.
class SmsReviewBadge extends StatelessWidget {
  const SmsReviewBadge({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final count = SmsReviewCount.of(context);
    return Stack(
      fit: StackFit.passthrough,
      alignment: Alignment.center,
      children: [
        child,
        if (count > 0)
          Positioned.fill(
            child: IgnorePointer(
              child: Center(
                child: Transform.translate(
                  offset: const Offset(10, -10),
                  child: Semantics(
                    label: count == 1
                        ? '1 pending SMS review'
                        : '$count pending SMS reviews',
                    child: Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: const Color(0xffef4444),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Theme.of(context).colorScheme.surface,
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class SmsReviewAlerts extends StatefulWidget {
  const SmsReviewAlerts({
    super.key,
    required this.pending,
    required this.onReview,
    required this.child,
  });
  final Future<Set<String>> Function() pending;
  final VoidCallback onReview;
  final Widget child;
  @override
  State<SmsReviewAlerts> createState() => _SmsReviewAlertsState();
}

class _SmsReviewAlertsState extends State<SmsReviewAlerts>
    with WidgetsBindingObserver {
  static const _key = 'sms.announcedPendingIds';
  int _revision = 0, _count = 0;
  bool _visible = false;
  ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? _notice;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    smsRevision.addListener(_refresh);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refresh();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refresh();
    } else {
      _revision++;
    }
  }

  Future<void> _refresh() async {
    final revision = ++_revision;
    if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    try {
      final ids = await widget.pending();
      final prefs = await SharedPreferences.getInstance();
      if (!mounted || revision != _revision) return;
      final seen = prefs.getStringList(_key)?.toSet() ?? <String>{};
      final fresh = ids.any((id) => !seen.contains(id));
      if (_count != ids.length || fresh) {
        if (_visible) _notice?.close();
        _visible = false;
        _notice = null;
        setState(() => _count = ids.length);
      }
      // Keep only opaque IDs that are still waiting. A replacement at the
      // same count must still alert, even after a cold start.
      if (!fresh) {
        if (seen.length != ids.length) {
          await prefs.setStringList(_key, ids.toList());
        }
        return;
      }
      final background = Theme.of(context).colorScheme.tertiary;
      final ink = monochromeOn(background);
      late final ScaffoldFeatureController<SnackBar, SnackBarClosedReason>
      notice;
      notice = ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          onVisible: () {
            // Only the front item in the messenger queue can be closed.
            if (identical(_notice, notice)) {
              _visible = true;
            } else if (mounted) {
              notice.close();
            }
          },
          duration: const Duration(seconds: 6),
          persist: MediaQuery.accessibleNavigationOf(context),
          behavior: SnackBarBehavior.floating,
          backgroundColor: background,
          content: Text(
            _count == 1
                ? '1 SMS transaction needs review'
                : '$_count SMS transactions need review',
            style: TextStyle(color: ink, fontWeight: FontWeight.w600),
          ),
          action: SnackBarAction(
            label: 'Review',
            textColor: ink,
            onPressed: () {
              if (mounted && _count > 0) widget.onReview();
            },
          ),
        ),
      );
      _notice = notice;
      notice.closed.then((_) {
        if (identical(_notice, notice)) _notice = null;
      });
      await prefs.setStringList(_key, ids.toList());
    } on Exception {
      // Retry on resume or the next change without logging transaction data.
      debugPrint('SMS review reminder could not refresh.');
    }
  }

  @override
  void dispose() {
    smsRevision.removeListener(_refresh);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      SmsReviewCount(count: _count, child: widget.child);
}
