import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:web/web.dart' as web;

import '../../../../core/presentation/desktop_scaffolds.dart';
import '../../../../core/presentation/eduma_icons.dart';
import '../../../../core/presentation/eduma_link.dart';
import '../../../../core/presentation/eduma_toast.dart';
import '../../../auth/data/auth_api.dart';
import '../../../main/logic/main_actions.dart';
import '../../../main/presentation/widgets/app_tab_shell.dart';
import '../../../main/presentation/widgets/main_home_notices.dart';

/// Plan & Billing screen (`/premium`) matching `BillingApi` (`/billing/*`).
class PremiumPage extends StatefulComponent {
  const PremiumPage({this.verifyReference, super.key});

  final String? verifyReference;

  @override
  State<PremiumPage> createState() => _PremiumPageState();
}

class _PremiumPageState extends State<PremiumPage> {
  EdumaSession? _session = MainActions.currentSession;
  bool _loadingSession = MainActions.currentSession == null;
  String? _sessionError;
  bool _loading = true;
  bool _unavailable = false;
  bool _busyAction = false;
  String? _error;
  String? _verifiedBanner;

  String _interval = 'month';
  List<_BillingPlan> _plans = const [];
  String _currentPlanId = 'free';
  String _subStatus = 'free';
  String? _subProvider;
  List<_BillingUsage> _usage = const [];

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _loadingSession = _session == null;
      _loading = true;
      _unavailable = false;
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

