import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

import '../../../../core/presentation/desktop_scaffolds.dart';
import '../../../../core/presentation/eduma_confirm_dialog.dart';
import '../../../../core/presentation/eduma_icons.dart';
import '../../../../core/presentation/eduma_toast.dart';
import '../../../../core/presentation/share_out_actions.dart';
import '../../../auth/data/auth_api.dart';
import '../../../main/data/main_api.dart';
import '../../../main/data/main_space.dart';
import '../../../main/logic/main_actions.dart';
import '../../../main/presentation/widgets/app_tab_shell.dart';
import '../../../main/presentation/widgets/main_home_notices.dart';

/// WhatsApp Bot linking, default upload space, and preferences (`/whatsapp`).
class WhatsAppPage extends StatefulComponent {
  const WhatsAppPage({super.key});

  @override
  State<WhatsAppPage> createState() => _WhatsAppPageState();
}

class _WhatsAppPageState extends State<WhatsAppPage> {
  EdumaSession? _session = MainActions.currentSession;
  bool _loadingSession = MainActions.currentSession == null;
  String? _sessionError;
  bool _loading = true;
  bool _unavailable = false;
  String? _error;

  String? _botPhone;
  String? _waUrl;
  bool _linked = false;
  String? _linkedPhone;
  String? _defaultSpaceId;
  bool _autoProcess = true;
  List<MainSpace> _spaces = const [];

  String? _pairCode;
  int _expiresRemaining = 0;
  Timer? _countdownTimer;
  bool _generatingCode = false;
  bool _savingSpace = false;
  bool _confirmUnlinkOpen = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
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

      final results = await Future.wait<Object?>([
        EdumaAuthApi.instance.getAuthenticated('/auth/whatsapp/bot-contact').catchError((err) => err),
        EdumaAuthApi.instance.getAuthenticated('/auth/whatsapp/status').catchError((err) => err),
        MainActions.loadHome(session).then<MainHomeData?>((value) => value).catchError((_) => null),
      ]);
      if (!mounted) return;

      final botRes = results[0];
      final statusRes = results[1];
      final home = results[2] as MainHomeData?;

      if (botRes is AuthApiException && botRes.statusCode == 501 ||
          statusRes is AuthApiException && statusRes.statusCode == 501) {
        setState(() => _unavailable = true);
        return;
      }

      if (botRes is Map<String, dynamic>) {
        final root = botRes['data'] is Map ? botRes['data'] as Map : botRes;
        _botPhone = '${root['phone'] ?? ''}'.trim().isEmpty ? null : '${root['phone']}'.trim();
        _waUrl = '${root['waUrl'] ?? ''}'.trim().isEmpty ? null : '${root['waUrl']}'.trim();
      }
      if (statusRes is Map<String, dynamic>) {
        final root = statusRes['data'] is Map ? statusRes['data'] as Map : statusRes;
        _linked = root['linked'] == true;
        final phone = '${root['phone'] ?? ''}'.trim();
        _linkedPhone = phone.isEmpty ? null : phone;
        final spId = '${root['defaultSpaceId'] ?? ''}'.trim();
        _defaultSpaceId = spId.isEmpty ? null : spId;
        final prefs = root['preferences'] is Map ? root['preferences'] as Map : const {};
        _autoProcess = prefs['autoProcess'] != false;
      }
      if (home != null) {
        _spaces = home.spaces;
      }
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

