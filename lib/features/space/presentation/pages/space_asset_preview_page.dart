import 'dart:async';

import 'package:http/browser_client.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

import '../../../../core/data/eduma_memory_cache.dart';
import '../../../../core/presentation/desktop_scaffolds.dart';
import '../../../../core/presentation/eduma_icons.dart';
import '../../../../core/presentation/eduma_link.dart';
import '../../../../core/presentation/eduma_rich_text.dart';
import '../../../../core/presentation/share_out_actions.dart';
import '../../../auth/data/auth_api.dart';
import '../../../main/data/main_space.dart';
import '../../data/space_detail_models.dart';
import '../../logic/space_detail_actions.dart';

class SpaceAssetPreviewPage extends StatefulComponent {
  const SpaceAssetPreviewPage({
    required this.spaceId,
    required this.assetId,
    this.directUrl = '',
    this.directName = '',
    this.initialPage = 1,
    super.key,
  });

  final String spaceId;
  final String assetId;
  final String directUrl;
  final String directName;
  final int initialPage;

  @override
  State<SpaceAssetPreviewPage> createState() => _SpaceAssetPreviewPageState();
}

class _SpaceAssetPreviewPageState extends State<SpaceAssetPreviewPage> {
  final BrowserClient _client = BrowserClient()..withCredentials = true;
  SpaceAsset? _asset;
  String? _textContent;
  double _zoom = 1.0;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void didUpdateComponent(covariant SpaceAssetPreviewPage oldComponent) {
    super.didUpdateComponent(oldComponent);
    if (oldComponent.spaceId != component.spaceId ||
        oldComponent.assetId != component.assetId ||
        oldComponent.directUrl != component.directUrl) {
      _asset = null;
      _textContent = null;
      _zoom = 1.0;
      unawaited(_load());
    }
  }

  @override
  void dispose() {
    _client.close();
    super.dispose();
  }

