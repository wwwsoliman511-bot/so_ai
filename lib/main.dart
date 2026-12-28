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
  final tts = FlutterTts();
  final speech = SpeechToText();
  bool listening = false;
  Future<void> send(String text) async {
    if (text.trim().isEmpty) return;
    setState(() {
      messages.add({'role': 'user', 'text': text.trim()});
      messages.add({'role': 'ai', 'text': 'جارٍ التفكير...'});
    });
    controller.clear();
    try {
      final history = messages
          .where((m) => m['text'] != 'جارٍ التفكير...')
          .map((m) => '${m['role'] == 'user' ? 'المستخدم' : 'SO AI'}: ${m['text']}')
          .join('\n');
      final prompt = Uri.encodeComponent(
        'أنت SO AI، مساعد ذكي مثل Meta AI. رد بالعربية. هذه المحادثة:\n$history\nرد على آخر رسالة فقط.',
      );
      final client = HttpClient();
      final request = await client.getUrl(
        Uri.parse('https://text.pollinations.ai/$prompt'),
      );
      final response = await request.close();
      final reply = await response.transform(utf8.decoder).join();
      setState(() => messages.last['text'] = reply.trim());
            saveChat();
    } catch (e) {
      setState(() => messages.last['text'] = 'صار خطأ، تأكد من النت وحاول مرة ثانية.');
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
            child: const Text('📷 الكاميرا'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, ImageSource.gallery),
            child: const Text('🖼️ المعرض'),
          ),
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
    try {
      final bytes = await file.readAsBytes();
      final body = jsonEncode({
        'model': 'openai',
        'messages': [
          {
            'role': 'user',
            'content': [
              {'type': 'text', 'text': 'صف هذه الصورة بالعربية بالتفصيل'},
              {
                'type': 'image_url',
                'image_url': {'url': 'data:image/jpeg;base64,${base64Encode(bytes)}'}
              },
            ],
          }
        ],
      });
      final client = HttpClient();
      final request = await client.postUrl(
        Uri.parse('https://text.pollinations.ai/openai'),
      );
      request.headers.contentType = ContentType.json;
      request.write(body);
      final response = await request.close();
      final result = jsonDecode(await response.transform(utf8.decoder).join());
      final reply = result['choices'][0]['message']['content'];
      setState(() => messages.last['text'] = reply);
    } catch (e) {
      setState(() => messages.last['text'] = 'ما قدرت أحلل الصورة، حاول مرة ثانية.');
    }
  }

  Future<void> saveFile(String text) async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/SO_AI.txt');
    await file.writeAsString(text);
    await Share.shareXFiles([XFile(file.path)], text: 'ملف من SO AI');
  }
  Future<void> buildApp() async {
    final ideaController = TextEditingController();
    final idea = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('ابنِ تطبيقًا'),
        content: TextField(
          controller: ideaController,
          decoration: const InputDecoration(hintText: 'مثال: آلة حاسبة، لعبة ثعبان...'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, ideaController.text),
            child: const Text('ابنِ'),
          ),
        ],
      ),
    );
    if (idea == null || idea.trim().isEmpty) return;
    setState(() {
      messages.add({'role': 'user', 'text': 'ابنِ تطبيق: $idea'});
      messages.add({'role': 'ai', 'text': 'جارٍ بناء التطبيق...'});
    });
    try {
      final prompt = Uri.encodeComponent(
        'اكتب تطبيق ويب كامل في ملف HTML واحد فقط، بدون أي شرح، يبدأ بـ <!DOCTYPE html>. التطبيق: $idea. اجعله جميلًا وبالعربية ويعمل باللمس.',
      );
      final client = HttpClient();
      final request = await client.getUrl(
        Uri.parse('https://text.pollinations.ai/$prompt'),
      );
      final response = await request.close();
      var html = await response.transform(utf8.decoder).join();
      final start = html.indexOf('<!DOCTYPE html>');
      if (start > 0) html = html.substring(start);
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/app.html');
      await file.writeAsString(html);
      setState(() => messages.last['text'] = 'تم بناء التطبيق ✅ اضغط مطوّلًا على هذه الرسالة لحفظه، أو انتظر فتحه الآن.');
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => AppPreview(html: html, title: idea)),
      );
    } catch (e) {
      setState(() => messages.last['text'] = 'فشل البناء، حاول مرة ثانية.');
    }
  }
    Future<void> speak(String text) async {
    await tts.setLanguage('ar-SA');
    await tts.speak(text);
  }

  Future<void> listen() async {
    if (listening) {
      await speech.stop();
      setState(() => listening = false);
      return;
    }
    final available = await speech.initialize();
    if (!available) return;
    setState(() => listening = true);
    await speech.listen(
      localeId: 'ar_SA',
      onResult: (result) {
        controller.text = result.recognizedWords;
        if (result.finalResult) {
          setState(() => listening = false);
          send(result.recognizedWords);
        }
      },
    );
  }
    Future<void> saveChat() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('chat', jsonEncode(messages));
  }

  Future<void> loadChat() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('chat');
    if (saved == null) return;
    setState(() {
      messages
        ..clear()
        ..addAll((jsonDecode(saved) as List)
            .map((e) => Map<String, String>.from(e)));
    });
  }

  @override
  void initState() {
    super.initState();
    loadChat();
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
     appBar: AppBar(
        title: const Text('SO AI'),
        actions: [
          IconButton(
            icon: const Icon(Icons.brightness_6),
            onPressed: () {
              themeMode.value = themeMode.value == ThemeMode.dark
                  ? ThemeMode.light
                  : ThemeMode.dark;
            },
          ),
        ],
      ),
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
                  child: GestureDetector(
                                        onTap: () => speak(messages[i]['text']!),
                                        onDoubleTap: () {
                      Clipboard.setData(
                          ClipboardData(text: messages[i]['text']!));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('تم نسخ الرد 📋')),
                      );
                    },
                    onLongPress: () => saveFile(messages[i]['text']!),
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isUser ? Colors.deepPurple : Colors.grey.shade800,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(messages[i]['text']!),
                    ),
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
              child: ActionChip(
                          label: Text(t),
                          onPressed: () => t == 'ابنِ تطبيقًا' ? buildApp() : send(t),
                        ),
                      ))
                  .toList(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                IconButton(
                  icon: Icon(listening ? Icons.mic : Icons.mic_none,
                      color: listening ? Colors.red : null),
                  onPressed: listen,
                ),
                IconButton(
                  icon: const Icon(Icons.image),
                  onPressed: pickImage,
                ),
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
class AppPreview extends StatelessWidget {
  final String html;
  final String title;
  const AppPreview({super.key, required this.html, required this.title});
  @override
  Widget build(BuildContext context) {
    final controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..loadHtmlString(html);
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: WebViewWidget(controller: controller),
    );
  }
}
