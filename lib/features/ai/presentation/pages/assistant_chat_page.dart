import 'package:jaspr/jaspr.dart';

import '../../../../core/presentation/eduma_link.dart';
import '../../../../core/presentation/flutter_embedded_page.dart';
import '../../../main/presentation/pages/main_home.dart';

/// `/assistantChat` / `/assistantNewChat`: Home with the AI assistant overlay
/// open over it (optionally resuming `conversationId`).
class AssistantChatPage extends StatefulComponent {
  const AssistantChatPage({this.conversationId, super.key});

  final String? conversationId;

  @override
  State<AssistantChatPage> createState() => _AssistantChatPageState();
}

class _AssistantChatPageState extends State<AssistantChatPage> {
  @override
  void initState() {
    super.initState();
    Future<void>.microtask(() {
      if (!mounted) return;
      openAiChatOverlay(
        context,
        conversationId: component.conversationId,
        onClosed: () {
          if (mounted) edumaNavigate(context, '/main', replace: true);
        },
      );
    });
  }

  @override
  Component build(BuildContext context) => const MainHomePage();
}
