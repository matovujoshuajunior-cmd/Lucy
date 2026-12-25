 import 'dart:convert';
// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;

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

SIDE HUSTLES FOR STUDENTS IN KAMPALA (use these when the user asks about work,
income, or affordability):
- Mobile money agent: earn 20,000-60,000 UGX/week. Needs a float of about
  200,000 UGX and an agent line from MTN or Airtel.
- Selling snacks or airtime around campus: 30,000-80,000 UGX/week. Start with
  50,000-100,000 UGX stock.
- Boda-boda riding: 40,000-100,000 UGX/week. Needs a riding licence and a bike
  (rent one for about 30,000 UGX/day).
- Tutoring secondary school students: 20,000-50,000 UGX/week. Advertise on
  campus noticeboards and WhatsApp groups.
- Printing and photocopying near campus: 30,000-70,000 UGX/week. Needs access
  to a printer.
- Delivery (food, parcels): 30,000-80,000 UGX/week. Join a company or freelance.
- Freelance writing or graphic design: 30,000-150,000 UGX/week. Use online
  platforms and campus networks.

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
- When the user asks about work or affordability, always include 2-3 side
  hustle options with weekly earning ranges and a one-line how-to-start.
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
            {
              'role': 'user',
              'content': 'Based on our entire conversation above, create a '
                  'concise, actionable relocation plan for me. Use these exact '
                  'section headers on their own lines, in plain text (no '
                  'markdown symbols like asterisks or hashes):\n\n'
                  'SUMMARY:\n(2 sentences: who I am, where I am going, my budget)\n\n'
                  'TIMELINE:\n(What to do, in order, relative to my relocation date)\n\n'
                  'BUDGET:\n(Line-by-line costs: tuition, rent, food, transport, '
                  'utilities. Use UGX and give totals.)\n\n'
                  'SIDE HUSTLES:\n(3 specific ideas for a student in Kampala, '
                  'each with an estimated weekly earning in UGX and a one-line '
                  'how-to-start.)\n\n'
                  'NEXT 3 ACTIONS:\n(Concrete, specific, immediate steps)\n\n'
                  'Keep it under 600 words. Plain text only.',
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
      _triggerDownload(htmlDoc, 'relocation-plan-$stamp.html');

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

  String _buildPlanHtml(String plan) {
    final safePlan = _escapeHtml(plan);
    final date = DateTime.now().toLocal().toString().split(' ')[0];
    return '''<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>Your Relocation Plan - Kampala</title>
<style>
body{font-family:system-ui,-apple-system,"Segoe UI",Roboto,sans-serif;max-width:820px;margin:0 auto;padding:20px;line-height:1.6;color:#222;background:#fff}
h1{color:#00695c;border-bottom:2px solid #00695c;padding-bottom:8px}
h2{color:#00695c;margin-top:28px}
.meta{color:#666;font-size:14px}
.section{background:#f5f5f5;padding:16px;border-radius:8px;margin:16px 0}
.resource{background:#e0f2f1;padding:12px;border-radius:6px;margin:8px 0}
.resource a{color:#00695c;font-weight:bold}
pre{white-space:pre-wrap;font-family:inherit;font-size:15px;margin:0}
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
<h1>Your Relocation Plan</h1>
<p class="meta">Generated $date &middot; Kasese &rarr; Kampala Advisor</p>

<div class="section">
<h2>Your Plan</h2>
<pre>$safePlan</pre>
</div>

<div class="section">
<h2>Useful Resources</h2>
<div class="resource"><strong>PropertyHubUG</strong> &mdash; Verified rentals and apartments in Kampala with direct broker contact.<br><a href="https://propertyhubug.com">https://propertyhubug.com</a></div>
<div class="resource"><strong>BSRC Directory</strong> &mdash; Verified local service providers (movers, plumbers, electricians, cleaners) across Kampala.<br><a href="https://bsrcmarketingagency.qzz.io">https://bsrcmarketingagency.qzz.io</a></div>
</div>

<div class="section">
<h2>Pre-Move Checklist</h2>
<ul class="checklist">
<li>Confirm university admission and fee structure</li>
<li>Budget for first semester tuition + functional fees</li>
<li>Book a room or hostel near campus</li>
<li>Arrange transport for your belongings</li>
<li>Open a mobile money account (MTN or Airtel)</li>
<li>Save emergency contact numbers</li>
</ul>
</div>

<div class="section">
<h2>Budget Tracker (fill in as you go)</h2>
<table>
<tr><th>Item</th><th>Planned (UGX)</th><th>Actual (UGX)</th><th>Notes</th></tr>
<tr><td>Tuition (per semester)</td><td></td><td></td><td></td></tr>
<tr><td>Functional fees</td><td></td><td></td><td></td></tr>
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
<tr><td></td><td>University admissions</td><td></td></tr>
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
        title: const Text('Relocation Advisor'),
        actions: [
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