      final ref = (component.verifyReference ?? '').trim();
      Map<String, dynamic> payload;
      if (ref.isNotEmpty) {
        payload = await EdumaAuthApi.instance.getAuthenticated(
          '/billing/verify/${Uri.encodeComponent(ref)}',
        );
        _verifiedBanner = 'Payment verified and subscription refreshed.';
      } else {
        payload = await EdumaAuthApi.instance.getAuthenticated('/billing/overview');
      }
      if (!mounted) return;
      _applyOverviewPayload(payload);
    } on AuthApiException catch (err) {
      if (!mounted) return;
      if (err.statusCode == 404 || err.statusCode == 405 || err.statusCode == 501) {
        setState(() => _unavailable = true);
      } else {
        setState(() => _error = err.message);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Could not load plan details right now.');
    } finally {
      if (mounted) {
        setState(() {
          _loadingSession = false;
          _loading = false;
        });
      }
    }
  }

  void _applyOverviewPayload(Map<String, dynamic> raw) {
    final root = raw['data'] is Map ? Map<String, dynamic>.from(raw['data'] as Map) : raw;
    final rawPlans = root['plans'];
    final parsedPlans = [
      if (rawPlans is List)
        for (final entry in rawPlans)
          if (entry is Map) _BillingPlan.fromMap(Map<String, dynamic>.from(entry)),
    ]..sort((first, second) => first.rank.compareTo(second.rank));

    final sub = root['subscription'] is Map ? root['subscription'] as Map : const {};
    final rawUsage = root['usage'];
    final parsedUsage = [
      if (rawUsage is List)
        for (final entry in rawUsage)
          if (entry is Map) _BillingUsage.fromMap(Map<String, dynamic>.from(entry)),
    ];

    setState(() {
      _plans = parsedPlans;
      _currentPlanId = '${sub['planId'] ?? sub['plan'] ?? 'free'}'.trim();
      _subStatus = '${sub['status'] ?? 'free'}'.trim().toLowerCase();
      final prov = '${sub['provider'] ?? ''}'.trim();
      _subProvider = prov.isEmpty ? null : prov;
      _usage = parsedUsage;
    });
  }

  Future<void> _startCheckout(String planId, String priceId) async {
    if (_busyAction) return;
    setState(() => _busyAction = true);
    try {
      final returnUrl = '${Uri.base.origin}/premium';
      final payload = await EdumaAuthApi.instance.postAuthenticated(
        '/billing/checkout',
        body: {'planId': planId, 'priceId': priceId, 'returnUrl': returnUrl},
      );
      final root = payload['data'] is Map ? payload['data'] as Map : payload;
      final url = '${root['url'] ?? root['checkoutUrl'] ?? root['authorizationUrl'] ?? ''}'.trim();
      if (url.isEmpty) {
        EdumaToast.error('Checkout link was not returned.');
      } else {
        web.window.location.href = url;
      }
    } on AuthApiException catch (err) {
      if (mounted) EdumaToast.error(err.message);
    } finally {
      if (mounted) setState(() => _busyAction = false);
    }
  }

  Future<void> _openPortal() async {
    if (_busyAction) return;
    setState(() => _busyAction = true);
    try {
      final returnUrl = '${Uri.base.origin}/premium';
      final payload = await EdumaAuthApi.instance.postAuthenticated(
        '/billing/portal',
        body: {'returnUrl': returnUrl},
      );
      final root = payload['data'] is Map ? payload['data'] as Map : payload;
      final url = '${root['url'] ?? ''}'.trim();
      if (url.isEmpty) {
        EdumaToast.error('Billing portal link was not returned.');
      } else {
        web.window.location.href = url;
      }
    } on AuthApiException catch (err) {
      if (mounted) EdumaToast.error(err.message);
    } finally {
      if (mounted) setState(() => _busyAction = false);
    }
  }

  @override
  Component build(BuildContext context) {
    final isPaid = _subStatus == 'active' || _subStatus == 'trialing' || _subStatus == 'past_due';
    final isWebManaged = _subProvider == null || (_subProvider != 'app_store' && _subProvider != 'play');

    return adaptivePageScaffold(
      title: 'Plan & billing',
      maxWidth: 960,
      showEdges: false,
      fullBleed: true,
      fallbackHref: '/profile',
      trailing: isPaid && isWebManaged
          ? button(
              classes: 'eduma-desktop-pill eduma-desktop-pill--outlined',
              type: ButtonType.button,
              disabled: _busyAction,
              onClick: () => unawaited(_openPortal()),
              [.text(_busyAction ? 'Opening…' : 'Manage billing')],
            )
          : null,
      body: [
        appSessionGateBody(
          session: _session,
          loadingSession: _loadingSession,
          sessionError: _sessionError,
          onRetrySession: () => unawaited(_load()),
          builder: (_) => [
            if (_verifiedBanner case final banner?) mainHomeNotice(banner, isError: false),
            if (_error case final msg?) mainHomeNotice(msg, isError: true),
            if (_loading)
              div(classes: 'ai-history__loading', [span(classes: 'main-home__spinner', [])])
            else if (_unavailable)
              appFeatureStateCard(
                icon: .ai,
                title: "Plans aren't available yet",
                message: 'Subscription management will appear here when billing is enabled on this server.',
              )
            else ...[
              article(classes: 'eduma-premium__card eduma-premium__summary-card', [
                span(classes: 'eduma-premium__eyebrow', [.text('YOUR PLAN')]),
                strong(classes: 'eduma-premium__summary-name', [
                  .text(
                    _plans.where((plan) => plan.id == _currentPlanId).map((plan) => plan.name).firstOrNull ??
                        (_currentPlanId.isEmpty
                            ? 'Free'
                            : '${_currentPlanId[0].toUpperCase()}${_currentPlanId.substring(1)}'),
                  ),
                ]),
              ]),
              span(classes: 'eduma-premium__section-label', [.text('AI features')]),
              article(classes: 'eduma-premium__card eduma-premium__ai-card', [
                span(classes: 'eduma-premium__ai-icon', [edumaIcon(EdumaIcons.microphone2, size: 18)]),
                div(classes: 'eduma-premium__ai-copy', [
                  strong([.text('Transcribe voice memos automatically')]),
                  span([.text('Included with paid plans')]),
                ]),
                button(
                  type: ButtonType.button,
                  classes: 'eduma-premium__upgrade-chip',
                  disabled: _busyAction,
                  onClick: () {
                    final paid = _plans
                        .where((plan) => plan.id != _currentPlanId && plan.prices.any((pr) => pr.amount > 0))
                        .firstOrNull;
                    final price = paid?.priceFor(_interval);
                    if (paid != null && price != null) {
                      unawaited(_startCheckout(paid.id, price.id));
                    }
                  },
                  [edumaIcon(EdumaIcons.lock, size: 12), span([.text('Upgrade')])],
                ),
              ]),
              if (_usage.isNotEmpty) ...[
                span(classes: 'eduma-premium__eyebrow-section', [.text('THIS PERIOD')]),
                article(classes: 'eduma-premium__card', [
                  for (final meter in _usage)
                    div(classes: 'eduma-premium__meter', [
                      div(classes: 'eduma-premium__meter-head', [
                        strong([.text(meter.label)]),
                        span([
                          .text(meter.limit == null ? '${meter.used} used' : '${meter.used} of ${meter.limit} used'),
                        ]),
                      ]),
                      if (meter.limit != null && meter.limit! > 0)
                        div(classes: 'eduma-premium__bar', [
                          div(
                            classes: 'eduma-premium__bar-fill',
                            attributes: {
                              'style':
                                  'width: ${((meter.used / meter.limit!) * 100).clamp(0, 100).toStringAsFixed(1)}%;',
                            },
                            [],
                          ),
                        ]),
                    ]),
                ]),
              ],
              div(classes: 'eduma-premium__interval-bar', [
                button(
                  type: ButtonType.button,
                  classes: _interval == 'month' ? 'ai-history__chip is-active' : 'ai-history__chip',
                  onClick: () => setState(() => _interval = 'month'),
                  [.text('Monthly')],
                ),
                button(
                  type: ButtonType.button,
                  classes: _interval == 'year' ? 'ai-history__chip is-active' : 'ai-history__chip',
                  onClick: () => setState(() => _interval = 'year'),
                  [.text('Yearly')],
                ),
              ]),
              div(classes: 'eduma-premium__grid', [
                for (final plan in _plans) _planCard(plan),
              ]),
              p(classes: 'eduma-premium__legal-note', [
                .text('By subscribing you agree to our '),
                edumaLink(to: '/legalDocument?id=terms', children: [.text('Terms')]),
                .text(' and '),
                edumaLink(to: '/legalDocument?id=refund', children: [.text('Refund Policy')]),
                .text('.'),
              ]),
            ],
          ],
        ),
      ],
    );
  }

  Component _planCard(_BillingPlan plan) {
    final active = plan.id == _currentPlanId;
    final price = plan.priceFor(_interval);
    final priceText = price == null
        ? 'Free'
        : (price.label != null && price.label!.trim().isNotEmpty
              ? price.label!
              : price.amount == 0
              ? 'Free'
              : '${price.currency} ${(price.amount / 100).toStringAsFixed(0)} / ${price.interval}');

    return article(
      classes: plan.highlight ? 'eduma-premium__card is-highlight' : 'eduma-premium__card',
      [
        div(classes: 'eduma-premium__card-top', [
          strong([.text(plan.name)]),
          if (active)
            span(classes: 'eduma-profile__tile-badge', [.text('Current plan')])
          else if (plan.highlight)
            span(classes: 'eduma-profile__tile-badge', [.text('Popular')]),
        ]),
        if (plan.tagline != null && plan.tagline!.isNotEmpty)
          p(classes: 'eduma-premium__tagline', [.text(plan.tagline!)]),
        div(classes: 'eduma-premium__price', [.text(priceText)]),
        ul(classes: 'eduma-premium__features', [
          for (final feat in plan.features)
            li([
              edumaIcon(EdumaIcons.check, size: 14),
              span([.text(feat)]),
            ]),
        ]),
        if (!active && price != null && price.amount > 0)
          button(
            type: ButtonType.button,
            classes: 'eduma-desktop-pill eduma-desktop-pill--primary eduma-premium__cta',
            disabled: _busyAction,
            onClick: () => unawaited(_startCheckout(plan.id, price.id)),
            [.text(_busyAction ? 'Redirecting…' : 'Upgrade to ${plan.name}')],
          ),
      ],
    );
  }
}