  Future<void> _generateCode() async {
    if (_generatingCode) return;
    setState(() {
      _generatingCode = true;
      _error = null;
    });
    try {
      final payload = await EdumaAuthApi.instance.postAuthenticated('/auth/whatsapp/pair-code');
      if (!mounted) return;
      final root = payload['data'] is Map ? payload['data'] as Map : payload;
      final codeText = '${root['code'] ?? ''}'.trim();
      final exp = int.tryParse('${root['expiresIn'] ?? ''}') ?? 300;
      if (codeText.isEmpty) {
        EdumaToast.error('Could not generate a link code.');
        return;
      }
      _countdownTimer?.cancel();
      setState(() {
        _pairCode = codeText;
        _expiresRemaining = exp;
      });
      _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }
        if (_expiresRemaining <= 1) {
          timer.cancel();
          setState(() {
            _expiresRemaining = 0;
            _pairCode = null;
          });
        } else {
          setState(() => _expiresRemaining--);
        }
      });
    } on AuthApiException catch (err) {
      if (!mounted) return;
      if (err.statusCode == 501) {
        setState(() => _unavailable = true);
      } else {
        setState(() => _error = err.message);
      }
    } finally {
      if (mounted) setState(() => _generatingCode = false);
    }
  }

  Future<void> _setDefaultSpace(String? nextSpaceId) async {
    if (_savingSpace) return;
    final prev = _defaultSpaceId;
    final clean = (nextSpaceId ?? '').trim().isEmpty ? null : nextSpaceId!.trim();
    setState(() {
      _defaultSpaceId = clean;
      _savingSpace = true;
    });
    try {
      await EdumaAuthApi.instance.patchAuthenticated(
        '/auth/whatsapp/default-space',
        body: {'spaceId': clean},
      );
      if (!mounted) return;
      EdumaToast.success('Default upload space updated.');
    } catch (_) {
      if (!mounted) return;
      setState(() => _defaultSpaceId = prev);
      EdumaToast.error('Could not update default space.');
    } finally {
      if (mounted) setState(() => _savingSpace = false);
    }
  }

  Future<void> _toggleAutoProcess(bool nextVal) async {
    final prev = _autoProcess;
    setState(() => _autoProcess = nextVal);
    try {
      await EdumaAuthApi.instance.patchAuthenticated(
        '/auth/whatsapp/preferences',
        body: {'autoProcess': nextVal},
      );
      if (!mounted) return;
      EdumaToast.success('WhatsApp preference updated.');
    } catch (_) {
      if (!mounted) return;
      setState(() => _autoProcess = prev);
      EdumaToast.error('Could not save WhatsApp preference.');
    }
  }

  Future<void> _unlink() async {
    await EdumaAuthApi.instance.postAuthenticated('/auth/whatsapp/unlink');
    if (!mounted) return;
    setState(() {
      _linked = false;
      _linkedPhone = null;
      _pairCode = null;
    });
    EdumaToast.success('WhatsApp unlinked.');
  }

  String _formatCountdown(int sec) {
    final min = sec ~/ 60;
    final rem = sec % 60;
    return '$min:${rem.toString().padLeft(2, '0')}';
  }

  @override
  Component build(BuildContext context) => adaptivePageScaffold(
    title: 'WhatsApp',
    subtitle: 'Send lecture slides and voice notes directly to your Spaces',
    maxWidth: 680,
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
          if (_loading)
            div(classes: 'ai-history__loading', [span(classes: 'main-home__spinner', [])])
          else if (_unavailable)
            appFeatureStateCard(
              icon: .ai,
              title: 'WhatsApp bot is currently offline',
              message: "WhatsApp linking is switched off on Eduma's server.",
            )
          else if (!_linked)
            article(classes: 'eduma-whatsapp__card', [
              div(classes: 'eduma-whatsapp__head', [
                span(classes: 'eduma-whatsapp__icon', [edumaIcon(EdumaIcons.whatsapp, size: 24)]),
                div([
                  h2([.text('Link your WhatsApp')]),
                  p([
                    .text(
                      _botPhone != null
                          ? 'Generate a one-time code and send it to $_botPhone on WhatsApp.'
                          : 'Generate a one-time code and message the Eduma WhatsApp bot.',
                    ),
                  ]),
                ]),
              ]),
              if (_pairCode case final codeText?)
                div(classes: 'eduma-whatsapp__code-box', [
                  span(classes: 'eduma-profile__group-caption', [
                    .text('ONE-TIME LINK CODE · EXPIRES IN ${_formatCountdown(_expiresRemaining)}'),
                  ]),
                  strong(classes: 'eduma-whatsapp__code', [.text(codeText)]),
                  div(classes: 'eduma-whatsapp__code-actions', [
                    button(
                      type: ButtonType.button,
                      classes: 'eduma-desktop-pill eduma-desktop-pill--outlined',
                      onClick: () => ShareOutActions.shareText(
                        text: codeText,
                        title: 'Eduma WhatsApp link code',
                        copiedMessage: 'Link code copied.',
                      ),
                      [
                        edumaIcon(EdumaIcons.copy, size: 15),
                        span([.text('Copy code')]),
                      ],
                    ),
                    if (_waUrl case final wa?)
                      a(
                        href: wa,
                        target: Target.blank,
                        classes: 'eduma-desktop-pill eduma-desktop-pill--primary',
                        attributes: {'rel': 'noopener noreferrer'},
                        [
                          edumaIcon(EdumaIcons.whatsapp, size: 15),
                          span([.text('Open WhatsApp')]),
                        ],
                      ),
                  ]),
                ])
              else
                button(
                  type: ButtonType.button,
                  classes: 'eduma-desktop-pill eduma-desktop-pill--primary',
                  disabled: _generatingCode,
                  onClick: () => unawaited(_generateCode()),
                  [
                    edumaIcon(EdumaIcons.key, size: 15),
                    span([.text(_generatingCode ? 'Generating…' : 'Generate link code')]),
                  ],
                ),
            ])
          else ...[
            article(classes: 'eduma-whatsapp__card', [
              div(classes: 'eduma-whatsapp__head', [
                span(classes: 'eduma-whatsapp__icon is-linked', [edumaIcon(EdumaIcons.whatsapp, size: 24)]),
                div([
                  h2([.text(_linkedPhone != null ? 'Linked to $_linkedPhone' : 'WhatsApp linked')]),
                  p([.text('Files and messages you forward to the bot save directly here.')]),
                ]),
              ]),
              div(classes: 'eduma-modal__field', [
                label(htmlFor: 'eduma-wa-default-space', [.text('Default upload space')]),
                select(
                  id: 'eduma-wa-default-space',
                  classes: 'eduma-modal__input',
                  disabled: _savingSpace,
                  onChange: (values) => unawaited(_setDefaultSpace(values.isEmpty ? null : values.first)),
                  [
                    option(
                      value: '',
                      selected: _defaultSpaceId == null,
                      [.text('Ask each time')],
                    ),
                    for (final sp in _spaces)
                      option(
                        value: sp.id,
                        selected: sp.id == _defaultSpaceId,
                        [.text(sp.title)],
                      ),
                  ],
                ),
              ]),
              button(
                type: ButtonType.button,
                classes: 'eduma-profile__tile',
                attributes: {'role': 'switch', 'aria-checked': '$_autoProcess'},
                onClick: () => unawaited(_toggleAutoProcess(!_autoProcess)),
                [
                  span(classes: 'eduma-profile__tile-icon', [edumaIcon(EdumaIcons.sparkles, size: 18)]),
                  div(classes: 'eduma-profile__tile-copy', [
                    strong(classes: 'eduma-profile__tile-title', [.text('Auto-summarize forwarded files')]),
                    span(classes: 'eduma-profile__tile-subtitle', [.text('Create notes automatically from PDFs and audio')]),
                  ]),
                  span(
                    classes: _autoProcess ? 'eduma-profile__switch is-on' : 'eduma-profile__switch',
                    attributes: {'aria-hidden': 'true'},
                    [span(classes: 'eduma-profile__switch-thumb', [])],
                  ),
                ],
              ),
              div(classes: 'eduma-whatsapp__unlink-row', [
                button(
                  type: ButtonType.button,
                  classes: 'eduma-desktop-pill eduma-desktop-pill--outlined',
                  onClick: () => setState(() => _confirmUnlinkOpen = true),
                  [.text('Unlink WhatsApp')],
                ),
              ]),
            ]),
          ],
        ],
      ),
    ],
    overlays: [
      EdumaConfirmDialog(
        id: 'eduma-wa-unlink-dialog',
        open: _confirmUnlinkOpen,
        title: 'Unlink WhatsApp?',
        message: 'You will no longer be able to save study files via WhatsApp until you link again.',
        confirmLabel: 'Unlink',
        destructive: true,
        onConfirm: _unlink,
        onClose: () => setState(() => _confirmUnlinkOpen = false),
      ),
    ],
  );
}
