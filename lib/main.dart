import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

// =============================================================
// TEDxDEEPDIVE - App Flutter (Homework 4)
// Schermate:
//   1. TedxHomeScreen   -> lista dei talk (API Lambda senza parametri)
//   2. TedxDetailScreen -> dettaglio + Watch Next + Book Matching (?id=...)
// =============================================================

// -------------------------------------------------------------
// 1. MODELLI DATI (rispecchiano il JSON della Lambda)
// -------------------------------------------------------------

/// Converte una lista JSON in List<String>, tollerando valori mancanti.
List<String> _stringList(dynamic value) =>
    (value as List? ?? const []).map((e) => e.toString()).toList();

/// Talk mostrato nella lista della home.
class TalkSummary {
  final String id;
  final String title;
  final String speaker;
  final List<String> tags;

  TalkSummary({
    required this.id,
    required this.title,
    required this.speaker,
    required this.tags,
  });

  factory TalkSummary.fromJson(Map<String, dynamic> json) => TalkSummary(
    id: json['_id'].toString(),
    title: (json['title'] ?? '').toString(),
    speaker: (json['speaker'] ?? '').toString(),
    tags: _stringList(json['tags']),
  );
}

/// Talk principale della schermata di dettaglio.
class MainTalk {
  final String id;
  final String title;
  final String speaker;
  final String description;
  final List<String> tags;
  final String url;
  final String duration; // secondi, come stringa

  MainTalk({
    required this.id,
    required this.title,
    required this.speaker,
    required this.description,
    required this.tags,
    required this.url,
    required this.duration,
  });

  factory MainTalk.fromJson(Map<String, dynamic> json) => MainTalk(
    id: json['_id'].toString(),
    title: (json['title'] ?? '').toString(),
    speaker: (json['speaker'] ?? '').toString(),
    description: (json['description'] ?? '').toString(),
    tags: _stringList(json['tags']),
    url: (json['url'] ?? '').toString(),
    duration: (json['duration'] ?? '').toString(),
  );
}

/// Video suggerito ("Watch Next") con la motivazione calcolata dal backend.
class WatchNextTalk {
  final String id;
  final String title;
  final String speaker;
  final String url;
  final String motivation;

  WatchNextTalk({
    required this.id,
    required this.title,
    required this.speaker,
    required this.url,
    required this.motivation,
  });

  factory WatchNextTalk.fromJson(Map<String, dynamic> json) => WatchNextTalk(
    id: json['_id'].toString(),
    title: (json['title'] ?? '').toString(),
    speaker: (json['speaker'] ?? '').toString(),
    url: (json['url'] ?? '').toString(),
    motivation: (json['motivation'] ?? '').toString(),
  );
}

/// Libro suggerito da Google Books (tramite la Lambda).
class BookMatch {
  final String title;
  final List<String> authors;
  final String publisher;
  final String description;

  BookMatch({
    required this.title,
    required this.authors,
    required this.publisher,
    required this.description,
  });

  factory BookMatch.fromJson(Map<String, dynamic> json) => BookMatch(
    title: (json['title'] ?? '').toString(),
    authors: _stringList(json['authors']),
    publisher: (json['publisher'] ?? '').toString(),
    description: (json['description'] ?? '').toString(),
  );
}

/// Risposta completa del dettaglio (caso con ?id=).
class TedxDetailResponse {
  final bool isHome;
  final MainTalk mainTalk;
  final String watchNextStatus;
  final List<WatchNextTalk> watchNext;
  final List<BookMatch> books;

  TedxDetailResponse({
    required this.isHome,
    required this.mainTalk,
    required this.watchNextStatus,
    required this.watchNext,
    required this.books,
  });

