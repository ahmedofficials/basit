import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../editor/editor_state.dart';
import '../models/clip_segment.dart';
import '../theme/basit_theme.dart';
import '../widgets/basit_pill_button.dart';
import 'editor_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.openEditorDirectly = false});

  final bool openEditorDirectly;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final EditorState _editorState = EditorState();

  @override
  void initState() {
    super.initState();
    if (widget.openEditorDirectly) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _goToEditor());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('بسيط')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(28),
                ),
                child: Column(
                  children: [
                    const Icon(Icons.auto_awesome_rounded, size: 54, color: BasitTheme.pink),
                    const SizedBox(height: 12),
                    Text('حرر فيديوهاتك بسرعة وبساطة', style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 16),
                    BasitPillButton(
                      label: 'استيراد فيديو',
                      icon: Icons.add_rounded,
                      onTap: _pickAndOpen,
                      backgroundColor: BasitTheme.pink,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              BasitPillButton(
                label: 'مشروع تجريبي',
                icon: Icons.play_circle_fill_rounded,
                onTap: _loadDemoAndOpen,
                backgroundColor: BasitTheme.mint,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickAndOpen() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.video);
    final path = result?.files.single.path;
    if (path == null || !mounted) {
      return;
    }

    _editorState.setSegments([
      ClipSegment(
        id: 'clip_0',
        sourcePath: path,
        trimStartMs: 0,
        trimEndMs: 15000,
        orderIndex: 0,
      ),
    ]);
    _goToEditor();
  }

  void _loadDemoAndOpen() {
    _editorState.setSegments([
      const ClipSegment(
        id: 'demo_0',
        sourcePath: '/tmp/demo.mp4',
        trimStartMs: 0,
        trimEndMs: 8000,
        orderIndex: 0,
      ),
      const ClipSegment(
        id: 'demo_1',
        sourcePath: '/tmp/demo.mp4',
        trimStartMs: 8000,
        trimEndMs: 15000,
        orderIndex: 1,
      ),
    ]);
    _goToEditor();
  }

  void _goToEditor() {
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        pageBuilder: (_, __, ___) => EditorScreen(state: _editorState),
        transitionsBuilder: (_, animation, __, child) {
          final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutBack);
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(begin: const Offset(0, 0.08), end: Offset.zero).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
  }
}
