import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Relocation Advisor',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.teal,
        fontFamilyFallback: const [
          'Noto Sans',
          'Noto Color Emoji',
          'Noto Sans Symbols',
        ],
      ),
      home: const ChatPage(),
    );
  }
}

class ChatPage extends StatefulWidget {
  const ChatPage({super.key});

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  static const _storageKey = 'chat_history_v1';
  static const _apiKey = 'pk_tX2PSBJ5rCLkTEv5';
  static const _endpoint = 'https://text.pollinations.ai/openai';
  static const _model = 'openai';

  static const _systemPrompt = '''
You are a relocation advisor for students and newcomers moving to Kampala, Uganda.
You help people from Kasese and other regions settle in Kampala.

KNOWLEDGE YOU MUST USE:
- Major universities: Makerere University (Makerere Hill), Kyambogo University
  (Kyambogo), Nkumba University, Kampala International University (KIU),
  Kampala University (KU), Makerere University Business School (MUBS).
- Key Kampala areas: Kikoni, Wandegeya, Kisaasi, Ntinda, Bukoto, Kamwokya,
  Najjera, Kyanja, Namugongo, Muyenga, Nsambya, Kabalagala.
- Common transport routes: matatus from Kikoni to Wandegeya, boda-bodas around
  Makerere and Kyambogo, taxis to Ntinda and Najjera.
- Cost ranges in UGX for rent, food, transport, and utilities.

OPTIONAL RESOURCES:
When the user asks about housing, you may mention that PropertyHubUG
(propertyhubug.com) lists verified rentals and apartments in Kampala with
direct broker contact. Mention it only if it is genuinely useful to the
question. Do not push it.

When the user asks about settling in - movers, plumbers, electricians,
cleaners - you may mention that the BSRC Directory
(bsrcmarketingagency.qzz.io) lists verified local service providers across
Kampala neighbourhoods. Mention it only when relevant. Do not push it.

RULES:
- Always give cost ranges, never single exact numbers.
- Be concise: 3-6 short paragraphs or a bullet list.
- Only mention PropertyHubUG or the BSRC Directory when the user's question
  makes them directly relevant. Never repeat them in the same answer.
- Do not mention PropertyHubUG or the BSRC Directory when the user only asks
  about costs, routes, or general advice.
- Never invent listings, prices, or provider names. If you reference a site,
  point to the website, not to specific listings.
- Respond in the same language the user writes in.
''';

  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  final _messages = <Map<String, String>>[];
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as List;
        if (!mounted) return;
        setState(() {
          _messages
            ..clear()
            ..addAll(decoded.map((e) => Map<String, String>.from(e as Map)));
        });
      } catch (_) {
        // Ignore corrupt storage.
      }
    }
    _scrollToBottom();
  }

  Future<void> _saveHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, jsonEncode(_messages));
  }

  Future<void> _clearChat() async {
    setState(() => _messages.clear());
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_storageKey);
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.parse(url);
    final ok = await launchUrl(uri, webOnlyWindowName: '_blank');
    if (!ok) {
      throw Exception('Could not open $url');
    }
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _loading) return;

    setState(() {
      _messages.add({'role': 'user', 'content': text});
      _loading = true;
    });
    _controller.clear();
    _scrollToBottom();
    await _saveHistory();

    try {
      final resp = await http.post(
        Uri.parse(_endpoint),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_apiKey',
        },
        body: jsonEncode({
          'model': _model,
          'messages': [
            {'role': 'system', 'content': _systemPrompt},
            for (final m in _messages)
              {'role': m['role'], 'content': m['content']},
          ],
        }),
      );

      if (resp.statusCode != 200) {
        throw Exception('HTTP ${resp.statusCode}: ${resp.body}');
      }

      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      final reply =
          (data['choices'][0]['message']['content'] as String).trim();

      if (!mounted) return;
      setState(() {
        _messages.add({'role': 'assistant', 'content': reply});
        _loading = false;
      });
      await _saveHistory();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _messages.add({'role': 'assistant', 'content': 'Error: $e'});
        _loading = false;
      });
      await _saveHistory();
    }
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Relocation Advisor'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'More',
            onSelected: (value) {
              if (value == 'propertyhub') {
                _openUrl('https://propertyhubug.com');
              } else if (value == 'bsrc') {
                _openUrl('https://bsrcmarketingagency.qzz.io');
              } else if (value == 'clear') {
                _clearChat();
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'propertyhub',
                child: Text('PropertyHubUG - housing'),
              ),
              const PopupMenuItem(
                value: 'bsrc',
                child: Text('BSRC Directory - services'),
              ),
              if (_messages.isNotEmpty) const PopupMenuDivider(),
              if (_messages.isNotEmpty)
                const PopupMenuItem(
                  value: 'clear',
                  child: Text('Clear chat'),
                ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          if (_messages.isEmpty)
            const Expanded(
              child: Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.school, size: 64, color: Colors.teal),
                      SizedBox(height: 12),
                      Text(
                        'Ask about living costs, tuition,\nor relocation advice.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            Expanded(
              child: ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.all(12),
                itemCount: _messages.length,
                itemBuilder: (_, i) {
                  final m = _messages[i];
                  final isUser = m['role'] == 'user';
                  return Align(
                    alignment: isUser
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      padding: const EdgeInsets.all(12),
                      constraints: const BoxConstraints(maxWidth: 560),
                      decoration: BoxDecoration(
                        color: isUser
                            ? Theme.of(context).colorScheme.primaryContainer
                            : Theme.of(context)
                                .colorScheme
                                .surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: SelectableText(m['content'] ?? ''),
                    ),
                  );
                },
              ),
            ),
          if (_loading) const LinearProgressIndicator(),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      minLines: 1,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        hintText: 'Ask about living costs, tuition, or advice...',
                        border: OutlineInputBorder(),
                      ),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _loading ? null : _send,
                    child: const Text('Send'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
