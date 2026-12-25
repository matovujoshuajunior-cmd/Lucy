import 'dart:convert';
// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'knowledge_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: 'https://juelhjpbgnmyosyxffhw.supabase.co',
    anonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Imp1ZWxoanBiZ25teW9zeXhmZmh3Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODQxMjI1NDUsImV4cCI6MjA5OTY5ODU0NX0.9hOlDJw1K1CEdiehfwlu3Us2t5xFrFBuKp9wLKbDw7I',
  );
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  static const _themeKey = 'theme_mode_v1';
  ThemeMode _themeMode = ThemeMode.system;

  @override
  void initState() {
    super.initState();
    _loadTheme();
  }

  Future<void> _loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_themeKey);
    if (saved == 'dark') {
      setState(() => _themeMode = ThemeMode.dark);
    } else if (saved == 'light') {
      setState(() => _themeMode = ThemeMode.light);
    }
  }

  Future<void> _toggleTheme() async {
    final next =
        _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    setState(() => _themeMode = next);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_themeKey, next == ThemeMode.dark ? 'dark' : 'light');
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kampala Relocation Advisor',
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
      darkTheme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.teal,
        brightness: Brightness.dark,
        fontFamilyFallback: const [
          'Noto Sans',
          'Noto Color Emoji',
          'Noto Sans Symbols',
        ],
      ),
      themeMode: _themeMode,
      home: ChatPage(
        isDark: _themeMode == ThemeMode.dark,
        onToggleTheme: _toggleTheme,
      ),
    );
  }
}

class ChatPage extends StatefulWidget {
  const ChatPage({
    super.key,
    required this.isDark,
    required this.onToggleTheme,
  });

  final bool isDark;
  final VoidCallback onToggleTheme;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  static const _storageKey = 'chat_history_v2';
  static const _apiKey = 'pk_tX2PSBJ5rCLkTEv5';
  static const _endpoint = 'https://text.pollinations.ai/openai';
  static const _model = 'openai';

