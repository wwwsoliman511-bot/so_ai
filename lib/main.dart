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
      final bytes = await file.readAsBytes();
      final body = jsonEncode({
        'model': 'openai',
        'messages': [
          {
            'role': 'user',
            'content': [
              {'type': 'text', 'text': 'أنت SO AI. صف هذه الصورة بالعربية بالتفصيل'},
              {
                'type': 'image_url',
                'image_url': {'url': 'data:image/jpeg;base64,${base64Encode(bytes)}'}
              },
            ],
          }
        ],
      });
      final client = HttpClient();
      final request =
          await client.postUrl(Uri.parse('https://text.pollinations.ai/openai'));
      request.headers.contentType = ContentType.json;
      request.write(body);
      final response = await request.close();
      final result =
          jsonDecode(await response.transform(utf8.decoder).join());
      addAi(result['choices'][0]['message']['content']);
    } catch (e) {
      addAi('ما قدرت أحلل الصورة، حاول مرة ثانية.');
    }
  }

  Future<void> saveFile(String text) async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/SO_AI.txt');
    await file.writeAsString(text);
    await Share.shareXFiles([XFile(file.path)], text: 'ملف من SO AI');
  }

  Future<dynamic> github(String method, String path, String token,
      [Map<String, dynamic>? body]) async {
    final client = HttpClient();
    final request =
        await client.openUrl(method, Uri.parse('https://api.github.com$path'));
    request.headers.set('Authorization', 'Bearer $token');
    request.headers.set('Accept', 'application/vnd.github+json');
    if (body != null) {
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode(body));
    }
    final response = await request.close();
    final text = await response.transform(utf8.decoder).join();
    if (response.statusCode >= 400) {
      throw Exception('GitHub ${response.statusCode}: $text');
    }
    return text.isEmpty ? null : jsonDecode(text);
  }

  Future<void> buildApp() async {
    final prefs = await SharedPreferences.getInstance();
    final ideaC = TextEditingController();
    final tokenC = TextEditingController(text: prefs.getString('gh_token') ?? '');
    final repoC = TextEditingController(text: prefs.getString('gh_repo') ?? '');
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('ابنِ تطبيق APK'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: ideaC,
                decoration: const InputDecoration(labelText: 'فكرة التطبيق')),
            TextField(controller: repoC,
                decoration: const InputDecoration(
                    labelText: 'المستودع', hintText: 'username/repo')),
            TextField(controller: tokenC, obscureText: true,
                decoration: const InputDecoration(labelText: 'GitHub Token')),
          ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('ابنِ APK')),
        ],
      ),
    );
    if (ok != true || ideaC.text.trim().isEmpty) return;
    final token = tokenC.text.trim();
    final repo = repoC.text.trim();
    await prefs.setString('gh_token', token);
    await prefs.setString('gh_repo', repo);
    setState(() {
      messages.add({'role': 'user', 'text': 'ابنِ تطبيق APK: ${ideaC.text}'});
      messages.add({'role': 'ai', 'text': 'جارٍ كتابة كود التطبيق...'});
    });
    toBottom();
    try {
      var code = await askAi(
          'اكتب تطبيق Flutter كامل في ملف main.dart واحد فقط، بدون أي شرح وبدون علامات كود. استخدم مكتبة material فقط، ممنوع أي حزم خارجية. التطبيق بالعربية واتجاه RTL وجميل ويعمل باللمس. الفكرة: ${ideaC.text}');
      code = code.replaceAll('```dart', '').replaceAll('```', '').trim();
      final start = code.indexOf('import');
      if (start > 0) code = code.substring(start);
      if (!code.contains('void main')) throw Exception('الكود المولد ناقص');

      addAi('تم كتابة الكود ✅ جارٍ رفعه إلى GitHub...');
      String? sha;
      try {
        final old = await github('GET', '/repos/$repo/contents/lib/main.dart', token);
        sha = old['sha'];
      } catch (_) {}
      await github('PUT', '/repos/$repo/contents/lib/main.dart', token, {
        'message': 'SO AI build: ${ideaC.text}',
        'content': base64Encode(utf8.encode(code)),
        if (sha != null) 'sha': sha,
      });

      addAi('تم الرفع ✅ جارٍ تشغيل البناء...');
      await github('POST',
          '/repos/$repo/actions/workflows/build.yml/dispatches', token,
          {'ref': 'main'});
      await Future.delayed(const Duration(seconds: 8));
      final runs = await github(
          'GET', '/repos/$repo/actions/runs?per_page=1', token);
      final run = runs['workflow_runs'][0];
      final runId = run['id'];
      final runUrl = run['html_url'];

      for (var i = 0; i < 40; i++) {
        await Future.delayed(const Duration(seconds: 15));
        final r = await github('GET', '/repos/$repo/actions/runs/$runId', token);
        addAi('جارٍ البناء... الحالة: ${r['status']}\n$runUrl');
        if (r['status'] == 'completed') {
          if (r['conclusion'] == 'success') {
            addAi('تم بناء تطبيقك بنجاح 🎉\nافتح الرابط وانزل لقسم Artifacts ونزّل APK:\n$runUrl');
          } else {
            addAi('فشل البناء ❌ شوف السبب هنا:\n$runUrl');
          }
          return;
        }
      }
      addAi('البناء أخذ وقت طويل، تابعه هنا:\n$runUrl');
    } catch (e) {
      addAi('فشل البناء: $e');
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
    toBottom();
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
              controller: scroll,
              padding: const EdgeInsets.all(12),
              itemCount: messages.length,
              itemBuilder: (context, i) {
                final isUser = messages[i]['role'] == 'user';
                return Align(
                  alignment:
                      isUser ? Alignment.centerRight : Alignment.centerLeft,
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
                          onPressed: () =>
                              t == 'ابنِ تطبيقًا' ? buildApp() : send(t),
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
                    icon: const Icon(Icons.image), onPressed: pickImage),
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
