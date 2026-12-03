import 'main_canvas.dart';

/// A pinned page resolved from `/spaces/{spaceId}/pages/pins` + `/spaces/{spaceId}/pages`.
class MainPinnedPage {
  const MainPinnedPage({
    required this.id,
    required this.spaceId,
    required this.spaceTitle,
    required this.title,
    required this.type,
    this.previewUrl,
    this.updatedAt,
  });

  final String id;
  final String spaceId;
  final String spaceTitle;
  final String title;
  final MainCanvasType type;
  final String? previewUrl;
  final DateTime? updatedAt;

  String get routePath => type == .dynamicCanvas ? '/spacePageCanvas' : '/spacePageStatic';

  String get viewerRoute => Uri(
    path: routePath,
    queryParameters: {'id': id, 'spaceId': spaceId},
  ).toString();
}
