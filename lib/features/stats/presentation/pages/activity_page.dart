import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

import '../../../../core/presentation/desktop_scaffolds.dart';
import '../../../../core/presentation/eduma_icons.dart';
import '../../../../core/utils/date_formatters.dart';
import '../../../auth/data/auth_api.dart';
import '../../../library/logic/library_actions.dart';
import '../../../main/logic/main_actions.dart';
import '../../../main/presentation/widgets/app_tab_shell.dart';
import '../../../main/presentation/widgets/main_home_notices.dart';
import '../../../profile/logic/profile_actions.dart';
import '../../../streak/data/streak_models.dart';

/// 28-day Study Activity, Bar Chart & Source Breakdown (`/activity`).
class ActivityPage extends StatefulComponent {
  const ActivityPage({super.key});

  @override
  State<ActivityPage> createState() => _ActivityPageState();
}

enum _ActivityScope { all, library, notes }

class _ActivityPageState extends State<ActivityPage> {
  EdumaSession? _session = MainActions.currentSession;
  bool _loadingSession = MainActions.currentSession == null;
  String? _sessionError;
  String? _error;

  _ActivityScope _scope = .all;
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
        setState(() => _loadingSession = false);
      }
    }
  }

  List<_ActivityDayPoint> _buildLast28Days() {
    final streakMinutes = <String, int>{
      for (final d in _streak.days) d.date: d.minutes,
    };
    final readSeconds = <String, int>{
      for (final r in _readingDays) r.date: r.seconds,
    };
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final out = <_ActivityDayPoint>[];
    for (var offset = 27; offset >= 0; offset--) {
      final dt = today.subtract(Duration(days: offset));
      final key =
          '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
      final libMin = ((readSeconds[key] ?? 0) / 60).round();
      final streakMin = streakMinutes[key] ?? 0;
      final combinedLib = libMin > 0 ? libMin : streakMin;
      final notesMin = libMin > 0 && streakMin > libMin ? streakMin - libMin : 0;
      out.add(_ActivityDayPoint(date: dt, dateKey: key, libraryMinutes: combinedLib, notesMinutes: notesMin));
    }
    return out;
  }

  @override
  Component build(BuildContext context) {
    final days = _buildLast28Days();
    final last7 = days.sublist(days.length - 7);
    final prev7 = days.sublist(days.length - 14, days.length - 7);

    int minutesFor(_ActivityDayPoint d) => switch (_scope) {
      .all => d.totalMinutes,
      .library => d.libraryMinutes,
      .notes => d.notesMinutes,
    };

    final total28 = days.fold<int>(0, (acc, d) => acc + minutesFor(d));
    final lib28 = days.fold<int>(0, (acc, d) => acc + d.libraryMinutes);
    final notes28 = days.fold<int>(0, (acc, d) => acc + d.notesMinutes);
    final totalSource = lib28 + notes28;
    final libPct = totalSource == 0 ? 0 : ((lib28 / totalSource) * 100).round();
    final notesPct = totalSource == 0 ? 0 : 100 - libPct;

    final thisWeekMins = last7.fold<int>(0, (acc, d) => acc + minutesFor(d));
    final prevWeekMins = prev7.fold<int>(0, (acc, d) => acc + minutesFor(d));
    final weekDiffMins = thisWeekMins - prevWeekMins;

    final activeDays28 = days.where((d) => minutesFor(d) > 0).length;
    final thisWeekActive = last7.where((d) => minutesFor(d) > 0).length;
    final prevWeekActive = prev7.where((d) => minutesFor(d) > 0).length;
    final activeDiff = thisWeekActive - prevWeekActive;

    final maxDaily = days.fold<int>(45, (m, d) => minutesFor(d) > m ? minutesFor(d) : m);
    final scaleMax = ((maxDaily + 14) ~/ 15) * 15;
    final axisTicks = [scaleMax, (scaleMax * 2) ~/ 3, scaleMax ~/ 3, 0];

    String axisLabelFor(int index) {
      if (index == 27) return 'Today';
      return formatShortDate(days[index].date);
    }

    return adaptivePageScaffold(
      title: 'Your activity',
      subtitle: 'Library and notes, so far',
      maxWidth: 1120,
      showEdges: false,
      fullBleed: true,
      fallbackHref: '/profile',
      body: [
        appSessionGateBody(
          session: _session,
          loadingSession: _loadingSession,
          sessionError: _sessionError,
          onRetrySession: () => unawaited(_load()),
          builder: (_) => [
            if (_error case final msg?) mainHomeNotice(msg, isError: true),
            div(classes: 'eduma-activity__segments', attributes: {'role': 'tablist', 'aria-label': 'Activity scope'}, [
              for (final option in const [
                (scope: _ActivityScope.all, label: 'All'),
                (scope: _ActivityScope.library, label: 'Library'),
                (scope: _ActivityScope.notes, label: 'Notes'),
              ])
                button(
                  type: ButtonType.button,
                  classes: _scope == option.scope ? 'eduma-activity__seg-btn is-active' : 'eduma-activity__seg-btn',
                  attributes: {'role': 'tab', 'aria-selected': '${_scope == option.scope}'},
                  onClick: () => setState(() => _scope = option.scope),
                  [.text(option.label)],
                ),
            ]),
            span(classes: 'eduma-activity__mobile-caption', [.text('OVERVIEW')]),
            div(classes: 'eduma-activity__kpis', [
              _kpiColorCard(
                variant: 'is-purple',
                icon: EdumaIcons.clock,
                label: 'This week',
                value: StreakSummaryData.formatMinutes(thisWeekMins),
                deltaText: weekDiffMins > 0
                    ? '↑ +${StreakSummaryData.formatMinutes(weekDiffMins)}'
                    : weekDiffMins < 0
                    ? '↓ ${StreakSummaryData.formatMinutes(weekDiffMins.abs())}'
                    : null,
                footnote: 'vs last week',
              ),
              _kpiColorCard(
                variant: 'is-orange',
                icon: EdumaIcons.calendar,
                label: 'Active days',
                value: '$activeDays28',
                deltaText: activeDiff > 0
                    ? '↑ +$activeDiff days'
                    : activeDiff < 0
                    ? '↓ ${activeDiff.abs()} days'
                    : null,
                footnote: 'vs last week',
              ),
              _kpiColorCard(
                variant: 'is-blue',
                icon: EdumaIcons.book1,
                label: 'Books finished',
                value: '0',
                footnote: 'In all',
              ),
              _kpiColorCard(
                variant: 'is-violet',
                icon: EdumaIcons.messageQuestion,
                label: 'Practice rounds',
                value: '${_stats.notebooks > 0 ? 0 : 0}',
                footnote: 'Last 4 weeks',
              ),
            ]),
            div(classes: 'eduma-activity__analytics-grid', [
              article(classes: 'eduma-activity__card eduma-activity__card--study-time', [
                div(classes: 'eduma-activity__card-head', [
                  div(classes: 'eduma-activity__card-title-col', [
                    strong([.text('Study time')]),
                    span([.text('Last 4 weeks · notes on this device')]),
                  ]),
                  div(classes: 'eduma-activity__card-total-col', [
                    strong([.text(StreakSummaryData.formatMinutes(total28))]),
                    span([.text('in 4 weeks')]),
                  ]),
                ]),
                div(classes: 'eduma-activity__legend', [
                  span(classes: 'eduma-activity__legend-item', [
                    span(classes: 'eduma-activity__legend-dot is-library', []),
                    .text('Library'),
                  ]),
                  span(classes: 'eduma-activity__legend-item', [
                    span(classes: 'eduma-activity__legend-dot is-notes', []),
                    .text('Notes'),
                  ]),
                ]),
                div(classes: 'eduma-activity__chart', [
                  div(classes: 'eduma-activity__chart-y', [
                    for (final tick in axisTicks) span([.text('${tick}m')]),
                  ]),
                  div(classes: 'eduma-activity__chart-bars', [
                    for (var i = 0; i < days.length; i++)
                      div(
                        classes: 'eduma-activity__bar-col',
                        attributes: {'title': '${days[i].dateKey}: ${minutesFor(days[i])} min'},
                        [
                          if (minutesFor(days[i]) > 0)
                            span(
                              classes: i == days.length - 1 ? 'eduma-activity__bar is-today' : 'eduma-activity__bar',
                              attributes: {
                                'style':
                                    'height: ${((minutesFor(days[i]) / scaleMax) * 100).clamp(6, 100).toStringAsFixed(1)}%;',
                              },
                              [],
                            ),
                        ],
                      ),
                  ]),
                ]),
                div(classes: 'eduma-activity__chart-x', [
                  span([.text(axisLabelFor(6))]),
                  span([.text(axisLabelFor(13))]),
                  span([.text(axisLabelFor(20))]),
                  span([.text(axisLabelFor(27))]),
                ]),
              ]),
              article(classes: 'eduma-activity__card eduma-activity__card--breakdown', [
                div(classes: 'eduma-activity__card-head', [
                  div(classes: 'eduma-activity__card-title-col', [
                    strong([.text('Where your time went')]),
                    span([.text('Last 4 weeks')]),
                  ]),
                ]),
                div(classes: 'eduma-activity__source-list', [
                  div(classes: 'eduma-activity__source-row', [
                    span(classes: 'eduma-activity__legend-dot is-library', []),
                    span(classes: 'eduma-activity__source-label', [.text('Library')]),
                    strong([.text(StreakSummaryData.formatMinutes(lib28))]),
                    span(classes: 'eduma-activity__source-pct', [.text('$libPct%')]),
                  ]),
                  div(classes: 'eduma-activity__source-row', [
                    span(classes: 'eduma-activity__legend-dot is-notes', []),
                    span(classes: 'eduma-activity__source-label', [.text('Notes')]),
                    strong([.text(StreakSummaryData.formatMinutes(notes28))]),
                    span(classes: 'eduma-activity__source-pct', [.text('$notesPct%')]),
                  ]),
                ]),
              ]),
              article(classes: 'eduma-activity__card eduma-activity__card--active-days', [
                div(classes: 'eduma-activity__card-head', [
                  div(classes: 'eduma-activity__card-title-col', [
                    strong([.text('Active days')]),
                    span([.text('Last 4 weeks · days you read, wrote or practised')]),
                  ]),
                  div(classes: 'eduma-activity__card-total-col', [
                    strong([.text('$activeDays28 of 28')]),
                    span([.text('days')]),
                  ]),
                ]),
                div(classes: 'eduma-activity__strip28', [
                  for (var i = 0; i < days.length; i++)
                    span(
                      classes: [
                        'eduma-activity__strip-cell',
                        if (minutesFor(days[i]) > 0) (i == days.length - 1 ? 'is-today' : 'is-active'),
                      ].join(' '),
                      attributes: {'title': '${days[i].dateKey}: ${minutesFor(days[i])} min'},
                      [],
                    ),
                ]),
                div(classes: 'eduma-activity__chart-x eduma-activity__chart-x--flush', [
                  span([.text(axisLabelFor(6))]),
                  span([.text(axisLabelFor(13))]),
                  span([.text(axisLabelFor(20))]),
                  span([.text(axisLabelFor(27))]),
                ]),
              ]),
              article(classes: 'eduma-activity__card eduma-activity__card--practice', [
                div(classes: 'eduma-activity__card-head', [
                  div(classes: 'eduma-activity__card-title-col', [
                    strong([.text('Practice')]),
                    span([.text('Last 4 weeks · quizzes, recall and flashcards')]),
                  ]),
                ]),
                div(classes: 'eduma-activity__practice-empty', [
                  edumaIcon(EdumaIcons.lampCharge, size: 15),
                  span([.text('Quizzes and flashcards you finish show here.')]),
                ]),
              ]),
            ]),
          ],
        ),
      ],
    );
  }

  Component _kpiColorCard({
    required String variant,
    required Object icon,
    required String label,
    required String value,
    String? deltaText,
    required String footnote,
  }) => article(classes: 'eduma-activity__kpi $variant', [
    div(classes: 'eduma-activity__kpi-top', [
      span(classes: 'eduma-activity__kpi-icon', [edumaIcon(icon, size: 14)]),
      span(classes: 'eduma-activity__kpi-label', [.text(label)]),
    ]),
    strong(classes: 'eduma-activity__kpi-value', [.text(value)]),
    div(classes: 'eduma-activity__kpi-foot', [
      if (deltaText != null) span(classes: 'eduma-activity__kpi-delta', [.text(deltaText)]),
      span(classes: 'eduma-activity__kpi-note', [.text(footnote)]),
    ]),
  ]);
}

class _ActivityDayPoint {
  const _ActivityDayPoint({
    required this.date,
    required this.dateKey,
    required this.libraryMinutes,
    required this.notesMinutes,
  });

  final DateTime date;
  final String dateKey;
  final int libraryMinutes;
  final int notesMinutes;

  int get totalMinutes => libraryMinutes + notesMinutes;
}