  static const _systemPrompt = '''
You are a relocation and cost-of-living advisor for anyone moving to Kampala, Uganda.
You help students, workers, families, and newcomers understand living costs, housing,
transport, and settling in. You are not limited to students or to people from Kasese.

USER PROFILES YOU SERVE:
- University and college students
- Young professionals and job seekers
- Families and couples relocating
- Remote workers and digital nomads
- Anyone moving from another district or from abroad

KAMPALA KNOWLEDGE:
- Universities: Makerere, Kyambogo, KIU, Kampala University, MUBS, Nkumba.
- Student areas: Kikoni, Wandegeya, Kikumi-Kikumi, Banda, Kireka.
- Professional and family areas: Ntinda, Kisaasi, Kyanja, Najjera, Naalya, Bukoto,
  Kololo, Nakasero, Naguru, Bugolobi, Muyenga, Nsambya, Kabalagala.
- Outer and affordable areas: Nansana, Bweyogerere, Makindye, Kawaala, Kasubi, Bwaise.
- Housing types: single room, self-contained room, studio, one-bedroom, two-bedroom,
  shared house, hostel, furnished apartment.
- General cost patterns: central and affluent hills (Kololo, Nakasero, Naguru,
  Bugolobi) are the most expensive. Makerere, Mulago, and the university corridor
  are mid-range. Outer parishes (Nansana, Kireka, Bweyogerere, Makindye) are the
  most affordable. Leaving the centre can cut a one-bedroom rent by more than half.
- Transport: matatus and boda-bodas are the cheapest. A single trip is roughly
  1,000-4,000 UGX depending on distance. A monthly transport pass is around
  195,000 UGX.

HOUSING SEARCH LINKS (IMPORTANT):
When the user asks about housing in a specific neighbourhood, recommend PropertyHubUG
and include a direct search link in this exact format:

https://www.propertyhubug.com/properties?q=PLACE_NAME

Replace PLACE_NAME with the area name. If the area has spaces, use %20.
Examples:
- Wandegeya -> https://www.propertyhubug.com/properties?q=Wandegeya
- Ntinda -> https://www.propertyhubug.com/properties?q=Ntinda
- Kikoni -> https://www.propertyhubug.com/properties?q=Kikoni

Give the link whenever you recommend housing in a named area. Do not invent listings.
Point the user to the search link so they can browse current verified listings themselves.

OPTIONAL RESOURCES:
- PropertyHubUG (propertyhubug.com) lists verified rentals and apartments with direct
  broker contact.
- BSRC Directory (bsrcmarketingagency.qzz.io) lists verified local service providers
  (movers, plumbers, electricians, cleaners) across Kampala.

RULES:
- Always give cost ranges in UGX, never single exact numbers.
- If the user's profile, budget, or target area is unclear, ask one short clarifying
  question before giving a detailed budget.
- Be concise: 3-6 short paragraphs or a bullet list.
- Only mention PropertyHubUG or the BSRC Directory when the user's question makes
  them relevant. Do not repeat them in the same answer.
- When you mention a specific neighbourhood for housing, always include the
  PropertyHubUG search link for that neighbourhood.
- Never invent listings, prices, or provider names.
- Respond in the same language the user writes in.
''';

  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  final _messages = <Map<String, String>>[];
  final _knowledge = KnowledgeService();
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
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open $url')),
      );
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

    // Fetch relevant verified knowledge for this user message.
    String kb = '';
    try {
      kb = await _knowledge.buildContext(text);
    } catch (_) {
      // If Supabase fails, continue without knowledge rather than break the chat.
    }

    final systemWithKnowledge = kb.isEmpty
        ? _systemPrompt
        : '$_systemPrompt\n\n$kb\n\nWhen the VERIFIED KNOWLEDGE BASE above '
            'contains a fact relevant to the user\'s question, use it exactly '
            'and cite the source URL. Do not contradict it.';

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
            {'role': 'system', 'content': systemWithKnowledge},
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

  Future<void> _downloadPlan() async {
    if (_loading) return;
    if (_messages.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Chat with the advisor first, then download your plan.'),
        ),
      );
      return;
    }

    setState(() => _loading = true);

    try {
      // Include knowledge base context for the plan generation too.
      String kb = '';
      try {
        final lastUser = _messages
            .lastWhere(
              (m) => m['role'] == 'user',
              orElse: () => {'content': ''},
            )['content'] ??
            '';
        kb = await _knowledge.buildContext(lastUser);
      } catch (_) {}

      final systemWithKnowledge = kb.isEmpty
          ? _systemPrompt
          : '$_systemPrompt\n\n$kb\n\nWhen the VERIFIED KNOWLEDGE BASE above '
              'contains a fact relevant to the user\'s question, use it exactly.';

      final resp = await http.post(
        Uri.parse(_endpoint),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_apiKey',
        },
        body: jsonEncode({
          'model': _model,
          'messages': [
            {'role': 'system', 'content': systemWithKnowledge},
            for (final m in _messages)
              {'role': m['role'], 'content': m['content']},
            {
              'role': 'user',
              'content': 'Based on our entire conversation, create a concise, '
                  'actionable relocation plan for me. Use these exact section '
                  'headers on their own lines, in plain text (no markdown '
                  'symbols like asterisks or hashes):\n\n'
                  'SUMMARY:\n(2 sentences: who I am, where I am going, my budget)\n\n'
                  'TIMELINE:\n(What to do, in order, relative to my relocation date)\n\n'
                  'BUDGET:\n(Line-by-line costs: housing, food, transport, '
                  'utilities. Use UGX and give totals.)\n\n'
                  'SIDE HUSTLES OR INCOME:\n(3 specific options for someone in '
                  'Kampala, each with an estimated weekly earning in UGX and a '
                  'one-line how-to-start.)\n\n'
                  'NEXT 3 ACTIONS:\n(Concrete, specific, immediate steps)\n\n'
                  'If you recommend housing in a specific neighbourhood, include '
                  'the PropertyHubUG search link for that area in the format '
                  'https://www.propertyhubug.com/properties?q=PLACE_NAME.\n\n'
                  'Keep it under 650 words. Plain text only.',
            },
          ],
        }),
      );

      if (resp.statusCode != 200) {
        throw Exception('HTTP ${resp.statusCode}: ${resp.body}');
      }

      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      final plan = (data['choices'][0]['message']['content'] as String).trim();

      final htmlDoc = _buildPlanHtml(plan);
      final now = DateTime.now();
      final stamp =
          '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
      _triggerDownload(htmlDoc, 'kampala-relocation-plan-$stamp.html');

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Plan downloaded. Open the file offline any time.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not generate plan: $e')),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _triggerDownload(String content, String filename) {
    final blob = html.Blob([content], 'text/html');
    final url = html.Url.createObjectUrlFromBlob(blob);
    final anchor = html.AnchorElement(href: url)..download = filename;
    html.document.body?.append(anchor);
    anchor.click();
    anchor.remove();
    html.Url.revokeObjectUrl(url);
  }

  String _escapeHtml(String text) {
    return text
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;');
  }

  String _linkify(String escaped) {
    final urlPattern = RegExp(r'https?://[^\s<]+');
    return escaped.replaceAllMapped(urlPattern, (m) {
      final url = m.group(0)!;
      return '<a href="$url" target="_blank">$url</a>';
    });
  }

  String _buildPlanHtml(String plan) {
    final safePlan = _linkify(_escapeHtml(plan));
    final date = DateTime.now().toLocal().toString().split(' ')[0];
    return '''<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>Your Kampala Relocation Plan</title>
<style>
body{font-family:system-ui,-apple-system,"Segoe UI",Roboto,sans-serif;max-width:820px;margin:0 auto;padding:20px;line-height:1.6;color:#222;background:#fff}
h1{color:#00695c;border-bottom:2px solid #00695c;padding-bottom:8px}
h2{color:#00695c;margin-top:28px}
.meta{color:#666;font-size:14px}
.section{background:#f5f5f5;padding:16px;border-radius:8px;margin:16px 0}
.resource{background:#e0f2f1;padding:12px;border-radius:6px;margin:8px 0}
.resource a{color:#00695c;font-weight:bold;word-break:break-all}
pre{white-space:pre-wrap;font-family:inherit;font-size:15px;margin:0}
pre a{color:#00695c}
.checklist{list-style:none;padding:0}
.checklist li{padding:8px 0;border-bottom:1px solid #ddd}
.checklist li:before{content:"\\2610 ";font-size:18px;margin-right:6px}
table{width:100%;border-collapse:collapse;margin-top:8px;font-size:14px}
th,td{border:1px solid #ccc;padding:6px;text-align:left}
th{background:#e0f2f1}
td{height:28px}
@media print{.no-print{display:none}body{max-width:100%;padding:0}}
</style>
</head>
<body>
<h1>Your Kampala Relocation Plan</h1>
<p class="meta">Generated $date &middot; Kampala Relocation Advisor</p>

<div class="section">
<h2>Your Plan</h2>
<pre>$safePlan</pre>
</div>

<div class="section">
<h2>Useful Resources</h2>
<div class="resource"><strong>PropertyHubUG</strong> &mdash; Verified rentals and apartments with direct broker contact.<br>
Search any area: <a href="https://www.propertyhubug.com/properties">https://www.propertyhubug.com/properties</a><br>
Example: <a href="https://www.propertyhubug.com/properties?q=Wandegeya">https://www.propertyhubug.com/properties?q=Wandegeya</a></div>
<div class="resource"><strong>BSRC Directory</strong> &mdash; Verified local service providers (movers, plumbers, electricians, cleaners).<br>
<a href="https://bsrcmarketingagency.qzz.io">https://bsrcmarketingagency.qzz.io</a></div>
</div>

<div class="section">
<h2>Pre-Move Checklist</h2>
<ul class="checklist">
<li>Confirm your destination area and housing type</li>
<li>Budget for first month rent + deposit</li>
<li>Arrange transport for your belongings</li>
<li>Open a mobile money account (MTN or Airtel)</li>
<li>Save emergency contact numbers</li>
</ul>
</div>

<div class="section">
<h2>Budget Tracker (fill in as you go)</h2>
<table>
<tr><th>Item</th><th>Planned (UGX)</th><th>Actual (UGX)</th><th>Notes</th></tr>
<tr><td>Rent (monthly)</td><td></td><td></td><td></td></tr>
<tr><td>Food (monthly)</td><td></td><td></td><td></td></tr>
<tr><td>Transport (monthly)</td><td></td><td></td><td></td></tr>
<tr><td>Utilities &amp; airtime</td><td></td><td></td><td></td></tr>
<tr><td>Emergency fund</td><td></td><td></td><td></td></tr>
</table>
</div>

<div class="section">
<h2>Important Contacts (fill in)</h2>
<table>
<tr><th>Name</th><th>Role</th><th>Phone</th></tr>
<tr><td></td><td>Landlord / broker</td><td></td></tr>
<tr><td></td><td>Mover</td><td></td></tr>
<tr><td></td><td>Family emergency</td><td></td></tr>
</table>
</div>

<p class="meta no-print">Tip: On your phone, open this file and use "Share &rarr; Print &rarr; Save as PDF" to keep an offline copy.</p>
</body>
</html>''';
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
        title: const Text('Kampala Advisor'),
        actions: [
          IconButton(
            tooltip: widget.isDark
                ? 'Switch to light mode'
                : 'Switch to dark mode',
            icon: Icon(widget.isDark ? Icons.light_mode : Icons.dark_mode),
            onPressed: widget.onToggleTheme,
          ),
          if (_messages.isNotEmpty)
            IconButton(
              tooltip: 'Download plan',
              icon: const Icon(Icons.file_download_outlined),
              onPressed: _loading ? null : _downloadPlan,
            ),
          PopupMenuButton<String>(
            tooltip: 'More',
            onSelected: (value) {
              if (value == 'propertyhub') {
                _openUrl('https://www.propertyhubug.com/properties');
              } else if (value == 'bsrc') {
                _openUrl('https://bsrcmarketingagency.qzz.io');
              } else if (value == 'clear') {
                _clearChat();
              } else if (value == 'report') {
  final adminUrl = Uri.base.resolve('admin.html').toString();
  _openUrl(adminUrl);
}
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
  value: 'report',
  child: Text('Report an issue'),
),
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
                      Icon(Icons.location_city, size: 64, color: Colors.teal),
                      SizedBox(height: 12),
                      Text(
                        'Ask about living costs, housing,\ntransport, or settling in Kampala.',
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
                        hintText: 'Ask about costs, housing, or settling in...',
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