  factory TedxDetailResponse.fromJson(Map<String, dynamic> json) =>
      TedxDetailResponse(
        isHome: json['is_home'] == true,
        mainTalk: MainTalk.fromJson(json['main_talk'] as Map<String, dynamic>),
        watchNextStatus: (json['watch_next_status'] ?? '').toString(),
        watchNext: (json['watch_next_analysis'] as List? ?? const [])
            .map((e) => WatchNextTalk.fromJson(e as Map<String, dynamic>))
            .toList(),
        books: (json['book_matching'] as List? ?? const [])
            .map((e) => BookMatch.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

// -------------------------------------------------------------
// 2. SERVIZIO API (chiamate HTTP alla Lambda)
// -------------------------------------------------------------

class ApiService {
  /// Function URL della Lambda. Se la funzione viene ricreata, aggiornare qui.
  static const String baseUrl =
      'https://3kitdl7ymu7gejbfbxw4mraumu0uhbzb.lambda-url.us-east-1.on.aws/';

  static const Duration _timeout = Duration(seconds: 25);

  /// GET generica: decodifica in UTF-8 e traduce gli errori in messaggi leggibili.
  static Future<Map<String, dynamic>> _get(Map<String, String>? query) async {
    final uri = Uri.parse(baseUrl).replace(queryParameters: query);
    try {
      final res = await http.get(uri).timeout(_timeout);
      final body = utf8.decode(res.bodyBytes);

      Map<String, dynamic> data;
      try {
        data = json.decode(body) as Map<String, dynamic>;
      } catch (_) {
        throw Exception('Risposta non valida dal server.');
      }
      if (res.statusCode != 200) {
        throw Exception(
            (data['error'] ?? 'Errore del server (${res.statusCode}).').toString());
      }
      return data;
    } on TimeoutException {
      throw Exception('Il server non risponde. Riprova tra poco.');
    } on http.ClientException {
      throw Exception('Connessione non riuscita. Controlla la rete.');
    }
  }

  /// Home: primi 50 talk.
  static Future<List<TalkSummary>> fetchHomeTalks() async {
    final data = await _get(null);
    return (data['talks'] as List? ?? const [])
        .map((e) => TalkSummary.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Dettaglio: talk + Watch Next + libri.
  static Future<TedxDetailResponse> fetchTalkDetail(String talkId) async {
    final data = await _get({'id': talkId});
    return TedxDetailResponse.fromJson(data);
  }
}

// -------------------------------------------------------------
// 3. UTILITA' GRAFICHE
// -------------------------------------------------------------

/// Durata in secondi (stringa) -> "55 min".
String formatDuration(String seconds) {
  final s = int.tryParse(seconds);
  if (s == null || s <= 0) return '';
  final m = s ~/ 60;
  return m < 1 ? '$s sec' : '$m min';
}

/// Toglie il prefisso "Exception: " dai messaggi di errore.
String cleanError(Object error) =>
    error.toString().replaceFirst('Exception: ', '');

AppBar buildAppBar(Widget title) => AppBar(
  title: title,
  backgroundColor: Colors.grey.shade900,
  elevation: 0,
);

/// Chip dei tag.
Widget tagChip(String tag) => Chip(
  label: Text(tag, style: const TextStyle(color: Colors.white, fontSize: 12)),
  backgroundColor: Colors.red.shade900,
  side: BorderSide.none,
  visualDensity: VisualDensity.compact,
);

/// Titolo di sezione nella schermata di dettaglio.
class SectionTitle extends StatelessWidget {
  final String text;
  final IconData icon;
  const SectionTitle(this.text, this.icon, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 10),
      child: Row(
        children: [
          Icon(icon, color: Colors.red.shade400),
          const SizedBox(width: 8),
          Text(text,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}

/// Messaggio di errore con pulsante "Riprova".
class ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const ErrorView({super.key, required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off, size: 48, color: Colors.white54),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: const Text('Riprova')),
          ],
        ),
      ),
    );
  }
}

// -------------------------------------------------------------
// 4. APP E SCHERMATA HOME
// -------------------------------------------------------------

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TEDxDEEPDIVE',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.red.shade800,
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: Colors.grey.shade900,
      ),
      home: const TedxHomeScreen(),
    );
  }
}

class TedxHomeScreen extends StatefulWidget {
  const TedxHomeScreen({super.key});

  @override
  State<TedxHomeScreen> createState() => _TedxHomeScreenState();
}

class _TedxHomeScreenState extends State<TedxHomeScreen> {
  late Future<List<TalkSummary>> _future;

  @override
  void initState() {
    super.initState();
    _future = ApiService.fetchHomeTalks();
  }

  void _reload() {
    setState(() {
      _future = ApiService.fetchHomeTalks();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: buildAppBar(
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: 'TEDx',
                style: TextStyle(
                    color: Colors.red.shade500, fontWeight: FontWeight.bold),
              ),
              const TextSpan(
                text: 'DEEPDIVE',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
      ),
      body: FutureBuilder<List<TalkSummary>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return ErrorView(
                message: cleanError(snapshot.error!), onRetry: _reload);
          }
          final talks = snapshot.data ?? [];
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: talks.length,
            itemBuilder: (context, i) => _TalkCard(talk: talks[i]),
          );
        },
      ),
    );
  }
}

class _TalkCard extends StatelessWidget {
  final TalkSummary talk;
  const _TalkCard({required this.talk});

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.grey.shade800,
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => TedxDetailScreen(talkId: talk.id)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(talk.title,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.bold)),
              if (talk.speaker.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(talk.speaker,
                    style: const TextStyle(color: Colors.white70)),
              ],
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 0,
                children: talk.tags.take(4).map(tagChip).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// -------------------------------------------------------------
// 5. SCHERMATA DETTAGLIO (talk + Watch Next + Book Matching)
// -------------------------------------------------------------

class TedxDetailScreen extends StatefulWidget {
  final String talkId;
  const TedxDetailScreen({super.key, required this.talkId});