class _BillingPrice {
  const _BillingPrice({
    required this.id,
    required this.interval,
    required this.amount,
    required this.currency,
    this.label,
  });

  final String id;
  final String interval;
  final int amount;
  final String currency;
  final String? label;

  factory _BillingPrice.fromMap(Map<String, dynamic> map) => _BillingPrice(
    id: '${map['id'] ?? map['_id'] ?? map['priceId'] ?? ''}',
    interval: '${map['interval'] ?? 'month'}'.toLowerCase(),
    amount: (map['amount'] as num?)?.toInt() ?? 0,
    currency: '${map['currency'] ?? 'NGN'}'.toUpperCase(),
    label: map['label']?.toString(),
  );
}

class _BillingPlan {
  const _BillingPlan({
    required this.id,
    required this.name,
    this.tagline,
    this.rank = 0,
    this.highlight = false,
    this.features = const [],
    this.prices = const [],
  });

  final String id;
  final String name;
  final String? tagline;
  final int rank;
  final bool highlight;
  final List<String> features;
  final List<_BillingPrice> prices;

  _BillingPrice? priceFor(String interval) {
    for (final pr in prices) {
      if (pr.interval == interval) return pr;
    }
    return prices.isEmpty ? null : prices.first;
  }

  factory _BillingPlan.fromMap(Map<String, dynamic> map) => _BillingPlan(
    id: '${map['id'] ?? map['_id'] ?? ''}',
    name: '${map['name'] ?? ''}',
    tagline: map['tagline']?.toString() ?? map['description']?.toString(),
    rank: (map['rank'] as num?)?.toInt() ?? 0,
    highlight: map['highlight'] == true || map['recommended'] == true,
    features: [for (final feat in (map['features'] as List? ?? const [])) '$feat'],
    prices: [
      for (final pr in (map['prices'] as List? ?? const []))
        if (pr is Map) _BillingPrice.fromMap(Map<String, dynamic>.from(pr)),
    ],
  );
}

class _BillingUsage {
  const _BillingUsage({required this.label, required this.used, this.limit});

  final String label;
  final int used;
  final int? limit;

  factory _BillingUsage.fromMap(Map<String, dynamic> map) => _BillingUsage(
    label: '${map['label'] ?? map['feature'] ?? ''}',
    used: (map['used'] as num?)?.toInt() ?? 0,
    limit: (map['limit'] as num?)?.toInt(),
  );
}
