import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:health_assistant_app/services/gemini_service.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("健康档案 (Profile)")),
      body: Markdown(
        data: GeminiService.userProfile,
        styleSheet: MarkdownStyleSheet(
          h1: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.indigo),
          h2: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.indigoAccent),
          h3: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black87),
          p: const TextStyle(fontSize: 14, height: 1.5),
          listBullet: const TextStyle(color: Colors.indigo),
        ),
      ),
    );
  }
}
