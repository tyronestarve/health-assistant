import 'package:flutter/material.dart';
import 'package:health_assistant_app/services/gemini_service.dart';
import 'package:health_assistant_app/services/sheets_service.dart';
import 'package:health_assistant_app/models/health_record.dart';
import 'package:intl/intl.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final GeminiService _gemini = GeminiService();
  final SheetsService _sheets = SheetsService();
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  
  // History structure: role: 'user'|'model', text: String
  final List<Map<String, String>> _messages = [
    {"role": "model", "text": "你好！我是你的专属代谢矫正专家。关于你的饮食、用药或身体反应，随时问我。"}
  ];
  
  bool _isLoading = false;
  String? _healthContext;

  @override
  void initState() {
    super.initState();
    _loadHealthContext();
  }

  Future<void> _loadHealthContext() async {
    try {
      final records = await _sheets.fetchLocalRecords();
      if (records.isEmpty) return;

      // Sort Date DESC
      records.sort((a, b) => b.date.compareTo(a.date));

      final buffer = StringBuffer();
      

      
      // 0. Target Info
      buffer.writeln("目标体重 (Target Weight): 75.0 kg");
      buffer.writeln("当前日期: ${DateFormat('yyyy-MM-dd').format(DateTime.now())}\n");

      // 1. Weight History (Only valid weights)
      final weights = records.where((r) => r.type == RecordType.weight && r.weight > 0).toList();
      if (weights.isNotEmpty) {
        buffer.writeln("体重记录 (Weight History - Descending):");
        for (var w in weights) {
          String extra = "";
          if (w.insight != null && w.insight!.isNotEmpty) extra += " (Bot: ${w.insight!.split('\n').first})";
          buffer.writeln("- ${DateFormat('yyyy-MM-dd').format(w.date)}: ${w.weight}kg$extra");
        }
      }

      // 2. Injection History
      final injections = records.where((r) => r.hasInjection).toList();
      if (injections.isNotEmpty) {
        buffer.writeln("\n注射记录 (Injection History - Descending):");
        for (var i in injections) {
          buffer.writeln("- ${DateFormat('yyyy-MM-dd').format(i.date)}: ${i.injectionDose} @ ${i.injectionSite}");
        }
      }

      // 3. Meal History (All)
      final meals = records.where((r) => r.type == RecordType.meal).toList();
      if (meals.isNotEmpty) {
        buffer.writeln("\n完整饮食记录 (Meal History - Descending):");
        for (var m in meals) {
           buffer.writeln("- ${DateFormat('yyyy-MM-dd HH:mm').format(m.date)}: ${m.title} -> ${m.insight?.replaceAll('\n', ' ') ?? ''}");
        }
      }

      setState(() {
        _healthContext = buffer.toString();
      });
      print("✅ Health Context Loaded (${_healthContext?.length} chars)");
    } catch (e) {
      print("⚠️ Failed to load health context: $e");
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendMessage() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _isLoading) return;

    _controller.clear();
    setState(() {
      _messages.add({"role": "user", "text": text});
      _isLoading = true;
    });
    _scrollToBottom();

    try {
      final response = await _gemini.chat(
        text, 
        _messages.sublist(0, _messages.length - 1),
        recordContext: _healthContext
      );
      
      setState(() {
        _messages.add({"role": "model", "text": response});
      });
    } catch (e) {
      setState(() {
        _messages.add({"role": "model", "text": "Error: $e"});
      });
    } finally {
      setState(() => _isLoading = false);
      _scrollToBottom();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Health Coach AI")),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.all(16),
              itemCount: _messages.length,
              itemBuilder: (ctx, i) {
                final msg = _messages[i];
                final isUser = msg['role'] == 'user';
                return Align(
                  alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    padding: const EdgeInsets.all(12),
                    constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.8),
                    decoration: BoxDecoration(
                      color: isUser ? Colors.blue.shade600 : Colors.grey.shade200,
                      borderRadius: BorderRadius.only(
                        topLeft: const Radius.circular(12),
                        topRight: const Radius.circular(12),
                        bottomLeft: isUser ? const Radius.circular(12) : Radius.zero,
                        bottomRight: isUser ? Radius.zero : const Radius.circular(12),
                      ),
                    ),
                    child: Text(
                      msg['text']!,
                      style: TextStyle(color: isUser ? Colors.white : Colors.black87),
                    ),
                  ),
                );
              },
            ),
          ),
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.all(8.0),
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          if (_messages.length <= 1)
            Container(
              height: 50,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  "我目前的减重效果如何？",
                  "下一次打针应该打哪里？",
                  "最近饮食有什么建议？",
                  "我的BMI趋势如何？"
                ].map((q) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ActionChip(
                    label: Text(q),
                    backgroundColor: Colors.indigo.shade50,
                    onPressed: () {
                      _controller.text = q;
                      _sendMessage();
                    },
                  ),
                )).toList(),
              ),
            ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(8.0),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      decoration: InputDecoration(
                        hintText: "Ask about diet, symptoms...",
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                      ),
                      onSubmitted: (_) => _sendMessage(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _sendMessage,
                    icon: const Icon(Icons.send),
                  )
                ],
              ),
            ),
          )
        ],
      ),
    );
  }
}
