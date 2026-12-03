import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'eduma_toast.dart';

/// Outbound share helper matching `ShareOutActions` in `../eduma`: uses the
/// browser Web Share API when available and falls back to copying to clipboard.
abstract final class ShareOutActions {
  static Future<void> shareLink({
    required String url,
    String? title,
    String? text,
    String copiedMessage = 'Link copied to clipboard.',
  }) async {
    final resolvedUrl = _resolveAbsoluteUrl(url);
    if (await _tryWebShare(title: title, text: text, url: resolvedUrl)) {
      return;
    }
    await copyText(resolvedUrl, message: copiedMessage);
  }

  static Future<void> shareText({
    required String text,
    String? title,
    String copiedMessage = 'Copied to clipboard.',
  }) async {
    if (await _tryWebShare(title: title, text: text)) {
      return;
    }
    await copyText(text, message: copiedMessage);
  }

  static Future<void> copyText(
    String value, {
    String message = 'Copied to clipboard.',
  }) async {
    try {
      await web.window.navigator.clipboard.writeText(value).toDart;
      EdumaToast.success(message);
    } catch (_) {
      EdumaToast.error('Could not copy to clipboard.');
    }
  }

  static Future<bool> _tryWebShare({String? title, String? text, String? url}) async {
    try {
      final shareData = web.ShareData(
        title: title ?? '',
        text: text ?? '',
        url: url ?? '',
      );
      if (!web.window.navigator.canShare(shareData)) return false;
      await web.window.navigator.share(shareData).toDart;
      return true;
    } catch (_) {
      return false;
    }
  }

  static String _resolveAbsoluteUrl(String url) {
    final trimmed = url.trim();
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    final path = trimmed.startsWith('/') ? trimmed : '/$trimmed';
    return '${web.window.location.origin}$path';
  }
}
