import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

import '../../../../core/presentation/desktop_scaffolds.dart';
import '../../../../core/presentation/eduma_icons.dart';
import '../../../../core/presentation/eduma_link.dart';
import '../../../auth/data/auth_api.dart';
import '../../../library/logic/library_actions.dart';
import '../../../main/logic/main_actions.dart';
import '../../../main/presentation/widgets/app_tab_shell.dart';
import '../../../main/presentation/widgets/main_home_notices.dart';
import '../../../profile/logic/profile_actions.dart';
import '../../../streak/data/streak_models.dart';

/// 30-day Study Activity, Heatmap & Reading Analytics (`/activity`).
class ActivityPage extends StatefulComponent {
  const ActivityPage({super.key});

  @override
  State<ActivityPage> createState() => _ActivityPageState();
}

class _ActivityPageState extends State<ActivityPage> {
  EdumaSession? _session = MainActions.currentSession;
  bool _loadingSession = MainActions.currentSession == null;
  String? _sessionError;
  bool _loading = true;
  String? _error;

  ProfileStats _stats = const ProfileStats();
  StreakSummaryData _streak = const StreakSummaryData();
  List<LibraryReadingDay> _readingDays = const [];

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _loadingSession = _session == null;
      _loading = true;
      _sessionError = null;
      _error = null;
    });
    try {
      final session = await MainActions.restoreSession();
      if (!mounted) return;
      if (session == null) {
        setState(() => _session = null);
        return;
      }
      setState(() => _session = session);
      final since = DateTime.now().subtract(const Duration(days: 30)).toUtc().toIso8601String().substring(0, 10);
      final results = await Future.wait<Object?>([
        ProfileActions.loadStats(),
        EdumaAuthApi.instance
            .getAuthenticated('/streaks/me', queryParameters: const {'days': '30'})
            .then(StreakSummaryData.fromPayload)
            .catchError((_) => const StreakSummaryData()),
        LibraryActions.loadReadingDays(since: since),
      ]);
      if (!mounted) return;
      setState(() {
        _stats = results[0] as ProfileStats;
        _streak = results[1] as StreakSummaryData;
        _readingDays = results[2] as List<LibraryReadingDay>;
      });
    } on AuthApiException catch (err) {
      if (!mounted) return;
      setState(() => _error = err.message);
    } finally {
      if (mounted) {
        setState(() {
          _loadingSession = false;
          _loading = false;
        });
      }
    }
  }

  List<_HeatmapDay> _buildLast30Days() {
    final streakMinutes = <String, int>{
      for (final d in _streak.days) d.date: d.minutes,
    };
    final readSeconds = <String, int>{
      for (final r in _readingDays) r.date: r.seconds,
    };
    final today = DateTime.now();
    final out = <_HeatmapDay>[];
    for (var offset = 29; offset >= 0; offset--) {
      final dt = DateTime(today.year, today.month, today.day).subtract(Duration(days: offset));
      final key =
          '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
      final mins = (streakMinutes[key] ?? 0) + ((readSeconds[key] ?? 0) ~/ 60);
      out.add(_HeatmapDay(dateKey: key, totalMinutes: mins));
    }
    return out;
  }

  @override
  Component build(BuildContext context) {
    final heatmap = _buildLast30Days();
    final activeDays = heatmap.where((d) => d.totalMinutes > 0).toList().reversed.toList();

    return adaptivePageScaffold(
      title: 'Study activity',
      subtitle: 'Last 30 days of reading and practice',
      maxWidth: 920,
      showEdges: false,
      fullBleed: true,
      fallbackHref: '/profile',
      trailing: button(
        classes: 'eduma-desktop-pill eduma-desktop-pill--outlined',
        type: ButtonType.button,
        disabled: _loading,
        onClick: () => unawaited(_load()),
        [edumaIcon(EdumaIcons.refresh, size: 15)],
      ),
      body: [
        appSessionGateBody(
          session: _session,
          loadingSession: _loadingSession,
          sessionError: _sessionError,
          onRetrySession: () => unawaited(_load()),
          builder: (_) => [
            if (_error case final msg?) mainHomeNotice(msg, isError: true),
            div(classes: 'eduma-activity__kpis', [
              _kpiCard(EdumaIcons.streakSolid, '${_streak.current} days', 'Current streak'),
              _kpiCard(EdumaIcons.award, '${_streak.best} days', 'Best streak'),
              _kpiCard(EdumaIcons.timer, _stats.formattedStudyTime, 'Time studied'),
              _kpiCard(EdumaIcons.layer, '${_stats.spaces}', 'Spaces'),
            ]),
            article(classes: 'eduma-activity__card', [
              div(classes: 'eduma-activity__card-head', [
                strong([.text('30-day activity')]),
                span([.text('${activeDays.length} active days')]),
              ]),
              div(classes: 'eduma-activity__heatmap', [
                for (final cell in heatmap)
                  span(
                    classes: 'eduma-activity__cell is-lvl-${cell.level}',
                    attributes: {
                      'title': '${cell.dateKey}: ${cell.totalMinutes} min',
                      'aria-label': '${cell.dateKey}: ${cell.totalMinutes} min',
                    },
                    [],
                  ),
              ]),
              div(classes: 'eduma-activity__legend', [
                span([.text('Less')]),
                for (var lvl = 0; lvl <= 4; lvl++)
                  span(classes: 'eduma-activity__cell is-lvl-$lvl', attributes: {'aria-hidden': 'true'}, []),
                span([.text('More')]),
              ]),
            ]),
            article(classes: 'eduma-activity__card', [
              div(classes: 'eduma-activity__card-head', [
                strong([.text('Recent study days')]),
                edumaLink(
                  to: '/streak',
                  classes: 'main-home__see-all-btn',
                  children: [.text('Open Streak'), edumaIcon(EdumaIcons.chevronRight, size: 12)],
                ),
              ]),
              if (_loading && activeDays.isEmpty)
                div(classes: 'ai-history__loading', [span(classes: 'main-home__spinner', [])])
              else if (activeDays.isEmpty)
                p(classes: 'eduma-modal__hint', [
                  .text('Open a note, canvas, library book, or quiz to start building your history.'),
                ])
              else
                div(classes: 'eduma-activity__days', [
                  for (final day in activeDays.take(10))
                    div(classes: 'eduma-activity__day-row', [
                      span([.text(day.dateKey)]),
                      strong([.text(StreakSummaryData.formatMinutes(day.totalMinutes))]),
                    ]),
                ]),
            ]),
          ],
        ),
      ],
    );
  }

  Component _kpiCard(Object icon, String value, String caption) => article(classes: 'eduma-activity__kpi', [
    span(classes: 'eduma-activity__kpi-icon', [edumaIcon(icon, size: 18)]),
    strong([.text(value)]),
    span(classes: 'eduma-activity__kpi-label', [.text(caption)]),
  ]);
}

class _HeatmapDay {
  const _HeatmapDay({required this.dateKey, required this.totalMinutes});

  final String dateKey;
  final int totalMinutes;

  int get level {
    if (totalMinutes <= 0) return 0;
    if (totalMinutes < 10) return 1;
    if (totalMinutes < 25) return 2;
    if (totalMinutes < 50) return 3;
    return 4;
  }
}