  @override
  State<TedxDetailScreen> createState() => _TedxDetailScreenState();
}

class _TedxDetailScreenState extends State<TedxDetailScreen> {
  late Future<TedxDetailResponse> _future;

  @override
  void initState() {
    super.initState();
    _future = ApiService.fetchTalkDetail(widget.talkId);
  }

  void _reload() {
    setState(() {
      _future = ApiService.fetchTalkDetail(widget.talkId);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: buildAppBar(const Text('Dettaglio talk')),
      body: FutureBuilder<TedxDetailResponse>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return ErrorView(
                message: cleanError(snapshot.error!), onRetry: _reload);
          }
          final detail = snapshot.data!;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _MainTalkCard(talk: detail.mainTalk),
              const SectionTitle('Watch Next', Icons.play_circle_outline),
              _WatchNextSection(detail: detail),
              const SectionTitle('Per approfondire', Icons.menu_book),
              _BooksSection(books: detail.books),
              const SizedBox(height: 24),
            ],
          );
        },
      ),
    );
  }
}

class _MainTalkCard extends StatelessWidget {
  final MainTalk talk;
  const _MainTalkCard({required this.talk});

  @override
  Widget build(BuildContext context) {
    final duration = formatDuration(talk.duration);
    return Card(
      color: Colors.grey.shade800,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(talk.title,
                style:
                const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(
              [
                if (talk.speaker.isNotEmpty) talk.speaker,
                if (duration.isNotEmpty) duration,
              ].join('  ·  '),
              style: const TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 12),
            Text(talk.description),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 0,
              children: talk.tags.map(tagChip).toList(),
            ),
            if (talk.url.isNotEmpty) ...[
              const SizedBox(height: 12),
              SelectableText(
                talk.url,
                style: TextStyle(color: Colors.red.shade200, fontSize: 12),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _WatchNextSection extends StatelessWidget {
  final TedxDetailResponse detail;
  const _WatchNextSection({required this.detail});

  @override
  Widget build(BuildContext context) {
    // Nessun video correlato disponibile: mostriamo il motivo spiegato dal backend.
    if (detail.watchNext.isEmpty) {
      return Card(
        color: Colors.grey.shade800,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              const Icon(Icons.info_outline, color: Colors.white54),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  detail.watchNextStatus.isEmpty
                      ? 'Nessun video suggerito.'
                      : detail.watchNextStatus,
                  style: const TextStyle(color: Colors.white70),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: detail.watchNext
          .map(
            (w) => Card(
          color: Colors.grey.shade800,
          margin: const EdgeInsets.only(bottom: 10),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            // Il click ricarica la stessa schermata con il nuovo ID.
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => TedxDetailScreen(talkId: w.id)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(w.title,
                            style: const TextStyle(
                                fontSize: 15, fontWeight: FontWeight.bold)),
                        if (w.speaker.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(w.speaker,
                              style:
                              const TextStyle(color: Colors.white70)),
                        ],
                        const SizedBox(height: 6),
                        Text(
                          w.motivation,
                          style: TextStyle(
                              color: Colors.red.shade200,
                              fontStyle: FontStyle.italic,
                              fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right, color: Colors.white54),
                ],
              ),
            ),
          ),
        ),
      )
          .toList(),
    );
  }
}

class _BooksSection extends StatelessWidget {
  final List<BookMatch> books;
  const _BooksSection({required this.books});

  @override
  Widget build(BuildContext context) {
    if (books.isEmpty) {
      return Card(
        color: Colors.grey.shade800,
        child: const Padding(
          padding: EdgeInsets.all(14),
          child: Text(
            'Nessun libro trovato (Google Books non ha risposto o non ci sono risultati).',
            style: TextStyle(color: Colors.white70),
          ),
        ),
      );
    }
    // Carosello orizzontale con i libri suggeriti.
    return SizedBox(
      height: 290,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: books.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (_, i) => _BookCard(book: books[i]),
      ),
    );
  }
}

class _BookCard extends StatelessWidget {
  final BookMatch book;
  const _BookCard({required this.book});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 270,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.grey.shade800,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.auto_stories, color: Colors.red.shade400),
          const SizedBox(height: 8),
          Text(
            book.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            book.authors.isEmpty ? 'Autore sconosciuto' : book.authors.join(', '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white70),
          ),
          if (book.publisher.isNotEmpty)
            Text(
              book.publisher,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white54, fontSize: 12),
            ),
          const SizedBox(height: 8),
          Expanded(
            child: Text(
              book.description.isEmpty
                  ? 'Nessuna descrizione disponibile.'
                  : book.description,
              overflow: TextOverflow.ellipsis,
              maxLines: 7,
              style: const TextStyle(fontSize: 12, color: Colors.white70),
            ),
          ),
        ],
      ),
    );
  }
}
