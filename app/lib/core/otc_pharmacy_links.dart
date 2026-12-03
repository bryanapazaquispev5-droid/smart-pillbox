import 'dart:convert';
import 'dart:io';

/// Represents a verified clickable product link at a Peruvian pharmacy.
class OtcPharmacyLink {
  const OtcPharmacyLink({required this.pharmacyName, required this.url});
  final String pharmacyName;
  final String url;
}

class OtcPharmacyGroup {
  const OtcPharmacyGroup({required this.medicationName, required this.links});
  final String medicationName;
  final List<OtcPharmacyLink> links;
}

class ChatMessage {
  const ChatMessage({
    required this.role,
    required this.text,
    this.isError = false,
    this.pharmacyGroups = const [],
  });

  final String role;
  final String text;
  final bool isError;
  final List<OtcPharmacyGroup> pharmacyGroups;
}

class ParsedAssistantReply {
  const ParsedAssistantReply({
    required this.cleanText,
    required this.medicationNames,
  });

  final String cleanText;
  final List<String> medicationNames;
}

final _otcTagPattern = RegExp(
  r'\[\[OTC:([^\[\]\n]{2,40})\]\]',
  caseSensitive: false,
);

/// Extracts `[[OTC:...]]` tags and returns clean text plus deduplicated names.
ParsedAssistantReply parseOtcReply(String rawReply) {
  final seen = <String>{};
  final meds = <String>[];

  for (final match in _otcTagPattern.allMatches(rawReply)) {
    final med = match.group(1)?.trim() ?? '';
    if (med.isEmpty) continue;
    if (!seen.add(med.toLowerCase())) continue;
    if (meds.length >= 3) break;
    meds.add(med);
  }

  final clean = rawReply
      .replaceAll(_otcTagPattern, '')
      .replaceAll('**', '')
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();

  return ParsedAssistantReply(cleanText: clean, medicationNames: meds);
}

List<String>? _inkafarmaUrlsCache;
List<String>? _mifarmaUrlsCache;

/// Resolves real, verified product URLs for [medicationNames] across Peruvian pharmacies.
/// Returns only pharmacies where an actual matching product URL exists.
Future<List<OtcPharmacyGroup>> resolveRealOtcLinks(
  List<String> medicationNames,
) async {
  if (medicationNames.isEmpty) return const [];
  final groups = <OtcPharmacyGroup>[];
  for (final med in medicationNames) {
    final results = await Future.wait([
      _findInRetailProduct(
        med,
        sitemapUrl: 'https://inkafarma.pe/sitemap-products-01.xml',
        pharmacyName: 'Inkafarma',
        isInkafarma: true,
      ),
      _findInRetailProduct(
        med,
        sitemapUrl: 'https://www.mifarma.com.pe/sitemap-products-01.xml',
        pharmacyName: 'Mifarma',
        isInkafarma: false,
      ),
      _findFarmaciaUniversalProduct(med),
    ]);
    final links = results.whereType<OtcPharmacyLink>().toList();
    if (links.isNotEmpty) {
      groups.add(OtcPharmacyGroup(medicationName: med, links: links));
    }
  }
  return groups;
}

Future<OtcPharmacyLink?> _findInRetailProduct(
  String medName, {
  required String sitemapUrl,
  required String pharmacyName,
  required bool isInkafarma,
}) async {
  try {
    final urls = await _loadSitemapUrls(sitemapUrl, isInkafarma: isInkafarma);
    final slug = _slugify(medName);
    if (slug.length < 3) return null;

    final matches = urls.where((u) => u.contains('/$slug')).toList();
    if (matches.isEmpty) return null;

    matches.sort((a, b) => _scoreProductUrl(b).compareTo(_scoreProductUrl(a)));
    final candidate = matches.first;
    if (await _isUrlReachable(candidate)) {
      return OtcPharmacyLink(pharmacyName: pharmacyName, url: candidate);
    }
  } catch (_) {}
  return null;
}

Future<List<String>> _loadSitemapUrls(
  String sitemapUrl, {
  required bool isInkafarma,
}) async {
  final cached = isInkafarma ? _inkafarmaUrlsCache : _mifarmaUrlsCache;
  if (cached != null) return cached;

  final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
  try {
    final req = await client.getUrl(Uri.parse(sitemapUrl));
    req.headers.set(HttpHeaders.userAgentHeader, 'Mozilla/5.0');
    final res = await req.close().timeout(const Duration(seconds: 6));
    if (res.statusCode != 200) return const [];
    final body = await utf8.decoder.bind(res).join();
    final urls = RegExp(r'<loc>(https://[^<]+/producto/[^<]+)</loc>')
        .allMatches(body)
        .map((m) => m.group(1)!)
        .toList();
    if (isInkafarma) {
      _inkafarmaUrlsCache = urls;
    } else {
      _mifarmaUrlsCache = urls;
    }
    return urls;
  } finally {
    client.close(force: true);
  }
}

Future<OtcPharmacyLink?> _findFarmaciaUniversalProduct(String medName) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
  try {
    final q = Uri.encodeComponent(_normalizePlain(medName));
    final uri = Uri.parse(
      'https://www.farmaciauniversal.com/api/catalog_system/pub/products/search/$q?_from=0&_to=4',
    );
    final req = await client.getUrl(uri);
    req.headers.set(HttpHeaders.userAgentHeader, 'Mozilla/5.0');
    final res = await req.close().timeout(const Duration(seconds: 6));
    if (res.statusCode < 200 || res.statusCode >= 300) return null;
    final body = await utf8.decoder.bind(res).join();
    final items = jsonDecode(body);
    if (items is! List || items.isEmpty) return null;

    final links = items
        .whereType<Map<String, dynamic>>()
        .map((e) => e['link'] as String? ?? '')
        .where((l) => l.startsWith('https://'))
        .toList();
    if (links.isEmpty) return null;
    links.sort((a, b) => _scoreProductUrl(b).compareTo(_scoreProductUrl(a)));
    return OtcPharmacyLink(
      pharmacyName: 'Farmacia Universal',
      url: links.first,
    );
  } catch (_) {
    return null;
  } finally {
    client.close(force: true);
  }
}

Future<bool> _isUrlReachable(String url) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
  try {
    final req = await client.headUrl(Uri.parse(url));
    req.headers.set(HttpHeaders.userAgentHeader, 'Mozilla/5.0');
    final res = await req.close().timeout(const Duration(seconds: 4));
    return res.statusCode >= 200 && res.statusCode < 400;
  } catch (_) {
    return false;
  } finally {
    client.close(force: true);
  }
}

int _scoreProductUrl(String url) {
  var score = 0;
  if (url.contains('tableta')) score += 5;
  if (url.contains('capsula')) score += 5;
  if (url.contains('comprimido')) score += 4;
  if (url.contains('500mg') || url.contains('500-mg')) score += 3;
  if (url.contains('400mg') || url.contains('400-mg')) score += 3;
  if (url.contains('pack-')) score -= 2;
  if (url.contains('perfusion')) score -= 5;
  return score;
}

String _normalizePlain(String value) {
  const from = 'áéíóúüñÁÉÍÓÚÜÑ';
  const to = 'aeiouunAEIOUUN';
  var out = value.trim();
  for (var i = 0; i < from.length; i++) {
    out = out.replaceAll(from[i], to[i]);
  }
  return out.toLowerCase();
}

String _slugify(String value) => _normalizePlain(value)
    .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
    .replaceAll(RegExp(r'^-+|-+$'), '');