  Future<void> _load() async {
    final spaceId = component.spaceId.trim();
    final assetId = component.assetId.trim();
    final directUrl = component.directUrl.trim();

    if (directUrl.isNotEmpty) {
      final resolved = SpaceAsset(
        id: assetId.isEmpty ? 'direct' : assetId,
        spaceId: spaceId,
        title: component.directName.trim().isEmpty ? 'File preview' : component.directName.trim(),
        fileName: component.directName.trim().isEmpty ? null : component.directName.trim(),
        assetType: 'document',
        size: '',
        url: directUrl,
        createdAt: DateTime.now(),
      );
      setState(() {
        _asset = resolved;
        _loading = false;
        _error = null;
      });
      unawaited(_maybeLoadText(resolved));
      return;
    }

    if (spaceId.isEmpty || assetId.isEmpty) {
      setState(() {
        _loading = false;
        _error = 'This preview link is missing its space or file id.';
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final session = SpaceDetailActions.currentSession ?? await SpaceDetailActions.restoreSession();
      if (!mounted) return;
      if (session == null) {
        setState(() {
          _loading = false;
          _error = 'Sign in to view this file.';
        });
        return;
      }

      EdumaMemoryCache.instance.ensureUser(session.userId);
      var bundle = EdumaMemoryCache.instance.spaces[spaceId];
      bundle ??= await SpaceDetailActions.loadSpace(session, spaceId);
      if (!mounted) return;
      EdumaMemoryCache.instance.spaces[spaceId] = bundle;

      SpaceAsset? asset;
      for (final item in bundle.assets) {
        if (item.id == assetId) {
          asset = item;
          break;
        }
      }
      if (asset == null) {
        // Refresh fresh from network before failing (cached list could be stale).
        bundle = await SpaceDetailActions.loadSpace(session, spaceId);
        if (!mounted) return;
        EdumaMemoryCache.instance.spaces[spaceId] = bundle;
        for (final item in bundle.assets) {
          if (item.id == assetId) {
            asset = item;
            break;
          }
        }
      }
      if (asset == null) {
        throw const MainApiException('This file is no longer available in the space.');
      }
      setState(() {
        _asset = asset;
        _loading = false;
      });
      unawaited(_maybeLoadText(asset));
    } on AuthApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.message;
      });
    } on MainApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.message;
      });
    }
  }

  Future<void> _maybeLoadText(SpaceAsset asset) async {
    final ext = asset.extension.toLowerCase();
    const textExts = {
      'md',
      'markdown',
      'txt',
      'json',
      'yaml',
      'yml',
      'csv',
      'dart',
      'js',
      'ts',
      'py',
      'css',
      'html',
      'xml',
      'sql',
      'sh',
      'log',
    };
    if (!textExts.contains(ext)) return;
    final uri = Uri.tryParse(asset.url.trim());
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) return;
    try {
      final res = await _client.get(uri);
      if (!mounted || res.statusCode < 200 || res.statusCode >= 300) return;
      setState(() => _textContent = res.body);
    } catch (_) {}
  }

  @override
  Component build(BuildContext context) {
    final asset = _asset;
    final title = asset?.displayName ?? 'File preview';
    final fallbackHref = component.spaceId.trim().isEmpty
        ? '/main'
        : '/spaceDetail?id=${Uri.encodeComponent(component.spaceId)}';

    return main_(
      classes: 'space-asset-preview',
      [
        pureAppBar(
          title: title,
          subtitle: asset?.fileName,
          fallbackHref: fallbackHref,
          trailing: asset == null
              ? null
              : button(
                  type: ButtonType.button,
                  classes: 'eduma-desktop-pill',
                  attributes: {'aria-label': 'Share file link', 'title': 'Share link'},
                  onClick: () {
                    final url = asset.url.trim().isNotEmpty ? asset.url : Uri.base.toString();
                    ShareOutActions.shareLink(url: url, title: asset.displayName);
                  },
                  [edumaIcon(EdumaIcons.share, size: 17)],
                ),
        ),
        div(classes: 'space-asset-preview__body', [
          if (_loading)
            div(
              classes: 'space-asset-preview__state',
              attributes: {'role': 'status', 'aria-live': 'polite'},
              [span(classes: 'main-home__spinner', [])],
            )
          else if (_error case final message?)
            div(
              classes: 'space-asset-preview__state space-asset-preview__state--error',
              attributes: {'role': 'alert'},
              [
                h2([.text('File unavailable')]),
                p([.text(message)]),
                edumaLink(
                  to: fallbackHref,
                  classes: 'space-asset-preview__back-link',
                  children: [.text('Back to space')],
                ),
              ],
            )
          else if (asset != null)
            _preview(asset),
        ]),
      ],
    );
  }

  Component _preview(SpaceAsset asset) {
    final uri = Uri.tryParse(asset.url.trim());
    if (uri == null || !uri.hasAuthority || (uri.scheme != 'http' && uri.scheme != 'https')) {
      return div(
        classes: 'space-asset-preview__state space-asset-preview__state--error',
        attributes: {'role': 'alert'},
        [
          h2([.text('File unavailable')]),
          p([.text('This file does not have a valid web address.')]),
        ],
      );
    }

    final extension = asset.extension.toLowerCase();
    final driveFileId = _driveFileId(uri);
    final apiBase = edumaApiBaseUrl.replaceAll(RegExp(r'/$'), '');
    final isImage = const {'jpg', 'jpeg', 'png', 'gif', 'webp', 'avif', 'bmp', 'svg'}.contains(extension);
    final isMarkdown = extension == 'md' || extension == 'markdown';
    final isText = const {
      'txt',
      'json',
      'yaml',
      'yml',
      'csv',
      'dart',
      'js',
      'ts',
      'py',
      'css',
      'html',
      'xml',
      'sql',
      'sh',
      'log',
    }.contains(extension);

    final previewUrl = driveFileId == null
        ? (extension == 'pdf' && component.initialPage > 1
              ? '$uri#page=${component.initialPage}'
              : uri.toString())
        : isImage
        ? '$apiBase/uploads/drive/${Uri.encodeComponent(driveFileId)}/thumbnail?sz=w1600'
        : Uri.https('drive.google.com', '/file/d/$driveFileId/preview').toString();
    final openUrl = driveFileId == null
        ? uri.toString()
        : '$apiBase/uploads/drive/${Uri.encodeComponent(driveFileId)}';

    final content = driveFileId != null
        ? isImage
              ? _imageZoomView(previewUrl, asset.displayName)
              : iframe(
                  src: previewUrl,
                  referrerPolicy: .noReferrer,
                  classes: 'space-asset-preview__document',
                  attributes: {'title': 'Preview of ${asset.displayName}'},
                  const [],
                )
        : isImage
        ? _imageZoomView(previewUrl, asset.displayName)
        : extension == 'pdf'
        ? iframe(
            src: previewUrl,
            referrerPolicy: .noReferrer,
            classes: 'space-asset-preview__document',
            attributes: {'title': 'Preview of ${asset.displayName}'},
            const [],
          )
        : const {'mp3', 'm4a', 'aac', 'ogg', 'wav', 'flac'}.contains(extension)
        ? audio(
            src: uri.toString(),
            controls: true,
            preload: .metadata,
            classes: 'space-asset-preview__audio',
            const [],
          )
        : const {'mp4', 'm4v', 'webm', 'mov'}.contains(extension)
        ? video(
            src: uri.toString(),
            controls: true,
            preload: .metadata,
            classes: 'space-asset-preview__video',
            const [],
          )
        : (isMarkdown && _textContent != null)
        ? div(classes: 'space-asset-preview__markdown', edumaRenderMarkdownBlocks(_textContent!))
        : (isText && _textContent != null)
        ? pre(classes: 'space-asset-preview__code', [code([.text(_textContent!)])])
        : div(
            classes: 'space-asset-preview__state',
            [
              h2([.text('Preview not available for this file type')]),
              p([.text('Download or open the file in a new tab to view it.')]),
            ],
          );

    return div(classes: 'space-asset-preview__content', [
      div(classes: 'space-asset-preview__viewer', [content]),
      div(classes: 'space-asset-preview__footer-actions', [
        if (isImage) ...[
          button(
            type: ButtonType.button,
            classes: 'eduma-desktop-pill',
            onClick: () => setState(() => _zoom = (_zoom - 0.25).clamp(0.5, 3.0)),
            [.text('− Zoom')],
          ),
          button(
            type: ButtonType.button,
            classes: 'eduma-desktop-pill',
            onClick: () => setState(() => _zoom = 1.0),
            [.text('${(_zoom * 100).round()}%')],
          ),
          button(
            type: ButtonType.button,
            classes: 'eduma-desktop-pill',
            onClick: () => setState(() => _zoom = (_zoom + 0.25).clamp(0.5, 3.0)),
            [.text('+ Zoom')],
          ),
        ],
        a(
          href: openUrl,
          attributes: {'download': asset.fileName ?? asset.displayName, 'rel': 'noopener noreferrer'},
          classes: 'space-asset-preview__open-link',
          [edumaIcon(EdumaIcons.download, size: 15), span([.text('Download')])],
        ),
        a(
          href: openUrl,
          target: Target.blank,
          attributes: {
            'rel': 'noopener noreferrer',
            'title': 'Open ${asset.displayName} in a new tab',
          },
          classes: 'space-asset-preview__open-link',
          [.text('Open in new tab')],
        ),
      ]),
    ]);
  }

  Component _imageZoomView(String url, String altText) => div(
    classes: 'space-asset-preview__image-stage',
    [
      img(
        src: url,
        alt: altText,
        classes: 'space-asset-preview__image',
        styles: Styles(raw: {'transform': 'scale($_zoom)', 'transform-origin': 'center center'}),
      ),
    ],
  );
}

String? _driveFileId(Uri uri) {
  const driveHosts = {
    'drive.google.com',
    'drive.usercontent.google.com',
    'docs.google.com',
  };
  if (!driveHosts.contains(uri.host.toLowerCase())) return null;

  final queryId = uri.queryParameters['id'];
  if (queryId != null && queryId.isNotEmpty) return queryId;

  final segments = uri.pathSegments;
  final dIndex = segments.indexOf('d');
  if (dIndex >= 0 && dIndex + 1 < segments.length) return segments[dIndex + 1];
  return null;
}
