import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:sagahelper/components/skeleton/constrained_content.dart';
import 'package:sagahelper/components/tool_card.dart';

class ToolsPage extends StatelessWidget {
  const ToolsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      appBar: AppBar(
        title: const Text('Tools'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        // Tools is a short list: cap it so cards don't span the whole window
        // on PC/tablet (responsive-ui.md Fase R3).
        child: ConstrainedContent(
          maxWidth: 800,
          child: ListView(
            padding: const EdgeInsets.only(top: 8, bottom: 24),
            children: [
              ToolCard(
                title: 'Recruitment Calculator',
                subtitle: 'Find the best tag combinations',
                icon: Icons.how_to_reg,
                onTap: () => context.push('/tools/recruitment'),
              ),
            ],
          ),
        ),
      ),
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
    );
  }
}
