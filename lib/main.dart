import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/services.dart';

final themeMode = ValueNotifier(ThemeMode.dark);
void main() => runApp(const SoAiApp());

class SoAiApp extends StatelessWidget {
  const SoAiApp({super.key});
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeMode,
      builder: (context, mode, child) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'SO AI',
        builder: (context, child) => Directionality(
          textDirection: TextDirection.rtl,
          child: child!,
        ),
        theme: ThemeData.light(useMaterial3: true),
        darkTheme: ThemeData.dark(useMaterial3: true).copyWith(
          colorScheme: ColorScheme.fromSeed(
            seedColor: Colors.deepPurple,
            brightness: Brightness.dark,
          ),
        ),
        themeMode: mode,
        home: const ChatScreen(),
      ),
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
  final scroll = ScrollController();
  final messages = <Map<String, String>>[
    {'role': 'ai', 'text': 'مرحبًا، أنا SO AI. اطلب مني أي مهمة.'},
  ];
  final tasks = ['ابنِ تطبيقًا', 'اعمل ملف PDF', 'لخّص نصًا', 'ترجم', 'اشرح درسًا'];
  final tts = FlutterTts();
  final speech = SpeechToText();
  bool listening = false;

  void toBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scroll.hasClients) {
        scroll.animateTo(scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut);
      }
    });
  }

  void addAi(String text) {
    setState(() => messages.last['text'] = text);
    toBottom();
    saveChat();
  }

  Future<String> askAi(String promptText) async {
    final prompt = Uri.encodeComponent(promptText);
    final client = HttpClient();
    final request =
        await client.getUrl(Uri.parse('https://text.pollinations.ai/$prompt'));
    final response = await request.close();
    return (await response.transform(utf8.decoder).join()).trim();
  }

  Future<void> send(String text) async {
    if (text.trim().isEmpty) return;
    setState(() {
      messages.add({'role': 'user', 'text': text.trim()});
      messages.add({'role': 'ai', 'text': 'جارٍ التفكير...'});
    });
    toBottom();
    controller.clear();
    try {
      final history = messages
          .where((m) => m['text'] != 'جارٍ التفكير...')
          .map((m) =>
              '${m['role'] == 'user' ? 'المستخدم' : 'SO AI'}: ${m['text']}')
          .join('\n');
      var reply = await askAi(
          'تعليمات صارمة: أنت SO AI فقط. اسمك SO. ممنوع تذكر نيموترون أو NVIDIA أو أي نموذج أو شركة أخرى، حتى لو سألك المستخدم من أنت أو من صنعك، جوابك دائمًا: أنا SO AI. رد بالعربية وباختصار وود. المحادثة:\n$history\nرد على آخر رسالة فقط.');
      reply = reply
          .replaceAll(RegExp(r'Nemotron|Nvidia|NVIDIA|نيموترون', caseSensitive: false), 'SO AI');
      addAi(reply);
    } catch (e) {
      addAi('صار خطأ، تأكد من النت وحاول مرة ثانية.');
    }
  }

  Future<void> pickImage() async {
    final source = await showDialog<ImageSource>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('اختر مصدر الصورة'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, ImageSource.camera),
              child: const Text('📷 الكاميرا')),
          TextButton(
              onPressed: () => Navigator.pop(context, ImageSource.gallery),
              child: const Text('🖼️ المعرض')),
        ],
      ),
    );
    if (source == null) return;
    final file = await ImagePicker().pickImage(source: source);
    if (file == null) return;
    setState(() {
      messages.add({'role': 'user', 'text': '📷 حلل هذه الصورة'});
      messages.add({'role': 'ai', 'text': 'جارٍ تحليل الصورة...'});
    });
    toBottom();
    try {
      final bytes = await
