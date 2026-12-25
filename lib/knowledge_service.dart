import 'package:supabase_flutter/supabase_flutter.dart';

/// Reads verified knowledge from the advisor.knowledge_base table and returns
/// a compact text block that can be injected into the AI system prompt.
class KnowledgeService {
  final _client = Supabase.instance.client;

  Future<String> buildContext(String userMessage) async {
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

    if (keywords.isEmpty) return '';

    final scored = <Map<String, dynamic>>[];
    for (final row in rows) {
      final text = '${row['title']} ${row['content']}'.toLowerCase();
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
      buf.writeln(
        '- [${row['category']}] ${row['title']}: ${row['content']}',
      );
      final source = row['source_url'] as String?;
      if (source != null && source.isNotEmpty) {
        buf.writeln('  Source: $source');
      }
    }
    return buf.toString();
  }
}
