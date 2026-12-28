import 'package:flutter/material.dart';

void main() => runApp(const SoAiApp());

class SoAiApp extends StatelessWidget {
  const SoAiApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'SO AI',
      theme: ThemeData.dark(useMaterial3: true).copyWith(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.deepPurple,
          brightness: Brightness.dark,
        ),
      ),
      home: const ChatScreen(),
    );
  }
}

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final controller = TextEditingController();
  final messages = <Map<String, String>>[
    {'role': 'ai', 'text': 'مرحبًا، أنا SO AI. اطلب مني أي مهمة.'},
  ];
  final tasks = ['ابنِ تطبيقًا', 'اعمل ملف PDF', 'لخّص نصًا', 'ترجم', 'اشرح درسًا'];

  void send(String text) {
    if (text.trim().isEmpty) return;
    setState(() {
      messages.add({'role': 'user', 'text': text.trim()});
      messages.add({'role': 'ai', 'text': 'استلمت طلبك: ${text.trim()}'});
    });
    controller.clear();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('SO AI')),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: messages.length,
              itemBuilder: (context, i) {
                final isUser = messages[i]['role'] == 'user';
                return Align(
                  alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isUser ? Colors.deepPurple : Colors.grey.shade800,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(messages[i]['text']!),
                  ),
                );
              },
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              children: tasks
                  .map((t) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ActionChip(label: Text(t), onPressed: () => send(t)),
                      ))
                  .toList(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: controller,
                    decoration: const InputDecoration(
                      hintText: 'اكتب مهمتك هنا...',
                      border: OutlineInputBorder(),
                    ),
                    onSubmitted: send,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.send),
                  onPressed: () => send(controller.text),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
