import 'package:supabase_flutter/supabase_flutter.dart';

class KnowledgeService {
  final _client = Supabase.instance.client;

  /// Fetch verified entries that match any keyword in the user's message.
  Future<String> buildContext(String userMessage) async {
    // Fetch all verified rows. The knowledge base is small (hundreds of rows),
    // so this is cheap and avoids full-text search setup.
    final rows = await _client
        .schema('advisor')
        .from('knowledge_base')
        .select('category, title, content, source_url')
        .eq('is_verified', true)
        .limit(500);

    if (rows.isEmpty) return '';

    final keywords = userMessage
        .toLowerCase()
        .split(RegExp(r'[^a-z0-9]+'))
        .where((w) => w.length > 2)
        .toSet();

    final scored = <Map<String, dynamic>>[];
    for (final row in rows) {
      final text =
          '${row['title']} ${row['content']}'.toLowerCase();
      var score = 0;
      for (final k in keywords) {
        if (text.contains(k)) score++;
      }
      if (score > 0) {
        scored.add({...row, '_score': score});
      }
    }

    scored.sort((a, b) => (b['_score'] as int).compareTo(a['_score'] as int));
    final top = scored.take(8).toList();

    if (top.isEmpty) return '';

    final buf = StringBuffer('VERIFIED KNOWLEDGE BASE (use these facts):\n');
    for (final row in top) {
      buf.writeln('- [${row['category']}] ${row['title']}: ${row['content']}');
      if (row['source_url'] != null && (row['source_url'] as String).isNotEmpty) {
        buf.writeln('  Source: ${row['source_url']}');
      }
    }
    return buf.toString();
  }
}
