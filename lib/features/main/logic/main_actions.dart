import '../../auth/data/auth_api.dart';
import '../data/main_api.dart';
import '../data/main_canvas.dart';
import '../data/main_pinned_page.dart';
import '../data/main_preferences.dart';
import '../data/main_space.dart';
import '../data/main_space_mutations.dart';

abstract final class MainActions {
  static EdumaSession? get currentSession => EdumaAuthApi.instance.currentSession;

  static Future<EdumaSession?> restoreSession({bool forceRefresh = false}) =>
      EdumaAuthApi.instance.restoreSession(forceRefresh: forceRefresh);

  static Future<MainHomeData> loadHome(EdumaSession session) => MainApi.instance.loadHome(session);

  static Future<List<MainCanvas>> loadRecentCanvases({int limit = 30}) =>
      MainApi.instance.loadRecentCanvases(limit: limit);

  static Future<MainSpace?> ensurePersonalSpace({String currentUserId = ''}) =>
      MainApi.instance.ensurePersonalSpace(currentUserId: currentUserId);

  static Future<List<MainPinnedPage>> loadPinnedPages(List<MainSpace> spaces) =>
      MainApi.instance.loadPinnedPages(spaces);

  static Future<List<String>> setSpacePinnedPageIds(String spaceId, List<String> pageIds) =>
      MainApi.instance.setSpacePinnedPageIds(spaceId, pageIds);

  static Future<MainSpacesPage> loadSpaces({
    required int page,
    String query = '',
    String currentUserId = '',
  }) => MainApi.instance.loadSpaces(
    page: page,
    query: query,
    currentUserId: currentUserId,
  );

  static Future<MainSpace?> createSpace({
    required String title,
    String? description,
    String? clientRef,
    String currentUserId = '',
  }) => MainApi.instance.createSpace(
    title: title,
    description: description,
    clientRef: clientRef,
    currentUserId: currentUserId,
  );

  static Future<MainSpacePreview> previewInvite(String input) => MainApi.instance.previewInvite(input);

  static Future<MainSpaceJoinResult> joinSpace(
    String input, {
    String currentUserId = '',
  }) => MainApi.instance.joinSpace(input, currentUserId: currentUserId);

  static Future<void> setSpacePinned(String spaceId, {required bool pinned}) =>
      MainApi.instance.setSpacePinned(spaceId, pinned: pinned);

  static Future<MainUserPreferences> loadPreferences() => MainPreferences.instance.load();

  static Future<void> saveSpaceGridView(bool grid) => MainPreferences.instance.saveSpaceGridView(grid);

  static Future<void> saveSpaceSort(MainSpaceSort sort) => MainPreferences.instance.saveSpaceSort(sort);
}
