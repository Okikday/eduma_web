import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

import 'eduma_icons.dart';

enum EdumaToastTone { info, success, error }

class EdumaToastMessage {
  const EdumaToastMessage({
    required this.id,
    required this.message,
    this.tone = EdumaToastTone.info,
    this.actionLabel,
    this.onAction,
  });

  final int id;
  final String message;
  final EdumaToastTone tone;
  final String? actionLabel;
  final VoidCallback? onAction;
}

/// App-wide floating toast notification controller matching `AppToast` in `../eduma`.
abstract final class EdumaToast {
  static int _nextId = 0;
  static final _controller = StreamController<EdumaToastMessage?>.broadcast();
  static Timer? _dismissTimer;

  static Stream<EdumaToastMessage?> get stream => _controller.stream;

  static void show(
    String message, {
    EdumaToastTone tone = EdumaToastTone.info,
    String? actionLabel,
    VoidCallback? onAction,
    Duration duration = const Duration(seconds: 4),
  }) {
    _dismissTimer?.cancel();
    final entry = EdumaToastMessage(
      id: ++_nextId,
      message: message,
      tone: tone,
      actionLabel: actionLabel,
      onAction: onAction,
    );
    _controller.add(entry);
    _dismissTimer = Timer(duration, dismiss);
  }

  static void success(String message, {String? actionLabel, VoidCallback? onAction}) =>
      show(message, tone: EdumaToastTone.success, actionLabel: actionLabel, onAction: onAction);

  static void error(String message) => show(message, tone: EdumaToastTone.error);

  static void dismiss() {
    _dismissTimer?.cancel();
    _controller.add(null);
  }
}

/// Top-level toast host rendered once inside `App`.
class EdumaToastHost extends StatefulComponent {
  const EdumaToastHost({super.key});

  @override
  State<EdumaToastHost> createState() => _EdumaToastHostState();
}

class _EdumaToastHostState extends State<EdumaToastHost> {
  StreamSubscription<EdumaToastMessage?>? _sub;
  EdumaToastMessage? _current;

  @override
  void initState() {
    super.initState();
    _sub = EdumaToast.stream.listen((msg) {
      if (mounted) setState(() => _current = msg);
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Component build(BuildContext context) {
    final msg = _current;
    if (msg == null) return .empty();
    final toneClass = switch (msg.tone) {
      EdumaToastTone.success => 'is-success',
      EdumaToastTone.error => 'is-error',
      EdumaToastTone.info => 'is-info',
    };
    final icon = switch (msg.tone) {
      EdumaToastTone.success => EdumaIcons.tickCircle,
      EdumaToastTone.error => EdumaIcons.warning2,
      EdumaToastTone.info => EdumaIcons.infoCircle,
    };
    return div(
      classes: 'eduma-toast-host',
      attributes: {'role': 'status', 'aria-live': 'polite'},
      [
        div(classes: 'eduma-toast $toneClass', [
          span(classes: 'eduma-toast__icon', [edumaIcon(icon, size: 18)]),
          span(classes: 'eduma-toast__msg', [.text(msg.message)]),
          if (msg.actionLabel case final label?)
            button(
              classes: 'eduma-toast__action',
              type: ButtonType.button,
              onClick: () {
                msg.onAction?.call();
                EdumaToast.dismiss();
              },
              [.text(label)],
            ),
          button(
            classes: 'eduma-toast__close',
            type: ButtonType.button,
            attributes: {'aria-label': 'Dismiss notification'},
            onClick: EdumaToast.dismiss,
            [edumaIcon(EdumaIcons.closePlain, size: 14)],
          ),
        ]),
      ],
    );
  }
}
