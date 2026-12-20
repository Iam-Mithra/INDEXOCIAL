import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:audioplayers/audioplayers.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:cryptography/cryptography.dart' as crypto;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:record/record.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:xml/xml.dart';

void main() => runApp(const IndexocialApp());

void _logDebug(String message) {
  if (kDebugMode) {
    debugPrint(message);
  }
}

Map<String, String> parseDataManifestHashes(String rawJson) {
  if (rawJson.trim().isEmpty) return {};
  try {
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map) return {};
    final files = decoded['files'];
    if (files is! Map) return {};
    final hashes = <String, String>{};
    for (final entry in files.entries) {
      final key = entry.key.toString().trim();
      final val = entry.value;
      if (key.isEmpty) continue;
      if (val is Map) {
        final sha = (val['sha256'] ?? '').toString().trim();
        if (sha.isNotEmpty) hashes[key] = sha;
      } else if (val is String && val.trim().isNotEmpty) {
        hashes[key] = val.trim();
      }
    }
    return hashes;
  } catch (e) {
    _logDebug('MANIFEST PARSE ERROR: $e');
    return {};
  }
}

// ============================================================================
// DESIGN TOKENS
// ============================================================================
class CivicPalette {
  static const Color signalYellow = Color(0xFFFFE600);
  static const Color yellowLight = Color(0xFFFFF176);
  static const Color yellowSubtle = Color(0xFF282508);

  // Dark Theme
  static const Color darkBg = Color(0xFF121418);
  static const Color darkCard = Color(0xFF1A1D24);
  static const Color darkCardBorder = Color(0xFF282C36);
  static const Color darkTextPrimary = Color(0xFFFFFFFF);
  static const Color darkTextMuted = Color(0xFF9EA3B0);

  // Light Theme
  static const Color lightBg = Color(0xFFF0F2F6);
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color lightCardBorder = Color(0xFFD1D5DB);
  static const Color lightTextPrimary = Color(0xFF0A0C10);
  static const Color lightTextMuted = Color(0xFF374151);

  // Status
  static const Color vermilion = Color(0xFFFF3B30);
  static const Color forestGreen = Color(0xFF34C759);

  static Color onAccentColor(Color accent) {
    return ThemeData.estimateBrightnessForColor(accent) == Brightness.dark
        ? Colors.white
        : darkBg;
  }
}

class CivicThemePalette {
  final String id;
  final String nameFr;
  final String nameEn;
  final Color primaryAccent;
  final Color darkBg;
  final Color darkCard;
  final Color darkCardBorder;
  final Color lightBg;
  final Color lightCard;
  final Color lightCardBorder;
  final IconData icon;

  const CivicThemePalette({
    required this.id,
    required this.nameFr,
    required this.nameEn,
    required this.primaryAccent,
    required this.darkBg,
    required this.darkCard,
    required this.darkCardBorder,
    required this.lightBg,
    required this.lightCard,
    required this.lightCardBorder,
    required this.icon,
  });
}

const List<CivicThemePalette> kColorPalettes = [
  CivicThemePalette(
    id: 'ORIGINAL',
    nameFr: 'Civique Original (Jaune Signal)',
    nameEn: 'Original Civic (Signal Yellow)',
    primaryAccent: Color(0xFFFFE600),
    darkBg: Color(0xFF121418),
    darkCard: Color(0xFF1A1D24),
    darkCardBorder: Color(0xFF282C36),
    lightBg: Color(0xFFF0F2F6),
    lightCard: Color(0xFFFFFFFF),
    lightCardBorder: Color(0xFFD1D5DB),
    icon: Icons.brightness_auto_rounded,
  ),
  CivicThemePalette(
    id: 'QUEBEC',
    nameFr: 'Québec Fleurdelisé (Bleu & Blanc)',
    nameEn: 'Quebec Flag (Blue & White)',
    primaryAccent: Color(0xFF2B6CB0),
    darkBg: Color(0xFF0F172A),
    darkCard: Color(0xFF1E293B),
    darkCardBorder: Color(0xFF334155),
    lightBg: Color(0xFFEFF6FF),
    lightCard: Color(0xFFFFFFFF),
    lightCardBorder: Color(0xFFBFDBFE),
    icon: Icons.flag_rounded,
  ),
  CivicThemePalette(
    id: 'MONTREAL',
    nameFr: 'Montréal Néon (Cyan & Magenta)',
    nameEn: 'Montreal Neon (Cyan & Magenta)',
    primaryAccent: Color(0xFF00E5FF),
    darkBg: Color(0xFF13091E),
    darkCard: Color(0xFF1F1032),
    darkCardBorder: Color(0xFF3B1E5E),
    lightBg: Color(0xFFF5F0FF),
    lightCard: Color(0xFFFFFFFF),
    lightCardBorder: Color(0xFFDDD0FC),
    icon: Icons.location_city_rounded,
  ),
  CivicThemePalette(
    id: 'AURORE',
    nameFr: 'Aurore Boréale (Émeraude & Nordique)',
    nameEn: 'Northern Lights (Nordic Emerald)',
    primaryAccent: Color(0xFF00E676),
    darkBg: Color(0xFF061A14),
    darkCard: Color(0xFF0C2B22),
    darkCardBorder: Color(0xFF184E3F),
    lightBg: Color(0xFFE8F5E9),
    lightCard: Color(0xFFFFFFFF),
    lightCardBorder: Color(0xFFA5D6A7),
    icon: Icons.auto_awesome_rounded,
  ),
  CivicThemePalette(
    id: 'FORET',
    nameFr: 'Forêt Laurentienne (Automne & Ambre)',
    nameEn: 'Laurentian Forest (Autumn Amber)',
    primaryAccent: Color(0xFFFF9100),
    darkBg: Color(0xFF1C130B),
    darkCard: Color(0xFF2E2013),
    darkCardBorder: Color(0xFF4A3420),
    lightBg: Color(0xFFFFF8E1),
    lightCard: Color(0xFFFFFFFF),
    lightCardBorder: Color(0xFFFFE082),
    icon: Icons.park_rounded,
  ),
  CivicThemePalette(
    id: 'CYBERPUNK',
    nameFr: 'Cyberpunk Québec (Vert Volt)',
    nameEn: 'Cyberpunk Quebec (Volt Green)',
    primaryAccent: Color(0xFF39FF14),
    darkBg: Color(0xFF0A0E0A),
    darkCard: Color(0xFF121B12),
    darkCardBorder: Color(0xFF223822),
    lightBg: Color(0xFFF1F8F1),
    lightCard: Color(0xFFFFFFFF),
    lightCardBorder: Color(0xFFC8E6C9),
    icon: Icons.bolt_rounded,
  ),
];

// ============================================================================
// CUSTOM GLOBE WIREFRAME ICON
// ============================================================================
class GlobeWireframeIcon extends StatelessWidget {
  final double size;
  final Color color;

  const GlobeWireframeIcon({
    super.key,
    this.size = 28.0,
    this.color = CivicPalette.signalYellow,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _GlobeWireframePainter(color: color)),
    );
  }
}

class _GlobeWireframePainter extends CustomPainter {
  final Color color;
  _GlobeWireframePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 1.5;

    final outlinePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8;

    final gridPaint = Paint()
      ..color = color.withValues(alpha: 0.6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;

    canvas.drawCircle(center, radius, outlinePaint);
    canvas.drawLine(Offset(center.dx, center.dy - radius), Offset(center.dx, center.dy + radius), gridPaint);
    canvas.drawLine(Offset(center.dx - radius, center.dy), Offset(center.dx + radius, center.dy), gridPaint);
    canvas.drawOval(Rect.fromCenter(center: center, width: radius * 1.1, height: radius * 2), gridPaint);
    canvas.drawOval(Rect.fromCenter(center: center, width: radius * 2, height: radius), gridPaint);
  }

  @override
  bool shouldRepaint(covariant _GlobeWireframePainter oldDelegate) => oldDelegate.color != color;
}

// ============================================================================
// ROOT APP (DÉTECTION AUTOMATIQUE DU THÈME DU TÉLÉPHONE PAR DÉFAUT)
// ============================================================================
class IndexocialApp extends StatefulWidget {
  const IndexocialApp({super.key});

  @override
  State<IndexocialApp> createState() => _IndexocialAppState();
}

class _IndexocialAppState extends State<IndexocialApp> with WidgetsBindingObserver {
  ThemeMode _themeMode = ThemeMode.system;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadThemePreference();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() {
    if (_themeMode == ThemeMode.system && mounted) {
      setState(() {});
    }
  }

  Future<void> _loadThemePreference() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('indexocial_theme_mode');
    if (!mounted) return;
    setState(() {
      if (saved == 'dark') {
        _themeMode = ThemeMode.dark;
      } else if (saved == 'light') {
        _themeMode = ThemeMode.light;
      } else {
        _themeMode = ThemeMode.system;
      }
    });
  }

  Future<void> _setThemeMode(ThemeMode mode) async {
    setState(() => _themeMode = mode);
    final prefs = await SharedPreferences.getInstance();
    if (mode == ThemeMode.dark) {
      await prefs.setString('indexocial_theme_mode', 'dark');
    } else if (mode == ThemeMode.light) {
      await prefs.setString('indexocial_theme_mode', 'light');
    } else {
      await prefs.remove('indexocial_theme_mode');
    }
  }

  bool get _effectiveIsDark {
    if (_themeMode == ThemeMode.dark) return true;
    if (_themeMode == ThemeMode.light) return false;
    return WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark;
  }

  ThemeData _buildTheme(bool dark) {
    final bg = dark ? CivicPalette.darkBg : CivicPalette.lightBg;
    final surface = dark ? CivicPalette.darkCard : CivicPalette.lightCard;
    final text = dark ? CivicPalette.darkTextPrimary : CivicPalette.lightTextPrimary;
    final border = dark ? CivicPalette.darkCardBorder : CivicPalette.lightCardBorder;

    return ThemeData(
      useMaterial3: true,
      brightness: dark ? Brightness.dark : Brightness.light,
      scaffoldBackgroundColor: bg,
      canvasColor: surface,
      primaryColor: CivicPalette.signalYellow,
      fontFamily: 'sans-serif-condensed',
      dividerColor: border,
      splashFactory: InkRipple.splashFactory,
      colorScheme: ColorScheme(
        brightness: dark ? Brightness.dark : Brightness.light,
        primary: CivicPalette.signalYellow,
        onPrimary: CivicPalette.darkBg,
        secondary: Colors.white,
        onSecondary: CivicPalette.darkBg,
        error: CivicPalette.vermilion,
        onError: Colors.white,
        surface: surface,
        onSurface: text,
      ),
      textTheme: TextTheme(
        bodyMedium: TextStyle(color: text, fontSize: 14, fontFamily: 'Roboto'),
        titleMedium: TextStyle(color: text, fontSize: 14, fontFamily: 'Roboto'),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(28),
          borderSide: BorderSide(color: border, width: 1.0),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(28),
          borderSide: BorderSide(color: border, width: 1.0),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(28),
          borderSide: const BorderSide(color: CivicPalette.signalYellow, width: 2.0),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = _effectiveIsDark;

    return MaterialApp(
      title: 'INDEXOCIAL // QC',
      debugShowCheckedModeBanner: false,
      scrollBehavior: AppScrollBehavior(),
      themeMode: _themeMode,
      theme: _buildTheme(false),
      darkTheme: _buildTheme(true),
      home: CivicLedgerScreen(
        isDark: isDark,
        themeMode: _themeMode,
        onToggleDark: () {
          _setThemeMode(isDark ? ThemeMode.light : ThemeMode.dark);
        },
        onUseSystemTheme: () {
          _setThemeMode(ThemeMode.system);
        },
      ),
    );
  }
}

class AppScrollBehavior extends MaterialScrollBehavior {
  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
        PointerDeviceKind.unknown,
      };
}

// ============================================================================
// DATA MODELS & CONSTANTS
// ============================================================================
enum NavTab { directory, saved, notes, docs, more }

class EcccWeatherAlert {
  final String alertNameFr;
  final String alertNameEn;
  final String alertType;
  final String riskColourFr;
  final String riskColourEn;
  final String impactFr;
  final String impactEn;
  final String featureNameFr;
  final String featureNameEn;
  final String alertTextFr;
  final String alertTextEn;
  final String eventEndDatetime;

  const EcccWeatherAlert({
    required this.alertNameFr,
    required this.alertNameEn,
    required this.alertType,
    required this.riskColourFr,
    required this.riskColourEn,
    required this.impactFr,
    required this.impactEn,
    required this.featureNameFr,
    required this.featureNameEn,
    required this.alertTextFr,
    required this.alertTextEn,
    required this.eventEndDatetime,
  });

  factory EcccWeatherAlert.fromProperties(Map props) {
    final alertNameFr = (props['alert_name_fr'] ?? '').toString().trim();
    final alertNameEn = (props['alert_name_en'] ?? props['alert_name'] ?? alertNameFr).toString().trim();
    final alertType = (props['alert_type'] ?? '').toString().trim().toLowerCase();
    final riskColourFr = (props['risk_colour_fr'] ?? '').toString().trim().toLowerCase();
    final riskColourEn = (props['risk_colour_en'] ?? props['risk_colour'] ?? riskColourFr).toString().trim().toLowerCase();
    final impactFr = (props['impact_fr'] ?? '').toString().trim();
    final impactEn = (props['impact_en'] ?? props['impact'] ?? impactFr).toString().trim();
    final featureNameFr = (props['feature_name_fr'] ?? '').toString().trim();
    final featureNameEn = (props['feature_name_en'] ?? props['feature_name'] ?? featureNameFr).toString().trim();
    final alertTextFr = (props['alert_text_fr'] ?? '').toString().trim();
    final alertTextEn = (props['alert_text_en'] ?? props['alert_text'] ?? alertTextFr).toString().trim();
    final eventEndDatetime = (props['event_end_datetime'] ?? '').toString().trim();

    return EcccWeatherAlert(
      alertNameFr: alertNameFr,
      alertNameEn: alertNameEn.isNotEmpty ? alertNameEn : alertNameFr,
      alertType: alertType,
      riskColourFr: riskColourFr,
      riskColourEn: riskColourEn.isNotEmpty ? riskColourEn : riskColourFr,
      impactFr: impactFr,
      impactEn: impactEn.isNotEmpty ? impactEn : impactFr,
      featureNameFr: featureNameFr,
      featureNameEn: featureNameEn.isNotEmpty ? featureNameEn : featureNameFr,
      alertTextFr: alertTextFr,
      alertTextEn: alertTextEn.isNotEmpty ? alertTextEn : alertTextFr,
      eventEndDatetime: eventEndDatetime,
    );
  }

  String alertName(bool isFr) => isFr ? alertNameFr : (alertNameEn.isNotEmpty ? alertNameEn : alertNameFr);
  String featureName(bool isFr) => isFr ? featureNameFr : (featureNameEn.isNotEmpty ? featureNameEn : featureNameFr);
  String alertText(bool isFr) => isFr ? alertTextFr : (alertTextEn.isNotEmpty ? alertTextEn : alertTextFr);

  bool get isSevereAlert {
    if (alertType == 'warning') return true;
    if (riskColourFr == 'orange' || riskColourFr == 'rouge' || riskColourEn == 'orange' || riskColourEn == 'red') return true;

    final lowerName = alertNameFr.toLowerCase();
    const severeKeywords = [
      'froid extrême',
      'refroidissement éolien',
      'tempête',
      'blizzard',
      'verglas',
      'pluie verglaçante',
      'bourrasques de neige',
      'onde de tempête',
      'tornade',
      'orage violent',
      'chaleur accablante',
      'extreme cold',
      'storm',
      'blizzard',
      'freezing rain',
      'tornado',
    ];
    return severeKeywords.any((kw) => lowerName.contains(kw));
  }
}

List<SocialResource> parseSocialResourcesJson(String jsonStr) {
  try {
    if (jsonStr.trim().isEmpty) return [];
    final dynamic decoded = jsonDecode(jsonStr);
    if (decoded is! List) return [];
    final List<SocialResource> list = [];
    for (final item in decoded) {
      if (item is Map) {
        try {
          final map = Map<String, dynamic>.from(item);
          list.add(SocialResource.fromJson(map));
        } catch (e) {
          _logDebug('SKIPPED MALFORMED RESOURCE ITEM: $e');
        }
      }
    }
    return list;
  } catch (e) {
    _logDebug('PARSE ERROR: $e');
    return [];
  }
}

Future<List<SocialResource>> computeParseSocialResources(String jsonStr) {
  if (kIsWeb) {
    return Future.value(parseSocialResourcesJson(jsonStr));
  }
  return Isolate.run(() => parseSocialResourcesJson(jsonStr));
}

Future<List<SocialResource>> computeParseMultipleSocialResources(List<String> jsonStrings) {
  List<SocialResource> parseAll(List<String> list) {
    final result = <SocialResource>[];
    for (final s in list) {
      if (s.isNotEmpty) {
        result.addAll(parseSocialResourcesJson(s));
      }
    }
    return result;
  }

  if (kIsWeb) {
    return Future.value(parseAll(jsonStrings));
  }
  return Isolate.run(() => parseAll(jsonStrings));
}

final RegExp _nonAsciiRegExp = RegExp(r'[^\x00-\x7F]');
final RegExp _diacriticA = RegExp(r'[àáâãäå]');
final RegExp _diacriticAe = RegExp(r'[æ]');
final RegExp _diacriticC = RegExp(r'[ç]');
final RegExp _diacriticE = RegExp(r'[èéêë]');
final RegExp _diacriticI = RegExp(r'[ìíîï]');
final RegExp _diacriticN = RegExp(r'[ñ]');
final RegExp _diacriticO = RegExp(r'[òóôõö]');
final RegExp _diacriticOe = RegExp(r'[œ]');
final RegExp _diacriticU = RegExp(r'[ùúûü]');
final RegExp _diacriticY = RegExp(r'[ýÿ]');
final RegExp _nonAlnumRegExp = RegExp(r'[^a-z0-9]');
final RegExp _nonPhoneDigitRegExp = RegExp(r'[^0-9+]');
final RegExp _controlCharsRegExp = RegExp(r'[\x00-\x1F\x7F]');
final RegExp _newlinesRegExp = RegExp(r'[\r\n]+');
final RegExp _vcardSpecialRegExp = RegExp(r'[\\;,]');
const Set<String> _allowedLaunchSchemes = {'https', 'http', 'tel', 'mailto', 'sms'};

Uri? sanitizeLaunchUri(String rawUri) {
  final trimmed = rawUri.trim();
  if (trimmed.isEmpty || _controlCharsRegExp.hasMatch(trimmed)) return null;

  final lower = trimmed.toLowerCase();
  if (lower.startsWith('tel:')) {
    final rawNumber = trimmed.substring(4).replaceAll(_nonPhoneDigitRegExp, '');
    final hasLeadingPlus = rawNumber.startsWith('+');
    final digitsOnly = rawNumber.replaceAll('+', '');
    if (digitsOnly.isEmpty) return null;
    return Uri(scheme: 'tel', path: hasLeadingPlus ? '+$digitsOnly' : digitsOnly);
  }

  final candidate = lower.startsWith('www.') ? 'https://$trimmed' : trimmed;
  final parsed = Uri.tryParse(candidate);
  if (parsed == null) return null;

  final scheme = parsed.scheme.toLowerCase();
  if (!_allowedLaunchSchemes.contains(scheme)) return null;

  if (scheme == 'http' || scheme == 'https') {
    return parsed.host.trim().isNotEmpty ? parsed : null;
  }
  if (scheme == 'mailto' || scheme == 'sms') {
    return (parsed.path.trim().isNotEmpty || parsed.hasQuery) ? parsed : null;
  }
  return null;
}

String sanitizeHttpUrl(String rawUrl) {
  final uri = sanitizeLaunchUri(rawUrl);
  if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) return '';
  return uri.toString();
}

String _escapeVCardValue(String raw) {
  final singleLine = raw
      .replaceAll(_newlinesRegExp, ' ')
      .replaceAll(_controlCharsRegExp, '')
      .trim();
  return singleLine.replaceAllMapped(_vcardSpecialRegExp, (m) => '\\${m[0]}');
}

String stripDiacritics(String str) {
  final lower = str.toLowerCase();
  if (!_nonAsciiRegExp.hasMatch(lower)) return lower;
  var result = lower;
  result = result.replaceAll(_diacriticA, 'a');
  result = result.replaceAll(_diacriticAe, 'ae');
  result = result.replaceAll(_diacriticC, 'c');
  result = result.replaceAll(_diacriticE, 'e');
  result = result.replaceAll(_diacriticI, 'i');
  result = result.replaceAll(_diacriticN, 'n');
  result = result.replaceAll(_diacriticO, 'o');
  result = result.replaceAll(_diacriticOe, 'oe');
  result = result.replaceAll(_diacriticU, 'u');
  result = result.replaceAll(_diacriticY, 'y');
  return result;
}

String _computeSortKey(String name) {
  final s = stripDiacritics(name.trim());
  if (s.isEmpty) return '2_';

  final clean = s.replaceAll(_nonAlnumRegExp, '');
  final codeUnit = s.codeUnitAt(0);

  if ((codeUnit >= 97 && codeUnit <= 122) || (codeUnit >= 65 && codeUnit <= 90)) {
    return '0_$clean';
  }
  if (codeUnit >= 48 && codeUnit <= 57) {
    return '1_$clean';
  }
  return '2_$clean';
}

String _mapToStandardCategoryId(String raw) {
  final upper = raw.trim().toUpperCase();
  if (upper.isEmpty) return 'OTHER';

  if (upper == 'CRISIS' || upper.contains('CRISE') || upper.contains('SUICIDE')) return 'CRISIS';
  if (upper == 'HEALTH' || upper.contains('SANTE') || upper.contains('SANTÉ') || upper.contains('PSYCHO') || upper.contains('ECOUTE') || upper.contains('ÉCOUTE')) return 'HEALTH';
  if (upper == 'FOOD' || upper.contains('ALIMENTAIRE') || upper.contains('NOURRITURE') || upper.contains('REPAS') || upper.contains('POPOTE')) return 'FOOD';
  if (upper == 'HOUSING' || upper.contains('LOGEMENT') || upper.contains('REFUGE') || upper.contains('ABRI') || upper.contains('SHELTER')) return 'HOUSING';
  if (upper == 'STUDENT' || upper.contains('ETUDIANT') || upper.contains('ÉTUDIANT') || upper.contains('EDUCATION') || upper.contains('ÉDUCATION') || upper.contains('ECOLE') || upper.contains('ÉCOLE')) return 'STUDENT';
  if (upper == 'VIOLENCE' || upper.contains('VIOLENCE') || upper.contains('SECURITE') || upper.contains('SÉCURITÉ') || upper.contains('CONJUGALE')) return 'VIOLENCE';
  if (upper == 'EMPLOYMENT' || upper.contains('EMPLOI') || upper.contains('TRAVAIL') || upper.contains('REINSERTION') || upper.contains('RÉINSERTION') || upper.contains('JOB')) return 'EMPLOYMENT';
  if (upper == 'INDIGENOUS' || upper.contains('AUTOCHTONE') || upper.contains('PREMIERE') || upper.contains('PREMIÈRE') || upper.contains('NATION') || upper.contains('INDIGENOUS')) return 'INDIGENOUS';
  if (upper == 'YOUTH' || upper.contains('JEUNESSE') || upper.contains('FAMILLE') || upper.contains('ENFANT') || upper.contains('PARENT')) return 'YOUTH';
  if (upper == 'ADDICTION' || upper.contains('DEPENDANCE') || upper.contains('DÉPENDANCE') || upper.contains('DROGUE') || upper.contains('ALCOOL') || upper.contains('SIS')) return 'ADDICTION';
  if (upper == 'LGBTQ' || upper.contains('LGBT') || upper.contains('GAY') || upper.contains('TRANS') || upper.contains('IDENTITE') || upper.contains('IDENTITÉ')) return 'LGBTQ';
  if (upper == 'SENIORS' || upper.contains('AINE') || upper.contains('AÎNÉ') || upper.contains('RETRAITE') || upper.contains('RETRAITÉ') || upper.contains('SENIOR') || upper.contains('AIDANCE')) return 'SENIORS';
  if (upper == 'LEGAL' || upper.contains('DROIT') || upper.contains('JUSTICE') || upper.contains('AVOCAT') || upper.contains('JURIDIQUE')) return 'LEGAL';

  return 'OTHER';
}

bool _computeHasValidPhone(String phone) {
  final trimmed = phone.trim();
  if (trimmed.isEmpty || trimmed == '-') return false;
  final lower = trimmed.toLowerCase();
  return lower != 'n/a' && lower != 'null';
}

class SocialResource {
  final String id;
  final String nameFr;
  final String nameEn;
  final List<String> categoryIds;
  final String region;
  final String phone;
  final bool hasValidPhone;
  final String cleanPhone;
  final String website;
  final String address;
  final String descFr;
  final String descEn;
  final List<String> tags;
  final bool isCustom;
  final String searchIndex;
  final String sortKeyFr;
  final String sortKeyEn;

  SocialResource({
    required this.id,
    required this.nameFr,
    required this.nameEn,
    required this.categoryIds,
    required this.region,
    required this.phone,
    required this.website,
    required this.address,
    required this.descFr,
    required this.descEn,
    required this.tags,
    this.isCustom = false,
    String? searchIndex,
    String? sortKeyFr,
    String? sortKeyEn,
  })  : hasValidPhone = _computeHasValidPhone(phone),
        cleanPhone = _computeHasValidPhone(phone) ? phone.replaceAll(_nonPhoneDigitRegExp, '') : '',
        sortKeyFr = sortKeyFr ?? _computeSortKey(nameFr),
        sortKeyEn = sortKeyEn ?? _computeSortKey(nameEn.isNotEmpty ? nameEn : nameFr),
        searchIndex = searchIndex ??
            stripDiacritics([
              nameFr,
              nameEn,
              phone,
              address,
              region,
              descFr,
              descEn,
              ...tags,
            ].join(' '));

  String get categoryId => categoryIds.isNotEmpty ? categoryIds.first : 'ALL';
  String name(bool fr) => fr ? nameFr : nameEn;
  String desc(bool fr) => fr ? descFr : descEn;

  String sortKey(bool fr) => fr ? sortKeyFr : sortKeyEn;

  String toVCard(bool fr) {
    final cleanName = _escapeVCardValue(name(fr));
    final cleanPhone = phone.replaceAll(_nonPhoneDigitRegExp, '');
    final cleanAddress = _escapeVCardValue(address);
    final safeWeb = sanitizeHttpUrl(website);

    return [
      'BEGIN:VCARD',
      'VERSION:3.0',
      'N:;$cleanName;;;',
      'FN:$cleanName',
      'ORG:$cleanName',
      if (cleanPhone.isNotEmpty) 'TEL;TYPE=CELL,VOICE:$cleanPhone',
      if (cleanAddress.isNotEmpty) 'ADR;TYPE=WORK:;;$cleanAddress;;;;',
      if (safeWeb.isNotEmpty) 'URL:$safeWeb',
      'END:VCARD',
    ].join('\r\n');
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'nameFr': nameFr,
    'nameEn': nameEn,
    'categoryIds': categoryIds,
    'categoryId': categoryId,
    'region': region,
    'phone': phone,
    'website': website,
    'address': address,
    'descFr': descFr,
    'descEn': descEn,
    'tags': tags,
    'isCustom': isCustom,
  };

  factory SocialResource.fromJson(Map<String, dynamic> json) {
    final nameFr = (json['nameFr'] ?? '').toString();
    final nameEn = (json['nameEn'] ?? '').toString();
    final phone = (json['phone'] ?? '').toString();
    final address = (json['address'] ?? 'Québec, QC').toString();
    final region = (json['region'] ?? 'PROVINCIAL (TOUT LE QUÉBEC)').toString();
    final descFr = (json['descFr'] ?? '').toString();
    final descEn = (json['descEn'] ?? '').toString();
    final website = (json['website'] ?? '').toString();
    final id = (json['id'] ?? '').toString();

    List<String> tags = [];
    if (json['tags'] is List) {
      tags = (json['tags'] as List).map((e) => e.toString()).toList();
    }

    List<String> categoryIds = [];
    if (json['categoryIds'] is List) {
      categoryIds = (json['categoryIds'] as List).map((e) => _mapToStandardCategoryId(e.toString())).toList();
    } else if (json['categoryId'] != null) {
      categoryIds = [_mapToStandardCategoryId(json['categoryId'].toString())];
    }
    if (categoryIds.isEmpty) {
      categoryIds = ['OTHER'];
    }

    final searchIndex = stripDiacritics([
      nameFr,
      nameEn,
      phone,
      address,
      region,
      descFr,
      descEn,
      ...tags,
    ].join(' '));

    return SocialResource(
      id: id,
      nameFr: nameFr,
      nameEn: nameEn,
      categoryIds: categoryIds,
      region: region,
      phone: phone,
      website: website,
      address: address,
      descFr: descFr,
      descEn: descEn,
      tags: tags,
      isCustom: json['isCustom'] == true,
      searchIndex: searchIndex,
    );
  }
}

class PersonalNote {
  final String id;
  final String title;
  final String content;
  final String dateStr;
  final String? audioPath;
  final bool isEncrypted;
  final String? encryptedContent;

  const PersonalNote({
    required this.id,
    required this.title,
    required this.content,
    required this.dateStr,
    this.audioPath,
    this.isEncrypted = false,
    this.encryptedContent,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'content': content,
    'dateStr': dateStr,
    'audioPath': audioPath,
    'isEncrypted': isEncrypted,
    'encryptedContent': encryptedContent,
  };

  factory PersonalNote.fromJson(Map<String, dynamic> json) => PersonalNote(
    id: (json['id'] ?? '').toString(),
    title: (json['title'] ?? '').toString(),
    content: (json['content'] ?? '').toString(),
    dateStr: (json['dateStr'] ?? '').toString(),
    audioPath: json['audioPath']?.toString(),
    isEncrypted: json['isEncrypted'] == true,
    encryptedContent: json['encryptedContent']?.toString(),
  );
}

class NoteVaultCrypto {
  static const int pbkdf2Iterations = 100000;
  static const int webPbkdf2Iterations = 600000;
  static const int _minAllowedIterations = 10000;
  static const int argon2MemoryKiB = 16384; // 16 MiB — memory-hard & responsive on mobile
  static const int argon2Iterations = 3;
  static const int argon2Parallelism = 1;
  static const int _minAllowedArgon2MemoryKiB = 4096;
  static const int _saltByteLength = 16;
  static const int _keyByteLength = 32;
  static const int _nonceByteLength = 12;
  static const int _macByteLength = 16;
  static final RegExp _pinRegExp = RegExp(r'^\d{4}$');

  static bool isValidPin(String pin) => _pinRegExp.hasMatch(pin);

  static Uint8List _randomBytes(int length) {
    final rng = Random.secure();
    return Uint8List.fromList(List<int>.generate(length, (_) => rng.nextInt(256)));
  }

  static void zeroize(Uint8List? bytes) {
    if (bytes == null) return;
    bytes.fillRange(0, bytes.length, 0);
  }

  static Future<Uint8List> _deriveKekPbkdf2(String pin, Uint8List salt, int iterations) async {
    Future<Uint8List> runPbkdf2() async {
      final pbkdf2 = crypto.Pbkdf2(
        macAlgorithm: crypto.Hmac.sha256(),
        iterations: iterations,
        bits: _keyByteLength * 8,
      );
      final secretKey = await pbkdf2.deriveKeyFromPassword(
        password: pin,
        nonce: salt,
      );
      final raw = await secretKey.extractBytes();
      return Uint8List.fromList(raw);
    }

    if (kIsWeb) return runPbkdf2();
    return Isolate.run(runPbkdf2);
  }

  static Future<Uint8List> _deriveKekArgon2id(
    String pin,
    Uint8List salt, {
    required int memoryKiB,
    required int iterations,
    required int parallelism,
  }) async {
    Future<Uint8List> runArgon2() async {
      final argon2 = crypto.Argon2id(
        parallelism: parallelism,
        memory: memoryKiB,
        iterations: iterations,
        hashLength: _keyByteLength,
      );
      final secretKey = await argon2.deriveKeyFromPassword(
        password: pin,
        nonce: salt,
      );
      final raw = await secretKey.extractBytes();
      return Uint8List.fromList(raw);
    }

    if (kIsWeb) return runArgon2();
    return Isolate.run(runArgon2);
  }

  static Future<Uint8List> _encryptRaw(Uint8List plainBytes, Uint8List keyBytes) async {
    final nonce = _randomBytes(_nonceByteLength);
    final aesGcm = crypto.AesGcm.with256bits();
    final box = await aesGcm.encrypt(
      plainBytes,
      secretKey: crypto.SecretKey(keyBytes),
      nonce: nonce,
    );
    final packed = Uint8List(_nonceByteLength + box.cipherText.length + _macByteLength);
    packed.setRange(0, _nonceByteLength, box.nonce);
    packed.setRange(_nonceByteLength, _nonceByteLength + box.cipherText.length, box.cipherText);
    packed.setRange(_nonceByteLength + box.cipherText.length, packed.length, box.mac.bytes);
    return packed;
  }

  static Future<Uint8List?> _decryptRaw(Uint8List packed, Uint8List keyBytes) async {
    if (packed.length < _nonceByteLength + _macByteLength) return null;
    try {
      final nonce = packed.sublist(0, _nonceByteLength);
      final cipherEnd = packed.length - _macByteLength;
      final cipherText = packed.sublist(_nonceByteLength, cipherEnd);
      final macBytes = packed.sublist(cipherEnd);
      final aesGcm = crypto.AesGcm.with256bits();
      final box = crypto.SecretBox(cipherText, nonce: nonce, mac: crypto.Mac(macBytes));
      final plain = await aesGcm.decrypt(box, secretKey: crypto.SecretKey(keyBytes));
      return Uint8List.fromList(plain);
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>> createVaultMeta(
    String pin, {
    int? iterations,
    bool? useArgon2id,
    int memoryKiB = argon2MemoryKiB,
    int argon2Passes = argon2Iterations,
    int parallelism = argon2Parallelism,
  }) async {
    if (!isValidPin(pin)) {
      throw ArgumentError('PIN must be exactly 4 digits');
    }
    final shouldUseArgon2 = useArgon2id ?? (iterations == null && !kIsWeb);
    final salt = _randomBytes(_saltByteLength);
    final dek = _randomBytes(_keyByteLength);
    Uint8List? kek;
    try {
      if (shouldUseArgon2) {
        kek = await _deriveKekArgon2id(
          pin,
          salt,
          memoryKiB: memoryKiB,
          iterations: argon2Passes,
          parallelism: parallelism,
        );
        final wrapped = await _encryptRaw(dek, kek);
        return {
          'v': 2,
          'kdf': 'argon2id',
          'salt': base64Encode(salt),
          'memoryKiB': memoryKiB,
          'iterations': argon2Passes,
          'parallelism': parallelism,
          'wrappedKey': base64Encode(wrapped),
        };
      } else {
        final pbkdf2Iter = iterations ?? (kIsWeb ? webPbkdf2Iterations : pbkdf2Iterations);
        kek = await _deriveKekPbkdf2(pin, salt, pbkdf2Iter);
        final wrapped = await _encryptRaw(dek, kek);
        return {
          'v': 1,
          'kdf': 'pbkdf2',
          'salt': base64Encode(salt),
          'iterations': pbkdf2Iter,
          'wrappedKey': base64Encode(wrapped),
        };
      }
    } finally {
      zeroize(dek);
      zeroize(kek);
    }
  }

  static Future<Uint8List?> unwrapVaultKey(String pin, Map<String, dynamic> meta) async {
    if (!isValidPin(pin)) return null;
    Uint8List? kek;
    try {
      final saltB64 = (meta['salt'] ?? '').toString();
      final wrappedB64 = (meta['wrappedKey'] ?? '').toString();
      if (saltB64.isEmpty || wrappedB64.isEmpty) return null;
      final salt = Uint8List.fromList(base64Decode(saltB64));
      final wrapped = Uint8List.fromList(base64Decode(wrappedB64));
      if (salt.length < 8) return null;

      final kdf = (meta['kdf'] ?? 'pbkdf2').toString().toLowerCase();
      if (kdf == 'argon2id') {
        final rawMem = meta['memoryKiB'];
        final rawIter = meta['iterations'];
        final rawPar = meta['parallelism'];
        final memoryKiB = rawMem is int ? rawMem : int.tryParse('$rawMem') ?? 0;
        final iterations = rawIter is int ? rawIter : int.tryParse('$rawIter') ?? 0;
        final parallelism = rawPar is int ? rawPar : int.tryParse('$rawPar') ?? 1;
        if (memoryKiB < _minAllowedArgon2MemoryKiB || iterations < 1 || parallelism < 1) {
          return null;
        }
        kek = await _deriveKekArgon2id(
          pin,
          salt,
          memoryKiB: memoryKiB,
          iterations: iterations,
          parallelism: parallelism,
        );
      } else {
        final rawIter = meta['iterations'];
        final iterations = rawIter is int ? rawIter : int.tryParse('$rawIter') ?? 0;
        if (iterations < _minAllowedIterations) {
          return null;
        }
        kek = await _deriveKekPbkdf2(pin, salt, iterations);
      }

      final dek = await _decryptRaw(wrapped, kek);
      if (dek == null || dek.length != _keyByteLength) {
        zeroize(dek);
        return null;
      }
      return dek;
    } catch (_) {
      return null;
    } finally {
      zeroize(kek);
    }
  }

  static Future<Map<String, dynamic>?> rewrapVaultMeta({
    required String oldPin,
    required String newPin,
    required Map<String, dynamic> currentMeta,
    int? iterations,
    bool? useArgon2id,
    int memoryKiB = argon2MemoryKiB,
    int argon2Passes = argon2Iterations,
    int parallelism = argon2Parallelism,
  }) async {
    if (!isValidPin(oldPin) || !isValidPin(newPin)) return null;
    final dek = await unwrapVaultKey(oldPin, currentMeta);
    if (dek == null) return null;
    Uint8List? newKek;
    try {
      final shouldUseArgon2 = useArgon2id ?? (iterations == null && !kIsWeb);
      final newSalt = _randomBytes(_saltByteLength);
      if (shouldUseArgon2) {
        newKek = await _deriveKekArgon2id(
          newPin,
          newSalt,
          memoryKiB: memoryKiB,
          iterations: argon2Passes,
          parallelism: parallelism,
        );
        final newWrapped = await _encryptRaw(dek, newKek);
        return {
          'v': 2,
          'kdf': 'argon2id',
          'salt': base64Encode(newSalt),
          'memoryKiB': memoryKiB,
          'iterations': argon2Passes,
          'parallelism': parallelism,
          'wrappedKey': base64Encode(newWrapped),
        };
      } else {
        final pbkdf2Iter = iterations ?? (kIsWeb ? webPbkdf2Iterations : pbkdf2Iterations);
        newKek = await _deriveKekPbkdf2(newPin, newSalt, pbkdf2Iter);
        final newWrapped = await _encryptRaw(dek, newKek);
        return {
          'v': 1,
          'kdf': 'pbkdf2',
          'salt': base64Encode(newSalt),
          'iterations': pbkdf2Iter,
          'wrappedKey': base64Encode(newWrapped),
        };
      }
    } finally {
      zeroize(dek);
      zeroize(newKek);
    }
  }

  static Future<String> encryptText(String plaintext, Uint8List dek) async {
    final bytes = Uint8List.fromList(utf8.encode(plaintext));
    final packed = await _encryptRaw(bytes, dek);
    return base64Encode(packed);
  }

  static Future<String?> decryptText(String encoded, Uint8List dek) async {
    try {
      final packed = Uint8List.fromList(base64Decode(encoded));
      final plainBytes = await _decryptRaw(packed, dek);
      if (plainBytes == null) return null;
      return utf8.decode(plainBytes);
    } catch (_) {
      return null;
    }
  }

  static Future<Uint8List> encryptBytes(Uint8List plainBytes, Uint8List dek) =>
      _encryptRaw(plainBytes, dek);

  static Future<Uint8List?> decryptBytes(Uint8List encryptedBytes, Uint8List dek) =>
      _decryptRaw(encryptedBytes, dek);
}

class RssArticle {
  final String title;
  final String link;
  final String pubDate;
  final String description;
  final String sourceName;
  final DateTime? dateTime;

  const RssArticle({
    required this.title,
    required this.link,
    required this.pubDate,
    required this.description,
    required this.sourceName,
    this.dateTime,
  });

  Map<String, dynamic> toJson() => {
        'title': title,
        'link': link,
        'pubDate': pubDate,
        'description': description,
        'sourceName': sourceName,
        'dateTime': dateTime?.toIso8601String(),
      };

  factory RssArticle.fromJson(Map<String, dynamic> json) => RssArticle(
        title: (json['title'] ?? '').toString(),
        link: (json['link'] ?? '').toString(),
        pubDate: (json['pubDate'] ?? '').toString(),
        description: (json['description'] ?? '').toString(),
        sourceName: (json['sourceName'] ?? '').toString(),
        dateTime: json['dateTime'] != null ? DateTime.tryParse(json['dateTime'].toString()) : null,
      );
}

class RssSource {
  final String source;
  final String nameFr;
  final String nameEn;
  final String urlFr;
  final String urlEn;

  const RssSource({
    required this.source,
    required this.nameFr,
    required this.nameEn,
    required this.urlFr,
    required this.urlEn,
  });

  String name(bool isFr) {
    if (isFr) {
      return nameFr.isNotEmpty ? nameFr : (nameEn.isNotEmpty ? nameEn : source);
    }
    return nameEn.isNotEmpty ? nameEn : (nameFr.isNotEmpty ? nameFr : source);
  }

  String url(bool isFr) {
    if (isFr) {
      return urlFr.isNotEmpty ? urlFr : urlEn;
    }
    return urlEn.isNotEmpty ? urlEn : urlFr;
  }

  Map<String, dynamic> toJson() => {
        'source': source,
        'nameFr': nameFr,
        'nameEn': nameEn,
        'urlFr': urlFr,
        'urlEn': urlEn,
      };

  factory RssSource.fromJson(Map<String, dynamic> json) {
    final rawSource = (json['source'] ?? json['id'] ?? '').toString().trim();
    final nameFr = (json['nameFr'] ?? json['name'] ?? json['title'] ?? rawSource).toString().trim();
    final nameEn = (json['nameEn'] ?? json['name'] ?? json['title'] ?? nameFr).toString().trim();
    final rawUrlFr = (json['urlFr'] ?? json['url'] ?? json['feed'] ?? '').toString().trim();
    final rawUrlEn = (json['urlEn'] ?? json['url'] ?? json['feed'] ?? rawUrlFr).toString().trim();
    final urlFr = sanitizeHttpUrl(rawUrlFr);
    final urlEn = sanitizeHttpUrl(rawUrlEn);

    return RssSource(
      source: rawSource.isNotEmpty ? rawSource : nameFr,
      nameFr: nameFr,
      nameEn: nameEn,
      urlFr: urlFr,
      urlEn: urlEn,
    );
  }
}

List<RssSource> parseRssSourcesJson(String rawJson) {
  if (rawJson.trim().isEmpty) return [];
  try {
    final decoded = jsonDecode(rawJson);
    if (decoded is! List) return [];
    final sources = <RssSource>[];
    for (final item in decoded) {
      if (item is Map) {
        final source = RssSource.fromJson(Map<String, dynamic>.from(item));
        if (source.urlFr.isNotEmpty || source.urlEn.isNotEmpty) {
          sources.add(source);
        }
      }
    }
    return sources;
  } catch (_) {
    return [];
  }
}

class OfflineGuideItem {
  final String id;
  final String fileName;
  final String titleFr;
  final String titleEn;
  final String categoryFr;
  final String categoryEn;
  final String descFr;
  final String descEn;
  final String lang;
  final IconData icon;

  const OfflineGuideItem({
    required this.id,
    required this.fileName,
    required this.titleFr,
    required this.titleEn,
    required this.categoryFr,
    required this.categoryEn,
    required this.descFr,
    required this.descEn,
    required this.lang,
    this.icon = Icons.picture_as_pdf_rounded,
  });

  String title(bool fr) => fr ? titleFr : titleEn;
  String category(bool fr) => fr ? categoryFr : categoryEn;
  String desc(bool fr) => fr ? descFr : descEn;
}

const List<OfflineGuideItem> kOfflineGuides = [
  OfflineGuideItem(
    id: 'G-01',
    fileName: 'aide-memoire_droits-itinerance.pdf',
    titleFr: 'Aide-Mémoire : Droits des Personnes en Situation d’Itinérance',
    titleEn: 'Homelessness Rights Cheat Sheet',
    categoryFr: 'Droits & Justice',
    categoryEn: 'Rights & Justice',
    descFr: 'Guide synthétique des droits fondamentaux et recours légaux pour les personnes en situation d’itinérance au Québec.',
    descEn: 'Essential guide to fundamental rights and legal recourse for individuals experiencing homelessness in Quebec.',
    lang: 'FR',
    icon: Icons.gavel_rounded,
  ),
  OfflineGuideItem(
    id: 'G-02',
    fileName: 'Blender2025.pdf',
    titleFr: 'Le Blender 2025 — Guide de Réduction des Méfaits',
    titleEn: 'The Blender 2025 — Harm Reduction Guide',
    categoryFr: 'Santé & Prévention',
    categoryEn: 'Health & Prevention',
    descFr: 'Guide de sensibilisation, analyse des substances et conseils de réduction des risques au Québec.',
    descEn: 'Substance awareness, testing, and harm reduction safety guide for Quebec.',
    lang: 'FR',
    icon: Icons.healing_rounded,
  ),
  OfflineGuideItem(
    id: 'G-03',
    fileName: 'BLENDER_ENG_2018_FIN_280218-1.pdf',
    titleFr: 'The Blender — Guide de Réduction des Risques (Anglais)',
    titleEn: 'The Blender — Harm Reduction & Safety Guide',
    categoryFr: 'Santé & Prévention',
    categoryEn: 'Health & Prevention',
    descFr: 'Édition anglaise complète du guide Blender sur l’information et la réduction des risques liés aux substances.',
    descEn: 'Comprehensive English edition of The Blender guide on substance information and harm reduction.',
    lang: 'EN',
    icon: Icons.healing_rounded,
  ),
  OfflineGuideItem(
    id: 'G-04',
    fileName: 'Charte_simplifiee.pdf',
    titleFr: 'Charte des Droits et Libertés de la Personne (Version Simplifiée)',
    titleEn: 'Charter of Human Rights and Freedoms (Simplified Version)',
    categoryFr: 'Droits & Justice',
    categoryEn: 'Rights & Justice',
    descFr: 'Guide explicatif simplifié des droits fondamentaux et de la protection contre la discrimination au Québec (CDPDJ).',
    descEn: 'Simplified guide to fundamental rights and protection against discrimination in Quebec (CDPDJ).',
    lang: 'FR',
    icon: Icons.auto_stories_rounded,
  ),
  OfflineGuideItem(
    id: 'G-05',
    fileName: 'Charte_simplifiee_EN.pdf',
    titleFr: 'Charte des Droits et Libertés du Québec (Version Simplifiée EN)',
    titleEn: 'Quebec Charter of Human Rights and Freedoms (Simplified)',
    categoryFr: 'Droits & Justice',
    categoryEn: 'Rights & Justice',
    descFr: 'Version anglaise simplifiée de la Charte des droits et libertés de la personne du Québec.',
    descEn: 'English simplified guide to the Quebec Charter of Human Rights and Freedoms.',
    lang: 'EN',
    icon: Icons.auto_stories_rounded,
  ),
  OfflineGuideItem(
    id: 'G-06',
    fileName: 'Constellation-Conditions-de-travail.pdf',
    titleFr: 'Guide des Conditions de Travail & Droits des Travailleurs',
    titleEn: 'Guide to Working Conditions & Workers’ Rights',
    categoryFr: 'Emploi & Travail',
    categoryEn: 'Employment & Labor',
    descFr: 'Information essentielle sur les normes du travail, la sécurité au travail et les recours pour les salariés au Québec.',
    descEn: 'Essential guide on labor standards, workplace safety, and employee rights in Quebec.',
    lang: 'FR',
    icon: Icons.work_rounded,
  ),
  OfflineGuideItem(
    id: 'G-07',
    fileName: 'Dope-Guide_digital.pdf',
    titleFr: 'Dope Guide Numérique (Réduction des Méfaits EN)',
    titleEn: 'Dope Guide Digital — Harm Reduction & Drug Info',
    categoryFr: 'Santé & Prévention',
    categoryEn: 'Health & Prevention',
    descFr: 'Guide numérique d’information sur les substances, les dosages et la prévention des surdoses (Anglais).',
    descEn: 'Digital guide providing drug checking info, dosage safety, and overdose prevention (English).',
    lang: 'EN',
    icon: Icons.medication_rounded,
  ),
  OfflineGuideItem(
    id: 'G-08',
    fileName: 'Guide-Dope_electronique.pdf',
    titleFr: 'Guide Dope Électronique (Information Drogues & Santé FR)',
    titleEn: 'Electronic Dope Guide — Drug Info & Harm Reduction',
    categoryFr: 'Santé & Prévention',
    categoryEn: 'Health & Prevention',
    descFr: 'Guide interactif d’information sur les substances et les pratiques de réduction des risques au Québec.',
    descEn: 'Interactive guide on substance awareness and harm reduction practices in Quebec.',
    lang: 'FR',
    icon: Icons.medication_rounded,
  ),
  OfflineGuideItem(
    id: 'G-09',
    fileName: 'GuideGAM-2017.pdf',
    titleFr: 'Guide de la Gestion Autonome de la Médication (GAM)',
    titleEn: 'Autonomous Medication Management Guide (GAM)',
    categoryFr: 'Santé Mentale',
    categoryEn: 'Mental Health',
    descFr: 'Guide d’accompagnement pour une prise de décision éclairée concernant les traitements psychiatriques et médicamenteux.',
    descEn: 'Support guide for informed decision-making regarding psychiatric treatment and medication.',
    lang: 'FR',
    icon: Icons.psychology_rounded,
  ),
  OfflineGuideItem(
    id: 'G-10',
    fileName: 'GuideGAM-EN-2019.pdf',
    titleFr: 'Guide GAM — Gestion Autonome de la Médication (Anglais)',
    titleEn: 'Autonomous Medication Management (GAM Guide - English)',
    categoryFr: 'Santé Mentale',
    categoryEn: 'Mental Health',
    descFr: 'Édition anglaise du guide GAM pour l’auto-gestion et le soutien en santé mentale.',
    descEn: 'English edition of the GAM guide for mental health self-management and empowerment.',
    lang: 'EN',
    icon: Icons.psychology_rounded,
  ),
  OfflineGuideItem(
    id: 'G-11',
    fileName: 'je-m_engage-le-pdf-mini-trans-101.pdf',
    titleFr: 'Mini-Guide Trans 101 & Inclusivité LGBTQ+',
    titleEn: 'Trans 101 & LGBTQ+ Inclusion Mini-Guide',
    categoryFr: 'LGBTQ+ & Diversité',
    categoryEn: 'LGBTQ+ & Diversity',
    descFr: 'Guide pratique de sensibilisation à la diversité de genre, aux pronoms et à l’inclusivité.',
    descEn: 'Practical awareness guide on gender diversity, pronouns, and inclusive community support.',
    lang: 'FR',
    icon: Icons.favorite_rounded,
  ),
  OfflineGuideItem(
    id: 'G-12',
    fileName: 'labour-standards-quebec.pdf',
    titleFr: 'Normes du Travail au Québec (Guide Simplifié EN)',
    titleEn: 'Labour Standards in Quebec — Summary Guide',
    categoryFr: 'Emploi & Travail',
    categoryEn: 'Employment & Labor',
    descFr: 'Résumé en anglais des normes du travail au Québec : salaire minimum, heures supplémentaires, congés et préavis.',
    descEn: 'Summary guide on Quebec labour standards: minimum wage, overtime, leave, and termination notice.',
    lang: 'EN',
    icon: Icons.badge_rounded,
  ),
  OfflineGuideItem(
    id: 'G-13',
    fileName: 'Lire-entre-les-lignes_version-electronique.pdf',
    titleFr: 'Lire Entre les Lignes — Analyse de Substances & Santé',
    titleEn: 'Read Between the Lines — Substance Testing Guide',
    categoryFr: 'Santé & Prévention',
    categoryEn: 'Health & Prevention',
    descFr: 'Guide d’information sur la vérification des substances et l’accompagnement psycho-social.',
    descEn: 'Informational guide on drug checking services and psychosocial harm reduction support.',
    lang: 'FR',
    icon: Icons.science_rounded,
  ),
  OfflineGuideItem(
    id: 'G-14',
    fileName: 'mini-guide_droits-des-locataires_ang_web.pdf',
    titleFr: 'Mini-Guide des Droits des Locataires (Anglais)',
    titleEn: 'Tenants’ Rights Mini-Guide (Quebec)',
    categoryFr: 'Logement',
    categoryEn: 'Housing',
    descFr: 'Résumé pratique des droits des locataires : baux, augmentations de loyer, réparations et recours au TAL (Anglais).',
    descEn: 'Practical summary of tenant rights: leases, rent increases, repairs, and TAL hearings in Quebec (English).',
    lang: 'EN',
    icon: Icons.home_work_rounded,
  ),
  OfflineGuideItem(
    id: 'G-15',
    fileName: 'mini-guide_droits-des-locataires_fr_web-2.pdf',
    titleFr: 'Mini-Guide des Droits des Locataires (Français)',
    titleEn: 'Tenants’ Rights Mini-Guide (French)',
    categoryFr: 'Logement',
    categoryEn: 'Housing',
    descFr: 'Guide essentiel sur les droits des locataires au Québec : reprise de logement, éviction, loyer et droits devant le TAL.',
    descEn: 'Essential guide to tenant rights in Quebec: repossession, eviction, rent, and TAL hearings.',
    lang: 'FR',
    icon: Icons.home_work_rounded,
  ),
  OfflineGuideItem(
    id: 'G-16',
    fileName: 'MTH_detaille_AQPSUD_2018_web_light.pdf',
    titleFr: 'Guide Détaillé sur la Réduction des Méfaits (AQPSUD)',
    titleEn: 'Detailed Harm Reduction Guide (AQPSUD)',
    categoryFr: 'Santé & Prévention',
    categoryEn: 'Health & Prevention',
    descFr: 'Document de référence sur la réduction des méfaits et le soutien communautaire au Québec.',
    descEn: 'Reference document on harm reduction, safety practices, and community support in Quebec.',
    lang: 'FR',
    icon: Icons.health_and_safety_rounded,
  ),
  OfflineGuideItem(
    id: 'G-17',
    fileName: 'Naloxone_Intranasal_spray_Fiche_INESSS_petit.pdf',
    titleFr: 'Fiche Naloxone Intranasale (INESSS - Anglais)',
    titleEn: 'Intranasal Naloxone Spray Factsheet (INESSS)',
    categoryFr: 'Urgence & Naloxone',
    categoryEn: 'Emergency & Naloxone',
    descFr: 'Instructions médicales d’urgence pour l’administration de la Naloxone par spray nasal (Anglais).',
    descEn: 'Emergency medical instructions for administering intranasal Naloxone spray (INESSS).',
    lang: 'EN',
    icon: Icons.emergency_rounded,
  ),
  OfflineGuideItem(
    id: 'G-18',
    fileName: 'Naloxone_vaporisateur_nasale_Fiche_INESSS.pdf',
    titleFr: 'Fiche Naloxone Vaporisateur Nasal (INESSS - Français)',
    titleEn: 'Intranasal Naloxone Spray Factsheet (French)',
    categoryFr: 'Urgence & Naloxone',
    categoryEn: 'Emergency & Naloxone',
    descFr: 'Guide d’intervention d’urgence INESSS pour l’administration du vaporisateur nasal de Naloxone lors d’une surdose.',
    descEn: 'INESSS emergency response guide for administering Naloxone nasal spray during an overdose.',
    lang: 'FR',
    icon: Icons.emergency_rounded,
  ),
  OfflineGuideItem(
    id: 'G-19',
    fileName: 'normes-travail-quebec_0.pdf',
    titleFr: 'Normes du Travail au Québec (Guide Général CNESST)',
    titleEn: 'Labour Standards in Quebec (Complete CNESST Guide)',
    categoryFr: 'Emploi & Travail',
    categoryEn: 'Employment & Labor',
    descFr: 'Guide complet de la CNESST couvrant l’ensemble des droits des salariés et obligations des employeurs au Québec.',
    descEn: 'Comprehensive CNESST guide covering all employee rights and employer responsibilities in Quebec.',
    lang: 'FR',
    icon: Icons.business_center_rounded,
  ),
  OfflineGuideItem(
    id: 'G-20',
    fileName: 'Read-Between-the-Lines_digital-file.pdf',
    titleFr: 'Read Between the Lines — Guide d’Analyse (Anglais)',
    titleEn: 'Read Between the Lines — Drug Awareness Guide',
    categoryFr: 'Santé & Prévention',
    categoryEn: 'Health & Prevention',
    descFr: 'Guide de sensibilisation à l’analyse des drogues et à la prévention des surdoses.',
    descEn: 'Substance checking and overdose prevention awareness guide.',
    lang: 'EN',
    icon: Icons.science_rounded,
  ),
];

class CategoryItem {
  final String id;
  final String labelFr;
  final String labelEn;
  final IconData icon;

  const CategoryItem(this.id, this.labelFr, this.labelEn, this.icon);
  String label(bool fr) => fr ? labelFr : labelEn;
}

const List<CategoryItem> kCategories = [
  CategoryItem('ALL', 'TOUTES LES CATÉGORIES', 'ALL CATEGORIES', Icons.grid_view_rounded),
  CategoryItem('CRISIS', 'CRISE & SUICIDE', 'CRISIS & SUICIDE', Icons.support_agent_rounded),
  CategoryItem('HEALTH', 'SANTÉ MENTALE & ÉCOUTE', 'MENTAL HEALTH', Icons.psychology_rounded),
  CategoryItem('FOOD', 'AIDE ALIMENTAIRE & NOURRITURE', 'FOOD AID & FOOD BANKS', Icons.restaurant_rounded),
  CategoryItem('HOUSING', 'REFUGES & LOGEMENT', 'SHELTERS & HOUSING', Icons.home_work_rounded),
  CategoryItem('STUDENT', 'ÉTUDIANTS & ÉDUCATION', 'STUDENTS & EDUCATION', Icons.school_rounded),
  CategoryItem('VIOLENCE', 'VIOLENCE & SÉCURITÉ', 'VIOLENCE & SAFETY', Icons.shield_rounded),
  CategoryItem('EMPLOYMENT', 'EMPLOI & RÉINSERTION', 'JOB SEARCH & REENTRY', Icons.work_rounded),
  CategoryItem('INDIGENOUS', 'PREMIÈRES NATIONS', 'FIRST NATIONS', Icons.diversity_3_rounded),
  CategoryItem('YOUTH', 'JEUNESSE & FAMILLE', 'YOUTH & FAMILY', Icons.child_care_rounded),
  CategoryItem('ADDICTION', 'DÉPENDANCES & SIS', 'ADDICTIONS', Icons.healing_rounded),
  CategoryItem('LGBTQ', 'LGBTQ+ & IDENTITÉ', 'LGBTQ+ & IDENTITY', Icons.favorite_rounded),
  CategoryItem('SENIORS', 'AÎNÉS & PROCHE AIDANCE', 'SENIORS & CAREGIVERS', Icons.elderly_rounded),
  CategoryItem('LEGAL', 'DROITS & JUSTICE', 'LEGAL & JUSTICE', Icons.gavel_rounded),
  CategoryItem('OTHER', 'AUTRES & SERVICES DIVERS', 'OTHER & MISCELLANEOUS', Icons.more_horiz_rounded),
];

final Map<String, CategoryItem> kCategoryMap = {
  for (final c in kCategories) c.id: c
};

const List<String> kQuebecRegions = [
  'PROVINCIAL (TOUT LE QUÉBEC)',
  '01 - BAS-SAINT-LAURENT',
  '02 - SAGUENAY–LAC-SAINT-JEAN',
  '03 - CAPITALE-NATIONALE',
  '04 - MAURICIE',
  '05 - ESTRIE',
  '06 - MONTRÉAL',
  '07 - OUTAOUAIS',
  '08 - ABITIBI-TÉMISCAMINGUE',
  '09 - CÔTE-NORD',
  '10 - NORD-DU-QUÉBEC',
  '11 - GASPÉSIE–ÎLES-DE-LA-MADELEINE',
  '12 - CHAUDIÈRE-APPALACHES',
  '13 - LAVAL',
  '14 - LANAUDIÈRE',
  '15 - LAURENTIDES',
  '16 - MONTÉRÉGIE (INCL. SUROÎT)',
  '17 - CENTRE-DU-QUÉBEC',
];

class FavoriteGroup {
  final String id;
  final String name;
  final String iconName;
  final List<String> resourceIds;

  FavoriteGroup({
    required this.id,
    required this.name,
    this.iconName = 'folder',
    required this.resourceIds,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'iconName': iconName,
        'resourceIds': resourceIds,
      };

  factory FavoriteGroup.fromJson(Map<String, dynamic> json) => FavoriteGroup(
        id: (json['id'] ?? '').toString(),
        name: (json['name'] ?? '').toString(),
        iconName: (json['iconName'] ?? 'folder').toString(),
        resourceIds: json['resourceIds'] is List
            ? (json['resourceIds'] as List)
                .where((e) => e != null)
                .map((e) => e.toString())
                .where((e) => e.isNotEmpty)
                .toList()
            : <String>[],
      );
}

// ============================================================================
// MAIN SCREEN
// ============================================================================
class CivicLedgerScreen extends StatefulWidget {
  final bool isDark;
  final ThemeMode themeMode;
  final VoidCallback onToggleDark;
  final VoidCallback onUseSystemTheme;

  const CivicLedgerScreen({
    super.key,
    required this.isDark,
    required this.themeMode,
    required this.onToggleDark,
    required this.onUseSystemTheme,
  });

  @override
  State<CivicLedgerScreen> createState() => _CivicLedgerScreenState();
}

class _CivicLedgerScreenState extends State<CivicLedgerScreen> {
  static const String _hideRedirectUrl = 'https://www.google.ca';
  static const String _cloudflareR2BaseUrl = String.fromEnvironment(
    'R2_BASE_URL',
    defaultValue: 'https://pub-967712ea2d0341e7bace1849e8bc4e40.r2.dev',
  );
  static const String _prefDataManifestHashes = 'indexocial_data_manifest_hashes';
  static const int _maxPdfDownloadBytes = 25 * 1024 * 1024;
  static const String _privacyPolicyWebUrl =
      'https://github.com/Iam-Mithra/INDEXOCIAL/blob/main/Privacy_policy.md';
  static const String _kofiSupportUrl = 'https://ko-fi.com/iam_mithra';

  // Official source URLs
  static const String _quebecCaUrl = 'https://www.quebec.ca';
  static const String _talGovQcUrl = 'https://www.tal.gouv.qc.ca';
  static const String _suicideHelpline988Url = 'https://988.ca';
  static const String _meteoGcUrl = 'https://meteo.gc.ca';
  static const String _twoOneOneQcUrl = 'https://www.211qc.ca';

  static const int _privacyFetchTimeoutMs = 6000;
  static const int _rssSourceTimeoutMs = 5000;
  static const int _rssFeedTimeoutMs = 8000;
  static const int _weatherFetchTimeoutMs = 15000;
  static const int _gpsTimeoutMs = 12000;
  static const int _guideFetchTimeoutMs = 15000;
  static const int _remoteAssetTimeoutMs = 6000;

  final http.Client _httpClient = http.Client();

  bool _isFr = true;
  NavTab _activeTab = NavTab.directory;
  bool _directoryFiltersDirty = true;
  bool _savedFiltersDirty = true;
  bool _isSyncingResources = false;

  bool _hasAcceptedDisclaimer = false;
  bool _disclaimerChecked = false;
  bool _hasSeenTour = false;
  bool _showFilterOptions = false;
  String _cachedPrivacyPolicyText = '';

  // --- ÉTAT COFFRE CHIFFRÉ DES NOTES (NIP 4 CHIFFRES OPTIONNEL, 100 % LOCAL) ---
  static const String _prefNoteVaultMeta = 'indexocial_note_vault_meta';
  static const String _prefNotePinFails = 'indexocial_note_pin_fails';
  static const String _prefNotePinLockUntilMs = 'indexocial_note_pin_lock_until_ms';
  Map<String, dynamic>? _noteVaultMeta;
  int _notePinFailedAttempts = 0;
  int _notePinLockUntilEpochMs = 0;
  bool _isVaultBusy = false;

  bool get _hasNoteVaultPin => _noteVaultMeta != null;
  int get _encryptedNotesCount => _notes.where((n) => n.isEncrypted).length;

  // --- ÉTAT PERFORMANCE DÉFILEMENT (PAGINATION VIRTUALISÉE) ---
  int _maxDisplayedItems = 60;

  // --- ÉTAT ALERTES MÉTÉO ECCC (PAGE PRINCIPALE UNIQUEMENT) ---
  bool _isLoadingWeather = false;
  String? _weatherError;
  bool _locationPermissionDeniedForever = false;
  bool _locationServiceDisabled = false;
  List<EcccWeatherAlert> _weatherAlerts = [];

  // --- ÉTAT ACCESSIBILITÉ & EASTER EGG PALETTE ---
  double _textScaleFactor = 1.0;
  bool _highContrast = false;
  bool _confirmEmergencyCalls = true;
  bool _lowDataMode = false;
  bool _lowBatteryMode = false;
  String _selectedPaletteId = 'ORIGINAL';
  bool _secretPalettesUnlocked = false;
  int _logoTapCount = 0;
  Timer? _logoTapTimer;

  CivicThemePalette get _activePalette {
    return kColorPalettes.firstWhere(
      (p) => p.id == _selectedPaletteId,
      orElse: () => kColorPalettes.first,
    );
  }

  Color get _bg => widget.isDark ? _activePalette.darkBg : _activePalette.lightBg;
  Color get _cardBg => widget.isDark ? _activePalette.darkCard : _activePalette.lightCard;

  Color get _cardBorder {
    if (_highContrast) {
      return widget.isDark ? Colors.white70 : Colors.black87;
    }
    return widget.isDark ? _activePalette.darkCardBorder : _activePalette.lightCardBorder;
  }

  double get _cardBorderWidth => _highContrast ? 2.2 : 1.0;

  Color get _textPrimary => widget.isDark ? CivicPalette.darkTextPrimary : CivicPalette.lightTextPrimary;

  Color get _textMuted {
    if (_highContrast) {
      return widget.isDark ? Colors.white : Colors.black;
    }
    return widget.isDark ? CivicPalette.darkTextMuted : CivicPalette.lightTextMuted;
  }

  Color get _accentText => _activePalette.primaryAccent;

  Color get _onAccent => CivicPalette.onAccentColor(_accentText);

  String _searchQuery = '';
  Timer? _searchDebounce;
  String _selectedCategory = 'ALL';

  String _savedSearchQuery = '';
  final _savedSearchController = TextEditingController();
  String _savedSelectedCategory = 'ALL';

  List<SocialResource> _resources = [];
  final Set<String> _addedAssetIds = {};
  final Set<String> _savedIds = {};
  List<FavoriteGroup> _favoriteGroups = [];
  String _selectedFavoriteGroupId = 'ALL';
  List<PersonalNote> _notes = [];

  final Set<String> _wizardCatIds = {};
  Set<String> _wizardRegions = {};
  bool _isLocatingWizardRegion = false;
  String? _detectedWizardRegion;

  // Shake Detection
  StreamSubscription<UserAccelerometerEvent>? _shakeSubscription;
  DateTime? _lastShakeTime;
  bool _enableShakeHide = true;

  // Audio Memo
  final AudioRecorder _audioRecorder = AudioRecorder();
  final AudioPlayer _audioPlayer = AudioPlayer();
  StreamSubscription<void>? _audioCompleteSubscription;
  bool _isRecordingAudio = false;
  int _recordSeconds = 0;
  Timer? _recordTimer;
  String? _playingAudioPath;

  // Add Resource Form
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _webController = TextEditingController();
  final _addressController = TextEditingController();
  final _descController = TextEditingController();
  Set<String> _newCatIds = {'HEALTH'};
  bool _submitOnlineToTeam = false;

  // Notes & Search Controllers & Scroll Controller
  final _noteTitleController = TextEditingController();
  final _noteBodyController = TextEditingController();
  final _searchController = TextEditingController();
  final ScrollController _mainScrollController = ScrollController();
  final ScrollController _categoryScrollController = ScrollController();
  final ValueNotifier<bool> _showScrollToTopNotifier = ValueNotifier<bool>(false);

  // --- ÉTAT GUIDES HORS LIGNE & TÉLÉCHARGEMENT BATCH ---
  String _selectedGuideCategory = 'ALL';
  String _guideSearchQuery = '';
  final Set<String> _downloadingGuideIds = {};
  final _guideSearchController = TextEditingController();
  String _pdfDownloadChoice = 'ask'; // 'ask', 'wifi_only', 'any', 'later'
  bool _pdfPromptOffered = false;
  Set<String> _offlineGuideLocalFileIds = {};
  bool _isBatchDownloadingPdfs = false;
  int _batchDownloadCurrentIndex = 0;
  int _batchDownloadTotalCount = 0;
  String? _batchDownloadCurrentGuideTitle;

  Future<void> _checkOfflineGuideLocalFiles() async {
    if (kIsWeb) return;
    try {
      Directory docDir;
      try {
        docDir = await getApplicationDocumentsDirectory();
      } catch (_) {
        docDir = Directory.systemTemp;
      }

      final Set<String> localIds = {};
      for (final guide in kOfflineGuides) {
        final safeFileName = _sanitizeCacheFileName(guide.fileName);
        final file = File('${docDir.path}/guides/$safeFileName');
        if (await file.exists()) {
          try {
            final len = await file.length();
            if (len > 0 && len <= _maxPdfDownloadBytes) {
              final raf = await file.open(mode: FileMode.read);
              final headerBytes = await raf.read(5);
              await raf.close();
              if (headerBytes.length >= 5 &&
                  headerBytes[0] == 0x25 &&
                  headerBytes[1] == 0x50 &&
                  headerBytes[2] == 0x44 &&
                  headerBytes[3] == 0x46 &&
                  headerBytes[4] == 0x2D) {
                localIds.add(guide.id);
              }
            }
          } catch (e) {
            _logDebug('Error checking file ${guide.fileName}: $e');
          }
        }
      }

      if (mounted) {
        setState(() {
          _offlineGuideLocalFileIds = localIds;
        });
      } else {
        _offlineGuideLocalFileIds = localIds;
      }
    } catch (e) {
      _logDebug('Error checking local guide files: $e');
    }
  }

  Future<bool> _isWifiConnected() async {
    if (kIsWeb) return false;
    try {
      final results = await Connectivity().checkConnectivity();
      return results.contains(ConnectivityResult.wifi);
    } catch (_) {
      return false;
    }
  }

  Future<bool> _isNetworkConnected() async {
    if (kIsWeb) return true;
    try {
      final results = await Connectivity().checkConnectivity();
      return results.any((r) => r != ConnectivityResult.none);
    } catch (_) {
      return true;
    }
  }

  Future<void> _initOfflinePdfDownloadCheck() async {
    if (kIsWeb) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      _pdfDownloadChoice = prefs.getString('indexocial_pdf_download_choice') ?? 'ask';
      _pdfPromptOffered = prefs.getBool('indexocial_pdf_prompt_offered') ?? false;

      await _checkOfflineGuideLocalFiles();
      if (!mounted) return;

      final missingCount = kOfflineGuides.length - _offlineGuideLocalFileIds.length;
      if (missingCount <= 0) return;

      if (_pdfDownloadChoice == 'ask' && !_pdfPromptOffered) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _showPdfDownloadPromptDialog();
        });
      } else if (_pdfDownloadChoice == 'wifi_only') {
        if (await _isWifiConnected()) {
          unawaited(_startBatchPdfDownload(wifiOnly: true));
        }
      } else if (_pdfDownloadChoice == 'any') {
        if (await _isNetworkConnected()) {
          unawaited(_startBatchPdfDownload(wifiOnly: false));
        }
      }
    } catch (e) {
      _logDebug('PDF download check error: $e');
    }
  }

  Future<void> _setPdfDownloadChoice(String choice) async {
    setState(() => _pdfDownloadChoice = choice);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('indexocial_pdf_download_choice', choice);
    await prefs.setBool('indexocial_pdf_prompt_offered', true);
  }

  Future<void> _showPdfDownloadPromptDialog() async {
    if (!mounted || kIsWeb) return;

    _pdfPromptOffered = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('indexocial_pdf_prompt_offered', true);
    if (!mounted) return;

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => AlertDialog(
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: _cardBorder, width: _cardBorderWidth),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: _accentText.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(Icons.download_for_offline_rounded, color: _accentText, size: 22),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _isFr
                    ? 'Guides hors ligne (57 MB)'
                    : 'Offline guides (57 MB)',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: _textPrimary, fontFamily: _fontCondensed),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _isFr
                  ? 'Télécharger les 20 guides juridiques, santé et logement (57 MB) pour les consulter sans connexion Internet ?'
                  : 'Download all 20 legal, health, and housing guides (57 MB) for offline access without internet connection?',
              style: TextStyle(fontSize: 13, height: 1.4, color: _textPrimary, fontFamily: _fontRoboto),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _bg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _cardBorder, width: 1.0),
              ),
              child: Row(
                children: [
                  Icon(Icons.sd_storage_rounded, size: 16, color: _accentText),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _isFr
                          ? 'Stockage local sécurisé. Exclu de la sauvegarde cloud.'
                          : 'Secure local storage. Excluded from cloud backup.',
                      style: TextStyle(fontSize: 11, color: _textMuted, fontFamily: _fontRoboto),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _setPdfDownloadChoice('later');
            },
            child: Text(
              _isFr ? 'PLUS TARD' : 'LATER',
              style: TextStyle(color: _textMuted, fontWeight: FontWeight.w800, fontSize: 12),
            ),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: _accentText,
              foregroundColor: _onAccent,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              _setPdfDownloadChoice('wifi_only');
              _startBatchPdfDownload(wifiOnly: true, userTriggered: true);
            },
            icon: const Icon(Icons.wifi_rounded, size: 16),
            label: Text(
              _isFr ? 'WI-FI UNIQUEMENT' : 'WI-FI ONLY',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 11.5, fontFamily: _fontCondensed),
            ),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: _cardBg,
              foregroundColor: _textPrimary,
              side: BorderSide(color: _cardBorder, width: _cardBorderWidth),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              _setPdfDownloadChoice('any');
              _startBatchPdfDownload(wifiOnly: false, userTriggered: true);
            },
            icon: const Icon(Icons.cell_tower_rounded, size: 16),
            label: Text(
              _isFr ? 'TOUS RÉSEAUX' : 'ANY NETWORK',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 11.5, fontFamily: _fontCondensed),
            ),
          ),
        ],
      ),
    );
  }

  Future<bool> _downloadSingleGuideSafely(OfflineGuideItem guide) async {
    if (kIsWeb) return false;
    final safeFileName = _sanitizeCacheFileName(guide.fileName);
    try {
      Directory docDir;
      try {
        docDir = await getApplicationDocumentsDirectory();
      } catch (_) {
        docDir = Directory.systemTemp;
      }

      final guidesDir = Directory('${docDir.path}/guides');
      if (!await guidesDir.exists()) {
        await guidesDir.create(recursive: true);
      }

      final targetFile = File('${guidesDir.path}/$safeFileName');
      final tempFile = File('${guidesDir.path}/$safeFileName.tmp');

      if (await targetFile.exists()) {
        final len = await targetFile.length();
        if (len > 0 && len <= _maxPdfDownloadBytes) {
          final raf = await targetFile.open(mode: FileMode.read);
          final headerBytes = await raf.read(5);
          await raf.close();
          if (headerBytes.length >= 5 &&
              headerBytes[0] == 0x25 &&
              headerBytes[1] == 0x50 &&
              headerBytes[2] == 0x44 &&
              headerBytes[3] == 0x46 &&
              headerBytes[4] == 0x2D) {
            return true;
          }
        }
      }

      Uint8List? pdfBytes = await _fetchBytesWithR2Fallback(
        'assets/Guides/${guide.fileName}',
        timeout: const Duration(milliseconds: _guideFetchTimeoutMs),
        validator: _isPdfHeader,
      );

      if (pdfBytes == null || !_isPdfHeader(pdfBytes)) {
        final branches = {_selectedJsonBranch, 'release/2.3.0', 'feature/external-pdf-guides', 'main'}.toList();
        for (final branch in branches) {
          final fileUrlUpper = _buildGitHubRawUrl('assets/Guides/${guide.fileName}', branch: branch);
          final fileUrlLower = _buildGitHubRawUrl('assets/guides/${guide.fileName}', branch: branch);

          try {
            http.Response resp = await _httpClient
                .get(Uri.parse(fileUrlUpper))
                .timeout(const Duration(milliseconds: _guideFetchTimeoutMs));
            if (resp.statusCode != 200 || !_isPdfHeader(resp.bodyBytes)) {
              resp = await _httpClient
                  .get(Uri.parse(fileUrlLower))
                  .timeout(const Duration(milliseconds: _guideFetchTimeoutMs));
            }

            if (resp.statusCode == 200 && _isPdfHeader(resp.bodyBytes)) {
              pdfBytes = resp.bodyBytes;
              break;
            }
          } catch (e) {
            _logDebug('Batch fetch notice ($branch): $e');
          }
        }
      }

      if (pdfBytes == null || !_isPdfHeader(pdfBytes)) {
        throw Exception('Failed to fetch valid PDF header for ${guide.fileName}');
      }

      if (await tempFile.exists()) await tempFile.delete();
      await tempFile.writeAsBytes(pdfBytes, flush: true);

      final tempLen = await tempFile.length();
      if (tempLen <= 0 || tempLen > _maxPdfDownloadBytes) {
        if (await tempFile.exists()) await tempFile.delete();
        throw Exception('Invalid temp file size for ${guide.fileName}');
      }

      if (await targetFile.exists()) await targetFile.delete();
      await tempFile.rename(targetFile.path);

      return true;
    } catch (e) {
      _logDebug('SINGLE GUIDE DOWNLOAD ERROR (${guide.fileName}): $e');
      return false;
    }
  }

  Future<void> _startBatchPdfDownload({required bool wifiOnly, bool userTriggered = false}) async {
    if (kIsWeb || _isBatchDownloadingPdfs) return;

    if (wifiOnly) {
      final isWifi = await _isWifiConnected();
      if (!isWifi) {
        if (userTriggered && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: CivicPalette.vermilion,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              content: Text(
                _isFr
                    ? 'Téléchargement annulé : Wi-Fi non connecté.'
                    : 'Download canceled: Wi-Fi not connected.',
                style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
              ),
            ),
          );
        }
        return;
      }
    } else {
      final isConnected = await _isNetworkConnected();
      if (!isConnected) {
        if (userTriggered && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: CivicPalette.vermilion,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              content: Text(
                _isFr
                    ? 'Téléchargement annulé : aucune connexion Internet.'
                    : 'Download canceled: no Internet connection.',
                style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
              ),
            ),
          );
        }
        return;
      }
    }

    await _checkOfflineGuideLocalFiles();
    final missing = kOfflineGuides.where((g) => !_offlineGuideLocalFileIds.contains(g.id)).toList();
    if (missing.isEmpty) {
      if (userTriggered && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: CivicPalette.forestGreen,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            content: Text(
              _isFr
                  ? 'Tous les 20 guides sont déjà téléchargés hors ligne !'
                  : 'All 20 guides are already downloaded offline!',
              style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
            ),
          ),
        );
      }
      return;
    }

    setState(() {
      _isBatchDownloadingPdfs = true;
      _batchDownloadCurrentIndex = 0;
      _batchDownloadTotalCount = missing.length;
    });

    for (int i = 0; i < missing.length; i++) {
      if (!mounted) break;
      final guide = missing[i];
      setState(() {
        _batchDownloadCurrentIndex = i + 1;
        _batchDownloadCurrentGuideTitle = guide.title(_isFr);
      });

      await _downloadSingleGuideSafely(guide);
      await _checkOfflineGuideLocalFiles();
    }

    if (mounted) {
      setState(() {
        _isBatchDownloadingPdfs = false;
        _batchDownloadCurrentGuideTitle = null;
      });

      final totalSaved = _offlineGuideLocalFileIds.length;
      if (userTriggered || totalSaved == kOfflineGuides.length) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: totalSaved == kOfflineGuides.length ? CivicPalette.forestGreen : CivicPalette.vermilion,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            content: Text(
              totalSaved == kOfflineGuides.length
                  ? (_isFr ? 'Tous les 20 guides sont disponibles hors ligne !' : 'All 20 guides are available offline!')
                  : (_isFr ? 'Téléchargement terminé ($totalSaved / 20 guides hors ligne).' : 'Download complete ($totalSaved / 20 offline guides).'),
              style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
            ),
          ),
        );
      }
    }
  }

  // --- ÉTAT RSS FEEDS ---
  bool _isLoadingRss = false;
  List<RssArticle> _rssArticles = [];
  List<RssSource> _rssSources = [];
  String? _lastRssTimestamp;
  String _selectedRssSource = 'ALL';
  int _docsSubTab = 0; // 0 = Guides hors ligne, 1 = Flux RSS en ligne

  String _buildR2Url(String relativePath, {bool bustCache = false}) {
    final base = _cloudflareR2BaseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    if (base.isEmpty) return '';
    final cleanPath = relativePath.replaceFirst(RegExp(r'^/+'), '');
    final suffix = bustCache ? '?t=${DateTime.now().millisecondsSinceEpoch}' : '';
    return '$base/$cleanPath$suffix';
  }

  String _buildGitHubRawUrl(String relativePath, {String? branch, bool bustCache = false}) {
    final targetBranch = branch ?? _selectedJsonBranch;
    final cleanPath = relativePath.replaceFirst(RegExp(r'^/+'), '');
    final suffix = bustCache ? '?t=${DateTime.now().millisecondsSinceEpoch}' : '';
    return 'https://raw.githubusercontent.com/Iam-Mithra/INDEXOCIAL/refs/heads/$targetBranch/$cleanPath$suffix';
  }

  Future<Uint8List?> _fetchBytesWithR2Fallback(
    String relativePath, {
    required Duration timeout,
    String? branch,
    bool bustCache = false,
    bool Function(Uint8List bytes)? validator,
  }) async {
    final candidateUrls = <String>[];
    if ((branch ?? _selectedJsonBranch) == 'main') {
      final r2 = _buildR2Url(relativePath, bustCache: bustCache);
      if (r2.isNotEmpty) candidateUrls.add(r2);
    }
    candidateUrls.add(_buildGitHubRawUrl(relativePath, branch: branch, bustCache: bustCache));

    for (final url in candidateUrls) {
      try {
        final resp = await _httpClient.get(Uri.parse(url)).timeout(timeout);
        if (resp.statusCode == 200 && resp.bodyBytes.isNotEmpty) {
          if (validator == null || validator(resp.bodyBytes)) {
            return resp.bodyBytes;
          }
        }
      } catch (e) {
        _logDebug('REMOTE FETCH FALLBACK ($url): $e');
      }
    }
    return null;
  }

  List<String> get _availableRssSourceNames {
    final names = <String>{};
    for (final a in _rssArticles) {
      if (a.sourceName.isNotEmpty) names.add(a.sourceName);
    }
    return names.toList();
  }

  List<RssArticle> get _filteredRssArticles {
    if (_selectedRssSource == 'ALL') {
      return _rssArticles;
    }
    return _rssArticles.where((a) => a.sourceName == _selectedRssSource).toList();
  }

  @override
  void initState() {
    super.initState();
    _mainScrollController.addListener(() {
      final show = _mainScrollController.offset >= 300;
      if (show != _showScrollToTopNotifier.value) {
        _showScrollToTopNotifier.value = show;
      }

      if (_mainScrollController.hasClients) {
        final maxScroll = _mainScrollController.position.maxScrollExtent;
        final currentScroll = _mainScrollController.offset;
        final totalCount = _filteredResources.length;

        if (maxScroll - currentScroll <= 500 && _maxDisplayedItems < totalCount) {
          setState(() {
            _maxDisplayedItems = min(_maxDisplayedItems + 40, totalCount);
          });
        }
      }
    });
    _audioCompleteSubscription = _audioPlayer.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _playingAudioPath = null);
    });
    _initializeApp();
  }

  bool _hasDismissedPwaBanner = false;

  Future<void> _loadPwaBannerPreference() async {
    if (!kIsWeb) return;
    final prefs = await SharedPreferences.getInstance();
    final dismissed = prefs.getBool('indexocial_pwa_banner_dismissed') ?? false;
    if (mounted) {
      setState(() => _hasDismissedPwaBanner = dismissed);
    }
  }

  Future<void> _initializeApp() async {
    await _loadAccessibilityPrefs();
    if (!mounted) return;
    _startShakeDetector();
    unawaited(_loadPwaBannerPreference());
    unawaited(_loadCachedAndRemoteData());
    unawaited(_fetchEcccWeatherAlerts());
    unawaited(_initOfflinePdfDownloadCheck());
  }

  // ==========================================================================
  // ECCC GEOMET-OGC WEATHER ALERTS (GEOLOCATOR + BBOX +/- 0.05)
  // ==========================================================================
  Future<void> _fetchEcccWeatherAlerts({bool force = false}) async {
    if (!mounted || _isLoadingWeather) return;
    if (_lowDataMode && !force) return;
    setState(() {
      _isLoadingWeather = true;
      _weatherError = null;
      _locationPermissionDeniedForever = false;
      _locationServiceDisabled = false;
    });

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (!mounted) return;
        setState(() {
          _isLoadingWeather = false;
          _locationServiceDisabled = true;
          _weatherError = _isFr
              ? 'Les services de localisation (GPS) sont désactivés sur votre appareil.'
              : 'Location services (GPS) are disabled on your device.';
        });
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          if (!mounted) return;
          setState(() {
            _isLoadingWeather = false;
            _weatherError = _isFr
                ? 'Permission de localisation refusée. Activez-la pour voir les alertes météo d’Environnement Canada.'
                : 'Location permission denied. Enable it to view Environment Canada weather alerts.';
          });
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        if (!mounted) return;
        setState(() {
          _isLoadingWeather = false;
          _locationPermissionDeniedForever = true;
          _weatherError = _isFr
              ? 'Permission GPS bloquée définitivement. Ouvrez les paramètres de l’application pour l’autoriser.'
              : 'GPS permission permanently denied. Open app settings to allow location access.';
        });
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(milliseconds: _gpsTimeoutMs),
        ),
      );

      const double delta = 0.05;
      final double minLon = position.longitude - delta;
      final double minLat = position.latitude - delta;
      final double maxLon = position.longitude + delta;
      final double maxLat = position.latitude + delta;

      final uri = Uri.https(
        'api.weather.gc.ca',
        '/collections/weather-alerts/items',
        {
          'f': 'json',
          'bbox': '$minLon,$minLat,$maxLon,$maxLat',
        },
      );

      final response = await _httpClient
          .get(uri)
          .timeout(const Duration(milliseconds: _weatherFetchTimeoutMs));
      if (response.statusCode != 200) {
        throw Exception('HTTP ${response.statusCode}');
      }

      final decodedBody = utf8.decode(response.bodyBytes, allowMalformed: true);
      final decoded = jsonDecode(decodedBody);
      if (decoded is! Map) {
        throw const FormatException('Invalid ECCC GeoJSON payload');
      }
      final List<dynamic> features = (decoded['features'] as List<dynamic>?) ?? [];

      final parsedAlerts = features
          .whereType<Map>()
          .map((feature) {
        final rawProps = feature['properties'];
        final props = rawProps is Map ? rawProps : {};
        return EcccWeatherAlert.fromProperties(props);
      })
          .where((alert) => alert.alertNameFr.isNotEmpty && alert.isSevereAlert)
          .toList();

      if (!mounted) return;
      setState(() {
        _weatherAlerts = parsedAlerts;
        _isLoadingWeather = false;
      });
    } catch (e) {
      _logDebug('ECCC WEATHER ERROR: $e');
      if (!mounted) return;
      setState(() {
        _isLoadingWeather = false;
        _weatherError = _isFr
            ? 'Impossible de vérifier les alertes météo d’Environnement Canada pour le moment.'
            : 'Unable to check Environment Canada weather alerts right now.';
      });
    }
  }

  // ==========================================================================
  // DÉTECTION GPS DE LA RÉGION ADMINISTRATIVE DU QUÉBEC (ASSISTANT)
  // ==========================================================================
  String _resolveQuebecRegionFromCoordinates(double lat, double lon) =>
      resolveQuebecRegionFromCoordinates(lat, lon);

  Future<void> _detectUserRegionForWizard() async {
    if (_isLocatingWizardRegion) return;

    if (_detectedWizardRegion != null && _wizardRegions.contains(_detectedWizardRegion)) {
      setState(() {
        _wizardRegions.remove(_detectedWizardRegion);
        _directoryFiltersDirty = true;
      });
      return;
    }

    setState(() => _isLocatingWizardRegion = true);

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: CivicPalette.vermilion,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            content: Text(
              _isFr
                  ? 'Activez le GPS de votre appareil pour détecter votre région.'
                  : 'Enable device GPS to detect your region.',
              style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.white),
            ),
          ),
        );
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: CivicPalette.vermilion,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            content: Text(
              _isFr
                  ? 'Permission de localisation refusée. Sélectionnez votre région manuellement.'
                  : 'Location permission denied. Select your region manually.',
              style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.white),
            ),
          ),
        );
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(milliseconds: _gpsTimeoutMs),
        ),
      );

      final detected = _resolveQuebecRegionFromCoordinates(
        position.latitude,
        position.longitude,
      );

      if (!mounted) return;
      setState(() {
        _detectedWizardRegion = detected;
        _wizardRegions = {detected};
        _directoryFiltersDirty = true;
      });

      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            backgroundColor: _accentText,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            duration: const Duration(seconds: 3),
            content: Text(
              _isFr ? 'RÉGION DÉTECTÉE : $detected' : 'DETECTED REGION: $detected',
              style: TextStyle(
                fontWeight: FontWeight.w900,
                color: _onAccent,
              ),
            ),
          ),
        );
    } catch (e) {
      _logDebug('WIZARD GPS REGION ERROR: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: CivicPalette.vermilion,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          content: Text(
            _isFr
                ? 'Impossible de déterminer votre position GPS.'
                : 'Unable to determine your GPS location.',
            style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.white),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isLocatingWizardRegion = false);
      } else {
        _isLocatingWizardRegion = false;
      }
    }
  }

  String _formatAlertEndDatetime(String rawIso) {
    if (rawIso.isEmpty) return '';
    final dt = DateTime.tryParse(rawIso)?.toLocal();
    if (dt == null) return rawIso;
    return _formatTimestamp(dt);
  }

  Widget _buildWeatherAlertsSection() {
    if (_isLoadingWeather) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _cardBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _cardBorder, width: _cardBorderWidth),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                color: _accentText,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                _isFr
                    ? 'Vérification des alertes météo officielles (ECCC — meteo.gc.ca)...'
                    : 'Checking official weather alerts (ECCC — meteo.gc.ca)...',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: _textMuted, fontFamily: 'Roboto'),
              ),
            ),
          ],
        ),
      );
    }

    if (_weatherError != null) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _cardBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _cardBorder, width: _cardBorderWidth),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.location_off_rounded, color: _accentText, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _weatherError!,
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: _textPrimary, fontFamily: 'Roboto'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (_locationPermissionDeniedForever)
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _accentText,
                      foregroundColor: _onAccent,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                    ),
                    onPressed: () async {
                      await Geolocator.openAppSettings();
                    },
                    icon: const Icon(Icons.settings_rounded, size: 16),
                    label: Text(
                      _isFr ? 'PARAMÈTRES APP' : 'APP SETTINGS',
                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 11.5),
                    ),
                  ),
                if (_locationServiceDisabled)
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _accentText,
                      foregroundColor: _onAccent,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                    ),
                    onPressed: () async {
                      await Geolocator.openLocationSettings();
                    },
                    icon: const Icon(Icons.gps_fixed_rounded, size: 16),
                    label: Text(
                      _isFr ? 'ACTIVER LE GPS' : 'ENABLE GPS',
                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 11.5),
                    ),
                  ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _bg,
                    foregroundColor: _textPrimary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                      side: BorderSide(color: _cardBorder, width: _cardBorderWidth),
                    ),
                  ),
                  onPressed: () => _fetchEcccWeatherAlerts(force: true),
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: Text(
                    _isFr ? 'RÉESSAYER' : 'RETRY',
                    style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 11.5),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    if (_weatherAlerts.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _cardBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _cardBorder, width: _cardBorderWidth),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: const Color(0xFF22C55E).withValues(alpha: 0.16),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.verified_user_rounded, color: Color(0xFF22C55E), size: 18),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _isFr
                    ? 'Aucune alerte météo grave active pour votre secteur (Source officielle : meteo.gc.ca).'
                    : 'No severe weather alerts active for your area (Official source: meteo.gc.ca).',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: _textPrimary, fontFamily: 'Roboto'),
              ),
            ),
            IconButton(
              icon: Icon(Icons.refresh_rounded, size: 18, color: _textMuted),
              onPressed: () => _fetchEcccWeatherAlerts(force: true),
              tooltip: _isFr ? 'Actualiser la météo' : 'Refresh weather',
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6, left: 2, right: 2),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(Icons.thunderstorm_rounded, size: 16, color: CivicPalette.vermilion),
                  const SizedBox(width: 6),
                  Text(
                    _isFr ? 'ALERTES MÉTÉO ECCC' : 'ECCC WEATHER ALERTS',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      color: _textPrimary,
                      letterSpacing: 0.5,
                      fontFamily: 'sans-serif-condensed',
                    ),
                  ),
                ],
              ),
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                icon: _isLoadingWeather
                    ? SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2, color: _accentText),
                      )
                    : Icon(Icons.refresh_rounded, size: 18, color: _textMuted),
                onPressed: () => _fetchEcccWeatherAlerts(force: true),
                tooltip: _isFr ? 'Actualiser les alertes météo' : 'Refresh weather alerts',
              ),
            ],
          ),
        ),
        ..._weatherAlerts.map((alert) {
          final Color levelColor;
          switch (alert.riskColourFr) {
            case 'rouge':
              levelColor = CivicPalette.vermilion;
              break;
            case 'orange':
              levelColor = const Color(0xFFFF8C00);
              break;
            default:
              levelColor = _accentText;
          }

          final String endFormatted = _formatAlertEndDatetime(alert.eventEndDatetime);

          return _ExpandableWeatherAlertCard(
            alert: alert,
            levelColor: levelColor,
            endFormatted: endFormatted,
            isFr: _isFr,
            bg: _bg,
            cardBg: _cardBg,
            cardBorder: _cardBorder,
            cardBorderWidth: _cardBorderWidth,
            textPrimary: _textPrimary,
            textMuted: _textMuted,
            accentText: _accentText,
            highContrast: _highContrast,
          );
        }),
      ],
    );
  }

  Future<void> _loadAccessibilityPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _textScaleFactor = prefs.getDouble('indexocial_text_scale') ?? 1.0;
      _highContrast = prefs.getBool('indexocial_high_contrast') ?? false;
      _confirmEmergencyCalls = prefs.getBool('indexocial_confirm_calls') ?? true;
      _lowDataMode = prefs.getBool('indexocial_low_data_mode') ?? false;
      _lowBatteryMode = prefs.getBool('indexocial_low_battery_mode') ?? false;
    });
  }

  Future<void> _saveAccessibilityPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('indexocial_text_scale', _textScaleFactor);
    await prefs.setBool('indexocial_high_contrast', _highContrast);
    await prefs.setBool('indexocial_confirm_calls', _confirmEmergencyCalls);
    await prefs.setBool('indexocial_low_data_mode', _lowDataMode);
    await prefs.setBool('indexocial_low_battery_mode', _lowBatteryMode);
  }

  void _toggleLowBatteryMode(bool val) {
    if (val && _enableShakeHide) {
      _showShakeDeactivatedDialog();
    }
    setState(() {
      _lowBatteryMode = val;
    });
    _saveAccessibilityPrefs();
    _startShakeDetector();
  }

  void _showShakeDeactivatedDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: _cardBorder, width: _cardBorderWidth),
        ),
        title: Row(
          children: [
            const Icon(Icons.battery_saver_rounded, color: CivicPalette.vermilion, size: 24),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _isFr ? 'DÉTECTION DE SECOUSSE DÉSACTIVÉE' : 'SHAKE DETECTION DEACTIVATED',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: _textPrimary, fontFamily: 'sans-serif-condensed'),
              ),
            ),
          ],
        ),
        content: Text(
          _isFr
              ? 'La détection de secousse (Mode Urgence Discrète) a été désactivée automatiquement afin d’économiser l’accéléromètre et préserver l’autonomie de votre batterie.'
              : 'Shake-to-Hide detection (Discreet Emergency Mode) has been automatically deactivated to reduce accelerometer usage and preserve battery life.',
          style: TextStyle(fontSize: 13, color: _textPrimary, fontFamily: 'Roboto', height: 1.4),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _accentText,
              foregroundColor: _onAccent,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              _isFr ? 'COMPRIS' : 'GOT IT',
              style: const TextStyle(fontWeight: FontWeight.w900, fontFamily: 'sans-serif-condensed'),
            ),
          ),
        ],
      ),
    );
  }

  void _startShakeDetector() {
    _shakeSubscription?.cancel();
    _shakeSubscription = null;
    if (_lowBatteryMode || !_enableShakeHide) return;
    _shakeSubscription = userAccelerometerEventStream().listen(
      (event) {
        if (!_enableShakeHide) return;

        final accelerationSq = event.x * event.x + event.y * event.y + event.z * event.z;
        if (accelerationSq > 225.0) {
          final now = DateTime.now();
          if (_lastShakeTime == null || now.difference(_lastShakeTime!) > const Duration(seconds: 2)) {
            _lastShakeTime = now;
            _quickHideEmergency();
          }
        }
      },
      onError: (Object e) {
        _logDebug('ACCELEROMETER NOTICE: $e');
      },
      cancelOnError: true,
    );
  }

  Future<void> _loadFavoriteGroups() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonStr = prefs.getString('indexocial_favorite_groups');
    if (jsonStr != null && jsonStr.isNotEmpty) {
      try {
        final decoded = jsonDecode(jsonStr);
        if (decoded is List && mounted) {
          final parsed = <FavoriteGroup>[];
          for (final item in decoded) {
            if (item is Map) {
              final group = FavoriteGroup.fromJson(Map<String, dynamic>.from(item));
              if (group.id.isNotEmpty && group.name.isNotEmpty) {
                parsed.add(group);
              }
            }
          }
          setState(() {
            _favoriteGroups = parsed;
            _savedFiltersDirty = true;
          });
        }
      } catch (e) {
        _logDebug('FAVORITE GROUPS PARSE NOTICE: $e');
      }
    }
  }

  Future<void> _saveFavoriteGroups() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonStr = jsonEncode(_favoriteGroups.map((g) => g.toJson()).toList());
    await prefs.setString('indexocial_favorite_groups', jsonStr);
  }

  void _createFavoriteGroup(String name) {
    if (name.trim().isEmpty) return;
    final newGroup = FavoriteGroup(
      id: 'GRP-${DateTime.now().millisecondsSinceEpoch}',
      name: name.trim(),
      resourceIds: [],
    );
    setState(() {
      _favoriteGroups.add(newGroup);
      _selectedFavoriteGroupId = newGroup.id;
      _savedFiltersDirty = true;
    });
    _saveFavoriteGroups();
  }

  void _deleteFavoriteGroup(String groupId) {
    setState(() {
      _favoriteGroups.removeWhere((g) => g.id == groupId);
      if (_selectedFavoriteGroupId == groupId) {
        _selectedFavoriteGroupId = 'ALL';
      }
      _savedFiltersDirty = true;
    });
    _saveFavoriteGroups();
  }

  void _toggleResourceInFavoriteGroup(String groupId, String resourceId) {
    final groupIndex = _favoriteGroups.indexWhere((g) => g.id == groupId);
    if (groupIndex == -1) return;

    final group = _favoriteGroups[groupIndex];
    final updatedIds = List<String>.from(group.resourceIds);
    if (updatedIds.contains(resourceId)) {
      updatedIds.remove(resourceId);
    } else {
      updatedIds.add(resourceId);
    }

    setState(() {
      _favoriteGroups[groupIndex] = FavoriteGroup(
        id: group.id,
        name: group.name,
        iconName: group.iconName,
        resourceIds: updatedIds,
      );
      _savedFiltersDirty = true;
    });
    _saveFavoriteGroups();
  }

  Future<void> _savePdfFileToPhoneDevice(Uint8List bytes, String filename) async {
    try {
      if (kIsWeb) {
        await Printing.sharePdf(bytes: bytes, filename: filename);
        return;
      }

      Directory? targetDir;
      try {
        targetDir = await getDownloadsDirectory();
      } catch (e) {
        _logDebug('DOWNLOADS DIR FALLBACK NOTICE: $e');
      }
      targetDir ??= await getApplicationDocumentsDirectory();

      final safeFileName = _sanitizeCacheFileName(filename);
      final file = File('${targetDir.path}/$safeFileName');
      await file.writeAsBytes(bytes, flush: true);

      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            backgroundColor: _accentText,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            duration: const Duration(seconds: 4),
            content: Text(
              _isFr
                  ? '💾 Fichier enregistré sur l’appareil : $filename'
                  : '💾 File saved on device: $filename',
              style: TextStyle(fontWeight: FontWeight.w900, color: _onAccent, fontSize: 12),
            ),
            action: SnackBarAction(
              label: _isFr ? 'PARTAGER' : 'SHARE',
              textColor: _onAccent,
              onPressed: () {
                SharePlus.instance.share(ShareParams(files: [XFile(file.path)], text: filename));
              },
            ),
          ),
        );
    } catch (e) {
      _logDebug('SAVE TO DEVICE ERROR: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: CivicPalette.vermilion,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          content: Text(
            _isFr ? 'Impossible d’enregistrer le fichier : $e' : 'Failed to save file: $e',
            style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
          ),
        ),
      );
    }
  }

  void _showFavoritePdfPreview({required String title, required Uint8List bytes, required String filename}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: _bg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Container(
          height: MediaQuery.of(ctx).size.height * 0.92,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: _bg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Scaffold(
            backgroundColor: _bg,
            appBar: AppBar(
              backgroundColor: _cardBg,
              elevation: 0,
              scrolledUnderElevation: 0,
              centerTitle: false,
              leading: IconButton(
                icon: Icon(Icons.close_rounded, color: _textPrimary),
                onPressed: () => Navigator.of(ctx).pop(),
              ),
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _isFr ? 'APERÇU PDF // FAVORIS' : 'PDF PREVIEW // FAVORITES',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      color: _accentText,
                      fontFamily: 'sans-serif-condensed',
                    ),
                  ),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                      color: _textPrimary,
                      fontFamily: 'Roboto',
                    ),
                  ),
                ],
              ),
              actions: [
                IconButton(
                  icon: Icon(Icons.download_rounded, color: _accentText),
                  tooltip: _isFr ? 'Enregistrer sur le téléphone' : 'Save on phone',
                  onPressed: () => _savePdfFileToPhoneDevice(bytes, filename),
                ),
                IconButton(
                  icon: Icon(Icons.share_rounded, color: _accentText),
                  tooltip: _isFr ? 'Partager / Exporter' : 'Share / Export',
                  onPressed: () => Printing.sharePdf(bytes: bytes, filename: filename),
                ),
                const SizedBox(width: 6),
              ],
            ),
            body: InteractiveViewer(
              minScale: 0.8,
              maxScale: 5.0,
              child: PdfPreview(
                build: (format) => bytes,
                allowPrinting: true,
                allowSharing: true,
                canChangePageFormat: false,
                canChangeOrientation: false,
                canDebug: false,
                pdfFileName: filename,
                loadingWidget: Center(
                  child: CircularProgressIndicator(color: _accentText),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _exportFavoriteGroupPdf({
    required String title,
    required List<SocialResource> resources,
    bool shareDirectly = false,
    bool saveToPhoneOnly = false,
  }) async {
    try {
      final pdf = pw.Document();

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(32),
          header: (context) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    'INDEXOCIAL QC',
                    style: pw.TextStyle(
                      fontSize: 18,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.amber900,
                    ),
                  ),
                  pw.Text(
                    _isFr ? 'Répertoire Civique du Québec' : 'Quebec Civic Directory',
                    style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
                  ),
                ],
              ),
              pw.SizedBox(height: 4),
              pw.Divider(thickness: 1.5, color: PdfColors.amber700),
              pw.SizedBox(height: 6),
            ],
          ),
          footer: (context) => pw.Column(
            children: [
              pw.Divider(thickness: 0.8, color: PdfColors.grey400),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    _isFr ? 'Généré par INDEXOCIAL QC' : 'Generated by INDEXOCIAL QC',
                    style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
                  ),
                  pw.Text(
                    'Page ${context.pageNumber} / ${context.pagesCount}',
                    style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
                  ),
                ],
              ),
            ],
          ),
          build: (context) => [
            pw.Text(
              title.toUpperCase(),
              style: pw.TextStyle(
                fontSize: 15,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.black,
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              _isFr
                  ? 'Nombre de contacts : ${resources.length} | Exporté le ${_formatTimestamp(DateTime.now())}'
                  : 'Contact count: ${resources.length} | Exported on ${_formatTimestamp(DateTime.now())}',
              style: const pw.TextStyle(fontSize: 9.5, color: PdfColors.grey800),
            ),
            pw.SizedBox(height: 14),
            ...resources.map((r) {
              return pw.Container(
                margin: const pw.EdgeInsets.only(bottom: 10),
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.grey400, width: 0.8),
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      r.name(_isFr),
                      style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColors.blueGrey900),
                    ),
                    pw.SizedBox(height: 3),
                    if (r.phone.isNotEmpty)
                      pw.Text(_isFr ? 'Téléphone : ${r.phone}' : 'Phone: ${r.phone}', style: const pw.TextStyle(fontSize: 9.5, color: PdfColors.black)),
                    if (r.website.isNotEmpty)
                      pw.Text(_isFr ? 'Site Web : ${r.website}' : 'Website: ${r.website}', style: const pw.TextStyle(fontSize: 9.5, color: PdfColors.blue800)),
                    if (r.region.isNotEmpty)
                      pw.Text(_isFr ? 'Région : ${r.region}' : 'Region: ${r.region}', style: const pw.TextStyle(fontSize: 9.5, color: PdfColors.grey800)),
                    if (r.desc(_isFr).isNotEmpty) ...[
                      pw.SizedBox(height: 3),
                      pw.Text(
                        r.desc(_isFr),
                        style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey900),
                      ),
                    ],
                  ],
                ),
              );
            }),
          ],
        ),
      );

      final bytes = await pdf.save();
      final slug = stripDiacritics(title).replaceAll(_nonAlnumRegExp, '_');
      final cleanSlug = slug.replaceAll(RegExp(r'_+'), '_').replaceAll(RegExp(r'^_|_$'), '');
      final filename = 'indexocial_${cleanSlug.isEmpty ? 'favoris' : cleanSlug}.pdf';

      if (saveToPhoneOnly) {
        await _savePdfFileToPhoneDevice(bytes, filename);
      } else if (shareDirectly) {
        await Printing.sharePdf(bytes: bytes, filename: filename);
      } else {
        if (!mounted) return;
        _showFavoritePdfPreview(title: title, bytes: bytes, filename: filename);
      }
    } catch (e) {
      _logDebug('PDF EXPORT ERROR: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: CivicPalette.vermilion,
          content: Text(_isFr ? 'Erreur lors de la création du PDF : $e' : 'PDF creation error: $e'),
        ),
      );
    }
  }

  void _exportFavoriteGroup({FavoriteGroup? group}) {
    final List<SocialResource> itemsToExport;
    final String groupTitle;

    if (group != null) {
      groupTitle = group.name;
      itemsToExport = _resources.where((r) => group.resourceIds.contains(r.id)).toList();
    } else {
      groupTitle = _isFr ? 'Tous mes favoris' : 'All My Favorites';
      itemsToExport = _resources.where((r) => _savedIds.contains(r.id)).toList();
    }

    if (itemsToExport.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: CivicPalette.vermilion,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          content: Text(
            _isFr ? 'Aucune ressource à exporter dans ce groupe.' : 'No resources to export in this group.',
            style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.white),
          ),
        ),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _cardBg,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.ios_share_rounded, color: _accentText, size: 22),
                      const SizedBox(width: 8),
                      Text(
                        _isFr ? 'Exporter / Partager' : 'Export / Share',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          color: _textPrimary,
                          fontFamily: 'sans-serif-condensed',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${groupTitle.toUpperCase()} (${itemsToExport.length} contacts)',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: _accentText),
                  ),
                  const SizedBox(height: 12),
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: CivicPalette.vermilion.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.picture_as_pdf_rounded, color: CivicPalette.vermilion, size: 20),
                    ),
                    title: Text(
                      _isFr ? 'APERÇU & EXPORT PDF (Visualiser / Imprimer)' : 'PREVIEW & EXPORT PDF (View / Print)',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: _textPrimary, fontFamily: 'sans-serif-condensed'),
                    ),
                    subtitle: Text(
                      _isFr ? 'Voir le document PDF dans l’application avant d’imprimer ou partager' : 'Preview PDF document in-app before printing or sharing',
                      style: TextStyle(fontSize: 11, color: _textMuted),
                    ),
                    onTap: () {
                      Navigator.pop(context);
                      _exportFavoriteGroupPdf(title: groupTitle, resources: itemsToExport, shareDirectly: false);
                    },
                  ),
                  const SizedBox(height: 4),
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: _accentText.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(Icons.download_rounded, color: _accentText, size: 20),
                    ),
                    title: Text(
                      _isFr ? 'ENREGISTRER SUR L’APPAREIL (Téléchargements)' : 'SAVE TO DEVICE (Downloads)',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: _textPrimary, fontFamily: 'sans-serif-condensed'),
                    ),
                    subtitle: Text(
                      _isFr ? 'Télécharger le fichier PDF directement dans la mémoire du téléphone' : 'Download PDF file directly to device storage',
                      style: TextStyle(fontSize: 11, color: _textMuted),
                    ),
                    onTap: () {
                      Navigator.pop(context);
                      _exportFavoriteGroupPdf(title: groupTitle, resources: itemsToExport, saveToPhoneOnly: true);
                    },
                  ),
                  const SizedBox(height: 4),
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: _accentText.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(Icons.share_rounded, color: _accentText, size: 20),
                    ),
                    title: Text(
                      _isFr ? 'PARTAGE DIRECT PDF (Sans aperçu)' : 'DIRECT PDF SHARE (No preview)',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: _textPrimary, fontFamily: 'sans-serif-condensed'),
                    ),
                    subtitle: Text(
                      _isFr ? 'Envoyer directement le fichier PDF vers une autre application' : 'Send PDF file directly to another application',
                      style: TextStyle(fontSize: 11, color: _textMuted),
                    ),
                    onTap: () {
                      Navigator.pop(context);
                      _exportFavoriteGroupPdf(title: groupTitle, resources: itemsToExport, shareDirectly: true);
                    },
                  ),
                  const SizedBox(height: 4),
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: _accentText.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(Icons.description_rounded, color: _accentText, size: 20),
                    ),
                    title: Text(
                      _isFr ? 'TEXTE BRUT (SMS / WhatsApp / Courriel)' : 'PLAIN TEXT (SMS / WhatsApp / Email)',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: _textPrimary, fontFamily: 'sans-serif-condensed'),
                    ),
                    subtitle: Text(
                      _isFr ? 'Partager la liste sous forme de message texte' : 'Share contact list as formatted text message',
                      style: TextStyle(fontSize: 11, color: _textMuted),
                    ),
                    onTap: () {
                      Navigator.pop(context);
                      final buffer = StringBuffer();
                      buffer.writeln('📋 INDEXOCIAL QC - ${groupTitle.toUpperCase()}');
                      buffer.writeln('Nombre de contacts : ${itemsToExport.length}');
                      buffer.writeln('----------------------------------------');

                      for (int i = 0; i < itemsToExport.length; i++) {
                        final r = itemsToExport[i];
                        buffer.writeln('${i + 1}. ${r.name(_isFr)}');
                        if (r.phone.isNotEmpty) buffer.writeln('   📞 Tél : ${r.phone}');
                        if (r.website.isNotEmpty) buffer.writeln('   🌐 Web : ${r.website}');
                        if (r.region.isNotEmpty) buffer.writeln('   📍 Région : ${r.region}');
                        buffer.writeln('');
                      }

                      buffer.writeln('----------------------------------------');
                      buffer.writeln('Partagé via INDEXOCIAL QC - Répertoire civique du Québec');

                      SharePlus.instance.share(ShareParams(text: buffer.toString(), subject: 'INDEXOCIAL QC - $groupTitle'));
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _openCreateGroupDialog() {
    showDialog<String>(
      context: context,
      builder: (_) => _CreateGroupDialog(
        isFr: _isFr,
        cardBg: _cardBg,
        textPrimary: _textPrimary,
        textMuted: _textMuted,
        accentText: _accentText,
        onAccent: _onAccent,
      ),
    ).then((groupName) {
      if (groupName != null && groupName.isNotEmpty) {
        _createFavoriteGroup(groupName);
      }
    });
  }

  void _openAssignGroupSheet(SocialResource resource) {
    showModalBottomSheet(
      context: context,
      backgroundColor: _cardBg,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.folder_special_rounded, color: _accentText, size: 22),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _isFr ? 'Classer dans un groupe de favoris' : 'Assign to favorite group',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            color: _textPrimary,
                            fontFamily: 'sans-serif-condensed',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    resource.name(_isFr),
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: _accentText),
                  ),
                  const SizedBox(height: 14),
                  if (_favoriteGroups.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        _isFr
                            ? 'Aucun groupe créé pour le moment. Créez votre premier groupe ci-dessous.'
                            : 'No groups created yet. Create your first group below.',
                        style: TextStyle(fontSize: 12.5, color: _textMuted),
                      ),
                    )
                  else
                    ..._favoriteGroups.map((grp) {
                      final isMember = grp.resourceIds.contains(resource.id);
                      return CheckboxListTile(
                        activeColor: _accentText,
                        checkColor: _onAccent,
                        title: Text(
                          grp.name,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: _textPrimary,
                          ),
                        ),
                        value: isMember,
                        onChanged: (val) {
                          _toggleResourceInFavoriteGroup(grp.id, resource.id);
                          setSheetState(() {});
                        },
                      );
                    }),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _bg,
                      foregroundColor: _textPrimary,
                      minimumSize: const Size(double.infinity, 44),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(color: _cardBorder, width: _cardBorderWidth),
                      ),
                    ),
                    onPressed: () {
                      Navigator.pop(context);
                      _openCreateGroupDialog();
                    },
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: Text(
                      _isFr ? '+ Créer un nouveau groupe' : '+ Create new group',
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
  }

  void _confirmDeleteFavoriteGroup(FavoriteGroup group) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(_isFr ? 'Supprimer le dossier ?' : 'Delete folder?', style: TextStyle(color: _textPrimary, fontWeight: FontWeight.w900)),
        content: Text(
          _isFr
              ? 'Voulez-vous vraiment supprimer le dossier "${group.name}" ? Vos contacts favoris ne seront pas supprimés.'
              : 'Are you sure you want to delete folder "${group.name}"? Saved contacts will not be deleted.',
          style: TextStyle(color: _textPrimary, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(_isFr ? 'Annuler' : 'Cancel', style: TextStyle(color: _textMuted, fontWeight: FontWeight.w800)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: CivicPalette.vermilion, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
            onPressed: () {
              Navigator.pop(context);
              _deleteFavoriteGroup(group.id);
            },
            child: Text(_isFr ? 'Supprimer' : 'Delete', style: const TextStyle(fontWeight: FontWeight.w900)),
          ),
        ],
      ),
    );
  }

  Widget _buildSavedGroupControlSection() {
    final currentGroup = _favoriteGroups.firstWhere(
      (g) => g.id == _selectedFavoriteGroupId,
      orElse: () => FavoriteGroup(id: 'ALL', name: _isFr ? 'Tous les favoris' : 'All Favorites', resourceIds: []),
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _cardBorder, width: _cardBorderWidth),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Icon(Icons.folder_special_rounded, color: _accentText, size: 18),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _isFr ? 'DOSSIERS FAVORIS' : 'FAVORITE FOLDERS',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          color: _textPrimary,
                          fontFamily: 'sans-serif-condensed',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _accentText,
                  foregroundColor: _onAccent,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: const Size(0, 30),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () => _exportFavoriteGroup(
                  group: _selectedFavoriteGroupId == 'ALL' ? null : currentGroup,
                ),
                icon: const Icon(Icons.share_rounded, size: 14),
                label: Text(
                  _isFr ? 'EXPORTER' : 'EXPORT',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    fontFamily: 'sans-serif-condensed',
                  ),
                ),
              ),
              if (_selectedFavoriteGroupId != 'ALL') ...[
                const SizedBox(width: 2),
                IconButton(
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                  icon: const Icon(Icons.delete_outline_rounded, color: CivicPalette.vermilion, size: 20),
                  onPressed: () => _confirmDeleteFavoriteGroup(currentGroup),
                  tooltip: _isFr ? 'Supprimer ce groupe' : 'Delete this group',
                ),
              ],
              const SizedBox(width: 2),
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                icon: Icon(Icons.add_location_alt_rounded, color: _accentText, size: 20),
                onPressed: _openAddResourceSheet,
                tooltip: _isFr ? 'Ajouter une ressource locale' : 'Add local resource',
              ),
              const SizedBox(width: 2),
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                icon: Icon(Icons.create_new_folder_rounded, color: _accentText, size: 20),
                onPressed: _openCreateGroupDialog,
                tooltip: _isFr ? 'Créer un groupe' : 'Create group',
              ),
            ],
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                FilterChip(
                  selected: _selectedFavoriteGroupId == 'ALL',
                  backgroundColor: _bg,
                  selectedColor: _accentText,
                  labelStyle: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 11.5,
                    color: _selectedFavoriteGroupId == 'ALL' ? _onAccent : _textPrimary,
                  ),
                  label: Text(_isFr ? 'TOUS (${_savedIds.length})' : 'ALL (${_savedIds.length})'),
                  onSelected: (_) => setState(() {
                    _selectedFavoriteGroupId = 'ALL';
                    _savedFiltersDirty = true;
                  }),
                ),
                ..._favoriteGroups.map((grp) {
                  final isSelected = _selectedFavoriteGroupId == grp.id;
                  final count = grp.resourceIds.where((id) => _savedIds.contains(id)).length;

                  return Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: FilterChip(
                      selected: isSelected,
                      backgroundColor: _bg,
                      selectedColor: _accentText,
                      avatar: isSelected
                          ? null
                          : Icon(Icons.folder_rounded, size: 16, color: _accentText),
                      labelStyle: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 11.5,
                        color: isSelected ? _onAccent : _textPrimary,
                      ),
                      label: Text('${grp.name.toUpperCase()} ($count)'),
                      onSelected: (_) => setState(() {
                        _selectedFavoriteGroupId = grp.id;
                        _savedFiltersDirty = true;
                      }),
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _loadPalettePref() async {
    final prefs = await SharedPreferences.getInstance();
    final savedId = prefs.getString('indexocial_active_palette');
    final unlocked = prefs.getBool('indexocial_secret_palettes_unlocked') ?? false;

    if (mounted) {
      setState(() {
        if (savedId != null && savedId.isNotEmpty) {
          _selectedPaletteId = savedId;
        }
        _secretPalettesUnlocked = unlocked || (_selectedPaletteId != 'ORIGINAL');
      });
    }
  }

  Future<void> _savePalettePref(String paletteId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('indexocial_active_palette', paletteId);
  }

  void _onLogoTapped() {
    _logoTapTimer?.cancel();
    setState(() {
      _logoTapCount++;
    });

    if (_logoTapCount >= 10) {
      _logoTapCount = 0;
      HapticFeedback.heavyImpact();
      setState(() {
        _secretPalettesUnlocked = true;
      });
      SharedPreferences.getInstance().then((prefs) {
        prefs.setBool('indexocial_secret_palettes_unlocked', true);
      });
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 3),
            backgroundColor: _accentText,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            content: Text(
              _isFr
                  ? '🔓 Menu secret des palettes déverrouillé ! Raccourci disponible dans ...Plus'
                  : '🔓 Secret palette menu unlocked! Shortcut available in ...More',
              style: TextStyle(fontWeight: FontWeight.w900, color: _onAccent),
            ),
          ),
        );
      _openSecretPaletteSheet();
    } else {
      _logoTapTimer = Timer(const Duration(seconds: 3), () {
        if (mounted) setState(() => _logoTapCount = 0);
      });

      if (_logoTapCount >= 5) {
        final remaining = 10 - _logoTapCount;
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            SnackBar(
              duration: const Duration(milliseconds: 900),
              backgroundColor: _accentText,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              content: Text(
                _isFr
                    ? '🎯 Encore $remaining clic${remaining > 1 ? "s" : ""} pour le menu secret !'
                    : '🎯 $remaining more tap${remaining > 1 ? "s" : ""} for secret menu!',
                style: TextStyle(fontWeight: FontWeight.w900, color: _onAccent),
              ),
            ),
          );
      }
    }
  }

  void _openSecretPaletteSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: _cardBg,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.only(left: 20, right: 20, top: 20, bottom: 28),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.style_rounded, color: _accentText, size: 24),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _isFr ? '⚜️ MENU SECRET : PALETTES DE COULEURS' : '⚜️ SECRET MENU: COLOR PALETTES',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                color: _textPrimary,
                                fontFamily: 'sans-serif-condensed',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _isFr
                            ? 'Félicitations ! Vous avez déverrouillé l’Easter Egg des thèmes.'
                            : 'Congratulations! You unlocked the secret theme Easter Egg.',
                        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: _accentText),
                      ),
                      const SizedBox(height: 18),
                      ...kColorPalettes.map((palette) {
                        final isSelected = _selectedPaletteId == palette.id;

                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          decoration: BoxDecoration(
                            color: _bg,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: isSelected ? palette.primaryAccent : _cardBorder,
                              width: isSelected ? 2.4 : _cardBorderWidth,
                            ),
                          ),
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                            leading: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: palette.primaryAccent.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(palette.icon, color: palette.primaryAccent, size: 22),
                            ),
                            title: Text(
                              palette.nameFr,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w900,
                                color: _textPrimary,
                                fontFamily: 'sans-serif-condensed',
                              ),
                            ),
                            trailing: Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: palette.primaryAccent,
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white, width: 2),
                              ),
                              child: isSelected
                                  ? const Icon(Icons.check_rounded, size: 14, color: Colors.black)
                                  : null,
                            ),
                            onTap: () {
                              setState(() {
                                _selectedPaletteId = palette.id;
                              });
                              setSheetState(() {});
                              _savePalettePref(palette.id);

                              ScaffoldMessenger.of(context)
                                ..clearSnackBars()
                                ..showSnackBar(
                                  SnackBar(
                                    backgroundColor: palette.primaryAccent,
                                    behavior: SnackBarBehavior.floating,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                    content: Text(
                                      _isFr ? '🎨 Palette changée : ${palette.nameFr}' : '🎨 Palette changed: ${palette.nameEn}',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w900,
                                        color: CivicPalette.onAccentColor(palette.primaryAccent),
                                      ),
                                    ),
                                  ),
                                );
                            },
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _quickHideEmergency() => _launchUri(_hideRedirectUrl);

  static const List<String> kRegionJsonFiles = [
    '01_bas_saint_laurent.json',
    '02_saguenaylac_saint_jean.json',
    '03_capitale_nationale.json',
    '04_mauricie_et_centre_du_quebec.json',
    '05_estrie.json',
    '06_montreal.json',
    '07_outaouais.json',
    '08_abitibi_temiscamingue.json',
    '09_cote_nord.json',
    '10_nord_du_quebec.json',
    '11_gaspesieiles_de_la_madeleine.json',
    '12_chaudiere_appalaches.json',
    '13_laval.json',
    '14_lanaudiere.json',
    '15_laurentides.json',
    '16_monteregie_incl_suroit.json',
    'provincial_tout_le_quebec.json',
  ];

  static const String _addedResourcesAssetFile = 'added_resources.json';

  Future<List<SocialResource>> _loadAllRegionAssets() async {
    final parsedAll = <SocialResource>[];
    const batchSize = 4;
    for (int i = 0; i < kRegionJsonFiles.length; i += batchSize) {
      final end = (i + batchSize < kRegionJsonFiles.length) ? i + batchSize : kRegionJsonFiles.length;
      final batch = kRegionJsonFiles.sublist(i, end);
      final rawBatch = await Future.wait(
        batch.map((fileName) async {
          try {
            return await rootBundle.loadString('assets/$fileName');
          } catch (e) {
            _logDebug('Region asset load notice ($fileName): $e');
            return '';
          }
        }),
      );
      final batchResources = await computeParseMultipleSocialResources(rawBatch);
      parsedAll.addAll(batchResources);
    }
    return parsedAll;
  }

  Future<Map<String, String>> _loadStoredManifestHashes(SharedPreferences prefs) async {
    final rawStored = prefs.getString(_prefDataManifestHashes);
    if (rawStored != null && rawStored.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawStored);
        if (decoded is Map) {
          return decoded.map((k, v) => MapEntry(k.toString(), v.toString()));
        }
      } catch (e) {
        _logDebug('STORED MANIFEST PARSE NOTICE: $e');
      }
    }
    try {
      final bundled = await rootBundle.loadString('assets/data_manifest.json');
      final hashes = parseDataManifestHashes(bundled);
      if (hashes.isNotEmpty) {
        await prefs.setString(_prefDataManifestHashes, jsonEncode(hashes));
      }
      return hashes;
    } catch (e) {
      _logDebug('BUNDLED MANIFEST NOTICE: $e');
      return {};
    }
  }

  Future<void> _loadCachedAndRemoteData({bool forceRemote = false}) async {
    if (_isSyncingResources) return;
    _isSyncingResources = true;
    try {
      final prefs = await SharedPreferences.getInstance();

      await _loadFavoriteGroups();
      await _loadPalettePref();

      final accepted = prefs.getBool('indexocial_disclaimer_accepted') ?? false;
      final seenTour = prefs.getBool('indexocial_tour_seen') ?? false;
      final savedList = prefs.getStringList('indexocial_saved_ids');
      final notesJsonStr = prefs.getString('indexocial_personal_notes');
      final vaultMetaStr = prefs.getString(_prefNoteVaultMeta);
      final vaultFails = prefs.getInt(_prefNotePinFails) ?? 0;
      final vaultLockUntil = prefs.getInt(_prefNotePinLockUntilMs) ?? 0;
      final cachedJsonStr = await _readTempCacheFile('indexocial_cached_resources');
      final customJsonStr = prefs.getString('indexocial_custom_resources');
      final cachedPrivacy = prefs.getString('indexocial_cached_privacy_policy') ?? '';

      Map<String, dynamic>? parsedVaultMeta;
      if (vaultMetaStr != null && vaultMetaStr.isNotEmpty) {
        try {
          final decodedMeta = jsonDecode(vaultMetaStr);
          if (decodedMeta is Map) {
            parsedVaultMeta = Map<String, dynamic>.from(decodedMeta);
          }
        } catch (e) {
          _logDebug('VAULT META PARSE NOTICE: $e');
        }
      }

      if (mounted) {
        setState(() {
          _hasAcceptedDisclaimer = accepted;
          _hasSeenTour = seenTour;
          _cachedPrivacyPolicyText = cachedPrivacy;
          _noteVaultMeta = parsedVaultMeta;
          _notePinFailedAttempts = vaultFails;
          _notePinLockUntilEpochMs = vaultLockUntil;

          if (savedList != null) {
            _savedIds
              ..clear()
              ..addAll(savedList);
            _savedFiltersDirty = true;
          }

          if (notesJsonStr != null) {
            try {
              final decodedNotes = jsonDecode(notesJsonStr);
              if (decodedNotes is List) {
                _notes = decodedNotes
                    .whereType<Map>()
                    .map((item) => PersonalNote.fromJson(Map<String, dynamic>.from(item)))
                    .toList();
              }
            } catch (e) {
              _logDebug('NOTES PARSE NOTICE: $e');
            }
          }
        });
      }

      // Prefer existing local cache on cold start to avoid double-parsing 17 bundled JSON files.
      List<SocialResource> baseResources = [];
      if (cachedJsonStr != null && cachedJsonStr.trim().isNotEmpty) {
        try {
          baseResources = await computeParseSocialResources(cachedJsonStr);
          _logDebug('Loaded ${baseResources.length} resources from local cache');
        } catch (e) {
          _logDebug('Cache load error: $e');
        }
      }

      if (baseResources.isEmpty) {
        baseResources = await _loadAllRegionAssets();
        if (baseResources.isNotEmpty) {
          _logDebug('Loaded ${baseResources.length} resources from bundled regional assets');
        }
      }

      List<SocialResource> customResources = [];
      if (customJsonStr != null && customJsonStr.isNotEmpty) {
        try {
          final decodedCustom = jsonDecode(customJsonStr);
          if (decodedCustom is List) {
            customResources = decodedCustom
                .whereType<Map>()
                .map((item) => SocialResource.fromJson(Map<String, dynamic>.from(item)))
                .toList();
          }
        } catch (e) {
          _logDebug('CUSTOM RESOURCES PARSE NOTICE: $e');
        }
      }

      // Load secondary added resources file once (assets/added_resources.json)
      List<SocialResource> addedList = [];
      try {
        final addedJson = await rootBundle.loadString('assets/$_addedResourcesAssetFile');
        if (addedJson.trim().isNotEmpty) {
          addedList = await computeParseSocialResources(addedJson);
          if (addedList.isNotEmpty) {
            _addedAssetIds
              ..clear()
              ..addAll(addedList.map((r) => r.id));
            _logDebug('Loaded ${addedList.length} added resources from assets/$_addedResourcesAssetFile');
          }
        }
      } catch (e) {
        _logDebug('Notice: assets/$_addedResourcesAssetFile not loaded: $e');
      }

      final mergedLocal = mergeDeduplicatedResources(
        customResources: customResources,
        priorityResources: addedList,
        baseResources: baseResources,
      );

      if (mounted && mergedLocal.isNotEmpty) {
        setState(() {
          _resources = mergedLocal;
          _markResourcesChanged();
        });
        _logDebug('Set state with ${_resources.length} resources from regional assets');
      }

      // Let initial UI frames settle smoothly before kicking off background network sync
      if (!forceRemote) {
        await Future.delayed(const Duration(seconds: 2));
        if (!mounted) return;
      }

      try {
        if (!_lowDataMode || forceRemote) {
          final remoteFiles = [...kRegionJsonFiles, _addedResourcesAssetFile];
          final storedHashes = await _loadStoredManifestHashes(prefs);
          Map<String, String> remoteHashes = {};

          // Smart Delta Sync (Cloudflare R2 primary -> GitHub Raw fallback)
          final manifestBytes = await _fetchBytesWithR2Fallback(
            'assets/data_manifest.json',
            timeout: const Duration(milliseconds: _remoteAssetTimeoutMs),
            bustCache: true,
          );
          if (manifestBytes != null) {
            remoteHashes = parseDataManifestHashes(
              const Utf8Decoder(allowMalformed: true).convert(manifestBytes),
            );
          }

          List<String> filesToFetch;
          bool isDeltaOnly = false;
          if (remoteHashes.isNotEmpty && !forceRemote && storedHashes.isNotEmpty) {
            filesToFetch = remoteFiles.where((f) {
              final remoteHash = remoteHashes[f];
              if (remoteHash == null || remoteHash.isEmpty) return false;
              return storedHashes[f] != remoteHash;
            }).toList();
            isDeltaOnly = true;
          } else {
            filesToFetch = remoteFiles;
          }

          if (filesToFetch.isEmpty) {
            _logDebug('Delta sync: all regional datasets up to date (0 downloads needed)');
          } else {
            final List<String> fetchedJsonStrings = [];
            final successfullyFetchedFiles = <String>{};
            const batchSize = 4;

            for (int i = 0; i < filesToFetch.length; i += batchSize) {
              final end = (i + batchSize < filesToFetch.length) ? i + batchSize : filesToFetch.length;
              final batch = filesToFetch.sublist(i, end);

              final batchResults = await Future.wait(
                batch.map((fileName) async {
                  final bytes = await _fetchBytesWithR2Fallback(
                    'assets/$fileName',
                    timeout: const Duration(milliseconds: _remoteAssetTimeoutMs),
                    bustCache: true,
                  );
                  if (bytes != null && bytes.isNotEmpty) {
                    return (fileName: fileName, body: const Utf8Decoder(allowMalformed: true).convert(bytes));
                  }
                  return (fileName: fileName, body: '');
                }),
              );

              for (final res in batchResults) {
                if (res.body.isNotEmpty) {
                  fetchedJsonStrings.add(res.body);
                  successfullyFetchedFiles.add(res.fileName);
                }
              }
            }

            final netResources = fetchedJsonStrings.isEmpty
                ? <SocialResource>[]
                : await computeParseMultipleSocialResources(fetchedJsonStrings);

            if (netResources.isNotEmpty) {
              final customOnly = _resources.where((r) => r.isCustom).toList();
              final mergedRemote = isDeltaOnly
                  ? mergeDeduplicatedResources(
                      customResources: customOnly,
                      priorityResources: netResources,
                      baseResources: _resources.where((r) => !r.isCustom).toList(),
                    )
                  : mergeDeduplicatedResources(
                      customResources: customOnly,
                      baseResources: netResources,
                    );
              if (mounted) {
                setState(() {
                  _resources = mergedRemote;
                  _markResourcesChanged();
                });
                _logDebug(
                  'Synced ${netResources.length} remote resources (${successfullyFetchedFiles.length} file(s), delta=$isDeltaOnly)',
                );
              }
              if (remoteHashes.isNotEmpty && successfullyFetchedFiles.isNotEmpty) {
                final updatedHashes = Map<String, String>.from(storedHashes);
                for (final f in successfullyFetchedFiles) {
                  final h = remoteHashes[f];
                  if (h != null) updatedHashes[f] = h;
                }
                await prefs.setString(_prefDataManifestHashes, jsonEncode(updatedHashes));
              }
              // Encode & write large cache file completely off the main isolate (native only;
              // Web localStorage has a 5MB quota and bundled assets already serve offline).
              if (!kIsWeb) {
                final remoteOnly = mergedRemote.where((r) => !r.isCustom).map((r) => r.toJson()).toList();
                await _encodeAndWriteTempCacheFile('indexocial_cached_resources', remoteOnly);
              }
            }
          }
        }
      } catch (e) {
        _logDebug('FETCH REMOTE REGIONAL ERROR: $e');
      }

      Future.delayed(const Duration(milliseconds: 600), () {
        if (mounted) unawaited(_loadCachedAndRemoteRssFeeds());
      });
    } finally {
      _isSyncingResources = false;
    }
  }

  final String _selectedJsonBranch = 'main';
  static final String? _fontRoboto = kIsWeb ? null : 'Roboto';
  static final String? _fontCondensed = kIsWeb ? null : 'sans-serif-condensed';

  static String _sanitizeCacheFileName(String key) => key
      .replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_')
      .replaceAll(RegExp(r'\.{2,}'), '_');

  static bool _isLargeWebCacheKey(String key) =>
      key == 'indexocial_cached_resources' || key == 'indexocial_cached_raw_rss_xml.json';

  Future<void> _encodeAndWriteTempCacheFile(String key, List<Map<String, dynamic>> payload) async {
    if (kIsWeb) return;
    try {
      final dir = await getTemporaryDirectory();
      final filePath = '${dir.path}/${_sanitizeCacheFileName(key)}';
      await Isolate.run(() {
        File(filePath).writeAsStringSync(jsonEncode(payload));
      });
    } catch (e) {
      _logDebug('ENCODE TEMP FILE CACHE NOTICE ($key): $e');
    }
  }

  Future<void> _writeTempCacheFile(String key, String content) async {
    if (kIsWeb && _isLargeWebCacheKey(key)) return;
    if (!kIsWeb) {
      try {
        final dir = await getTemporaryDirectory();
        final file = File('${dir.path}/${_sanitizeCacheFileName(key)}');
        await file.writeAsString(content, flush: true);
        return;
      } catch (e) {
        _logDebug('WRITE TEMP FILE CACHE NOTICE ($key): $e');
      }
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, content);
    } catch (e) {
      _logDebug('WRITE CACHE PREF ERROR ($key): $e');
    }
  }

  Future<String?> _readTempCacheFile(String key) async {
    if (kIsWeb && _isLargeWebCacheKey(key)) return null;
    if (!kIsWeb) {
      try {
        final dir = await getTemporaryDirectory();
        final file = File('${dir.path}/${_sanitizeCacheFileName(key)}');
        if (await file.exists()) {
          return await file.readAsString();
        }
      } catch (e) {
        _logDebug('READ TEMP FILE CACHE NOTICE ($key): $e');
      }
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(key);
    } catch (e) {
      _logDebug('READ CACHE PREF ERROR ($key): $e');
    }
    return null;
  }

  Future<void> _loadCachedAndRemoteRssFeeds() async {
    final cachedXmlMapStr = await _readTempCacheFile('indexocial_cached_raw_rss_xml.json');
    final cachedTs = await _readTempCacheFile('indexocial_last_rss_ts.txt');

    if (cachedXmlMapStr != null && cachedXmlMapStr.isNotEmpty) {
      try {
        final decoded = jsonDecode(cachedXmlMapStr);
        if (decoded is Map) {
          final cachedArticles = <RssArticle>[];
          decoded.forEach((feedUrl, entry) {
            if (entry is Map) {
              final sourceName = (entry['source'] ?? '').toString();
              final rawXml = (entry['xml'] ?? '').toString();
              if (rawXml.isNotEmpty) {
                cachedArticles.addAll(_parseRssXml(rawXml, sourceName).take(3));
              }
            } else if (entry is String && entry.isNotEmpty) {
              cachedArticles.addAll(_parseRssXml(entry, 'GENERAL').take(3));
            }
          });

          cachedArticles.sort((a, b) {
            final dtA = a.dateTime ?? DateTime.fromMillisecondsSinceEpoch(0);
            final dtB = b.dateTime ?? DateTime.fromMillisecondsSinceEpoch(0);
            return dtB.compareTo(dtA);
          });

          if (mounted && cachedArticles.isNotEmpty) {
            setState(() {
              _rssArticles = cachedArticles;
              _lastRssTimestamp = cachedTs;
            });
          }
        }
      } catch (e) {
        _logDebug('CACHE TEMP XML RSS ERROR: $e');
      }
    }

    await _fetchAndCacheRssFeeds();
  }

  Future<List<RssSource>> _getOrFetchRssSources({bool force = false}) async {
    if (!_lowDataMode || force) {
      try {
        final bytes = await _fetchBytesWithR2Fallback(
          'assets/Rssfeed.json',
          timeout: const Duration(milliseconds: _rssSourceTimeoutMs),
          bustCache: true,
        );

        if (bytes != null && bytes.isNotEmpty) {
          final body = utf8.decode(bytes, allowMalformed: true);
          final sources = parseRssSourcesJson(body);
          if (sources.isNotEmpty) {
            await _writeTempCacheFile('indexocial_cached_rss_sources_json.json', body);
            if (mounted) {
              setState(() => _rssSources = sources);
            }
            return sources;
          }
        }
      } catch (e) {
        _logDebug('FETCH RSSFEED.JSON ERROR: $e');
      }
    }

    if (_rssSources.isNotEmpty) return _rssSources;

    final cachedJson = await _readTempCacheFile('indexocial_cached_rss_sources_json.json');
    if (cachedJson != null && cachedJson.isNotEmpty) {
      final sources = parseRssSourcesJson(cachedJson);
      if (sources.isNotEmpty) {
        if (mounted) {
          setState(() => _rssSources = sources);
        }
        return sources;
      }
    }

    try {
      final assetJson = await rootBundle.loadString('assets/Rssfeed.json');
      final sources = parseRssSourcesJson(assetJson);
      if (sources.isNotEmpty) {
        if (mounted) {
          setState(() => _rssSources = sources);
        }
        return sources;
      }
    } catch (e) {
      _logDebug('LOCAL RSSFEED.JSON LOAD NOTICE: $e');
    }

    return _rssSources;
  }

  Future<void> _fetchAndCacheRssFeeds({bool showFeedback = false}) async {
    if (_isLoadingRss) return;
    if (_lowDataMode && !showFeedback) return;

    if (mounted) {
      setState(() => _isLoadingRss = true);
    } else {
      _isLoadingRss = true;
    }

    try {
      final sources = await _getOrFetchRssSources(force: showFeedback);
      final allFetchedArticles = <RssArticle>[];
      final feedCacheMap = <String, Map<String, dynamic>>{};

      const batchSize = 4;
      for (int i = 0; i < sources.length; i += batchSize) {
        final end = (i + batchSize < sources.length) ? i + batchSize : sources.length;
        final batch = sources.sublist(i, end);

        final batchResults = await Future.wait(
          batch.map((feed) async {
            final feedUrl = feed.url(_isFr);
            final sourceKey = feed.source.isNotEmpty ? feed.source : feed.name(_isFr);
            if (feedUrl.isEmpty) return null;

            try {
              final ts = DateTime.now().millisecondsSinceEpoch;
              final feedUri = feedUrl.contains('?') ? '$feedUrl&t=$ts' : '$feedUrl?t=$ts';

              final Uri requestUri = kIsWeb
                  ? Uri.base.resolve('/api/rss?url=${Uri.encodeComponent(feedUri)}')
                  : Uri.parse(feedUri);

              final resp = await _httpClient
                  .get(requestUri)
                  .timeout(const Duration(milliseconds: _rssFeedTimeoutMs));

              if (resp.statusCode == 200 && resp.bodyBytes.isNotEmpty) {
                final rawXml = utf8.decode(resp.bodyBytes, allowMalformed: true);
                final parsed = _parseRssXml(rawXml, sourceKey);
                return (feedUrl: feedUrl, sourceKey: sourceKey, rawXml: rawXml, articles: parsed.take(3).toList());
              }
            } catch (e) {
              _logDebug('RSS FETCH ERROR ($sourceKey): $e');
            }
            return null;
          }),
        );

        for (final res in batchResults) {
          if (res != null) {
            feedCacheMap[res.feedUrl] = {
              'source': res.sourceKey,
              'xml': res.rawXml,
            };
            allFetchedArticles.addAll(res.articles);
          }
        }
      }

      if (allFetchedArticles.isNotEmpty) {
        allFetchedArticles.sort((a, b) {
          final dtA = a.dateTime ?? DateTime.fromMillisecondsSinceEpoch(0);
          final dtB = b.dateTime ?? DateTime.fromMillisecondsSinceEpoch(0);
          return dtB.compareTo(dtA);
        });

        final nowStr = _formatTimestamp(DateTime.now());
        await _writeTempCacheFile('indexocial_cached_raw_rss_xml.json', jsonEncode(feedCacheMap));
        await _writeTempCacheFile('indexocial_last_rss_ts.txt', nowStr);

        if (mounted) {
          setState(() {
            _rssArticles = allFetchedArticles;
            _lastRssTimestamp = nowStr;
            _isLoadingRss = false;
          });

          if (showFeedback) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                backgroundColor: _accentText,
                behavior: SnackBarBehavior.floating,
                content: Text(
                  _isFr
                      ? 'Rssfeed.json & flux actualisés (${sources.length} sources, ${allFetchedArticles.length} articles) !'
                      : 'Rssfeed.json & RSS feeds refreshed (${sources.length} sources, ${allFetchedArticles.length} articles)!',
                  style: TextStyle(fontWeight: FontWeight.bold, color: _onAccent),
                ),
              ),
            );
          }
        }
      } else if (mounted) {
        setState(() => _isLoadingRss = false);
        if (showFeedback) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: _accentText,
              behavior: SnackBarBehavior.floating,
              content: Text(
                _isFr
                    ? 'Rssfeed.json synchronisé (${sources.length} sources).'
                    : 'Rssfeed.json synced (${sources.length} sources).',
                style: TextStyle(fontWeight: FontWeight.bold, color: _onAccent),
              ),
            ),
          );
        }
      }
    } finally {
      if (_isLoadingRss) {
        if (mounted) {
          setState(() => _isLoadingRss = false);
        } else {
          _isLoadingRss = false;
        }
      }
    }
  }

  List<RssArticle> _parseRssXml(String xmlStr, String defaultSource) =>
      parseRssXml(xmlStr, defaultSource);

  Future<void> _acceptDisclaimer() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('indexocial_disclaimer_accepted', true);
    if (!mounted) return;
    setState(() => _hasAcceptedDisclaimer = true);

    if (!_hasSeenTour) {
      _hasSeenTour = true;
      await prefs.setBool('indexocial_tour_seen', true);
      if (!mounted) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openAppTourSheet();
      });
    }
  }

  Future<void> _persistSavedIds() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('indexocial_saved_ids', _savedIds.toList());
  }

  Future<void> _persistCustomResources() async {
    final prefs = await SharedPreferences.getInstance();
    final customOnly = _resources.where((r) => r.isCustom).toList();
    await prefs.setString('indexocial_custom_resources', jsonEncode(customOnly.map((r) => r.toJson()).toList()));
  }

  Future<void> _persistNotes() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('indexocial_personal_notes', jsonEncode(_notes.map((n) => n.toJson()).toList()));
  }

  String _formatTimestamp(DateTime dt) {
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')} '
        '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  void _addPersonalNote() {
    final title = _noteTitleController.text.trim();
    final body = _noteBodyController.text.trim();
    if (title.isEmpty && body.isEmpty) return;

    final now = DateTime.now();
    setState(() {
      _notes.insert(
        0,
        PersonalNote(
          id: now.millisecondsSinceEpoch.toString(),
          title: title.isEmpty ? (_isFr ? 'NOTE SANS TITRE' : 'UNTITLED NOTE') : title.toUpperCase(),
          content: body,
          dateStr: _formatTimestamp(now),
        ),
      );
      _noteTitleController.clear();
      _noteBodyController.clear();
    });
    _persistNotes();
  }

  Future<void> _confirmDeletePersonalNote(PersonalNote note) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: _cardBorder, width: _cardBorderWidth),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: CivicPalette.vermilion.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.delete_forever_rounded, color: CivicPalette.vermilion, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _isFr ? 'SUPPRIMER LA NOTE' : 'DELETE NOTE',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: _textPrimary),
              ),
            ),
          ],
        ),
        content: Text(
          note.audioPath != null
              ? (_isFr
                  ? 'Voulez-vous vraiment supprimer définitivement « ${note.title} » ainsi que son mémo vocal local ?'
                  : 'Are you sure you want to permanently delete "${note.title}" and its local voice recording?')
              : (_isFr
                  ? 'Voulez-vous vraiment supprimer définitivement la note « ${note.title} » ?'
                  : 'Are you sure you want to permanently delete the note "${note.title}"?'),
          style: TextStyle(fontSize: 13, color: _textPrimary, fontFamily: 'Roboto', height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(_isFr ? 'ANNULER' : 'CANCEL', style: TextStyle(color: _textMuted, fontWeight: FontWeight.w800)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: CivicPalette.vermilion,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(_isFr ? 'SUPPRIMER' : 'DELETE', style: const TextStyle(fontWeight: FontWeight.w900)),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      _deletePersonalNote(note.id);
    }
  }

  void _deleteAudioFileWithCompanion(String audioPath) {
    if (kIsWeb || audioPath.isEmpty) return;
    final candidates = <String>{audioPath};
    if (audioPath.endsWith('.enc')) {
      candidates.add(audioPath.substring(0, audioPath.length - 4));
    } else {
      candidates.add('$audioPath.enc');
    }
    for (final path in candidates) {
      final f = File(path);
      unawaited(
        f.exists().then((exists) {
          if (exists) {
            return f.delete().then<void>((_) {});
          }
          return null;
        }).catchError((Object e) {
          _logDebug('DELETE AUDIO CLEANUP NOTICE ($path): $e');
        }),
      );
    }
  }

  void _deletePersonalNote(String id) {
    final removedNotes = _notes.where((n) => n.id == id).toList();
    setState(() => _notes.removeWhere((n) => n.id == id));
    unawaited(_persistNotes());

    for (final note in removedNotes) {
      final audioPath = note.audioPath;
      if (audioPath != null && audioPath.isNotEmpty) {
        if (_playingAudioPath == audioPath) {
          _playingAudioPath = null;
          unawaited(_audioPlayer.stop().then<void>((_) {}, onError: (_) {}));
        }
        _deleteAudioFileWithCompanion(audioPath);
      }
    }
  }

  void _copyAllNotes() {
    if (_notes.isEmpty) return;

    final plainNotes = _notes.where((n) => !n.isEncrypted).toList();
    final lockedCount = _notes.length - plainNotes.length;

    if (plainNotes.isEmpty) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            backgroundColor: CivicPalette.vermilion,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            duration: const Duration(seconds: 3),
            content: Text(
              _isFr
                  ? 'Toutes vos notes sont chiffrées. Déverrouillez-les d’abord pour les copier.'
                  : 'All your notes are encrypted. Decrypt them first to copy.',
              style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white),
            ),
          ),
        );
      return;
    }

    final buffer = StringBuffer();
    buffer.writeln(_isFr
        ? '=== MES NOTES PERSONNELLES // INDEXOCIAL ==='
        : '=== MY PERSONAL NOTES // INDEXOCIAL ===');
    buffer.writeln('${_isFr ? "Exporté le" : "Exported on"} : ${_formatTimestamp(DateTime.now())}');
    buffer.writeln('============================================\n');

    for (final note in plainNotes) {
      buffer.writeln('• ${note.title} (${note.dateStr})');
      if (note.content.isNotEmpty) {
        buffer.writeln(note.content);
      }
      if (note.audioPath != null) {
        buffer.writeln(_isFr
            ? '[Fichier audio enregistré localement sur l’appareil]'
            : '[Audio memo saved locally on device]');
      }
      buffer.writeln('\n--------------------------------------------\n');
    }

    Clipboard.setData(ClipboardData(text: buffer.toString().trim()));

    final skippedMsg = lockedCount > 0
        ? (_isFr ? ' ($lockedCount chiffrée(s) ignorée(s))' : ' ($lockedCount encrypted skipped)')
        : '';

    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          backgroundColor: _accentText,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          duration: const Duration(seconds: 3),
          content: Text(
            _isFr
                ? 'NOTES COPIÉES (${plainNotes.length})$skippedMsg !'
                : 'NOTES COPIED (${plainNotes.length})$skippedMsg!',
            style: TextStyle(
              fontWeight: FontWeight.w900,
              color: _onAccent,
            ),
          ),
        ),
      );
  }

  Future<void> _persistVaultMeta(Map<String, dynamic>? meta) async {
    final prefs = await SharedPreferences.getInstance();
    if (meta == null) {
      await prefs.remove(_prefNoteVaultMeta);
    } else {
      await prefs.setString(_prefNoteVaultMeta, jsonEncode(meta));
    }
  }

  Future<void> _recordPinFailure() async {
    _notePinFailedAttempts++;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    if (_notePinFailedAttempts >= 8) {
      _notePinLockUntilEpochMs = nowMs + 300000;
    } else if (_notePinFailedAttempts >= 5) {
      _notePinLockUntilEpochMs = nowMs + 30000;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefNotePinFails, _notePinFailedAttempts);
    await prefs.setInt(_prefNotePinLockUntilMs, _notePinLockUntilEpochMs);
  }

  Future<void> _resetPinFailures() async {
    _notePinFailedAttempts = 0;
    _notePinLockUntilEpochMs = 0;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefNotePinFails);
    await prefs.remove(_prefNotePinLockUntilMs);
  }

  Future<bool> _showPreEncryptHoldWarning({required bool isFirstTimeSetup}) async {
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PreEncryptHoldDialog(
        isFr: _isFr,
        isFirstTimeSetup: isFirstTimeSetup,
        bg: _bg,
        cardBg: _cardBg,
        cardBorder: _cardBorder,
        cardBorderWidth: _cardBorderWidth,
        textPrimary: _textPrimary,
        textMuted: _textMuted,
        accentText: _accentText,
        onAccent: _onAccent,
      ),
    );
    return confirmed == true;
  }

  Future<PinDialogResult?> _showPinDialog({
    required PinDialogMode mode,
    required String title,
    String? subtitle,
  }) {
    return showDialog<PinDialogResult>(
      context: context,
      barrierDismissible: false,
      builder: (_) => FourDigitPinDialog(
        mode: mode,
        title: title,
        subtitle: subtitle,
        isFr: _isFr,
        bg: _bg,
        cardBg: _cardBg,
        cardBorder: _cardBorder,
        cardBorderWidth: _cardBorderWidth,
        textPrimary: _textPrimary,
        textMuted: _textMuted,
        accentText: _accentText,
        onAccent: _onAccent,
        initialLockUntilEpochMs: _notePinLockUntilEpochMs,
        onVerifyPin: (pin) async {
          if (_noteVaultMeta == null) return null;
          final nowMs = DateTime.now().millisecondsSinceEpoch;
          if (nowMs < _notePinLockUntilEpochMs) return null;
          final dek = await NoteVaultCrypto.unwrapVaultKey(pin, _noteVaultMeta!);
          if (dek == null) {
            await _recordPinFailure();
            return null;
          }
          await _resetPinFailures();
          return dek;
        },
        getLockUntilEpochMs: () => _notePinLockUntilEpochMs,
        getFailedAttempts: () => _notePinFailedAttempts,
      ),
    );
  }

  Future<({PersonalNote note, String? oldAudioToDelete, String? writtenAudioPath})> _encryptSingleNote(
    PersonalNote note,
    Uint8List dek,
  ) async {
    if (note.isEncrypted) {
      return (note: note, oldAudioToDelete: null, writtenAudioPath: null);
    }

    String? updatedAudioPath = note.audioPath;
    String? oldAudioToDelete;
    String? writtenAudioPath;
    if (!kIsWeb && updatedAudioPath != null && updatedAudioPath.isNotEmpty) {
      if (_playingAudioPath == updatedAudioPath) {
        _playingAudioPath = null;
        await _audioPlayer.stop().then<void>((_) {}, onError: (_) {});
      }
      final plainFile = File(updatedAudioPath);
      if (await plainFile.exists()) {
        final plainBytes = await plainFile.readAsBytes();
        final encBytes = await NoteVaultCrypto.encryptBytes(plainBytes, dek);
        final encPath = updatedAudioPath.endsWith('.enc') ? updatedAudioPath : '$updatedAudioPath.enc';
        await File(encPath).writeAsBytes(encBytes, flush: true);
        if (encPath != updatedAudioPath) {
          oldAudioToDelete = updatedAudioPath;
          writtenAudioPath = encPath;
        }
        updatedAudioPath = encPath;
      }
    }

    final cipherText = await NoteVaultCrypto.encryptText(note.content, dek);
    return (
      note: PersonalNote(
        id: note.id,
        title: note.title,
        content: '',
        dateStr: note.dateStr,
        audioPath: updatedAudioPath,
        isEncrypted: true,
        encryptedContent: cipherText,
      ),
      oldAudioToDelete: oldAudioToDelete,
      writtenAudioPath: writtenAudioPath,
    );
  }

  Future<({PersonalNote note, String? oldAudioToDelete, String? writtenAudioPath})?> _decryptSingleNote(
    PersonalNote note,
    Uint8List dek,
  ) async {
    if (!note.isEncrypted) {
      return (note: note, oldAudioToDelete: null, writtenAudioPath: null);
    }

    final encContent = note.encryptedContent;
    final decryptedContent = (encContent == null || encContent.isEmpty)
        ? ''
        : await NoteVaultCrypto.decryptText(encContent, dek);
    if (decryptedContent == null) return null;

    String? updatedAudioPath = note.audioPath;
    String? oldAudioToDelete;
    String? writtenAudioPath;
    if (!kIsWeb && updatedAudioPath != null && updatedAudioPath.endsWith('.enc')) {
      final encFile = File(updatedAudioPath);
      final plainPath = updatedAudioPath.substring(0, updatedAudioPath.length - 4);
      if (await encFile.exists()) {
        final encBytes = await encFile.readAsBytes();
        final plainBytes = await NoteVaultCrypto.decryptBytes(encBytes, dek);
        if (plainBytes == null) return null;
        await File(plainPath).writeAsBytes(plainBytes, flush: true);
        oldAudioToDelete = updatedAudioPath;
        writtenAudioPath = plainPath;
      }
      updatedAudioPath = plainPath;
    }

    return (
      note: PersonalNote(
        id: note.id,
        title: note.title,
        content: decryptedContent,
        dateStr: note.dateStr,
        audioPath: updatedAudioPath,
        isEncrypted: false,
        encryptedContent: null,
      ),
      oldAudioToDelete: oldAudioToDelete,
      writtenAudioPath: writtenAudioPath,
    );
  }

  Future<void> _toggleNoteEncryption(PersonalNote note) async {
    if (_isVaultBusy) return;
    _isVaultBusy = true;
    Uint8List? dek;
    try {
      if (!note.isEncrypted) {
        final isFirstTime = !_hasNoteVaultPin;
        final acknowledged = await _showPreEncryptHoldWarning(isFirstTimeSetup: isFirstTime);
        if (!acknowledged || !mounted) return;

        if (isFirstTime) {
          final pinResult = await _showPinDialog(
            mode: PinDialogMode.create,
            title: _isFr ? 'CRÉER UN NIP À 4 CHIFFRES' : 'CREATE 4-DIGIT PIN',
            subtitle: _isFr
                ? 'Ce NIP unique protégera toutes les notes et mémos que vous choisissez de chiffrer.'
                : 'This single PIN protects all notes and voice memos you choose to encrypt.',
          );
          if (pinResult == null || pinResult.pin == null || !mounted) return;

          final meta = await NoteVaultCrypto.createVaultMeta(pinResult.pin!);
          dek = await NoteVaultCrypto.unwrapVaultKey(pinResult.pin!, meta);
          if (dek == null) return;

          await _persistVaultMeta(meta);
          await _resetPinFailures();
          if (mounted) {
            setState(() => _noteVaultMeta = meta);
          }
        } else {
          final pinResult = await _showPinDialog(
            mode: PinDialogMode.verify,
            title: _isFr ? 'ENTREZ VOTRE NIP' : 'ENTER YOUR PIN',
            subtitle: _isFr
                ? 'Confirmez votre NIP à 4 chiffres pour chiffrer cette note.'
                : 'Confirm your 4-digit PIN to encrypt this note.',
          );
          if (pinResult == null || !mounted) return;
          if (pinResult.forgotPin) {
            _isVaultBusy = false;
            await _confirmAndResetEncryptedVault();
            return;
          }
          dek = pinResult.dek;
          if (dek == null) return;
        }

        final encResult = await _encryptSingleNote(note, dek);
        if (!mounted) return;
        final idx = _notes.indexWhere((n) => n.id == note.id);
        if (idx != -1) {
          setState(() => _notes[idx] = encResult.note);
          await _persistNotes();
          // Delete source plaintext audio ONLY AFTER persisted metadata commits.
          if (encResult.oldAudioToDelete != null && !kIsWeb) {
            await File(encResult.oldAudioToDelete!).delete().then<void>((_) {}, onError: (Object e) {
              _logDebug('POST-ENCRYPT CLEANUP NOTICE: $e');
            });
          }
          if (!mounted) return;
          ScaffoldMessenger.of(context)
            ..clearSnackBars()
            ..showSnackBar(
              SnackBar(
                backgroundColor: _accentText,
                behavior: SnackBarBehavior.floating,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                content: Text(
                  _isFr ? '🔒 Note chiffrée localement.' : '🔒 Note encrypted locally.',
                  style: TextStyle(fontWeight: FontWeight.w900, color: _onAccent),
                ),
              ),
            );
        }
      } else {
        if (!_hasNoteVaultPin) return;
        final pinResult = await _showPinDialog(
          mode: PinDialogMode.verify,
          title: _isFr ? 'DÉCHIFFRER LA NOTE' : 'DECRYPT NOTE',
          subtitle: _isFr
              ? 'Entrez votre NIP à 4 chiffres pour déverrouiller cette note.'
              : 'Enter your 4-digit PIN to unlock this note.',
        );
        if (pinResult == null || !mounted) return;
        if (pinResult.forgotPin) {
          _isVaultBusy = false;
          await _confirmAndResetEncryptedVault();
          return;
        }
        dek = pinResult.dek;
        if (dek == null) return;

        final decResult = await _decryptSingleNote(note, dek);
        if (!mounted) return;
        if (decResult == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: CivicPalette.vermilion,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              content: Text(
                _isFr ? 'Impossible de déchiffrer cette note.' : 'Unable to decrypt this note.',
                style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
              ),
            ),
          );
          return;
        }

        final idx = _notes.indexWhere((n) => n.id == note.id);
        if (idx != -1) {
          setState(() => _notes[idx] = decResult.note);
          await _persistNotes();
          // Delete old .enc audio ONLY AFTER decrypted metadata commits.
          if (decResult.oldAudioToDelete != null && !kIsWeb) {
            await File(decResult.oldAudioToDelete!).delete().then<void>((_) {}, onError: (Object e) {
              _logDebug('POST-DECRYPT CLEANUP NOTICE: $e');
            });
          }
          if (!mounted) return;
          ScaffoldMessenger.of(context)
            ..clearSnackBars()
            ..showSnackBar(
              SnackBar(
                backgroundColor: _accentText,
                behavior: SnackBarBehavior.floating,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                content: Text(
                  _isFr ? '🔓 Note déchiffrée.' : '🔓 Note decrypted.',
                  style: TextStyle(fontWeight: FontWeight.w900, color: _onAccent),
                ),
              ),
            );
        }
      }
    } catch (e) {
      _logDebug('NOTE VAULT ERROR: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: CivicPalette.vermilion,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            content: Text(
              _isFr ? 'Erreur de chiffrement local.' : 'Local encryption error.',
              style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
            ),
          ),
        );
      }
    } finally {
      NoteVaultCrypto.zeroize(dek);
      _isVaultBusy = false;
    }
  }

  Future<void> _changeNoteVaultPin() async {
    if (_isVaultBusy || !_hasNoteVaultPin) return;
    _isVaultBusy = true;
    try {
      final result = await _showPinDialog(
        mode: PinDialogMode.change,
        title: _isFr ? 'CHANGER LE NIP' : 'CHANGE PIN',
        subtitle: _isFr
            ? 'Entrez votre NIP actuel, puis choisissez un nouveau NIP à 4 chiffres.'
            : 'Enter your current PIN, then choose a new 4-digit PIN.',
      );
      if (result == null || !mounted) return;
      if (result.forgotPin) {
        _isVaultBusy = false;
        await _confirmAndResetEncryptedVault();
        return;
      }
      if (result.oldPin == null || result.pin == null || _noteVaultMeta == null) return;

      final updatedMeta = await NoteVaultCrypto.rewrapVaultMeta(
        oldPin: result.oldPin!,
        newPin: result.pin!,
        currentMeta: _noteVaultMeta!,
      );
      if (updatedMeta == null || !mounted) return;

      await _persistVaultMeta(updatedMeta);
      await _resetPinFailures();
      if (!mounted) return;
      setState(() => _noteVaultMeta = updatedMeta);

      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            backgroundColor: _accentText,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            content: Text(
              _isFr ? 'NIP à 4 chiffres mis à jour.' : '4-digit PIN updated.',
              style: TextStyle(fontWeight: FontWeight.w900, color: _onAccent),
            ),
          ),
        );
    } finally {
      _isVaultBusy = false;
    }
  }

  Future<void> _removeAllNoteEncryption() async {
    if (_isVaultBusy || !_hasNoteVaultPin) return;
    _isVaultBusy = true;
    Uint8List? dek;
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: _cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: _cardBorder, width: _cardBorderWidth),
          ),
          title: Row(
            children: [
              Icon(Icons.lock_open_rounded, color: _accentText, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _isFr ? 'RETIRER TOUT LE CHIFFREMENT' : 'REMOVE ALL ENCRYPTION',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: _textPrimary),
                ),
              ),
            ],
          ),
          content: Text(
            _isFr
                ? 'Toutes vos notes et mémos vocaux chiffrés ($_encryptedNotesCount) seront déchiffrés en clair sur cet appareil et votre NIP à 4 chiffres sera supprimé. Aucune note ne sera perdue.'
                : 'All encrypted notes and voice memos ($_encryptedNotesCount) will be decrypted back to plain local notes and your 4-digit PIN will be removed. No notes will be lost.',
            style: TextStyle(fontSize: 13, color: _textPrimary, fontFamily: 'Roboto', height: 1.4),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(_isFr ? 'ANNULER' : 'CANCEL', style: TextStyle(color: _textMuted, fontWeight: FontWeight.w800)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _accentText,
                foregroundColor: _onAccent,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(_isFr ? 'CONTINUER' : 'CONTINUE', style: const TextStyle(fontWeight: FontWeight.w900)),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;

      final pinResult = await _showPinDialog(
        mode: PinDialogMode.verify,
        title: _isFr ? 'CONFIRMER AVEC VOTRE NIP' : 'CONFIRM WITH YOUR PIN',
        subtitle: _isFr
            ? 'Entrez votre NIP à 4 chiffres pour tout déchiffrer et retirer le NIP.'
            : 'Enter your 4-digit PIN to decrypt everything and remove the PIN.',
      );
      if (pinResult == null || !mounted) return;
      if (pinResult.forgotPin) {
        _isVaultBusy = false;
        await _confirmAndResetEncryptedVault();
        return;
      }
      dek = pinResult.dek;
      if (dek == null) return;

      final updatedNotes = <PersonalNote>[];
      final oldEncFilesToDelete = <String>[];
      final writtenPlainFiles = <String>[];
      int decryptedCount = 0;

      try {
        for (final note in _notes) {
          if (!note.isEncrypted) {
            updatedNotes.add(note);
            continue;
          }
          final decResult = await _decryptSingleNote(note, dek);
          if (decResult == null) {
            throw Exception('Decryption failed for note ${note.id}');
          }
          updatedNotes.add(decResult.note);
          if (decResult.oldAudioToDelete != null) {
            oldEncFilesToDelete.add(decResult.oldAudioToDelete!);
          }
          if (decResult.writtenAudioPath != null) {
            writtenPlainFiles.add(decResult.writtenAudioPath!);
          }
          decryptedCount++;
        }
      } catch (e) {
        // Roll back any newly written plaintext audio files; .enc originals remain intact.
        if (!kIsWeb) {
          for (final plainPath in writtenPlainFiles) {
            await File(plainPath).delete().then<void>((_) {}, onError: (_) {});
          }
        }
        rethrow;
      }

      // CRITICAL ATOMIC ORDER: Persist decrypted notes FIRST before erasing vault key metadata.
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'indexocial_personal_notes',
        jsonEncode(updatedNotes.map((n) => n.toJson()).toList()),
      );
      await _persistVaultMeta(null);
      await _resetPinFailures();

      // Safe to remove old .m4a.enc files now that decrypted notes are durably committed.
      if (!kIsWeb) {
        for (final encPath in oldEncFilesToDelete) {
          await File(encPath).delete().then<void>((_) {}, onError: (Object e) {
            _logDebug('REMOVE-ALL CLEANUP NOTICE ($encPath): $e');
          });
        }
      }

      if (!mounted) return;
      setState(() {
        _notes = updatedNotes;
        _noteVaultMeta = null;
      });

      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            backgroundColor: _accentText,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            content: Text(
              _isFr
                  ? '🔓 Chiffrement retiré ($decryptedCount note(s) déchiffrée(s)) et NIP supprimé.'
                  : '🔓 Encryption removed ($decryptedCount note(s) decrypted) and PIN cleared.',
              style: TextStyle(fontWeight: FontWeight.w900, color: _onAccent),
            ),
          ),
        );
    } catch (e) {
      _logDebug('REMOVE ALL ENCRYPTION ERROR: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: CivicPalette.vermilion,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            content: Text(
              _isFr ? 'Impossible de retirer tout le chiffrement.' : 'Unable to remove all encryption.',
              style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
            ),
          ),
        );
      }
    } finally {
      NoteVaultCrypto.zeroize(dek);
      _isVaultBusy = false;
    }
  }

  Future<void> _confirmAndResetEncryptedVault() async {
    if (_isVaultBusy) return;
    final encryptedCount = _encryptedNotesCount;

    final step1 = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: CivicPalette.vermilion, width: 1.5),
        ),
        title: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: CivicPalette.vermilion, size: 24),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _isFr ? 'NIP OUBLIÉ — RÉINITIALISATION' : 'FORGOT PIN — VAULT RESET',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: _textPrimary),
              ),
            ),
          ],
        ),
        content: Text(
          _isFr
              ? 'Indexocial est 100 % hors ligne et ne peut pas récupérer votre NIP.\n\nLa réinitialisation supprimera DÉFINITIVEMENT vos $encryptedCount note(s)/mémo(s) chiffré(s) ainsi que le NIP. Vos notes non chiffrées, favoris et guides resteront intacts.'
              : 'Indexocial is 100% offline and cannot recover your PIN.\n\nResetting will PERMANENTLY DELETE your $encryptedCount encrypted note(s)/recording(s) and clear the PIN. Your unencrypted notes, favorites, and guides will remain untouched.',
          style: TextStyle(fontSize: 13, color: _textPrimary, fontFamily: 'Roboto', height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(_isFr ? 'ANNULER' : 'CANCEL', style: TextStyle(color: _textMuted, fontWeight: FontWeight.w800)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: CivicPalette.vermilion,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(_isFr ? 'CONTINUER' : 'CONTINUE', style: const TextStyle(fontWeight: FontWeight.w900)),
          ),
        ],
      ),
    );
    if (step1 != true || !mounted) return;

    final step2 = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: CivicPalette.vermilion, width: 2),
        ),
        title: Text(
          _isFr ? 'CONFIRMATION FINALE' : 'FINAL CONFIRMATION',
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: CivicPalette.vermilion),
        ),
        content: Text(
          _isFr
              ? 'Cette action est irréversible. Supprimer définitivement les $encryptedCount élément(s) chiffré(s) et réinitialiser le NIP ?'
              : 'This action cannot be undone. Permanently delete all $encryptedCount encrypted item(s) and reset the PIN?',
          style: TextStyle(fontSize: 13, color: _textPrimary, fontFamily: 'Roboto', height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(_isFr ? 'NON, RETOUR' : 'NO, GO BACK', style: TextStyle(color: _textMuted, fontWeight: FontWeight.w800)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: CivicPalette.vermilion,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(_isFr ? 'SUPPRIMER ET RÉINITIALISER' : 'DELETE & RESET', style: const TextStyle(fontWeight: FontWeight.w900)),
          ),
        ],
      ),
    );
    if (step2 != true || !mounted) return;

    _isVaultBusy = true;
    try {
      final encryptedNotes = _notes.where((n) => n.isEncrypted).toList();
      for (final note in encryptedNotes) {
        final audioPath = note.audioPath;
        if (audioPath != null && audioPath.isNotEmpty) {
          if (_playingAudioPath == audioPath) {
            _playingAudioPath = null;
            unawaited(_audioPlayer.stop().then<void>((_) {}, onError: (_) {}));
          }
          if (!kIsWeb) {
            _deleteAudioFileWithCompanion(audioPath);
          }
        }
      }

      await _persistVaultMeta(null);
      await _resetPinFailures();
      if (!mounted) return;
      setState(() {
        _notes.removeWhere((n) => n.isEncrypted);
        _noteVaultMeta = null;
      });
      await _persistNotes();
      if (!mounted) return;

      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            backgroundColor: CivicPalette.vermilion,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            content: Text(
              _isFr
                  ? 'Coffre réinitialisé : ${encryptedNotes.length} élément(s) chiffré(s) supprimé(s).'
                  : 'Vault reset: ${encryptedNotes.length} encrypted item(s) permanently deleted.',
              style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white),
            ),
          ),
        );
    } finally {
      _isVaultBusy = false;
    }
  }

  @override
  void dispose() {
    _httpClient.close();
    unawaited(_shakeSubscription?.cancel());
    unawaited(_audioCompleteSubscription?.cancel());
    _recordTimer?.cancel();
    _searchDebounce?.cancel();
    _logoTapTimer?.cancel();
    _showScrollToTopNotifier.dispose();
    _mainScrollController.dispose();
    unawaited(_audioRecorder.dispose());
    unawaited(_audioPlayer.dispose());
    _searchController.dispose();
    _savedSearchController.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    _webController.dispose();
    _addressController.dispose();
    _descController.dispose();
    _noteTitleController.dispose();
    _noteBodyController.dispose();
    _guideSearchController.dispose();
    _categoryScrollController.dispose();
    super.dispose();
  }

  List<SocialResource>? _sortedResourcesFr;
  List<SocialResource>? _sortedResourcesEn;
  List<SocialResource> _cachedDirectoryResources = [];
  List<SocialResource> _cachedSavedResources = [];

  void _markResourcesChanged() {
    _sortedResourcesFr = null;
    _sortedResourcesEn = null;
    _directoryFiltersDirty = true;
    _savedFiltersDirty = true;
  }

  List<SocialResource> _getSortedResources(bool isFr) {
    if (isFr) {
      _sortedResourcesFr ??= List<SocialResource>.from(_resources)
        ..sort((a, b) => a.sortKeyFr.compareTo(b.sortKeyFr));
      return _sortedResourcesFr!;
    } else {
      _sortedResourcesEn ??= List<SocialResource>.from(_resources)
        ..sort((a, b) => a.sortKeyEn.compareTo(b.sortKeyEn));
      return _sortedResourcesEn!;
    }
  }

  void _recomputeSavedResources() {
    _maxDisplayedItems = 60;
    _cachedSavedResources = filterSavedResources(
      resources: _getSortedResources(_isFr),
      savedIds: _savedIds,
      favoriteGroups: _favoriteGroups,
      selectedFavoriteGroupId: _selectedFavoriteGroupId,
      savedSelectedCategory: _savedSelectedCategory,
      savedSearchQuery: _savedSearchQuery,
      isFr: _isFr,
      alreadySorted: true,
    );
  }

  void _recomputeDirectoryResources() {
    _maxDisplayedItems = 60;
    _cachedDirectoryResources = filterDirectoryResources(
      resources: _getSortedResources(_isFr),
      searchQuery: _searchQuery,
      selectedCategory: _selectedCategory,
      wizardCatIds: _wizardCatIds,
      wizardRegions: _wizardRegions,
      isFr: _isFr,
      alreadySorted: true,
    );
  }

  List<SocialResource> get _filteredResources {
    if (_activeTab == NavTab.saved) {
      if (_savedFiltersDirty) {
        _recomputeSavedResources();
        _savedFiltersDirty = false;
      }
      return _cachedSavedResources;
    } else {
      if (_directoryFiltersDirty) {
        _recomputeDirectoryResources();
        _directoryFiltersDirty = false;
      }
      return _cachedDirectoryResources;
    }
  }

  Future<void> _startVoiceRecording() async {
    try {
      if (!await _audioRecorder.hasPermission() || !mounted) return;
      String dirPath = '';
      if (!kIsWeb) {
        try {
          final dir = await getApplicationDocumentsDirectory();
          dirPath = dir.path;
        } catch (_) {
          dirPath = Directory.systemTemp.path;
        }
      }
      if (!mounted) return;
      final path = kIsWeb ? '' : '$dirPath/memo_${DateTime.now().millisecondsSinceEpoch}.m4a';

      await _audioRecorder.start(const RecordConfig(encoder: AudioEncoder.aacLc), path: path);
      if (!mounted) {
        unawaited(_audioRecorder.stop().then<void>((_) {}, onError: (_) {}));
        return;
      }
      setState(() {
        _isRecordingAudio = true;
        _recordSeconds = 0;
      });

      _recordTimer?.cancel();
      _recordTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) {
          _recordTimer?.cancel();
          return;
        }
        setState(() => _recordSeconds++);
      });
    } catch (e) {
      _logDebug('RECORD ERROR: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: CivicPalette.vermilion,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            content: Text(
              _isFr
                  ? 'Veuillez redémarrer complètement l’application pour activer les plugins natifs audio.'
                  : 'Please fully restart the application to register native audio plugins.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _stopVoiceRecording() async {
    try {
      final path = await _audioRecorder.stop();
      if (!mounted) return;

      if (path != null && path.isNotEmpty) {
        final now = DateTime.now();
        final voiceNote = PersonalNote(
          id: now.millisecondsSinceEpoch.toString(),
          title: _isFr ? '🎙 MÉMO VOCAL D\'URGENCE' : '🎙 EMERGENCY VOICE MEMO',
          content: _isFr ? 'Enregistrement audio local (${_recordSeconds}s)' : 'Local audio recording (${_recordSeconds}s)',
          dateStr: _formatTimestamp(now),
          audioPath: path,
        );

        setState(() => _notes.insert(0, voiceNote));
        unawaited(_persistNotes());
      }
    } catch (e) {
      _logDebug('STOP ERROR: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: CivicPalette.vermilion,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            content: Text(
              _isFr
                  ? 'Erreur lors de l’arrêt de l’enregistrement audio.'
                  : 'Error stopping audio recording.',
              style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
            ),
          ),
        );
      }
    } finally {
      _recordTimer?.cancel();
      if (mounted) {
        setState(() => _isRecordingAudio = false);
      } else {
        _isRecordingAudio = false;
      }
    }
  }

  Future<void> _playVoiceNote(String path) async {
    try {
      if (_playingAudioPath == path) {
        await _audioPlayer.stop();
        if (!mounted) return;
        setState(() => _playingAudioPath = null);
      } else {
        await _audioPlayer.stop();
        final Source audioSource = kIsWeb ? UrlSource(path) : DeviceFileSource(path);
        await _audioPlayer.play(audioSource);
        if (!mounted) return;
        setState(() => _playingAudioPath = path);
      }
    } catch (e) {
      _logDebug('PLAY AUDIO ERROR: $e');
      if (mounted) {
        setState(() => _playingAudioPath = null);
        if (kIsWeb) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: CivicPalette.vermilion,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              content: Text(
                _isFr
                    ? 'Ce mémo vocal Web a expiré après le rechargement de la page.'
                    : 'This Web voice memo expired after the page reloaded.',
                style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
              ),
            ),
          );
        }
      }
    }
  }

  Future<void> _launchUri(String rawUri) async {
    final uri = sanitizeLaunchUri(rawUri);
    if (uri == null) return;

    if (_confirmEmergencyCalls && uri.scheme == 'tel') {
      if (!mounted) return;
      final displayPhone = uri.path;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: _cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: _cardBorder, width: _cardBorderWidth),
          ),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _accentText.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.phone_in_talk_rounded, color: _accentText, size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _isFr ? 'CONFIRMER L’APPEL' : 'CONFIRM CALL',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: _textPrimary),
                ),
              ),
            ],
          ),
          content: Text(
            _isFr
                ? 'Voulez-vous vraiment composer le $displayPhone ?'
                : 'Do you really want to call $displayPhone?',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: _textPrimary, fontFamily: 'Roboto'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(
                _isFr ? 'ANNULER' : 'CANCEL',
                style: TextStyle(color: _textMuted, fontWeight: FontWeight.w800),
              ),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: _accentText,
                foregroundColor: _onAccent,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              ),
              onPressed: () => Navigator.pop(ctx, true),
              icon: const Icon(Icons.call_rounded, size: 18),
              label: Text(
                _isFr ? 'APPELER' : 'CALL',
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }

    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      _logDebug('LAUNCH URI ERROR (${uri.scheme}): $e');
    }
  }

  void _openMap(String address) {
    final query = Uri.encodeComponent(address);
    _launchUri('https://www.google.com/maps/search/?api=1&query=$query');
  }

  void _openAppTourSheet() {
    int currentStep = 0;

    final steps = [
      (
      icon: Icons.phone_in_talk_rounded,
      color: CivicPalette.vermilion,
      titleFr: '1. Appels d’urgence 24/7 en 1 clic',
      titleEn: '1. 24/7 One-Tap Emergency Calls',
      descFr:
      'Accédez instantanément aux lignes d’urgence du Québec : 911 (Urgence), 811 (Info-Social & Santé), 988 (Prévention suicide) et 211 (Services communautaires).',
      descEn:
      'Instantly reach essential Quebec helplines at the top of the screen: 911 (Emergency), 811 (Info-Social & Health), 988 (Suicide Crisis), and 211 (Community Aid).',
      tab: NavTab.directory,
      ),
      (
      icon: Icons.my_location_rounded,
      color: _accentText,
      titleFr: '2. Filtre GPS « MON SECTEUR »',
      titleEn: '2. GPS Sector Filter ("MY SECTOR")',
      descFr:
      'Appuyez sur le bouton « MON SECTEUR (GPS) » pour détecter automatiquement votre région administrative du Québec (ex: Montréal, Mauricie, Capitale-Nationale) et filtrer l’aide locale.',
      descEn:
      'Tap the "MY SECTOR (GPS)" button to automatically detect your Quebec administrative region (e.g. Montreal, Mauricie, Quebec City) and filter local aid.',
      tab: NavTab.directory,
      ),
      (
      icon: Icons.folder_special_rounded,
      color: _accentText,
      titleFr: '3. Dossiers Favoris & Exportation PDF',
      titleEn: '3. Favorite Folders & PDF Export',
      descFr:
      'Créez des dossiers sur mesure (Logement, Santé, Famille), classez vos contacts d’un tap et exportez vos listes sous forme de document PDF imprimable ou message texte.',
      descEn:
      'Create custom folders (Housing, Health, Family), categorize contacts in one tap, and export printable PDF sheets or text messages.',
      tab: NavTab.saved,
      ),
      (
      icon: Icons.thunderstorm_rounded,
      color: CivicPalette.vermilion,
      titleFr: '4. Alertes Météo d’Urgence ECCC',
      titleEn: '4. ECCC Live Severe Weather Alerts',
      descFr:
      'Suivez les alertes météo graves officielles d’Environnement Canada en direct pour votre secteur, avec cartes compactes dépliables et bouton de rafraîchissement.',
      descEn:
      'Track official severe weather alert banners from Environment Canada live for your area, with compact expandable cards and refresh button.',
      tab: NavTab.directory,
      ),
      (
      icon: Icons.mic_rounded,
      color: _accentText,
      titleFr: '5. Notes & Mémos Vocaux Confidentiels',
      titleEn: '5. Private Notes & Confidential Voice Memos',
      descFr:
      'Notez vos rendez-vous et numéros de dossier, enregistrez des mémos vocaux stockés en toute sécurité sur votre appareil et copiez toutes vos notes en un clic.',
      descEn:
      'Jot down appointments and case numbers, record confidential voice memos stored locally on your device, and copy all notes in one tap.',
      tab: NavTab.notes,
      ),
      (
      icon: Icons.shield_rounded,
      color: CivicPalette.vermilion,
      titleFr: '6. Sortie Rapide « ✕ HIDE » & Secousse',
      titleEn: '6. Quick Hide Safety Mode ("✕ HIDE")',
      descFr:
      'Besoin de quitter l’application en toute confidentialité ? Appuyez sur le bouton rouge « ✕ HIDE » ou secouez votre téléphone pour rediriger immédiatement vers Google.ca.',
      descEn:
      'Need to exit the app discreetly? Tap the red "✕ HIDE" button or shake your phone to immediately redirect to Google.ca.',
      tab: NavTab.more,
      ),
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        side: BorderSide(color: _cardBorder, width: _cardBorderWidth),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final step = steps[currentStep];
          final isLast = currentStep == steps.length - 1;

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(color: _cardBorder, borderRadius: BorderRadius.circular(2)),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          GlobeWireframeIcon(size: 22, color: _accentText),
                          const SizedBox(width: 8),
                          Text(
                            _isFr ? 'DÉCOUVRIR INDEXOCIAL' : 'INDEXOCIAL TOUR',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                              color: _accentText,
                              letterSpacing: 0.8,
                              fontFamily: 'sans-serif-condensed',
                            ),
                          ),
                        ],
                      ),
                      Text(
                        '${currentStep + 1} / ${steps.length}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          color: _textMuted,
                          fontFamily: 'Roboto',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: List.generate(steps.length, (i) {
                      final active = i == currentStep;
                      return Expanded(
                        child: Container(
                          height: 4,
                          margin: EdgeInsets.only(right: i < steps.length - 1 ? 6 : 0),
                          decoration: BoxDecoration(
                            color: active ? _accentText : _cardBorder,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: step.color.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: step.color.withValues(alpha: 0.4)),
                    ),
                    child: Icon(step.icon, color: step.color, size: 30),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    _isFr ? step.titleFr : step.titleEn,
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                      color: _textPrimary,
                      fontFamily: 'sans-serif-condensed',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _isFr ? step.descFr : step.descEn,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: _textMuted,
                      height: 1.45,
                      fontFamily: 'Roboto',
                    ),
                  ),
                  const SizedBox(height: 14),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        backgroundColor: _bg,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(color: _cardBorder, width: _cardBorderWidth),
                        ),
                      ),
                      onPressed: () {
                        Navigator.pop(ctx);
                        setState(() => _activeTab = step.tab);
                      },
                      icon: Icon(Icons.arrow_outward_rounded, size: 15, color: _accentText),
                      label: Text(
                        _isFr ? 'Aller à cet onglet maintenant' : 'Go to this tab now',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: _accentText,
                          fontFamily: 'Roboto',
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      if (currentStep > 0) ...[
                        Expanded(
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _bg,
                              foregroundColor: _textPrimary,
                              minimumSize: const Size(0, 44),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                                side: BorderSide(color: _cardBorder, width: _cardBorderWidth),
                              ),
                            ),
                            onPressed: () => setModalState(() => currentStep--),
                            child: Text(
                              _isFr ? 'PRÉCÉDENT' : 'PREVIOUS',
                              style: const TextStyle(fontWeight: FontWeight.w900, fontFamily: 'sans-serif-condensed'),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                      ] else ...[
                        Expanded(
                          child: TextButton(
                            onPressed: () => Navigator.pop(ctx),
                            child: Text(
                              _isFr ? 'PASSER' : 'SKIP',
                              style: TextStyle(color: _textMuted, fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        flex: 2,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _accentText,
                            foregroundColor: _onAccent,
                            minimumSize: const Size(0, 44),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                          ),
                          onPressed: () {
                            if (isLast) {
                              Navigator.pop(ctx);
                            } else {
                              setModalState(() => currentStep++);
                            }
                          },
                          icon: Icon(isLast ? Icons.check_rounded : Icons.arrow_forward_rounded, size: 18),
                          label: Text(
                            isLast
                                ? (_isFr ? 'TERMINER LE TOUR' : 'FINISH TOUR')
                                : (_isFr ? 'SUIVANT' : 'NEXT'),
                            style: const TextStyle(fontWeight: FontWeight.w900, fontFamily: 'sans-serif-condensed'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _openPrivacyPolicyModal() async {
    final prefs = await SharedPreferences.getInstance();
    String policyText = _cachedPrivacyPolicyText.isNotEmpty
        ? _cachedPrivacyPolicyText
        : (prefs.getString('indexocial_cached_privacy_policy') ?? '');

    if (!_lowDataMode || policyText.isEmpty) {
      try {
        final bytes = await _fetchBytesWithR2Fallback(
          'Privacy_policy.md',
          timeout: const Duration(milliseconds: _privacyFetchTimeoutMs),
          branch: 'main',
        );
        if (bytes != null) {
          final fetched = utf8.decode(bytes, allowMalformed: true).trim();
          if (fetched.isNotEmpty && !fetched.trimLeft().startsWith('<!DOCTYPE html>')) {
            policyText = fetched;
            _cachedPrivacyPolicyText = fetched;
            await prefs.setString('indexocial_cached_privacy_policy', fetched);
          }
        }
      } catch (e) {
        _logDebug('PRIVACY POLICY FETCH NOTICE: $e');
      }
    }

    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        side: BorderSide(color: _cardBorder, width: _cardBorderWidth),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.8,
        maxChildSize: 0.95,
        builder: (_, scrollController) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(color: _cardBorder, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Icon(Icons.privacy_tip_rounded, color: _accentText, size: 24),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _isFr ? 'POLITIQUE DE CONFIDENTIALITÉ' : 'PRIVACY POLICY',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: _textPrimary,
                          fontFamily: 'sans-serif-condensed',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: SingleChildScrollView(
                    controller: scrollController,
                    child: SelectableText(
                      policyText.isNotEmpty
                          ? policyText
                          : (_isFr
                          ? 'Impossible de charger la politique de confidentialité hors-ligne. Cliquez sur « Source Web » ci-dessous.'
                          : 'Unable to load privacy policy offline. Tap "Web Source" below.'),
                      style: TextStyle(fontSize: 13.5, color: _textPrimary, height: 1.45, fontFamily: 'Roboto'),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _bg,
                          foregroundColor: _textPrimary,
                          minimumSize: const Size(0, 44),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                            side: BorderSide(color: _cardBorder, width: _cardBorderWidth),
                          ),
                        ),
                        onPressed: () => _launchUri(_privacyPolicyWebUrl),
                        icon: const Icon(Icons.open_in_new_rounded, size: 16),
                        label: Text(
                          _isFr ? 'SOURCE WEB' : 'WEB SOURCE',
                          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12, fontFamily: 'sans-serif-condensed'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _accentText,
                          foregroundColor: _onAccent,
                          minimumSize: const Size(0, 44),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                        ),
                        onPressed: () => Navigator.pop(ctx),
                        child: Text(
                          _isFr ? 'FERMER' : 'CLOSE',
                          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12, fontFamily: 'sans-serif-condensed'),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showSupportContactDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: _cardBorder, width: _cardBorderWidth),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: CivicPalette.vermilion.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.warning_amber_rounded, color: CivicPalette.vermilion, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _isFr ? 'SUPPORT TECHNIQUE' : 'APP SUPPORT',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _textPrimary),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: CivicPalette.vermilion.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: CivicPalette.vermilion.withValues(alpha: 0.3)),
              ),
              child: Text(
                _isFr
                    ? '⚠ URGENCE : Si vous êtes en danger immédiat, composez le 911 ou le 988.'
                    : '⚠ EMERGENCY: If you are in danger, call 911 or 988 immediately.',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _textPrimary),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              _isFr
                  ? 'Pour signaler un bogue, un lien brisé ou proposer une ressource :'
                  : 'To report a bug, broken link, or suggest a resource:',
              style: TextStyle(fontSize: 13, color: _textMuted),
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _bg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _cardBorder, width: _cardBorderWidth),
              ),
              child: SelectableText(
                'support@indexocial.com',
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: _accentText),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(_isFr ? 'ANNULER' : 'CANCEL', style: TextStyle(color: _textMuted, fontWeight: FontWeight.w700)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _accentText,
              foregroundColor: _onAccent,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            ),
            onPressed: () {
              Navigator.pop(context);
              _launchUri('mailto:support@indexocial.com?subject=INDEXOCIAL%20-%20Support');
            },
            child: Text(_isFr ? 'ÉCRIRE UN COURRIEL' : 'SEND EMAIL', style: const TextStyle(fontWeight: FontWeight.w900)),
          ),
        ],
      ),
    );
  }



  void _showContactQRCode(SocialResource item) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: _cardBorder, width: _cardBorderWidth),
        ),
        title: Text(
          'QR CODE // CONTACT',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: _textPrimary),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              item.name(_isFr),
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: _textPrimary),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
              child: SizedBox(
                width: 200,
                height: 200,
                child: QrImageView(
                  data: item.toVCard(_isFr),
                  version: QrVersions.auto,
                  errorCorrectionLevel: QrErrorCorrectLevel.M,
                  size: 200.0,
                  backgroundColor: Colors.white,
                  eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: Colors.black),
                  dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: Colors.black),
                  errorStateBuilder: (cxt, err) => Center(
                    child: Text(_isFr ? 'Erreur QR' : 'QR Error', style: const TextStyle(color: Colors.black, fontSize: 12)),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              _isFr ? 'Scannez avec l’appareil photo pour ajouter aux contacts.' : 'Scan with camera to add to contacts.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: _textMuted),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _accentText,
              foregroundColor: _onAccent,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            ),
            onPressed: () => Navigator.pop(context),
            child: Text(_isFr ? 'FERMER' : 'CLOSE', style: const TextStyle(fontWeight: FontWeight.w900)),
          ),
        ],
      ),
    );
  }

  void _shareResource(SocialResource item) {
    final cardText = _isFr
        ? '🏛 ${item.nameFr}\n📍 ${item.address}\n📞 ${item.phone}\n🌐 ${item.website}\n📄 ${item.descFr}'
        : '🏛 ${item.nameEn}\n📍 ${item.address}\n📞 ${item.phone}\n🌐 ${item.website}\n📄 ${item.descEn}';
    SharePlus.instance.share(ShareParams(text: cardText));
  }

  void _showReportIssueDialog(SocialResource item) {
    showDialog<String>(
      context: context,
      builder: (_) => _ReportIssueDialog(
        item: item,
        isFr: _isFr,
        bg: _bg,
        cardBg: _cardBg,
        cardBorder: _cardBorder,
        cardBorderWidth: _cardBorderWidth,
        textPrimary: _textPrimary,
        textMuted: _textMuted,
        accentText: _accentText,
        onAccent: _onAccent,
      ),
    ).then((comment) {
      if (comment == null) return;
      final subject = Uri.encodeComponent('INDEXOCIAL - Signalement de problème: ${item.nameFr}');
      final body = Uri.encodeComponent(
        'SIGNALEMENT DE PROBLÈME // INDEXOCIAL\n'
        '-----------------------------------\n'
        'Ressource : ${item.nameFr}\n'
        'ID : ${item.id}\n'
        'Téléphone : ${item.phone}\n'
        'Adresse : ${item.address}\n'
        'Région : ${item.region}\n'
        'Site web : ${item.website}\n\n'
        'DESCRIPTION DU PROBLÈME :\n'
        '${comment.isEmpty ? "(Aucune description fournie)" : comment}\n',
      );
      _launchUri('mailto:support@indexocial.com?subject=$subject&body=$body');
    });
  }

  void _toggleSave(String id) {
    setState(() {
      if (_savedIds.contains(id)) {
        _savedIds.remove(id);
      } else {
        _savedIds.add(id);
      }
      _directoryFiltersDirty = true;
      _savedFiltersDirty = true;
    });
    _persistSavedIds();
  }

  void _resetFilters() {
    setState(() {
      _maxDisplayedItems = 60;
      if (_activeTab == NavTab.saved) {
        _savedSearchQuery = '';
        _savedSearchController.clear();
        _savedSelectedCategory = 'ALL';
        _selectedFavoriteGroupId = 'ALL';
        _savedFiltersDirty = true;
      } else {
        _searchQuery = '';
        _searchController.clear();
        _selectedCategory = 'ALL';
        _wizardCatIds.clear();
        _wizardRegions.clear();
        _directoryFiltersDirty = true;
      }
    });
  }

  void _confirmDeleteCustomResource(SocialResource item) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: _cardBorder, width: _cardBorderWidth),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: CivicPalette.vermilion.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.delete_forever_rounded, color: CivicPalette.vermilion, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _isFr ? 'SUPPRIMER LA RESSOURCE' : 'DELETE RESOURCE',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: _textPrimary),
              ),
            ),
          ],
        ),
        content: Text(
          _isFr
              ? 'Voulez-vous vraiment supprimer définitivement « ${item.nameFr} » de vos ressources locales ?'
              : 'Are you sure you want to permanently delete "${item.nameEn}" from your local resources?',
          style: TextStyle(fontSize: 13, color: _textPrimary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(_isFr ? 'ANNULER' : 'CANCEL', style: TextStyle(color: _textMuted, fontWeight: FontWeight.w700)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: CivicPalette.vermilion,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            ),
            onPressed: () {
              Navigator.pop(context);
              _deleteCustomResource(item.id);
            },
            child: Text(_isFr ? 'SUPPRIMER' : 'DELETE', style: const TextStyle(fontWeight: FontWeight.w900)),
          ),
        ],
      ),
    );
  }

  void _deleteCustomResource(String id) {
    bool groupsUpdated = false;
    setState(() {
      _resources.removeWhere((r) => r.id == id && r.isCustom);
      _savedIds.remove(id);
      for (int i = 0; i < _favoriteGroups.length; i++) {
        final group = _favoriteGroups[i];
        if (group.resourceIds.contains(id)) {
          groupsUpdated = true;
          _favoriteGroups[i] = FavoriteGroup(
            id: group.id,
            name: group.name,
            iconName: group.iconName,
            resourceIds: group.resourceIds.where((rId) => rId != id).toList(),
          );
        }
      }
      _markResourcesChanged();
    });
    _persistSavedIds();
    _persistCustomResources();
    if (groupsUpdated) _saveFavoriteGroups();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: CivicPalette.vermilion,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        duration: const Duration(seconds: 2),
        content: Text(
          _isFr ? 'Ressource supprimée.' : 'Resource deleted.',
          style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        ),
      ),
    );
  }

  bool _submitNewResource() {
    if (!(_formKey.currentState?.validate() ?? false)) return false;
    final nameInput = _nameController.text.trim().toUpperCase();
    final phoneInput = _phoneController.text.trim();
    final addressInput = _addressController.text.trim();
    final descInput = _descController.text.trim();
    final webInput = _webController.text.trim();
    final safeWebsite = webInput.isEmpty ? 'https://www.211qc.ca' : sanitizeHttpUrl(webInput);
    final shouldSendOnline = _submitOnlineToTeam;

    final created = SocialResource(
      id: 'LOC-${DateTime.now().millisecondsSinceEpoch}',
      nameFr: nameInput,
      nameEn: nameInput,
      categoryIds: _newCatIds.isEmpty ? ['HEALTH'] : _newCatIds.toList(),
      region: kQuebecRegions.first,
      phone: phoneInput.isEmpty ? 'N/A' : phoneInput,
      website: safeWebsite,
      address: addressInput.isEmpty ? 'Québec, QC' : addressInput,
      descFr: descInput.isEmpty ? 'Ressource locale ajoutée par l’utilisateur.' : descInput,
      descEn: descInput.isEmpty ? 'Local resource added by user.' : descInput,
      tags: ['local', 'custom'],
      isCustom: true,
    );

    setState(() {
      _resources.insert(0, created);
      _savedIds.add(created.id);
      _activeTab = NavTab.directory;
      _markResourcesChanged();
      _nameController.clear();
      _phoneController.clear();
      _webController.clear();
      _addressController.clear();
      _descController.clear();
      _newCatIds = {'HEALTH'};
      _submitOnlineToTeam = false;
    });
    _persistSavedIds();
    _persistCustomResources();

    if (shouldSendOnline) {
      final subject = Uri.encodeComponent('INDEXOCIAL - Nouvelle proposition de ressource: $nameInput');
      final catLabels = created.categoryIds.map((cId) {
        final cat = kCategoryMap[cId] ?? kCategories.first;
        return cat.labelFr;
      }).join(', ');

      final jsonMap = {
        'id': 'QC-${created.id.replaceFirst('LOC-', '')}',
        'nameFr': created.nameFr,
        'nameEn': created.nameEn,
        'categoryIds': created.categoryIds,
        'region': created.region,
        'phone': created.phone,
        'website': created.website,
        'address': created.address,
        'descFr': created.descFr,
        'descEn': created.descEn,
        'tags': ['communautaire', 'quebec'],
      };

      const encoder = JsonEncoder.withIndent('  ');
      final jsonBlock = ',\n${encoder.convert(jsonMap)}';

      final body = Uri.encodeComponent(
        '==================================================\n'
            '1. VERSION TEXTE (.TXT) - LECTURE RAPIDE\n'
            '==================================================\n'
            'Nom de la ressource : $nameInput\n'
            'Catégories : $catLabels\n'
            'Région : ${created.region}\n'
            'Téléphone : ${created.phone}\n'
            'Adresse : ${created.address}\n'
            'Site Web : ${created.website}\n'
            'Description : ${created.descFr}\n\n'
            '==================================================\n'
            '2. VERSION JSON (À COLLER DANS resources.json)\n'
            '==================================================\n'
            '$jsonBlock\n',
      );

      _launchUri('mailto:contact@indexocial.com?subject=$subject&body=$body');
    }

    return true;
  }

  void _openAddResourceSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        side: BorderSide(color: _cardBorder, width: _cardBorderWidth),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              14,
              20,
              MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: SingleChildScrollView(
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(color: _cardBorder, borderRadius: BorderRadius.circular(2)),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            _isFr ? 'Ajouter Une Ressource Locale' : 'Add Local Resource',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: _textPrimary, fontFamily: 'Roboto'),
                          ),
                        ),
                        IconButton(
                          icon: Icon(Icons.close_rounded, color: _textMuted),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                    Text(
                      _isFr ? 'Seul le nom de la ressource est obligatoire.' : 'Only the resource name is required.',
                      style: TextStyle(fontSize: 12, color: _textMuted, fontFamily: 'Roboto'),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _nameController,
                      style: TextStyle(color: _textPrimary, fontFamily: 'Roboto'),
                      validator: (v) => (v == null || v.trim().isEmpty) ? (_isFr ? 'Nom requis' : 'Name required') : null,
                      decoration: InputDecoration(labelText: _isFr ? 'Nom de la ressource *' : 'Resource Name *'),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _isFr ? 'Catégories (Sélection multiple) :' : 'Categories (Multi-select):',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: _textPrimary, fontFamily: 'Roboto'),
                    ),
                    const SizedBox(height: 6),
                    _buildCategoryChecklist(
                      maxHeight: 180,
                      selectedIds: _newCatIds,
                      onChanged: (id, checked) {
                        setState(() {
                          if (checked) {
                            _newCatIds.add(id);
                          } else if (_newCatIds.length > 1) {
                            _newCatIds.remove(id);
                          }
                        });
                        setModalState(() {});
                      },
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _addressController,
                      style: TextStyle(color: _textPrimary, fontFamily: 'Roboto'),
                      decoration: InputDecoration(labelText: _isFr ? 'Adresse physique (Optionnel)' : 'Physical Address (Optional)'),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _phoneController,
                      style: TextStyle(color: _textPrimary, fontFamily: 'Roboto'),
                      decoration: InputDecoration(labelText: _isFr ? 'Numéro de téléphone (Optionnel)' : 'Phone Number (Optional)'),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _webController,
                      style: TextStyle(color: _textPrimary, fontFamily: 'Roboto'),
                      decoration: InputDecoration(labelText: _isFr ? 'Site web / Lien (Optionnel)' : 'Website / Link (Optional)'),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _descController,
                      style: TextStyle(color: _textPrimary, fontFamily: 'Roboto'),
                      maxLines: 3,
                      decoration: InputDecoration(labelText: _isFr ? 'Description des services (Optionnel)' : 'Description (Optional)'),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _bg,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: _submitOnlineToTeam ? _accentText : _cardBorder,
                          width: _cardBorderWidth,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Checkbox(
                                value: _submitOnlineToTeam,
                                activeColor: _accentText,
                                checkColor: _onAccent,
                                onChanged: (val) {
                                  setState(() => _submitOnlineToTeam = val ?? false);
                                  setModalState(() {});
                                },
                              ),
                              Expanded(
                                child: GestureDetector(
                                  onTap: () {
                                    setState(() => _submitOnlineToTeam = !_submitOnlineToTeam);
                                    setModalState(() {});
                                  },
                                  child: Text(
                                    _isFr
                                        ? 'Soumettre cette ressource à Indexocial (publication en ligne)'
                                        : 'Submit this resource to Indexocial (online publication)',
                                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: _textPrimary, fontFamily: 'Roboto'),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Padding(
                            padding: const EdgeInsets.only(left: 44, right: 8, bottom: 4),
                            child: Text(
                              _isFr
                                  ? 'Lorsque cette case est cochée, une copie de cette ressource est envoyée par courriel à l’équipe Indexocial (contact@indexocial.com) pour révision et ajout au répertoire officiel en ligne.'
                                  : 'When checked, a copy of this resource is sent by email to the Indexocial team (contact@indexocial.com) for review and addition to the official online directory.',
                              style: TextStyle(fontSize: 11.5, color: _textMuted, height: 1.35, fontFamily: 'Roboto'),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _accentText,
                        foregroundColor: _onAccent,
                        minimumSize: const Size(double.infinity, 48),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                      ),
                      onPressed: () {
                        if (_submitNewResource()) {
                          Navigator.pop(ctx);
                        }
                      },
                      icon: const Icon(Icons.add_rounded),
                      label: Text(
                        _isFr ? 'Enregistrer la ressource' : 'Save Resource',
                        style: const TextStyle(fontWeight: FontWeight.w900, fontFamily: 'sans-serif-condensed'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _openEditResourceSheet(SocialResource item) {
    _nameController.text = item.nameFr;
    _phoneController.text = item.phone == 'N/A' ? '' : item.phone;
    _addressController.text = item.address == 'Québec, QC' ? '' : item.address;
    _webController.text = item.website == 'https://www.211qc.ca' ? '' : item.website;
    _descController.text = item.descFr.startsWith('Ressource locale') ? '' : item.descFr;
    _newCatIds = Set<String>.from(item.categoryIds);
    _submitOnlineToTeam = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        side: BorderSide(color: _cardBorder, width: _cardBorderWidth),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              14,
              20,
              MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: SingleChildScrollView(
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(color: _cardBorder, borderRadius: BorderRadius.circular(2)),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            _isFr ? 'Modifier Ma Ressource' : 'Edit My Resource',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: _textPrimary, fontFamily: 'Roboto'),
                          ),
                        ),
                        IconButton(
                          icon: Icon(Icons.close_rounded, color: _textMuted),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _nameController,
                      style: TextStyle(color: _textPrimary, fontFamily: 'Roboto'),
                      validator: (v) => (v == null || v.trim().isEmpty) ? (_isFr ? 'Nom requis' : 'Name required') : null,
                      decoration: InputDecoration(labelText: _isFr ? 'Nom de la ressource *' : 'Resource Name *'),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _isFr ? 'Catégories (Sélection multiple) :' : 'Categories (Multi-select):',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: _textPrimary, fontFamily: 'Roboto'),
                    ),
                    const SizedBox(height: 6),
                    _buildCategoryChecklist(
                      maxHeight: 180,
                      selectedIds: _newCatIds,
                      onChanged: (id, checked) {
                        setState(() {
                          if (checked) {
                            _newCatIds.add(id);
                          } else if (_newCatIds.length > 1) {
                            _newCatIds.remove(id);
                          }
                        });
                        setModalState(() {});
                      },
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _addressController,
                      style: TextStyle(color: _textPrimary, fontFamily: 'Roboto'),
                      decoration: InputDecoration(labelText: _isFr ? 'Adresse physique (Optionnel)' : 'Physical Address (Optional)'),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _phoneController,
                      style: TextStyle(color: _textPrimary, fontFamily: 'Roboto'),
                      decoration: InputDecoration(labelText: _isFr ? 'Numéro de téléphone (Optionnel)' : 'Phone Number (Optional)'),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _webController,
                      style: TextStyle(color: _textPrimary, fontFamily: 'Roboto'),
                      decoration: InputDecoration(labelText: _isFr ? 'Site web / Lien (Optionnel)' : 'Website / Link (Optional)'),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _descController,
                      style: TextStyle(color: _textPrimary, fontFamily: 'Roboto'),
                      maxLines: 3,
                      decoration: InputDecoration(labelText: _isFr ? 'Description des services (Optionnel)' : 'Description (Optional)'),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _accentText,
                        foregroundColor: _onAccent,
                        minimumSize: const Size(double.infinity, 48),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                      ),
                      onPressed: () {
                        if (!_formKey.currentState!.validate()) return;
                        final nameInput = _nameController.text.trim().toUpperCase();
                        final phoneInput = _phoneController.text.trim();
                        final addressInput = _addressController.text.trim();
                        final descInput = _descController.text.trim();
                        final webInput = _webController.text.trim();

                        final updated = SocialResource(
                          id: item.id,
                          nameFr: nameInput,
                          nameEn: nameInput,
                          categoryIds: _newCatIds.isEmpty ? ['HEALTH'] : _newCatIds.toList(),
                          region: item.region,
                          phone: phoneInput.isEmpty ? 'N/A' : phoneInput,
                          website: webInput.isEmpty ? 'https://www.211qc.ca' : webInput,
                          address: addressInput.isEmpty ? 'Québec, QC' : addressInput,
                          descFr: descInput.isEmpty ? 'Ressource locale ajoutée par l’utilisateur.' : descInput,
                          descEn: descInput.isEmpty ? 'Local resource added by user.' : descInput,
                          tags: item.tags,
                          isCustom: true,
                        );

                        final idx = _resources.indexWhere((r) => r.id == item.id);
                        if (idx != -1) {
                          setState(() {
                            _resources[idx] = updated;
                            _markResourcesChanged();
                            _nameController.clear();
                            _phoneController.clear();
                            _webController.clear();
                            _addressController.clear();
                            _descController.clear();
                            _newCatIds = {'HEALTH'};
                          });
                          _persistCustomResources();
                        }
                        Navigator.pop(ctx);
                      },
                      icon: const Icon(Icons.check_rounded),
                      label: Text(
                        _isFr ? 'Enregistrer les modifications' : 'Save Changes',
                        style: const TextStyle(fontWeight: FontWeight.w900, fontFamily: 'sans-serif-condensed'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _openEditNoteDialog(PersonalNote note) {
    if (note.isEncrypted) return;
    showDialog<({String title, String content})>(
      context: context,
      builder: (_) => _EditNoteDialog(
        note: note,
        isFr: _isFr,
        cardBg: _cardBg,
        cardBorder: _cardBorder,
        cardBorderWidth: _cardBorderWidth,
        textPrimary: _textPrimary,
        textMuted: _textMuted,
        accentText: _accentText,
        onAccent: _onAccent,
      ),
    ).then((result) {
      if (result == null) return;
      final idx = _notes.indexWhere((n) => n.id == note.id);
      if (idx != -1 && mounted) {
        final updated = PersonalNote(
          id: note.id,
          title: result.title.isEmpty
              ? (_isFr ? 'NOTE SANS TITRE' : 'UNTITLED NOTE')
              : result.title.toUpperCase(),
          content: result.content,
          dateStr: note.dateStr,
          audioPath: note.audioPath,
        );
        setState(() => _notes[idx] = updated);
        _persistNotes();
      }
    });
  }

  void _openAccessibilitySheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        side: BorderSide(color: _cardBorder, width: _cardBorderWidth),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) {
          void updateSetting(VoidCallback fn) {
            setState(fn);
            setModalState(() {});
            _saveAccessibilityPrefs();
          }

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(color: _cardBorder, borderRadius: BorderRadius.circular(2)),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Icon(Icons.accessibility_new_rounded, color: _accentText, size: 24),
                      const SizedBox(width: 10),
                      Text(
                        _isFr ? 'ACCESSIBILITÉ' : 'ACCESSIBILITY',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: _textPrimary,
                          fontFamily: 'sans-serif-condensed',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Text(
                    _isFr ? 'Taille du texte' : 'Text Size',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900, color: _textPrimary, fontFamily: 'Roboto'),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      for (final opt in [
                        (1.0, _isFr ? 'Normal' : 'Normal'),
                        (1.15, _isFr ? 'Grand' : 'Large'),
                        (1.3, _isFr ? 'Très grand' : 'Extra Large'),
                      ])
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            child: ChoiceChip(
                              showCheckmark: false,
                              side: BorderSide(color: _cardBorder, width: _cardBorderWidth),
                              label: Center(
                                child: Text(
                                  opt.$2,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 12,
                                    color: _textScaleFactor == opt.$1 ? _onAccent : _textPrimary,
                                  ),
                                ),
                              ),
                              selected: _textScaleFactor == opt.$1,
                              selectedColor: _accentText,
                              backgroundColor: _bg,
                              onSelected: (_) => updateSetting(() => _textScaleFactor = opt.$1),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: _accentText,
                    activeTrackColor: _accentText.withValues(alpha: 0.3),
                    title: Text(
                      _isFr ? 'Contraste renforcé' : 'High Contrast',
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: _textPrimary, fontFamily: 'Roboto'),
                    ),
                    subtitle: Text(
                      _isFr
                          ? 'Bordures épaissies et textes secondaires plus lisibles'
                          : 'Thicker card borders and higher secondary text contrast',
                      style: TextStyle(fontSize: 11.5, color: _textMuted, fontFamily: 'Roboto'),
                    ),
                    value: _highContrast,
                    onChanged: (val) => updateSetting(() => _highContrast = val),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: _accentText,
                    activeTrackColor: _accentText.withValues(alpha: 0.3),
                    title: Text(
                      _isFr ? 'Confirmation avant les appels (911 / 988 / 811)' : 'Confirm before calls (911 / 988 / 811)',
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: _textPrimary, fontFamily: 'Roboto'),
                    ),
                    subtitle: Text(
                      _isFr
                          ? 'Demande une confirmation avant de lancer un appel'
                          : 'Asks for confirmation before dialing a number',
                      style: TextStyle(fontSize: 11.5, color: _textMuted, fontFamily: 'Roboto'),
                    ),
                    value: _confirmEmergencyCalls,
                    onChanged: (val) => updateSetting(() => _confirmEmergencyCalls = val),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: _accentText,
                    activeTrackColor: _accentText.withValues(alpha: 0.3),
                    title: Text(
                      _isFr ? 'Mode Économie de données' : 'Low Data Mode',
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: _textPrimary, fontFamily: 'Roboto'),
                    ),
                    subtitle: Text(
                      _isFr
                          ? 'Désactive la synchronisation automatique en arrière-plan et réduit les requêtes réseau.'
                          : 'Disables automatic background network sync and reduces cellular data usage.',
                      style: TextStyle(fontSize: 11.5, color: _textMuted, fontFamily: 'Roboto'),
                    ),
                    value: _lowDataMode,
                    onChanged: (val) => updateSetting(() => _lowDataMode = val),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: _accentText,
                    activeTrackColor: _accentText.withValues(alpha: 0.3),
                    title: Text(
                      _isFr ? 'Mode Économie de batterie' : 'Low Battery Mode',
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: _textPrimary, fontFamily: 'Roboto'),
                    ),
                    subtitle: Text(
                      _isFr
                          ? 'Désactive la détection de secousse (capteur) et réduit les animations pour économiser l’énergie.'
                          : 'Disables shake detection sensor and reduces animations to save battery power.',
                      style: TextStyle(fontSize: 11.5, color: _textMuted, fontFamily: 'Roboto'),
                    ),
                    value: _lowBatteryMode,
                    onChanged: (val) {
                      updateSetting(() => _toggleLowBatteryMode(val));
                    },
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _accentText,
                      foregroundColor: _onAccent,
                      minimumSize: const Size(double.infinity, 44),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                    ),
                    onPressed: () => Navigator.pop(context),
                    child: Text(
                      _isFr ? 'FERMER' : 'DONE',
                      style: const TextStyle(fontWeight: FontWeight.w900, fontFamily: 'sans-serif-condensed'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final systemScale = MediaQuery.textScalerOf(context).scale(1.0);
    final effectiveScale = (systemScale * _textScaleFactor).clamp(0.85, 2.2);
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(effectiveScale),
      ),
      child: _hasAcceptedDisclaimer ? _buildMainScaffold() : _buildDisclaimerView(),
    );
  }

  Widget _buildPwaSmartAppBanner() {
    if (!kIsWeb || _hasDismissedPwaBanner) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      color: widget.isDark ? const Color(0xFF1C202B) : const Color(0xFFE9ECF2),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: CivicPalette.signalYellow.withOpacity(0.5),
            width: 1.2,
          ),
        ),
      ),
      child: Row(
        children: [
          InkWell(
            onTap: () async {
              setState(() => _hasDismissedPwaBanner = true);
              final prefs = await SharedPreferences.getInstance();
              await prefs.setBool('indexocial_pwa_banner_dismissed', true);
            },
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.all(4.0),
              child: Icon(Icons.close_rounded, size: 18, color: _textMuted),
            ),
          ),
          const SizedBox(width: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.asset(
              'assets/logo.png',
              width: 32,
              height: 32,
              fit: BoxFit.cover,
              errorBuilder: (ctx, err, stack) => GlobeWireframeIcon(size: 32, color: _accentText),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _isFr ? 'Application Native Android' : 'Native Android App',
                  style: TextStyle(
                    color: _textPrimary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  _isFr ? 'Sur Google Play • Gratuit' : 'On Google Play • Free',
                  style: TextStyle(
                    color: _textMuted,
                    fontSize: 11,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: CivicPalette.signalYellow,
              foregroundColor: CivicPalette.darkBg,
              elevation: 2,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            onPressed: () async {
              final url = Uri.parse('https://play.google.com/store/apps/details?id=com.iammithra.indexocial');
              if (await canLaunchUrl(url)) {
                await launchUrl(url, mode: LaunchMode.externalApplication);
              }
            },
            child: Text(
              _isFr ? 'Télécharger' : 'Download',
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMainScaffold() {
    final isDesktop = MediaQuery.of(context).size.width >= 960;

    return Scaffold(
      backgroundColor: _bg,
      floatingActionButton: ValueListenableBuilder<bool>(
        valueListenable: _showScrollToTopNotifier,
        builder: (context, show, _) {
          if (!show) return const SizedBox.shrink();
          return FloatingActionButton.small(
            elevation: 4,
            backgroundColor: _accentText,
            foregroundColor: _onAccent,
            shape: const CircleBorder(),
            onPressed: () {
              _mainScrollController.animateTo(
                0,
                duration: const Duration(milliseconds: 400),
                curve: Curves.easeOutCubic,
              );
            },
            tooltip: _isFr ? 'Retourner en haut' : 'Scroll to top',
            child: const Icon(Icons.arrow_upward_rounded, size: 20),
          );
        },
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (kIsWeb && !_hasDismissedPwaBanner) _buildPwaSmartAppBanner(),
            _buildTopNavBar(showSubtitle: true),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 800),
                  child: NotificationListener<ScrollNotification>(
                    onNotification: (notification) {
                      if (notification is ScrollUpdateNotification) {
                        final metrics = notification.metrics;
                        final total = _filteredResources.length;
                        if (metrics.maxScrollExtent - metrics.pixels <= 600 && _maxDisplayedItems < total) {
                          _maxDisplayedItems = min(_maxDisplayedItems + 40, total);
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (mounted) setState(() {});
                          });
                        }
                      }
                      return false;
                    },
                    child: RefreshIndicator(
                      color: _onAccent,
                      backgroundColor: _accentText,
                      onRefresh: () async {
                        await _loadCachedAndRemoteData(forceRemote: true);
                      },
                      child: CustomScrollView(
                        controller: _mainScrollController,
                        scrollCacheExtent: const ScrollCacheExtent.pixels(250),
                        physics: const AlwaysScrollableScrollPhysics(),
                        slivers: [
                        SliverPadding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          sliver: SliverToBoxAdapter(
                            child: RepaintBoundary(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _buildHeroWelcomeBanner(),
                                  const SizedBox(height: 16),
                                  _buildQuickEmergencyGrid(),
                                  if (_activeTab == NavTab.directory) ...[
                                    const SizedBox(height: 14),
                                    _buildWeatherAlertsSection(),
                                  ],
                                  const SizedBox(height: 18),
                                  if (_activeTab == NavTab.directory || _activeTab == NavTab.saved) ...[
                                    _buildSearchBar(),
                                    const SizedBox(height: 14),
                                    _buildHorizontalCategorySelector(),
                                    const SizedBox(height: 16),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                        if (_activeTab == NavTab.directory || _activeTab == NavTab.saved)
                          ..._buildDirectorySlivers(isDesktop)
                        else
                          SliverPadding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            sliver: SliverToBoxAdapter(
                              child: _buildActiveTabContent(isDesktop),
                            ),
                          ),
                        const SliverToBoxAdapter(
                          child: SizedBox(height: 80),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      ),
      bottomNavigationBar: _buildFloatingBottomNav(),
    );
  }

  // ==========================================================================
  // TOP BAR (SHARED BY DISCLAIMER & MAIN SCREEN)
  // ==========================================================================
  Widget _buildTopNavBar({required bool showSubtitle}) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: showSubtitle ? 12 : 16, vertical: showSubtitle ? 8 : 12),
      decoration: BoxDecoration(
        color: _bg,
        border: Border(bottom: BorderSide(color: _cardBorder, width: _highContrast ? 1.8 : 0.8)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _onLogoTapped,
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(7),
                    child: Image.asset(
                      'assets/logo.png',
                      width: 28,
                      height: 28,
                      fit: BoxFit.cover,
                      errorBuilder: (ctx, err, stack) => GlobeWireframeIcon(size: 28, color: _accentText),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'INDEXOCIAL // QC',
                          style: TextStyle(
                            fontFamily: 'sans-serif-condensed',
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: _accentText,
                            letterSpacing: -0.5,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (showSubtitle)
                          Text(
                            _isFr ? 'Répertoire d’aide sociale Québec' : 'Quebec Social Aid Directory',
                            style: TextStyle(fontSize: 10, color: _textMuted, fontWeight: FontWeight.w600, fontFamily: 'Roboto'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => setState(() {
                  _isFr = !_isFr;
                  _directoryFiltersDirty = true;
                  _savedFiltersDirty = true;
                }),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: _cardBg,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: _cardBorder, width: _cardBorderWidth),
                  ),
                  child: Text(
                    _isFr ? 'EN' : 'FR',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: _textPrimary, fontFamily: 'Roboto'),
                  ),
                ),
              ),
              if (_lowDataMode) ...[
                const SizedBox(width: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
                  decoration: BoxDecoration(
                    color: _accentText.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: _accentText.withValues(alpha: 0.5)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.bolt_rounded, size: 12, color: _accentText),
                      const SizedBox(width: 2),
                      Text(
                        _isFr ? 'ÉCO DATA' : 'LOW DATA',
                        style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900, color: _accentText, fontFamily: 'sans-serif-condensed'),
                      ),
                    ],
                  ),
                ),
              ],
              if (_lowBatteryMode) ...[
                const SizedBox(width: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
                  decoration: BoxDecoration(
                    color: CivicPalette.vermilion.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: CivicPalette.vermilion.withValues(alpha: 0.5)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.battery_saver_rounded, size: 12, color: CivicPalette.vermilion),
                      const SizedBox(width: 2),
                      Text(
                        _isFr ? 'ÉCO BATT' : 'LOW BATT',
                        style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900, color: CivicPalette.vermilion, fontFamily: 'sans-serif-condensed'),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(width: 4),
              InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: _quickHideEmergency,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                  decoration: BoxDecoration(
                    color: CivicPalette.vermilion,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    '✕ HIDE',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      fontFamily: 'sans-serif-condensed',
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ==========================================================================
  // DISCLAIMER ONBOARDING VIEW
  // ==========================================================================
  Widget _buildDisclaimerView() {
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: Column(
          children: [
            _buildTopNavBar(showSubtitle: false),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _isFr
                          ? 'Avis important et conditions d\'utilisation — Indexocial'
                          : 'Important Notice & Terms of Use — Indexocial',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: _textPrimary,
                        fontFamily: 'sans-serif-condensed',
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _isFr
                          ? 'Bienvenue sur Indexocial. Avant d\'accéder au répertoire des ressources communautaires et sociales, veuillez lire attentivement et accepter les conditions suivantes :'
                          : 'Welcome to Indexocial. Before accessing the community and social services directory, please carefully read and accept the following terms:',
                      style: TextStyle(fontSize: 13, color: _textMuted, height: 1.4, fontFamily: 'Roboto'),
                    ),
                    const SizedBox(height: 16),
                    _buildDisclaimerSection(
                      title: _isFr
                          ? '1. En cas d\'urgence vitale ou de crise immédiate'
                          : '1. In Case of Emergency or Immediate Crisis',
                      body: _isFr
                          ? 'Indexocial est un outil d\'orientation et d\'information, pas un service d\'intervention d\'urgence. Si vous ou une personne de votre entourage êtes en danger immédiat, en détresse psychologique aiguë ou nécessitez des soins médicaux urgents, fermez cette application et composez immédiatement le 911 (ou le 988 pour la ligne d\'aide en cas de crise de suicide, ou le 811 pour Info-Santé / Info-Social au Québec).'
                          : 'Indexocial is an informational and referral directory, not an emergency response service. If you or someone around you is in immediate danger, experiencing acute psychological distress, or requires urgent medical attention, close this app and immediately call 911 (or 988 for the Suicide Crisis Helpline, or 811 for Info-Santé / Info-Social in Quebec).',
                    ),
                    _buildDisclaimerSection(
                      title: _isFr
                          ? '2. Exactitude et mise à jour des informations'
                          : '2. Accuracy and Updates of Information',
                      body: _isFr
                          ? 'Les informations présentées dans Indexocial (horaires, critères d\'admissibilité, disponibilité des places, adresses, numéros de téléphone et informations transmises par des intervenants ou organismes) sont fournies à titre indicatif. Les services évoluent rapidement : contactez toujours la ressource par téléphone avant de vous déplacer.'
                          : 'The information provided in Indexocial (opening hours, eligibility criteria, spot availability, addresses, phone numbers, and updates shared by community workers or organizations) is for informational purposes only. Services change rapidly: always call ahead before traveling.',
                    ),
                    _buildDisclaimerSection(
                      title: _isFr
                          ? '3. Absence de représentation gouvernementale et indépendance'
                          : '3. No Government Representation & Independence',
                      body: _isFr
                          ? 'Indexocial est une initiative indépendante et ne représente aucun gouvernement ni organisme public (notamment le gouvernement du Québec ou du Canada). L’application n’est pas affiliée aux organismes ni aux ministères mentionnés et ne fournit ni ne traite aucun service gouvernemental officiel. Les informations publiques proviennent de sources officielles telles que quebec.ca, tal.gouv.qc.ca et canada.ca.'
                          : 'Indexocial is an independent application and does not represent any government entity or public body (including the Government of Quebec or Canada). The app is not affiliated with listed organizations or government ministries and does not provide or process official government services. Public information references official sources such as quebec.ca, tal.gouv.qc.ca, and canada.ca.',
                    ),
                    _buildDisclaimerSection(
                      title: _isFr ? '4. Absence de conseils professionnels' : '4. No Professional Advice',
                      body: _isFr
                          ? 'Le contenu disponible sur Indexocial ne constitue en aucun cas un avis médical, juridique, psychologique ou financier. L\'application ne remplace pas l\'accompagnement d\'un professionnel de la santé ou d\'un travailleur social qualifié.'
                          : 'The content available on Indexocial does not constitute medical, legal, psychological, or financial advice. This app is not a substitute for support from a qualified healthcare professional or social worker.',
                    ),
                    _buildDisclaimerSection(
                      title: _isFr
                          ? '5. Protection de la vie privée et chiffrement local'
                          : '5. Privacy Protection & Local Encryption',
                      body: _isFr
                          ? 'Vos recherches, favoris, notes et mémos vocaux restent stockés localement sur votre appareil. Vous pouvez chiffrer individuellement vos notes et mémos vocaux avec un NIP unique à 4 chiffres (100 % hors ligne, aucune récupération possible en cas d’oubli : seule la suppression des éléments chiffrés réinitialise le coffre). Lorsque vous quittez l\'application pour visiter un site externe ou appeler un organisme, les politiques de confidentialité de ces tiers s\'appliquent.'
                          : 'Your searches, favorites, notes, and voice recordings stay stored locally on your device. You may individually encrypt notes and voice memos with a single 4-digit PIN (100% offline, no recovery if forgotten: only permanently deleting encrypted items resets the vault). Once you leave the app to visit an external website or call an organization, those third parties\' privacy policies apply.',
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: _openPrivacyPolicyModal,
                        icon: Icon(Icons.privacy_tip_rounded, size: 16, color: _accentText),
                        label: Text(
                          _isFr
                              ? 'Consulter la politique de confidentialité complète'
                              : 'View full privacy policy',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: _accentText,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _cardBg,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: _disclaimerChecked ? _accentText : _cardBorder,
                          width: _cardBorderWidth,
                        ),
                      ),
                      child: Row(
                        children: [
                          Checkbox(
                            value: _disclaimerChecked,
                            activeColor: _accentText,
                            checkColor: _onAccent,
                            onChanged: (val) => setState(() => _disclaimerChecked = val ?? false),
                          ),
                          Expanded(
                            child: GestureDetector(
                              onTap: () => setState(() => _disclaimerChecked = !_disclaimerChecked),
                              child: Text(
                                _isFr
                                    ? 'J\'ai lu et compris ces conditions. Je reconnais qu\'Indexocial est une application indépendante non gouvernementale et ne remplace pas les services d\'urgence.'
                                    : 'I have read and understood these terms. I acknowledge that Indexocial is an independent non-government app and does not replace emergency services.',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _textPrimary, height: 1.35, fontFamily: 'Roboto'),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _disclaimerChecked ? _accentText : _cardBorder,
                        foregroundColor: _disclaimerChecked ? _onAccent : _textMuted,
                        minimumSize: const Size(double.infinity, 50),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                      ),
                      onPressed: _disclaimerChecked ? _acceptDisclaimer : null,
                      child: Text(
                        _isFr ? 'Accepter et continuer' : 'Accept and Continue',
                        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13, fontFamily: 'sans-serif-condensed'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDisclaimerSection({required String title, required String body}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _cardBorder, width: _cardBorderWidth),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900, color: _accentText, fontFamily: 'Roboto')),
          const SizedBox(height: 4),
          Text(body, style: TextStyle(fontSize: 12.5, color: _textMuted, height: 1.35, fontFamily: 'Roboto')),
        ],
      ),
    );
  }

  // ==========================================================================
  // HERO BANNER & QUICK EMERGENCY GRID
  // ==========================================================================
  Widget _buildHeroWelcomeBanner() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _cardBorder, width: _cardBorderWidth),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 12, offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(width: 8, height: 8, decoration: BoxDecoration(color: _accentText, shape: BoxShape.circle)),
              const SizedBox(width: 8),
              Text(
                _isFr ? 'ACCÈS DIRECT • INDÉPENDANT' : 'DIRECT ACCESS • INDEPENDENT',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: _accentText, letterSpacing: 1.0, fontFamily: 'Roboto'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          RichText(
            text: TextSpan(
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: _textPrimary, height: 1.15, fontFamily: 'sans-serif-condensed'),
              children: [
                TextSpan(text: _isFr ? 'L’AIDE SOCIALE À VOTRE ' : 'SOCIAL SUPPORT AT YOUR '),
                TextSpan(text: _isFr ? 'PORTÉE.' : 'FINGERTIPS.', style: TextStyle(color: _accentText)),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _isFr
                ? 'Lignes d’urgence, refuges, soutien psychosocial et défense des droits au Québec.'
                : 'Emergency lines, shelters, mental health, and advocacy in Quebec.',
            style: TextStyle(fontSize: 13, color: _textMuted, height: 1.35, fontFamily: 'Roboto'),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickEmergencyGrid() {
    final cells = [
      ('911', _isFr ? 'URGENCE' : 'EMERGENCY', 'tel:911', CivicPalette.vermilion),
      ('811', 'INFO-SOCIAL', 'tel:811', _accentText),
      ('988', 'SUICIDE', 'tel:988', _accentText),
      ('211', _isFr ? 'REFUGES & AID' : 'COMMUNITY AID', 'tel:211', _textPrimary),
    ];

    return Row(
      children: List.generate(cells.length, (idx) {
        final item = cells[idx];
        return Expanded(
          child: Container(
            margin: EdgeInsets.only(right: idx < cells.length - 1 ? 8 : 0),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => _launchUri(item.$3),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
                decoration: BoxDecoration(
                  color: _cardBg,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _cardBorder, width: _cardBorderWidth),
                ),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(color: item.$4.withValues(alpha: 0.15), shape: BoxShape.circle),
                      child: Icon(Icons.phone_in_talk_rounded, color: item.$4, size: 16),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      item.$1,
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: _textPrimary, fontFamily: 'sans-serif-condensed'),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.$2,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: _textMuted, fontFamily: 'Roboto'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  // ==========================================================================
  // SEARCH & CATEGORIES
  // ==========================================================================
  Widget _buildSearchBar() {
    final isSavedTab = _activeTab == NavTab.saved;
    final controller = isSavedTab ? _savedSearchController : _searchController;
    final query = isSavedTab ? _savedSearchQuery : _searchQuery;

    return Container(
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: _cardBorder, width: _cardBorderWidth),
      ),
      child: Row(
        children: [
          const SizedBox(width: 16),
          Icon(Icons.search_rounded, color: _textMuted, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: (v) {
                _searchDebounce?.cancel();
                _searchDebounce = Timer(const Duration(milliseconds: 250), () {
                  if (mounted) {
                    setState(() {
                      if (isSavedTab) {
                        _savedSearchQuery = v;
                        _savedFiltersDirty = true;
                      } else {
                        _searchQuery = v;
                        _directoryFiltersDirty = true;
                      }
                    });
                  }
                });
              },
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _textPrimary, fontFamily: 'Roboto'),
              decoration: InputDecoration(
                hintText: isSavedTab
                    ? (_isFr ? 'Rechercher dans mes favoris...' : 'Search in my saved contacts...')
                    : (_isFr ? 'Rechercher refuge, 811, organisme...' : 'Search shelter, 811, service...'),
                hintStyle: TextStyle(color: _textMuted, fontSize: 13, fontFamily: 'Roboto'),
                fillColor: Colors.transparent,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),
          if (query.isNotEmpty)
            IconButton(
              icon: Icon(Icons.close_rounded, size: 18, color: _textMuted),
              onPressed: () {
                controller.clear();
                setState(() {
                  if (isSavedTab) {
                    _savedSearchQuery = '';
                    _savedFiltersDirty = true;
                  } else {
                    _searchQuery = '';
                    _directoryFiltersDirty = true;
                  }
                });
              },
            )
          else
            Container(
              margin: const EdgeInsets.only(right: 6),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(color: _accentText, borderRadius: BorderRadius.circular(22)),
              child: Text(
                _isFr ? 'FILTRER' : 'FILTER',
                style: TextStyle(color: _onAccent, fontWeight: FontWeight.w900, fontSize: 11.5, fontFamily: 'sans-serif-condensed'),
              ),
            ),
        ],
      ),
    );
  }

  void _scrollCategories(bool right) {
    if (!_categoryScrollController.hasClients) return;
    final target = _categoryScrollController.offset + (right ? 220 : -220);
    final maxScroll = _categoryScrollController.position.maxScrollExtent;
    _categoryScrollController.animateTo(
      target.clamp(0.0, maxScroll),
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOutCubic,
    );
  }

  Widget _buildHorizontalCategorySelector() {
    final isSavedTab = _activeTab == NavTab.saved;
    final selectedCat = isSavedTab ? _savedSelectedCategory : _selectedCategory;

    Widget listView = SizedBox(
      height: 40,
      child: ListView.builder(
        controller: _categoryScrollController,
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: kCategories.length,
        itemBuilder: (context, idx) {
          final cat = kCategories[idx];
          final selected = selectedCat == cat.id;
          return Container(
            margin: EdgeInsets.only(right: idx < kCategories.length - 1 ? 8 : 0),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () {
                setState(() {
                  if (isSavedTab) {
                    _savedSelectedCategory = cat.id;
                    _savedFiltersDirty = true;
                  } else {
                    _selectedCategory = cat.id;
                    _directoryFiltersDirty = true;
                  }
                });
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: selected ? _accentText : _cardBg,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: selected ? _accentText : _cardBorder,
                    width: _cardBorderWidth,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(cat.icon, size: 15, color: selected ? _onAccent : _textMuted),
                    const SizedBox(width: 6),
                    Text(
                      cat.label(_isFr),
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: selected ? _onAccent : _textPrimary,
                        fontFamily: 'Roboto',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );

    if (kIsWeb) {
      return ListenableBuilder(
        listenable: _categoryScrollController,
        builder: (context, child) {
          final hasPosition = _categoryScrollController.hasClients &&
              _categoryScrollController.position.hasContentDimensions;
          final offset = hasPosition ? _categoryScrollController.offset : 0.0;
          final maxScroll = hasPosition ? _categoryScrollController.position.maxScrollExtent : 1.0;
          final canScrollLeft = hasPosition && offset > 2.0;
          final canScrollRight = !hasPosition || (maxScroll > 2.0 && offset < maxScroll - 2.0);

          return Row(
            children: [
              AnimatedSize(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                child: canScrollLeft
                    ? Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: _buildCategoryScrollArrow(
                          isRight: false,
                          onTap: () => _scrollCategories(false),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
              Expanded(
                child: ShaderMask(
                  shaderCallback: (Rect bounds) {
                    return LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [
                        canScrollLeft ? Colors.transparent : Colors.black,
                        Colors.black,
                        Colors.black,
                        canScrollRight ? Colors.transparent : Colors.black,
                      ],
                      stops: const [0.0, 0.05, 0.95, 1.0],
                    ).createShader(bounds);
                  },
                  blendMode: BlendMode.dstIn,
                  child: child!,
                ),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                child: canScrollRight
                    ? Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: _buildCategoryScrollArrow(
                          isRight: true,
                          onTap: () => _scrollCategories(true),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          );
        },
        child: listView,
      );
    }

    return listView;
  }

  Widget _buildCategoryScrollArrow({
    required bool isRight,
    required VoidCallback onTap,
  }) {
    return Material(
      color: _cardBg,
      shape: CircleBorder(
        side: BorderSide(color: _cardBorder, width: _cardBorderWidth),
      ),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Tooltip(
          message: isRight
              ? (_isFr ? 'Défiler vers la droite' : 'Scroll right')
              : (_isFr ? 'Défiler vers la gauche' : 'Scroll left'),
          child: SizedBox(
            width: 32,
            height: 32,
            child: Icon(
              isRight ? Icons.chevron_right_rounded : Icons.chevron_left_rounded,
              color: _accentText,
              size: 20,
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================================================
  // BOTTOM NAV & TAB SWITCHER
  // ==========================================================================
  Widget _buildFloatingBottomNav() {
    final navItems = [
      (NavTab.directory, Icons.home_rounded, _isFr ? 'Accueil' : 'Home'),
      (NavTab.saved, Icons.bookmark_rounded, _isFr ? 'Favoris' : 'Saved'),
      (NavTab.notes, Icons.note_alt_rounded, _isFr ? 'Notes' : 'Notes'),
      (NavTab.docs, Icons.folder_rounded, _isFr ? 'Guides' : 'Docs'),
      (NavTab.more, Icons.more_horiz_rounded, _isFr ? 'Plus' : 'More'),
    ];

    return SafeArea(
      bottom: true,
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          color: widget.isDark ? const Color(0xFF16181E) : Colors.white,
          borderRadius: BorderRadius.circular(32),
          border: Border.all(color: _cardBorder, width: _cardBorderWidth),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 16, offset: const Offset(0, 6)),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: navItems.map((item) {
            final active = _activeTab == item.$1;
            return InkWell(
              borderRadius: BorderRadius.circular(24),
              onTap: () => setState(() => _activeTab = item.$1),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: EdgeInsets.symmetric(horizontal: active ? 14 : 10, vertical: 8),
                decoration: BoxDecoration(
                  color: active ? _accentText : Colors.transparent,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Row(
                  children: [
                    Icon(item.$2, size: 20, color: active ? _onAccent : _textMuted),
                    if (active) ...[
                      const SizedBox(width: 6),
                      Text(
                        item.$3,
                        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, color: _onAccent, fontFamily: 'Roboto'),
                      ),
                    ],
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildActiveTabContent(bool isDesktop) {
    switch (_activeTab) {
      case NavTab.notes:
        return _buildPersonalNotesView();
      case NavTab.docs:
        return _buildUsefulDocsView();
      case NavTab.more:
        return _buildMoreView();
      case NavTab.directory:
      case NavTab.saved:
        return const SizedBox.shrink();
    }
  }

  // ==========================================================================
  // DIRECTORY & CARDS
  // ==========================================================================
  Widget _buildHomeFilterSection() {
    final activeCount = _wizardCatIds.length + (_wizardRegions.isNotEmpty ? 1 : 0);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: activeCount > 0 ? _accentText : _cardBorder,
          width: activeCount > 0 ? 2.0 : _cardBorderWidth,
        ),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 8, offset: const Offset(0, 3)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _showFilterOptions ? _accentText : _bg,
                    foregroundColor: _showFilterOptions ? _onAccent : _textPrimary,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                      side: BorderSide(
                        color: _showFilterOptions ? _accentText : _cardBorder,
                        width: _cardBorderWidth,
                      ),
                    ),
                  ),
                  onPressed: () => setState(() => _showFilterOptions = !_showFilterOptions),
                  icon: Icon(
                    _showFilterOptions ? Icons.filter_alt_off_rounded : Icons.filter_alt_rounded,
                    size: 18,
                    color: _showFilterOptions ? _onAccent : _accentText,
                  ),
                  label: Text(
                    activeCount > 0
                        ? (_isFr ? 'Filtres ($activeCount)' : 'Filters ($activeCount)')
                        : (_isFr ? 'Filtres' : 'Filters'),
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 12,
                      fontFamily: 'sans-serif-condensed',
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _wizardRegions.isNotEmpty && !_wizardRegions.contains(kQuebecRegions.first)
                      ? _accentText
                      : _bg,
                  foregroundColor: _wizardRegions.isNotEmpty && !_wizardRegions.contains(kQuebecRegions.first)
                      ? _onAccent
                      : _textPrimary,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: BorderSide(
                      color: _wizardRegions.isNotEmpty && !_wizardRegions.contains(kQuebecRegions.first)
                          ? _accentText
                          : _cardBorder,
                      width: _cardBorderWidth,
                    ),
                  ),
                ),
                onPressed: _detectUserRegionForWizard,
                icon: _isLocatingWizardRegion
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: _accentText),
                      )
                    : Icon(
                        Icons.my_location_rounded,
                        size: 18,
                        color: _wizardRegions.isNotEmpty && !_wizardRegions.contains(kQuebecRegions.first)
                            ? _onAccent
                            : _accentText,
                      ),
                label: Text(
                  _isFr ? 'MON SECTEUR (GPS)' : 'MY SECTOR (GPS)',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 11.5,
                    fontFamily: 'sans-serif-condensed',
                  ),
                ),
              ),
              if (activeCount > 0) ...[
                const SizedBox(width: 6),
                TextButton(
                  style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(36, 30)),
                  onPressed: () => setState(() {
                    _wizardCatIds.clear();
                    _wizardRegions.clear();
                    _directoryFiltersDirty = true;
                  }),
                  child: Text(
                    _isFr ? 'Effacer' : 'Clear',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: _accentText),
                  ),
                ),
              ],
            ],
          ),
          if (_showFilterOptions) ...[
            const SizedBox(height: 14),
            Text(
              _isFr ? 'Par catégories :' : 'By categories:',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: _textPrimary, fontFamily: 'Roboto'),
            ),
            const SizedBox(height: 6),
            _buildCategoryChecklist(
              maxHeight: 140,
              selectedIds: _wizardCatIds,
              onChanged: (id, checked) {
                setState(() {
                  if (checked) {
                    _wizardCatIds.add(id);
                  } else {
                    _wizardCatIds.remove(id);
                  }
                  _directoryFiltersDirty = true;
                });
              },
            ),
            const SizedBox(height: 12),
            Text(
              _isFr ? 'Par région :' : 'By region:',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: _textPrimary, fontFamily: 'Roboto'),
            ),
            const SizedBox(height: 6),
            _buildWizardRegionMenu(),
          ],
        ],
      ),
    );
  }

  List<Widget> _buildDirectorySlivers(bool isDesktop) {
    final items = _filteredResources;
    final hasActiveFilter = _searchQuery.trim().isNotEmpty || (_activeTab == NavTab.directory && (_selectedCategory != 'ALL' || _wizardCatIds.isNotEmpty || _wizardRegions.isNotEmpty));

    return [
      if (_activeTab == NavTab.saved)
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverToBoxAdapter(
            child: _buildSavedGroupControlSection(),
          ),
        ),
      if (_activeTab == NavTab.directory)
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: _buildHomeFilterSection(),
            ),
          ),
        ),
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        sliver: SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _activeTab == NavTab.saved
                      ? (_isFr ? 'CONTACTS SAUVEGARDÉS (${items.length})' : 'SAVED CONTACTS (${items.length})')
                      : (_isFr ? 'RÉPERTOIRE (${items.length})' : 'DIRECTORY (${items.length})'),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    color: _textPrimary,
                    letterSpacing: 0.5,
                    fontFamily: 'sans-serif-condensed',
                  ),
                ),
                if (_activeTab == NavTab.saved)
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _accentText,
                      foregroundColor: _onAccent,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      minimumSize: const Size(0, 32),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: _openAddResourceSheet,
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: Text(
                      _isFr ? 'AJOUTER RESSOURCE' : 'ADD RESOURCE',
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w900,
                        fontFamily: 'sans-serif-condensed',
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      if (items.isEmpty)
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverToBoxAdapter(
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: _cardBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: _cardBorder, width: _cardBorderWidth),
              ),
              child: Column(
                children: [
                  Icon(
                    _activeTab == NavTab.saved && !hasActiveFilter
                        ? Icons.bookmark_border_rounded
                        : Icons.search_off_rounded,
                    size: 40,
                    color: _textMuted,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _activeTab == NavTab.saved && !hasActiveFilter
                        ? (_isFr ? 'Vos favoris seront visibles ici.' : 'Your favorites will be visible here.')
                        : (_isFr ? 'Aucune ressource trouvée.' : 'No resource found.'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: _textPrimary, fontFamily: 'Roboto'),
                  ),
                  if (_activeTab == NavTab.saved && !hasActiveFilter) ...[
                    const SizedBox(height: 14),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _accentText,
                        foregroundColor: _onAccent,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      ),
                      onPressed: _openAddResourceSheet,
                      icon: const Icon(Icons.add_location_alt_rounded, size: 18),
                      label: Text(
                        _isFr ? 'Ajouter une ressource locale' : 'Add local resource',
                        style: const TextStyle(fontWeight: FontWeight.w900, fontFamily: 'sans-serif-condensed'),
                      ),
                    ),
                  ],
                  if (hasActiveFilter) ...[
                    const SizedBox(height: 12),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _accentText,
                        foregroundColor: _onAccent,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                      ),
                      onPressed: _resetFilters,
                      child: Text(_isFr ? 'Réinitialiser les filtres' : 'Reset filters', style: const TextStyle(fontWeight: FontWeight.w900)),
                    ),
                  ],
                ],
              ),
            ),
          ),
        )
      else
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverList.builder(
            addAutomaticKeepAlives: false,
            addRepaintBoundaries: false,
            itemCount: items.length > _maxDisplayedItems ? _maxDisplayedItems : items.length,
            itemBuilder: (context, idx) {
              final item = items[idx];
              return KeyedSubtree(
                key: ValueKey(item.id),
                child: _buildResourceCard(item),
              );
            },
          ),
        ),
    ];
  }

  Widget _buildResourceCard(SocialResource item) {
    final isSaved = _savedIds.contains(item.id);
    final hasValidPhone = item.hasValidPhone;
    final cleanPhone = item.cleanPhone;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _cardBorder, width: _cardBorderWidth),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    ...item.categoryIds.map((cId) {
                      final catObj = kCategoryMap[cId] ?? kCategories.first;
                      if (catObj.id == 'ALL') return const SizedBox.shrink();
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                        decoration: BoxDecoration(
                          color: _accentText.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: _accentText.withValues(alpha: 0.4)),
                        ),
                        child: Text(
                          catObj.label(_isFr),
                          style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900, color: _accentText, fontFamily: 'Roboto'),
                        ),
                      );
                    }),
                    if (item.isCustom)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                        decoration: BoxDecoration(
                          color: CivicPalette.vermilion.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: CivicPalette.vermilion.withValues(alpha: 0.4)),
                        ),
                        child: Text(
                          _isFr ? 'PERSO' : 'CUSTOM',
                          style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: CivicPalette.vermilion, fontFamily: 'Roboto'),
                        ),
                      ),
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (item.isCustom) ...[
                    IconButton(
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                      icon: Icon(Icons.edit_rounded, color: _accentText, size: 19),
                      onPressed: () => _openEditResourceSheet(item),
                      tooltip: _isFr ? 'Modifier ma ressource' : 'Edit my resource',
                    ),
                    IconButton(
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                      icon: const Icon(Icons.delete_outline_rounded, color: CivicPalette.vermilion, size: 19),
                      onPressed: () => _confirmDeleteCustomResource(item),
                      tooltip: _isFr ? 'Supprimer ma ressource' : 'Delete my resource',
                    ),
                  ],
                  if (isSaved)
                    IconButton(
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                      icon: Icon(Icons.folder_open_rounded, color: _accentText, size: 19),
                      onPressed: () => _openAssignGroupSheet(item),
                      tooltip: _isFr ? 'Classer dans un groupe' : 'Assign to group',
                    ),
                  IconButton(
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                    tooltip: isSaved
                        ? (_isFr ? 'Retirer des favoris' : 'Remove from saved')
                        : (_isFr ? 'Enregistrer en favori' : 'Save bookmark'),
                    icon: Icon(
                      isSaved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                      color: isSaved ? _accentText : _textMuted,
                      size: 19,
                    ),
                    onPressed: () => _toggleSave(item.id),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            item.name(_isFr),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w900, color: _textPrimary, fontFamily: 'Roboto'),
          ),
          const SizedBox(height: 2),
          Text(
            item.desc(_isFr),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11.5, color: _textMuted, height: 1.25, fontFamily: 'Roboto'),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () => _openMap(item.address),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.location_on_rounded, color: _accentText, size: 14),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(
                          item.address,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: _accentText,
                            decoration: TextDecoration.underline,
                            fontFamily: 'Roboto',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: hasValidPhone ? _accentText : _cardBorder,
                    foregroundColor: hasValidPhone ? _onAccent : _textMuted,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    minimumSize: const Size(0, 34),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: hasValidPhone ? () => _launchUri('tel:$cleanPhone') : null,
                  icon: Icon(Icons.phone_rounded, size: 15, color: hasValidPhone ? _onAccent : _textMuted),
                  label: Text(
                    hasValidPhone ? item.phone : (_isFr ? 'Aucun téléphone' : 'No phone'),
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 11.5,
                      color: hasValidPhone ? _onAccent : _textMuted,
                      fontFamily: 'sans-serif-condensed',
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              _buildMiniActionButton(
                icon: Icons.share_rounded,
                onTap: () => _shareResource(item),
                tooltip: _isFr ? 'Partager' : 'Share',
              ),
              const SizedBox(width: 4),
              _buildMiniActionButton(
                icon: Icons.language_rounded,
                onTap: () => _launchUri(item.website),
                tooltip: _isFr ? 'Site Web' : 'Website',
              ),
              const SizedBox(width: 4),
              _buildMiniActionButton(
                icon: Icons.qr_code_2_rounded,
                onTap: () => _showContactQRCode(item),
                tooltip: _isFr ? 'QR Code' : 'QR Code',
              ),
              const SizedBox(width: 4),
              _buildMiniActionButton(
                icon: Icons.report_problem_outlined,
                onTap: () => _showReportIssueDialog(item),
                tooltip: _isFr ? 'Signaler' : 'Report',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMiniActionButton({required IconData icon, required VoidCallback onTap, String? tooltip}) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Tooltip(
        message: tooltip ?? '',
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: _bg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _cardBorder, width: _cardBorderWidth),
          ),
          child: Icon(icon, size: 16, color: _textPrimary),
        ),
      ),
    );
  }

  Widget _buildCategoryChecklist({
    required double maxHeight,
    required Set<String> selectedIds,
    required void Function(String id, bool checked) onChanged,
  }) {
    return Container(
      constraints: BoxConstraints(maxHeight: maxHeight),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _cardBorder, width: _cardBorderWidth),
      ),
      child: RawScrollbar(
        thumbColor: _accentText,
        radius: const Radius.circular(8),
        thickness: 4,
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: 2),
          children: kCategories.where((c) => c.id != 'ALL').map((c) {
            final checked = selectedIds.contains(c.id);
            return CheckboxListTile(
              dense: true,
              visualDensity: VisualDensity.compact,
              value: checked,
              activeColor: _accentText,
              checkColor: _onAccent,
              secondary: Icon(c.icon, size: 16, color: checked ? _accentText : _textMuted),
              title: Text(
                c.label(_isFr),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: checked ? FontWeight.w800 : FontWeight.w600,
                  color: _textPrimary,
                  fontFamily: 'Roboto',
                ),
              ),
              onChanged: (val) => onChanged(c.id, val ?? false),
            );
          }).toList(),
        ),
      ),
    );
  }

  String _formatRegionDisplay(String reg) {
    if (!_isFr && reg.contains('PROVINCIAL (TOUT LE QUÉBEC)')) {
      return 'PROVINCIAL (ALL QUEBEC)';
    }
    return reg;
  }

  Widget _buildWizardRegionMenu() {
    return Container(
      constraints: const BoxConstraints(maxHeight: 140),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _cardBorder, width: _cardBorderWidth),
      ),
      child: RawScrollbar(
        thumbColor: _accentText,
        radius: const Radius.circular(8),
        thickness: 4,
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: 2),
          children: kQuebecRegions.map((reg) {
            final checked = _wizardRegions.contains(reg);
            return CheckboxListTile(
              dense: true,
              visualDensity: VisualDensity.compact,
              value: checked,
              activeColor: _accentText,
              checkColor: _onAccent,
              secondary: Icon(Icons.location_on_rounded, size: 16, color: checked ? _accentText : _textMuted),
              title: Text(
                _formatRegionDisplay(reg),
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: checked ? FontWeight.w800 : FontWeight.w600,
                  color: _textPrimary,
                  fontFamily: 'Roboto',
                ),
              ),
              onChanged: (isChecked) {
                setState(() {
                  if (isChecked == true) {
                    if (reg == kQuebecRegions.first) {
                      _wizardRegions = {kQuebecRegions.first};
                    } else {
                      _wizardRegions
                        ..remove(kQuebecRegions.first)
                        ..add(reg);
                    }
                  } else {
                    _wizardRegions.remove(reg);
                  }
                  _directoryFiltersDirty = true;
                });
              },
            );
          }).toList(),
        ),
      ),
    );
  }

  // ==========================================================================
  // PERSONAL NOTES & DICTAPHONE VIEW
  // ==========================================================================
  Widget _buildPersonalNotesView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(_isFr ? 'Carnet De Notes & Mémos Vocaux' : 'Personal Notes & Voice Memos',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: _textPrimary, fontFamily: 'Roboto')),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: _isRecordingAudio ? CivicPalette.vermilion : _cardBorder,
              width: _cardBorderWidth,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: _isRecordingAudio
                          ? CivicPalette.vermilion.withValues(alpha: 0.2)
                          : _accentText.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      _isRecordingAudio ? Icons.mic_rounded : Icons.mic_none_rounded,
                      color: _isRecordingAudio ? CivicPalette.vermilion : _accentText,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_isFr ? 'Dictaphone d’Urgence (Mémo Vocal)' : 'Emergency Dictaphone (Voice Memo)',
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: _textPrimary, fontFamily: 'Roboto')),
                        const SizedBox(height: 2),
                        Text(_isFr ? 'Stocké localement sur l’appareil en toute confidentialité' : 'Stored locally on your device in full privacy',
                            style: TextStyle(fontSize: 12, color: _textMuted, fontFamily: 'Roboto')),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (_isRecordingAudio) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(width: 10, height: 10, decoration: const BoxDecoration(color: CivicPalette.vermilion, shape: BoxShape.circle)),
                    const SizedBox(width: 8),
                    Text(
                      'ENREGISTREMENT EN COURS : ${_recordSeconds.toString().padLeft(2, '0')}s',
                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: CivicPalette.vermilion, fontFamily: 'sans-serif-condensed'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: CivicPalette.vermilion,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(double.infinity, 44),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  ),
                  onPressed: _stopVoiceRecording,
                  icon: const Icon(Icons.stop_rounded, size: 18),
                  label: Text(_isFr ? 'ARRÊTER ET ENREGISTRER LE MÉMO' : 'STOP & SAVE MEMO',
                      style: const TextStyle(fontWeight: FontWeight.w900, fontFamily: 'sans-serif-condensed')),
                ),
              ] else
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _accentText,
                    foregroundColor: _onAccent,
                    minimumSize: const Size(double.infinity, 44),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  ),
                  onPressed: _startVoiceRecording,
                  icon: const Icon(Icons.mic_rounded, size: 18),
                  label: Text(_isFr ? 'DÉMARRER UN MÉMO VOCAL' : 'START VOICE MEMO',
                      style: const TextStyle(fontWeight: FontWeight.w900, fontFamily: 'sans-serif-condensed')),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: _cardBorder, width: _cardBorderWidth),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _noteTitleController,
                style: TextStyle(fontWeight: FontWeight.bold, color: _textPrimary, fontFamily: 'Roboto'),
                decoration: InputDecoration(
                  hintText: _isFr ? 'Titre de la note écrite...' : 'Written note title...',
                  hintStyle: TextStyle(color: _textMuted, fontSize: 13, fontFamily: 'Roboto'),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _noteBodyController,
                maxLines: 3,
                style: TextStyle(color: _textPrimary, fontSize: 13.5, fontFamily: 'Roboto'),
                decoration: InputDecoration(
                  hintText: _isFr ? 'Détails, dates, numéros de dossier...' : 'Details, dates, case numbers...',
                  hintStyle: TextStyle(color: _textMuted, fontSize: 13, fontFamily: 'Roboto'),
                ),
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _bg,
                  foregroundColor: _textPrimary,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(color: _cardBorder, width: _cardBorderWidth),
                  ),
                ),
                onPressed: _addPersonalNote,
                icon: const Icon(Icons.save_rounded, size: 18),
                label: Text(_isFr ? 'Enregistrer la note écrite' : 'Save written note',
                    style: const TextStyle(fontWeight: FontWeight.w900, fontFamily: 'sans-serif-condensed')),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                _isFr ? 'Mes Notes & Mémos (${_notes.length})' : 'My Notes & Memos (${_notes.length})',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: _textPrimary,
                  fontFamily: 'Roboto',
                ),
              ),
            ),
            if (_notes.isNotEmpty)
              TextButton.icon(
                style: TextButton.styleFrom(
                  backgroundColor: _accentText.withValues(alpha: 0.15),
                  foregroundColor: _accentText,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: _accentText.withValues(alpha: 0.5)),
                  ),
                ),
                onPressed: _copyAllNotes,
                icon: Icon(Icons.copy_all_rounded, size: 16, color: _accentText),
                label: Text(
                  _isFr ? 'Copier toutes mes notes' : 'Copy all notes',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w900,
                    color: _accentText,
                    fontFamily: 'sans-serif-condensed',
                  ),
                ),
              ),
          ],
        ),
        if (_hasNoteVaultPin) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: _textPrimary,
                  side: BorderSide(color: _cardBorder, width: _cardBorderWidth),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                onPressed: _changeNoteVaultPin,
                icon: Icon(Icons.pin_rounded, size: 15, color: _accentText),
                label: Text(
                  _isFr ? 'Changer le NIP' : 'Change PIN',
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, fontFamily: 'sans-serif-condensed'),
                ),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: CivicPalette.vermilion,
                  side: BorderSide(color: CivicPalette.vermilion.withValues(alpha: 0.55), width: _cardBorderWidth),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                onPressed: _removeAllNoteEncryption,
                icon: const Icon(Icons.lock_open_rounded, size: 15, color: CivicPalette.vermilion),
                label: Text(
                  _isFr ? 'Retirer tout le chiffrement' : 'Remove all encryption',
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, fontFamily: 'sans-serif-condensed'),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 10),
        if (_notes.isEmpty)
          Text(_isFr ? 'Aucune note pour le moment.' : 'No notes yet.', style: TextStyle(color: _textMuted, fontFamily: 'Roboto'))
        else
          Column(
            children: _notes.map((note) {
              final isPlaying = !note.isEncrypted && _playingAudioPath == note.audioPath;
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: _cardBg,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: note.isEncrypted ? _accentText.withValues(alpha: 0.55) : _cardBorder,
                    width: _cardBorderWidth,
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              if (note.isEncrypted) ...[
                                Icon(Icons.lock_rounded, size: 15, color: _accentText),
                                const SizedBox(width: 6),
                              ],
                              Expanded(
                                child: Text(
                                  note.title,
                                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: _textPrimary, fontFamily: 'Roboto'),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(note.dateStr, style: TextStyle(fontSize: 11, color: _accentText, fontWeight: FontWeight.w800, fontFamily: 'Roboto')),
                          if (note.isEncrypted) ...[
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Icon(
                                  note.audioPath != null ? Icons.mic_off_rounded : Icons.enhanced_encryption_rounded,
                                  size: 13,
                                  color: _textMuted,
                                ),
                                const SizedBox(width: 5),
                                Expanded(
                                  child: Text(
                                    note.audioPath != null
                                        ? (_isFr
                                            ? 'Mémo vocal et contenu chiffrés — touchez le cadenas pour déverrouiller'
                                            : 'Voice memo & content encrypted — tap padlock to unlock')
                                        : (_isFr
                                            ? 'Contenu chiffré — touchez le cadenas pour déverrouiller'
                                            : 'Encrypted content — tap padlock to unlock'),
                                    style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: _textMuted, fontFamily: 'Roboto'),
                                  ),
                                ),
                              ],
                            ),
                          ] else ...[
                            if (note.content.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(note.content, style: TextStyle(fontSize: 13, color: _textMuted, fontFamily: 'Roboto')),
                            ],
                            if (note.audioPath != null) ...[
                              const SizedBox(height: 8),
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: isPlaying ? CivicPalette.vermilion : _accentText,
                                  foregroundColor: isPlaying ? Colors.white : _onAccent,
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                ),
                                onPressed: () => _playVoiceNote(note.audioPath!),
                                icon: Icon(isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 16),
                                label: Text(
                                  isPlaying ? 'PAUSE' : (_isFr ? 'ÉCOUTER LE MÉMO' : 'PLAY VOICE MEMO'),
                                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 11, fontFamily: 'sans-serif-condensed'),
                                ),
                              ),
                            ],
                          ],
                        ],
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: Icon(
                            note.isEncrypted ? Icons.lock_rounded : Icons.lock_open_rounded,
                            color: note.isEncrypted ? _accentText : _textMuted,
                            size: 20,
                          ),
                          onPressed: () => _toggleNoteEncryption(note),
                          tooltip: note.isEncrypted
                              ? (_isFr ? 'Déchiffrer cette note' : 'Decrypt this note')
                              : (_isFr ? 'Chiffrer cette note (NIP 4 chiffres)' : 'Encrypt this note (4-digit PIN)'),
                        ),
                        if (!note.isEncrypted)
                          IconButton(
                            icon: Icon(Icons.edit_rounded, color: _accentText, size: 20),
                            onPressed: () => _openEditNoteDialog(note),
                            tooltip: _isFr ? 'Modifier cette note' : 'Edit this note',
                          ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline_rounded, color: CivicPalette.vermilion, size: 20),
                          onPressed: () => _confirmDeletePersonalNote(note),
                          tooltip: _isFr ? 'Supprimer cette note' : 'Delete this note',
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
      ],
    );
  }

  void _openGuideShareSheet(OfflineGuideItem guide, Uint8List? pdfBytes) {
    final title = guide.title(_isFr);
    final category = guide.category(_isFr);
    final r2PdfUrl = _buildR2Url('assets/Guides/${guide.fileName}');
    final directPdfUrl = r2PdfUrl.isNotEmpty
        ? r2PdfUrl
        : _buildGitHubRawUrl('assets/Guides/${guide.fileName}');
    final shareText = _isFr
        ? '📄 $title ($category)\n\nConsultez ce guide juridique et pratique au Québec :\n$directPdfUrl\n\nPartagé via INDEXOCIAL QC'
        : '📄 $title ($category)\n\nCheck out this Quebec guide & factsheet:\n$directPdfUrl\n\nShared via INDEXOCIAL QC';

    showModalBottomSheet(
      context: context,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: _textMuted.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: _accentText.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.share_rounded, color: _accentText, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _isFr ? 'FEUILLE DE PARTAGE' : 'SHARE SHEET',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: _accentText, fontFamily: _fontCondensed),
                      ),
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: _textPrimary, fontFamily: _fontRoboto),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ListTile(
              leading: Icon(Icons.ios_share_rounded, color: _accentText),
              title: Text(_isFr ? 'Partage système natif (Toutes les apps)' : 'Native System Share (All Apps)', style: TextStyle(color: _textPrimary, fontWeight: FontWeight.w800, fontSize: 13.5)),
              subtitle: Text(_isFr ? 'Messenger, SMS, WhatsApp, Mail, AirDrop...' : 'Messenger, SMS, WhatsApp, Mail, AirDrop...', style: TextStyle(color: _textMuted, fontSize: 11)),
              onTap: () async {
                Navigator.pop(ctx);
                if (pdfBytes != null && pdfBytes.isNotEmpty) {
                  await Printing.sharePdf(bytes: pdfBytes, filename: guide.fileName);
                } else {
                  await SharePlus.instance.share(ShareParams(text: shareText, subject: title));
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.sms_rounded, color: Colors.green),
              title: Text(_isFr ? 'Envoyer par SMS / Texto' : 'Send via SMS Text', style: TextStyle(color: _textPrimary, fontWeight: FontWeight.w800, fontSize: 13.5)),
              onTap: () {
                Navigator.pop(ctx);
                _launchUri('sms:?body=${Uri.encodeComponent(shareText)}');
              },
            ),
            ListTile(
              leading: const Icon(Icons.mail_rounded, color: Colors.amber),
              title: Text(_isFr ? 'Envoyer par Courriel' : 'Send via Email', style: TextStyle(color: _textPrimary, fontWeight: FontWeight.w800, fontSize: 13.5)),
              onTap: () {
                Navigator.pop(ctx);
                _launchUri('mailto:?subject=${Uri.encodeComponent(title)}&body=${Uri.encodeComponent(shareText)}');
              },
            ),
            ListTile(
              leading: Icon(Icons.link_rounded, color: _accentText),
              title: Text(_isFr ? 'Copier le lien du guide PDF' : 'Copy direct PDF link', style: TextStyle(color: _textPrimary, fontWeight: FontWeight.w800, fontSize: 13.5)),
              onTap: () {
                Navigator.pop(ctx);
                Clipboard.setData(ClipboardData(text: directPdfUrl));
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    backgroundColor: _accentText,
                    behavior: SnackBarBehavior.floating,
                    content: Text(
                      _isFr ? '📋 Lien du PDF copié dans le presse-papier !' : '📋 PDF link copied to clipboard!',
                      style: TextStyle(fontWeight: FontWeight.bold, color: _onAccent),
                    ),
                  ),
                );
              },
            ),
            ListTile(
              leading: Icon(Icons.download_rounded, color: _accentText),
              title: Text(_isFr ? 'Télécharger le fichier PDF' : 'Download PDF file', style: TextStyle(color: _textPrimary, fontWeight: FontWeight.w800, fontSize: 13.5)),
              onTap: () async {
                Navigator.pop(ctx);
                if (pdfBytes != null && pdfBytes.isNotEmpty) {
                  await Printing.sharePdf(bytes: pdfBytes, filename: guide.fileName);
                }
              },
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  void _showInAppPdfViewer(OfflineGuideItem guide, Uint8List bytes) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: _bg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Container(
          height: MediaQuery.of(ctx).size.height * 0.92,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: _bg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Scaffold(
            backgroundColor: _bg,
            appBar: AppBar(
              backgroundColor: _cardBg,
              elevation: 0,
              scrolledUnderElevation: 0,
              centerTitle: false,
              leading: IconButton(
                icon: Icon(Icons.close_rounded, color: _textPrimary),
                onPressed: () => Navigator.of(ctx).pop(),
              ),
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    guide.category(_isFr).toUpperCase(),
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      color: _accentText,
                      fontFamily: _fontCondensed,
                    ),
                  ),
                  Text(
                    guide.title(_isFr),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                      color: _textPrimary,
                      fontFamily: _fontRoboto,
                    ),
                  ),
                ],
              ),
              actions: [
                IconButton(
                  icon: Icon(Icons.download_rounded, color: _accentText),
                  tooltip: _isFr ? 'Télécharger / Partager le PDF' : 'Download / Share PDF',
                  onPressed: () {
                    if (kIsWeb) {
                      _openGuideShareSheet(guide, bytes);
                    } else {
                      _savePdfFileToPhoneDevice(bytes, guide.fileName);
                    }
                  },
                ),
                IconButton(
                  icon: Icon(Icons.share_rounded, color: _accentText),
                  tooltip: _isFr ? 'Partager / Exporter' : 'Share / Export',
                  onPressed: () => _openGuideShareSheet(guide, bytes),
                ),
                const SizedBox(width: 6),
              ],
            ),
            body: InteractiveViewer(
              minScale: 0.8,
              maxScale: 5.0,
              child: PdfPreview(
                build: (format) => bytes,
                allowPrinting: true,
                allowSharing: true,
                canChangePageFormat: false,
                canChangeOrientation: false,
                canDebug: false,
                pdfFileName: guide.fileName,
                onShared: (context) => _openGuideShareSheet(guide, bytes),
                loadingWidget: Center(
                  child: CircularProgressIndicator(color: _accentText),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  bool _isPdfHeader(Uint8List bytes) {
    return bytes.length >= 5 &&
        bytes.length <= _maxPdfDownloadBytes &&
        bytes[0] == 0x25 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x44 &&
        bytes[3] == 0x46 &&
        bytes[4] == 0x2D;
  }

  Future<void> _openOfflineGuidePdf(OfflineGuideItem guide, {bool shareDirectly = false}) async {
    final safeFileName = _sanitizeCacheFileName(guide.fileName);
    bool addedDownloading = false;
    try {
      Uint8List? pdfBytes;

      if (!kIsWeb) {
        try {
          Directory docDir;
          try {
            docDir = await getApplicationDocumentsDirectory();
          } catch (_) {
            docDir = Directory.systemTemp;
          }
          final localGuideFile = File('${docDir.path}/guides/$safeFileName');

          if (await localGuideFile.exists()) {
            final b = await localGuideFile.readAsBytes();
            if (_isPdfHeader(b)) pdfBytes = b;
          }
        } catch (e) {
          _logDebug('LOCAL GUIDE CACHE READ NOTICE (${guide.fileName}): $e');
        }
      }

      if (pdfBytes == null) {
        if (_downloadingGuideIds.contains(guide.id)) return;
        addedDownloading = true;
        if (mounted) {
          setState(() => _downloadingGuideIds.add(guide.id));
        } else {
          _downloadingGuideIds.add(guide.id);
        }

        // Primary: Cloudflare R2; fallback: GitHub Raw (preserving branch resilience)
        final r2Bytes = await _fetchBytesWithR2Fallback(
          'assets/Guides/${guide.fileName}',
          timeout: const Duration(milliseconds: _guideFetchTimeoutMs),
          validator: _isPdfHeader,
        );
        if (r2Bytes != null && _isPdfHeader(r2Bytes)) {
          pdfBytes = r2Bytes;
        } else {
          final branches = {_selectedJsonBranch, 'release/2.3.0', 'feature/external-pdf-guides', 'main'}.toList();
          for (final branch in branches) {
            final fileUrlUpper = _buildGitHubRawUrl('assets/Guides/${guide.fileName}', branch: branch);
            final fileUrlLower = _buildGitHubRawUrl('assets/guides/${guide.fileName}', branch: branch);

            try {
              http.Response resp = await _httpClient
                  .get(Uri.parse(fileUrlUpper))
                  .timeout(const Duration(milliseconds: _guideFetchTimeoutMs));
              if (resp.statusCode != 200 || !_isPdfHeader(resp.bodyBytes)) {
                resp = await _httpClient
                    .get(Uri.parse(fileUrlLower))
                    .timeout(const Duration(milliseconds: _guideFetchTimeoutMs));
              }

              if (resp.statusCode == 200 && _isPdfHeader(resp.bodyBytes)) {
                pdfBytes = resp.bodyBytes;
                break;
              }
            } catch (e) {
              _logDebug('PDF fetch notice ($branch): $e');
            }
          }
        }

        if (pdfBytes == null || !_isPdfHeader(pdfBytes)) {
          throw Exception('HTTP 404 - Invalid or missing PDF file');
        }

        if (!kIsWeb) {
          try {
            Directory docDir;
            try {
              docDir = await getApplicationDocumentsDirectory();
            } catch (_) {
              docDir = Directory.systemTemp;
            }
            final guidesDir = Directory('${docDir.path}/guides');
            if (!await guidesDir.exists()) {
              await guidesDir.create(recursive: true);
            }
            final localGuideFile = File('${guidesDir.path}/$safeFileName');
            final tmpFile = File('${guidesDir.path}/$safeFileName.tmp');

            if (await tmpFile.exists()) await tmpFile.delete();
            await tmpFile.writeAsBytes(pdfBytes, flush: true);

            final tempLen = await tmpFile.length();
            if (tempLen > 0 && tempLen <= _maxPdfDownloadBytes) {
              if (await localGuideFile.exists()) await localGuideFile.delete();
              await tmpFile.rename(localGuideFile.path);
              _offlineGuideLocalFileIds.add(guide.id);
              if (mounted) setState(() {});
            } else if (await tmpFile.exists()) {
              await tmpFile.delete();
            }
          } catch (e) {
            _logDebug('LOCAL GUIDE CACHE WRITE NOTICE (${guide.fileName}): $e');
          }
        }
      }

      if (shareDirectly) {
        if (mounted) _openGuideShareSheet(guide, pdfBytes);
      } else if (mounted) {
        _showInAppPdfViewer(guide, pdfBytes);
      }
    } catch (e) {
      _logDebug('GUIDE PDF ERROR (${guide.fileName}): $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: CivicPalette.vermilion,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            content: Text(
              _isFr
                  ? 'Impossible de charger le guide PDF. Vérifiez votre connexion.'
                  : 'Unable to load PDF guide. Please check your connection.',
              style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
            ),
          ),
        );
      }
    } finally {
      if (addedDownloading) {
        if (mounted) {
          setState(() => _downloadingGuideIds.remove(guide.id));
        } else {
          _downloadingGuideIds.remove(guide.id);
        }
      }
    }
  }

  List<OfflineGuideItem> get _filteredOfflineGuides {
    final q = stripDiacritics(_guideSearchQuery.trim());
    final selectedCat = _selectedGuideCategory == 'ALL' ? '' : stripDiacritics(_selectedGuideCategory);
    return kOfflineGuides.where((guide) {
      if (selectedCat.isNotEmpty) {
        final catFr = stripDiacritics(guide.categoryFr);
        final catEn = stripDiacritics(guide.categoryEn);
        if (!catFr.contains(selectedCat) &&
            !selectedCat.contains(catFr) &&
            !catEn.contains(selectedCat) &&
            !selectedCat.contains(catEn)) {
          return false;
        }
      }
      if (q.isNotEmpty) {
        final titleStr = stripDiacritics(guide.title(_isFr));
        final descStr = stripDiacritics(guide.desc(_isFr));
        final catFr = stripDiacritics(guide.categoryFr);
        final catEn = stripDiacritics(guide.categoryEn);
        if (!titleStr.contains(q) && !descStr.contains(q) && !catFr.contains(q) && !catEn.contains(q)) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  Widget _buildOfflineGuidesView() {
    final guides = _filteredOfflineGuides;
    final savedOfflineCount = _offlineGuideLocalFileIds.length;
    final totalGuides = kOfflineGuides.length;
    final isAllDownloaded = savedOfflineCount == totalGuides;

    final categories = [
      {'id': 'ALL', 'label': _isFr ? 'Tous les guides' : 'All guides'},
      {'id': 'Droits & Justice', 'label': _isFr ? 'Droits & Justice' : 'Rights & Justice'},
      {'id': 'Logement', 'label': _isFr ? 'Logement' : 'Housing'},
      {'id': 'Santé & Prévention', 'label': _isFr ? 'Santé & Prévention' : 'Health & Prevention'},
      {'id': 'Santé Mentale', 'label': _isFr ? 'Santé Mentale' : 'Mental Health'},
      {'id': 'Emploi & Travail', 'label': _isFr ? 'Emploi & Travail' : 'Employment & Labor'},
      {'id': 'LGBTQ+ & Diversité', 'label': _isFr ? 'LGBTQ+ & Diversité' : 'LGBTQ+ & Diversity'},
      {'id': 'Urgence & Naloxone', 'label': _isFr ? 'Urgence & Naloxone' : 'Emergency & Naloxone'},
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _isFr ? 'Guides & Fiches Pratiques' : 'Guides & Factsheets',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: _textPrimary, fontFamily: _fontCondensed),
                  ),
                  Text(
                    _isFr ? '20 guides juridiques, logement, santé et droits' : '20 legal, housing, health, and rights guides',
                    style: TextStyle(fontSize: 11.5, color: _textMuted, fontFamily: _fontRoboto),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (!kIsWeb) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isAllDownloaded
                  ? CivicPalette.forestGreen.withValues(alpha: widget.isDark ? 0.2 : 0.1)
                  : _cardBg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isAllDownloaded ? CivicPalette.forestGreen : _cardBorder,
                width: _cardBorderWidth,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      isAllDownloaded
                          ? Icons.check_circle_rounded
                          : (_isBatchDownloadingPdfs ? Icons.downloading_rounded : Icons.offline_pin_rounded),
                      color: isAllDownloaded ? CivicPalette.forestGreen : _accentText,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _isBatchDownloadingPdfs
                            ? (_isFr
                                ? 'Téléchargement en cours ($_batchDownloadCurrentIndex/$_batchDownloadTotalCount)...'
                                : 'Downloading ($_batchDownloadCurrentIndex/$_batchDownloadTotalCount)...')
                            : (_isFr
                                ? 'Guides hors ligne : $savedOfflineCount/$totalGuides'
                                : 'Offline guides: $savedOfflineCount/$totalGuides'),
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w900,
                          color: isAllDownloaded ? CivicPalette.forestGreen : _textPrimary,
                          fontFamily: _fontCondensed,
                        ),
                      ),
                    ),
                    if (!isAllDownloaded && !_isBatchDownloadingPdfs)
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _accentText,
                          foregroundColor: _onAccent,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          minimumSize: const Size(0, 34),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: () => _startBatchPdfDownload(
                          wifiOnly: _pdfDownloadChoice == 'wifi_only',
                          userTriggered: true,
                        ),
                        icon: const Icon(Icons.download_rounded, size: 14),
                        label: Text(
                          savedOfflineCount > 0
                              ? (_isFr ? 'RÉESSAYER' : 'RETRY')
                              : (_isFr ? 'TÉLÉCHARGER TOUT' : 'DOWNLOAD ALL'),
                          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 10.5, fontFamily: _fontCondensed),
                        ),
                      ),
                  ],
                ),
                if (_isBatchDownloadingPdfs) ...[
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: _batchDownloadTotalCount > 0 ? (_batchDownloadCurrentIndex / _batchDownloadTotalCount) : null,
                      backgroundColor: _cardBorder,
                      color: _accentText,
                      minHeight: 6,
                    ),
                  ),
                  if (_batchDownloadCurrentGuideTitle != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      _batchDownloadCurrentGuideTitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: _textMuted, fontFamily: _fontRoboto),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),

        // BARRE DE RECHERCHE DANS LES GUIDES
        Container(
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: _cardBorder, width: _cardBorderWidth),
          ),
          child: Row(
            children: [
              const SizedBox(width: 14),
              Icon(Icons.search_rounded, color: _textMuted, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _guideSearchController,
                  onChanged: (v) => setState(() => _guideSearchQuery = v),
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: _textPrimary, fontFamily: _fontRoboto),
                  decoration: InputDecoration(
                    hintText: _isFr ? 'Rechercher un guide, droit, logement...' : 'Search guide, rights, housing...',
                    hintStyle: TextStyle(color: _textMuted, fontSize: 12.5, fontFamily: _fontRoboto),
                    fillColor: Colors.transparent,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              if (_guideSearchQuery.isNotEmpty)
                IconButton(
                  icon: Icon(Icons.close_rounded, size: 16, color: _textMuted),
                  onPressed: () {
                    _guideSearchController.clear();
                    setState(() => _guideSearchQuery = '');
                  },
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // FILTRES PAR CATÉGORIES DE GUIDES
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: categories.map((cat) {
              final catId = cat['id']!;
              final catLabel = cat['label']!;
              final selected = _selectedGuideCategory == catId;
              return Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  showCheckmark: false,
                  label: Text(
                    catLabel,
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 11.5,
                      color: selected ? _onAccent : _textPrimary,
                      fontFamily: _fontRoboto,
                    ),
                  ),
                  selected: selected,
                  selectedColor: _accentText,
                  backgroundColor: _cardBg,
                  side: BorderSide(
                    color: selected ? _accentText : _cardBorder,
                    width: _cardBorderWidth,
                  ),
                  onSelected: (_) => setState(() => _selectedGuideCategory = catId),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 14),

        // LISTE DES CARTES DE GUIDES
        if (guides.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: _cardBorder, width: _cardBorderWidth),
            ),
            child: Column(
              children: [
                Icon(Icons.menu_book_rounded, size: 36, color: _textMuted),
                const SizedBox(height: 10),
                Text(
                  _isFr ? 'Aucun guide ne correspond à votre recherche' : 'No guide matches your search',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: _textPrimary, fontFamily: _fontRoboto),
                ),
              ],
            ),
          )
        else
          Column(
            children: guides.map((guide) {
              final isDownloading = _downloadingGuideIds.contains(guide.id);
              final isGuideLocal = _offlineGuideLocalFileIds.contains(guide.id);
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _cardBg,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: _cardBorder, width: _cardBorderWidth),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: widget.isDark ? 0.2 : 0.05),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: _accentText.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(guide.icon, color: _accentText, size: 20),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                guide.category(_isFr).toUpperCase(),
                                style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: _accentText, fontFamily: _fontCondensed),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                guide.title(_isFr),
                                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: _textPrimary, fontFamily: _fontRoboto),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: isGuideLocal
                                ? CivicPalette.forestGreen.withValues(alpha: 0.15)
                                : _bg,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isGuideLocal ? CivicPalette.forestGreen : _cardBorder,
                              width: 1.0,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isGuideLocal ? Icons.check_circle_rounded : Icons.cloud_download_rounded,
                                size: 12,
                                color: isGuideLocal ? CivicPalette.forestGreen : _textMuted,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                isGuideLocal ? (_isFr ? 'HORS LIGNE' : 'OFFLINE') : guide.lang,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w900,
                                  color: isGuideLocal ? CivicPalette.forestGreen : _textMuted,
                                  fontFamily: 'Roboto',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      guide.desc(_isFr),
                      style: TextStyle(fontSize: 12.5, color: _textMuted, height: 1.35, fontFamily: _fontRoboto),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _accentText,
                              foregroundColor: _onAccent,
                              minimumSize: const Size(0, 44),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                            ),
                            onPressed: isDownloading ? null : () => _openOfflineGuidePdf(guide, shareDirectly: false),
                            icon: isDownloading
                                ? SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: _onAccent),
                                  )
                                : const Icon(Icons.picture_as_pdf_rounded, size: 18),
                            label: Text(
                              isDownloading
                                  ? (_isFr ? 'Chargement du guide...' : 'Loading guide...')
                                  : (_isFr ? 'LIRE LE GUIDE (PDF)' : 'READ GUIDE (PDF)'),
                              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12, fontFamily: _fontCondensed),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filledTonal(
                          style: IconButton.styleFrom(
                            backgroundColor: _accentText.withValues(alpha: 0.15),
                            foregroundColor: _accentText,
                            minimumSize: const Size(44, 44),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          ),
                          onPressed: () => _openGuideShareSheet(guide, null),
                          icon: const Icon(Icons.share_rounded, size: 18),
                          tooltip: _isFr ? 'Partager (SMS, Messenger, etc.)' : 'Share (SMS, Messenger, etc.)',
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
      ],
    );
  }

  // ==========================================================================
  // USEFUL DOCUMENTS & GUIDES VIEW (2 BOUTONS : GUIDES HORS LIGNE vs RSS EN LIGNE)
  // ==========================================================================
  Widget _buildUsefulDocsView() {
    final filteredArticles = _filteredRssArticles;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _docsSubTab == 0 ? _accentText : _cardBg,
                  foregroundColor: _docsSubTab == 0 ? _onAccent : _textPrimary,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(
                      color: _docsSubTab == 0 ? _accentText : _cardBorder,
                      width: _cardBorderWidth,
                    ),
                  ),
                ),
                onPressed: () => setState(() => _docsSubTab = 0),
                icon: const Icon(Icons.menu_book_rounded, size: 18),
                label: Text(
                  _isFr ? 'Guides hors ligne' : 'Offline Guides',
                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12, fontFamily: 'sans-serif-condensed'),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _docsSubTab == 1 ? _accentText : _cardBg,
                  foregroundColor: _docsSubTab == 1 ? _onAccent : _textPrimary,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(
                      color: _docsSubTab == 1 ? _accentText : _cardBorder,
                      width: _cardBorderWidth,
                    ),
                  ),
                ),
                onPressed: () => setState(() => _docsSubTab = 1),
                icon: const Icon(Icons.rss_feed_rounded, size: 18),
                label: Text(
                  _isFr ? 'Flux RSS (en ligne)' : 'Live RSS Feeds',
                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12, fontFamily: 'sans-serif-condensed'),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (_docsSubTab == 0)
          _buildOfflineGuidesView()
        else
          _buildLiveRssContentView(filteredArticles),
      ],
    );
  }

  Widget _buildLiveRssContentView(List<RssArticle> filteredArticles) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _isFr ? 'Flux RSS (en ligne)' : 'Live RSS Feeds',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: _textPrimary, fontFamily: _fontCondensed),
                  ),
                  if (_lastRssTimestamp != null)
                    Text(
                      _isFr ? 'Dernière synchronisation : $_lastRssTimestamp' : 'Last sync: $_lastRssTimestamp',
                      style: TextStyle(fontSize: 11, color: _textMuted, fontFamily: _fontRoboto),
                    ),
                ],
              ),
            ),
            IconButton(
              icon: _isLoadingRss
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2.2, color: _accentText),
                    )
                  : Icon(Icons.refresh_rounded, size: 22, color: _accentText),
              onPressed: _isLoadingRss ? null : () => _fetchAndCacheRssFeeds(showFeedback: true),
              tooltip: _isFr ? 'Actualiser les flux RSS' : 'Refresh RSS feeds',
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          _isFr
              ? 'Consultez les dernières actualités et communiqués officiels en direct des sources québécoises.'
              : 'View live news articles and press releases from official Quebec sources.',
          style: TextStyle(fontSize: 12.5, color: _textMuted, fontFamily: _fontRoboto),
        ),
        const SizedBox(height: 14),

        // SÉLECTEUR DYNAMIQUE DE SOURCES RSS / ATOM
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final srcName in ['ALL', ..._availableRssSourceNames])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    showCheckmark: false,
                    avatar: Icon(
                      srcName == 'ALL' ? Icons.filter_alt_rounded : Icons.newspaper_rounded,
                      size: 14,
                      color: _selectedRssSource == srcName ? _onAccent : _accentText,
                    ),
                    label: Text(
                      srcName == 'ALL' ? (_isFr ? 'Toutes les sources' : 'All sources') : srcName,
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 11.5,
                        color: _selectedRssSource == srcName ? _onAccent : _textPrimary,
                        fontFamily: _fontRoboto,
                      ),
                    ),
                    selected: _selectedRssSource == srcName,
                    selectedColor: _accentText,
                    backgroundColor: _cardBg,
                    side: BorderSide(
                      color: _selectedRssSource == srcName ? _accentText : _cardBorder,
                      width: _cardBorderWidth,
                    ),
                    onSelected: (_) => setState(() => _selectedRssSource = srcName),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // LISTE DES ARTICLES RSS FILTRÉS
        if (_isLoadingRss && filteredArticles.isEmpty)
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: _cardBorder, width: _cardBorderWidth),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: _accentText),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _isFr
                        ? 'Chargement des articles en direct...'
                        : 'Loading live news articles...',
                    style: TextStyle(fontSize: 12.5, color: _textMuted, fontFamily: _fontRoboto),
                  ),
                ),
              ],
            ),
          )
        else if (filteredArticles.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: _cardBorder, width: _cardBorderWidth),
            ),
            child: Column(
              children: [
                Icon(Icons.newspaper_rounded, size: 36, color: _textMuted),
                const SizedBox(height: 10),
                Text(
                  _isFr ? 'Aucun article disponible pour cette source' : 'No article available for this source',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: _textPrimary, fontFamily: _fontRoboto),
                ),
              ],
            ),
          )
        else
          Column(
            children: filteredArticles.map((article) {
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _cardBg,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: _cardBorder.withValues(alpha: 0.8), width: _cardBorderWidth),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: widget.isDark ? 0.2 : 0.05),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: _accentText.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: _accentText.withValues(alpha: 0.4)),
                          ),
                          child: Text(
                            article.sourceName,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w900,
                              color: _accentText,
                              fontFamily: _fontRoboto,
                            ),
                          ),
                        ),
                        if (article.pubDate.isNotEmpty)
                          Expanded(
                            child: Text(
                              article.pubDate,
                              textAlign: TextAlign.end,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 10.5, color: _textMuted, fontFamily: _fontRoboto),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      article.title,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w900,
                        color: _textPrimary,
                        fontFamily: _fontRoboto,
                      ),
                    ),
                    if (article.description.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        article.description,
                        style: TextStyle(fontSize: 12.5, color: _textMuted, height: 1.35, fontFamily: _fontRoboto),
                      ),
                    ],
                    if (article.link.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => _launchUri(article.link),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                          decoration: BoxDecoration(
                            color: _accentText,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.open_in_new_rounded, size: 14, color: _onAccent),
                              const SizedBox(width: 6),
                              Text(
                                _isFr ? 'Lire l’article complet' : 'Read full article',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w900,
                                  color: _onAccent,
                                  fontFamily: _fontRoboto,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              );
            }).toList(),
          ),
      ],
    );
  }

  // ==========================================================================
  // MORE VIEW
  // ==========================================================================
  Widget _buildMoreView() {
    final isSystemTheme = widget.themeMode == ThemeMode.system;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(_isFr ? 'Plus D’Options & Support' : 'More Options & Support',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: _textPrimary, fontFamily: 'Roboto')),
        const SizedBox(height: 12),
        _buildMoreCard(
          icon: Icons.settings_rounded,
          iconColor: _accentText,
          title: _isFr ? 'Paramètres, Données & Accessibilité' : 'Settings, Data & Accessibility',
          subtitle: isSystemTheme
              ? (_isFr
              ? 'Thème du téléphone, synchronisation et options d’accessibilité'
              : 'Device theme, online data sync, and accessibility options')
              : (_isFr
              ? 'Thème, synchronisation des données et options d’accessibilité'
              : 'Theme, online data sync, and accessibility options'),
          children: [
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: _accentText,
                foregroundColor: _onAccent,
                minimumSize: const Size(double.infinity, 44),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              ),
              onPressed: () async {
                await _loadCachedAndRemoteData(forceRemote: true);
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    backgroundColor: _accentText,
                    behavior: SnackBarBehavior.floating,
                    content: Text(_isFr ? 'Actualisé avec succès !' : 'Data updated successfully !',
                        style: TextStyle(fontWeight: FontWeight.bold, color: _onAccent)),
                  ),
                );
              },
              icon: const Icon(Icons.sync_rounded, size: 18),
              label: Text(_isFr ? 'Actualiser les données en ligne' : 'Refresh online data',
                  style: const TextStyle(fontWeight: FontWeight.w900, fontFamily: 'sans-serif-condensed')),
            ),
            const SizedBox(height: 10),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: _bg,
                foregroundColor: _textPrimary,
                minimumSize: const Size(double.infinity, 44),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: BorderSide(color: _cardBorder, width: _cardBorderWidth),
                ),
              ),
              onPressed: widget.onToggleDark,
              icon: Icon(widget.isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded, size: 18),
              label: Text(
                widget.isDark
                    ? (_isFr ? 'Passer en mode clair' : 'Switch to light mode')
                    : (_isFr ? 'Passer en mode sombre' : 'Switch to dark mode'),
                style: const TextStyle(fontWeight: FontWeight.w900, fontFamily: 'sans-serif-condensed'),
              ),
            ),
            if (!isSystemTheme) ...[
              const SizedBox(height: 8),
              Center(
                child: TextButton.icon(
                  onPressed: widget.onUseSystemTheme,
                  icon: Icon(Icons.smartphone_rounded, size: 16, color: _accentText),
                  label: Text(
                    _isFr ? 'Utiliser le thème du téléphone' : 'Use device theme',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: _accentText,
                      fontFamily: 'Roboto',
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 10),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: _bg,
                foregroundColor: _textPrimary,
                minimumSize: const Size(double.infinity, 44),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: BorderSide(color: _cardBorder, width: _cardBorderWidth),
                ),
              ),
              onPressed: _openAccessibilitySheet,
              icon: Icon(Icons.accessibility_new_rounded, size: 18, color: _accentText),
              label: Text(
                _isFr ? 'Options d’accessibilité' : 'Accessibility Options',
                style: const TextStyle(fontWeight: FontWeight.w900, fontFamily: 'sans-serif-condensed'),
              ),
            ),
            if (_secretPalettesUnlocked) ...[
              const SizedBox(height: 10),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _accentText,
                  foregroundColor: _onAccent,
                  minimumSize: const Size(double.infinity, 44),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                ),
                onPressed: _openSecretPaletteSheet,
                icon: const Icon(Icons.palette_rounded, size: 18),
                label: Text(
                  _isFr ? 'Menu des Palettes de Couleurs (Secret)' : 'Secret Color Palette Menu',
                  style: const TextStyle(fontWeight: FontWeight.w900, fontFamily: 'sans-serif-condensed'),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 14),
        _buildMoreCard(
          icon: Icons.explore_rounded,
          iconColor: _accentText,
          title: _isFr ? 'Tour de l’application' : 'App Tour & Features',
          subtitle: _isFr
              ? 'Visite guidée rapide des fonctionnalités d’Indexocial QC'
              : 'Quick guided walkthrough of Indexocial QC features',
          children: [
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: _accentText,
                foregroundColor: _onAccent,
                minimumSize: const Size(double.infinity, 44),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              ),
              onPressed: _openAppTourSheet,
              icon: const Icon(Icons.play_circle_outline_rounded, size: 18),
              label: Text(
                _isFr ? 'Lancer le tour de l’application' : 'Start App Tour',
                style: const TextStyle(fontWeight: FontWeight.w900, fontFamily: 'sans-serif-condensed'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _buildMoreCard(
          icon: Icons.vibration_rounded,
          iconColor: CivicPalette.vermilion,
          title: _isFr ? 'Mode « Urgence Discrète »' : 'Panic / Quick Hide Mode',
          subtitle: _isFr ? 'Secouez le téléphone pour masquer l’application' : 'Shake device to instantly hide app',
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeThumbColor: _accentText,
              activeTrackColor: _accentText.withValues(alpha: 0.3),
              title: Text(_isFr ? 'Détection de secousse active' : 'Shake detection active',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: _textPrimary, fontFamily: 'Roboto')),
              subtitle: Text(
                _isFr
                    ? 'Un geste rapide de secousse redirige immédiatement vers Google.ca.'
                    : 'A quick shake gesture instantly redirects to Google.ca.',
                style: TextStyle(fontSize: 11.5, color: _textMuted, fontFamily: 'Roboto'),
              ),
              value: _enableShakeHide,
              onChanged: (val) {
                setState(() => _enableShakeHide = val);
                _startShakeDetector();
              },
            ),
            const SizedBox(height: 8),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: CivicPalette.vermilion,
                foregroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 42),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              ),
              onPressed: _quickHideEmergency,
              icon: const Icon(Icons.close_rounded, size: 18),
              label: Text(_isFr ? 'Tester la sortie rapide (✕ HIDE)' : 'Test Quick Hide (✕ HIDE)',
                  style: const TextStyle(fontWeight: FontWeight.w900, fontFamily: 'sans-serif-condensed')),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _buildMoreCard(
          icon: Icons.support_agent_rounded,
          iconColor: _accentText,
          title: _isFr ? 'Support Technique & Signalement' : 'Technical Support & Reporting',
          subtitle: _isFr ? 'Signaler un bogue ou proposer une ressource' : 'Report a bug or suggest a resource',
          children: [
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: _accentText,
                foregroundColor: _onAccent,
                minimumSize: const Size(double.infinity, 44),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              ),
              onPressed: _showSupportContactDialog,
              icon: const Icon(Icons.email_rounded, size: 18),
              label: Text(_isFr ? 'Contacter le support' : 'Contact Support',
                  style: const TextStyle(fontWeight: FontWeight.w900, fontFamily: 'sans-serif-condensed')),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _buildMoreCard(
          icon: Icons.local_cafe_rounded,
          iconColor: _accentText,
          title: _isFr ? 'Faire un don (Ko-fi)' : 'Donate (Ko-fi)',
          subtitle: _isFr
              ? 'Indexocial est gratuit et sans publicité. Soutenez le développement de l’app !'
              : 'Indexocial is free and ad-free. Support the development of the app!',
          children: [
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: _accentText,
                foregroundColor: _onAccent,
                minimumSize: const Size(double.infinity, 44),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              ),
              onPressed: () => _launchUri(_kofiSupportUrl),
              icon: const Icon(Icons.favorite_rounded, size: 18),
              label: Text(
                _isFr ? 'Soutenir sur Ko-fi' : 'Support on Ko-fi',
                style: const TextStyle(fontWeight: FontWeight.w900, fontFamily: 'sans-serif-condensed'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _buildMoreCard(
          icon: Icons.account_balance_rounded,
          iconColor: _accentText,
          title: _isFr ? 'Sources officielles' : 'Official Sources',
          subtitle: _isFr
              ? 'Application indépendante (non gouvernementale). Liens vers les portails officiels :'
              : 'Independent app (non-government). Links to official portals:',
          children: [
            _buildOfficialSourceButton(
              label: _isFr ? 'Gouvernement du Québec (quebec.ca)' : 'Government of Quebec (quebec.ca)',
              url: _quebecCaUrl,
            ),
            const SizedBox(height: 8),
            _buildOfficialSourceButton(
              label: _isFr ? 'Tribunal administratif du logement (tal.gouv.qc.ca)' : 'Rental Tribunal (tal.gouv.qc.ca)',
              url: _talGovQcUrl,
            ),
            const SizedBox(height: 8),
            _buildOfficialSourceButton(
              label: _isFr ? 'Ligne d’aide 988 (988.ca)' : 'Suicide Crisis Helpline 988 (988.ca)',
              url: _suicideHelpline988Url,
            ),
            const SizedBox(height: 8),
            _buildOfficialSourceButton(
              label: _isFr ? 'Environnement Canada — Météo (meteo.gc.ca)' : 'Environment Canada — Weather (meteo.gc.ca)',
              url: _meteoGcUrl,
            ),
            const SizedBox(height: 10),
            Text(
              _isFr
                  ? 'Répertoire communautaire (organisme non gouvernemental) : 211qc.ca'
                  : 'Community directory (non-government organization): 211qc.ca',
              style: TextStyle(fontSize: 11.5, color: _textMuted, fontFamily: 'Roboto'),
            ),
            const SizedBox(height: 6),
            TextButton.icon(
              style: TextButton.styleFrom(padding: EdgeInsets.zero, alignment: Alignment.centerLeft),
              onPressed: () => _launchUri(_twoOneOneQcUrl),
              icon: Icon(Icons.open_in_new_rounded, size: 15, color: _accentText),
              label: Text(
                'https://www.211qc.ca',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: _accentText,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _buildMoreCard(
          icon: Icons.gavel_rounded,
          iconColor: _accentText,
          title: _isFr ? 'Conditions & Confidentialité' : 'Terms & Privacy',
          subtitle: _isFr ? 'Avis légaux et politique de confidentialité' : 'Legal notices and privacy policy',
          children: [
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: _bg,
                foregroundColor: _textPrimary,
                minimumSize: const Size(double.infinity, 44),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: BorderSide(color: _cardBorder, width: _cardBorderWidth),
                ),
              ),
              onPressed: () => setState(() => _hasAcceptedDisclaimer = false),
              icon: const Icon(Icons.description_rounded, size: 18),
              label: Text(_isFr ? 'Lire les conditions d’utilisation' : 'Read Terms of Use',
                  style: const TextStyle(fontWeight: FontWeight.w900, fontFamily: 'sans-serif-condensed')),
            ),
            const SizedBox(height: 10),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: _bg,
                foregroundColor: _textPrimary,
                minimumSize: const Size(double.infinity, 44),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: BorderSide(color: _cardBorder, width: _cardBorderWidth),
                ),
              ),
              onPressed: _openPrivacyPolicyModal,
              icon: const Icon(Icons.privacy_tip_rounded, size: 18),
              label: Text(_isFr ? 'Politique de confidentialité' : 'Privacy Policy',
                  style: const TextStyle(fontWeight: FontWeight.w900, fontFamily: 'sans-serif-condensed')),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Center(
          child: Text(
            'INDEXOCIAL QC v2.3.0',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w900,
              color: _textMuted.withValues(alpha: 0.7),
              fontFamily: 'sans-serif-condensed',
              letterSpacing: 1.0,
            ),
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildOfficialSourceButton({required String label, required String url}) {
    return ElevatedButton.icon(
      style: ElevatedButton.styleFrom(
        backgroundColor: _bg,
        foregroundColor: _textPrimary,
        minimumSize: const Size(double.infinity, 42),
        alignment: Alignment.centerLeft,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: _cardBorder, width: _cardBorderWidth),
        ),
      ),
      onPressed: () => _launchUri(url),
      icon: Icon(Icons.open_in_new_rounded, size: 16, color: _accentText),
      label: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: _textPrimary, fontFamily: 'Roboto'),
      ),
    );
  }

  Widget _buildMoreCard({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required List<Widget> children,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _cardBorder, width: _cardBorderWidth),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: iconColor.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(14)),
                child: Icon(icon, color: iconColor, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: _textPrimary, fontFamily: 'Roboto')),
                    const SizedBox(height: 2),
                    Text(subtitle, style: TextStyle(fontSize: 12, color: _textMuted, fontFamily: 'Roboto')),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }
}

class _ExpandableWeatherAlertCard extends StatefulWidget {
  final EcccWeatherAlert alert;
  final Color levelColor;
  final String endFormatted;
  final bool isFr;
  final Color bg;
  final Color cardBg;
  final Color cardBorder;
  final double cardBorderWidth;
  final Color textPrimary;
  final Color textMuted;
  final Color accentText;
  final bool highContrast;

  const _ExpandableWeatherAlertCard({
    required this.alert,
    required this.levelColor,
    required this.endFormatted,
    required this.isFr,
    required this.bg,
    required this.cardBg,
    required this.cardBorder,
    required this.cardBorderWidth,
    required this.textPrimary,
    required this.textMuted,
    required this.accentText,
    required this.highContrast,
  });

  @override
  State<_ExpandableWeatherAlertCard> createState() => _ExpandableWeatherAlertCardState();
}

class _ExpandableWeatherAlertCardState extends State<_ExpandableWeatherAlertCard> {
  bool _isExpanded = false;

  @override
  Widget build(BuildContext context) {
    final alert = widget.alert;
    final levelColor = widget.levelColor;

    final String riskBadgeText;
    if (widget.isFr) {
      riskBadgeText = alert.riskColourFr.isNotEmpty
          ? 'RISQUE ${alert.riskColourFr.toUpperCase()}'
          : alert.alertType.toUpperCase();
    } else {
      final colorEn = alert.riskColourFr == 'rouge'
          ? 'RED'
          : (alert.riskColourFr == 'orange'
              ? 'ORANGE'
              : (alert.riskColourFr == 'jaune' ? 'YELLOW' : alert.riskColourFr.toUpperCase()));
      riskBadgeText = alert.riskColourFr.isNotEmpty ? 'RISK $colorEn' : alert.alertType.toUpperCase();
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: widget.cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: levelColor, width: widget.highContrast ? 2.4 : 1.6),
        boxShadow: [
          BoxShadow(
            color: levelColor.withValues(alpha: 0.12),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              if (alert.alertTextFr.isNotEmpty || widget.endFormatted.isNotEmpty) {
                setState(() => _isExpanded = !_isExpanded);
              }
            },
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // LIGNE 1 : Icône + Badge Risque + Secteur + Flèche
                Row(
                  children: [
                    Icon(Icons.warning_amber_rounded, color: levelColor, size: 18),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: levelColor,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        riskBadgeText,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w900,
                          color: CivicPalette.onAccentColor(levelColor),
                          fontFamily: 'sans-serif-condensed',
                        ),
                      ),
                    ),
                    if (alert.featureName(widget.isFr).isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Icon(Icons.place_rounded, size: 14, color: levelColor),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(
                          alert.featureName(widget.isFr),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: widget.accentText,
                            fontFamily: 'Roboto',
                          ),
                        ),
                      ),
                    ] else
                      const Spacer(),
                    Icon(
                      _isExpanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                      color: levelColor,
                      size: 22,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                // LIGNE 2 : Titre complet de l'alerte
                Text(
                  alert.alertName(widget.isFr).toUpperCase(),
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w900,
                    color: widget.textPrimary,
                    height: 1.25,
                    fontFamily: 'sans-serif-condensed',
                  ),
                ),
              ],
            ),
          ),
          if (_isExpanded) ...[
            if (widget.endFormatted.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                widget.isFr ? 'Fin prévue : ${widget.endFormatted}' : 'Expected end: ${widget.endFormatted}',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: widget.textMuted,
                  fontFamily: 'Roboto',
                ),
              ),
            ],
            if (alert.alertText(widget.isFr).isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: widget.bg.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: widget.cardBorder.withValues(alpha: 0.5), width: 1),
                ),
                child: Text(
                  alert.alertText(widget.isFr),
                  style: TextStyle(
                    fontSize: 12,
                    color: widget.textPrimary,
                    height: 1.35,
                    fontFamily: 'Roboto',
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

// ============================================================================
// PURE TESTABLE HELPERS (REGION RESOLUTION, DEDUP, FILTERING, RSS PARSING)
// ============================================================================
const Set<String> kKnownCategoryIds = {
  'CRISIS',
  'HEALTH',
  'FOOD',
  'HOUSING',
  'STUDENT',
  'VIOLENCE',
  'EMPLOYMENT',
  'INDIGENOUS',
  'YOUTH',
  'ADDICTION',
  'LGBTQ',
  'SENIORS',
  'LEGAL',
};

String resolveQuebecRegionFromCoordinates(double lat, double lon) {
  // Outside Quebec's rough geographic bounding box -> fall back to provincial
  if (lat < 44.9 || lat > 62.6 || lon < -79.8 || lon > -57.0) {
    return kQuebecRegions.first;
  }

  // Check Gaspésie–Îles-de-la-Madeleine before Côte-Nord because the Gaspé
  // peninsula extends north of 48.5°N while east of -70.0°W.
  if ((lat >= 47.0 && lat <= 48.0 && lon >= -62.5 && lon <= -61.0) ||
      (lat >= 47.8 && lat <= 49.3 && lon >= -67.2 && lon <= -64.0)) {
    return '11 - GASPÉSIE–ÎLES-DE-LA-MADELEINE';
  }
  if (lat >= 49.0 && lon <= -70.0) {
    return '10 - NORD-DU-QUÉBEC';
  }
  if (lat >= 48.5 && lon > -70.0) {
    return '09 - CÔTE-NORD';
  }
  if (lat >= 47.3 && lat < 48.9 && lon >= -70.0 && lon < -67.2) {
    return '01 - BAS-SAINT-LAURENT';
  }
  if (lat >= 48.0 && lat < 50.5 && lon >= -73.5 && lon <= -70.0) {
    return '02 - SAGUENAY–LAC-SAINT-JEAN';
  }
  if (lat >= 46.2 && lat < 49.0 && lon <= -76.5) {
    return '08 - ABITIBI-TÉMISCAMINGUE';
  }
  if (lat >= 45.3 && lat < 47.8 && lon >= -77.5 && lon <= -74.7) {
    return '07 - OUTAOUAIS';
  }
  if (lat > 45.51 && lat <= 45.71 && lon >= -73.89 && lon <= -73.51) {
    return '13 - LAVAL';
  }
  if (lat >= 45.40 && lat <= 45.71 && lon >= -73.99 && lon <= -73.47) {
    return '06 - MONTRÉAL';
  }
  if (lat >= 45.65 && lat < 47.5 && lon >= -75.8 && lon <= -73.85) {
    return '15 - LAURENTIDES';
  }
  if (lat >= 45.68 && lat < 47.8 && lon > -74.2 && lon <= -73.15) {
    return '14 - LANAUDIÈRE';
  }
  if (lat >= 46.2 && lat < 48.5 && lon > -73.5 && lon <= -72.0) {
    return '04 - MAURICIE';
  }
  if (lat >= 46.65 && lat < 48.2 && lon > -72.4 && lon <= -69.7) {
    return '03 - CAPITALE-NATIONALE';
  }
  if (lat >= 45.8 && lat < 47.35 && lon >= -71.6 && lon <= -69.6) {
    return '12 - CHAUDIÈRE-APPALACHES';
  }
  if (lat >= 45.8 && lat < 46.65 && lon >= -72.9 && lon < -71.5) {
    return '17 - CENTRE-DU-QUÉBEC';
  }
  if (lat >= 45.0 && lat < 45.85 && lon >= -72.45 && lon <= -70.7) {
    return '05 - ESTRIE';
  }
  if (lat >= 45.0 && lat < 46.05 && lon >= -74.5 && lon < -72.45) {
    return '16 - MONTÉRÉGIE (INCL. SUROÎT)';
  }

  return kQuebecRegions.first;
}

List<SocialResource> mergeDeduplicatedResources({
  List<SocialResource> customResources = const [],
  List<SocialResource> priorityResources = const [],
  List<SocialResource> baseResources = const [],
}) {
  final seenIds = <String>{};
  final merged = <SocialResource>[];

  void addIfUnique(Iterable<SocialResource> items) {
    for (final item in items) {
      if (item.id.isEmpty || seenIds.add(item.id)) {
        merged.add(item);
      }
    }
  }

  addIfUnique(customResources);
  addIfUnique(priorityResources);
  addIfUnique(baseResources);
  return merged;
}

List<SocialResource> filterDirectoryResources({
  required List<SocialResource> resources,
  required String searchQuery,
  required String selectedCategory,
  required Set<String> wizardCatIds,
  required Set<String> wizardRegions,
  required bool isFr,
  bool alreadySorted = false,
}) {
  final qDir = stripDiacritics(searchQuery.trim());
  final filterAllRegions =
      wizardRegions.isEmpty || wizardRegions.contains(kQuebecRegions.first);
  final userRegionCodes = filterAllRegions
      ? <String>{}
      : wizardRegions
          .map((r) => r.split(' ').first)
          .where((c) => c.length == 2)
          .toSet();

  final list = resources.where((item) {
    if (selectedCategory == 'OTHER') {
      final matchesOther = item.categoryIds.contains('OTHER') ||
          item.categoryIds.contains('AUTRES') ||
          !item.categoryIds.any((c) => kKnownCategoryIds.contains(c));
      if (!matchesOther) return false;
    } else if (selectedCategory != 'ALL' &&
        !item.categoryIds.contains(selectedCategory)) {
      return false;
    }

    if (wizardCatIds.isNotEmpty &&
        !wizardCatIds.any((cId) => item.categoryIds.contains(cId))) {
      return false;
    }

    if (!filterAllRegions) {
      if (item.region != kQuebecRegions.first) {
        if (!wizardRegions.contains(item.region)) {
          final itemCode = item.region.split(' ').first;
          if (!userRegionCodes.contains(itemCode)) return false;
        }
      }
    }

    if (qDir.isNotEmpty && !item.searchIndex.contains(qDir)) {
      return false;
    }

    return true;
  }).toList();

  if (!alreadySorted) {
    list.sort((a, b) => a.sortKey(isFr).compareTo(b.sortKey(isFr)));
  }
  return list;
}

List<SocialResource> filterSavedResources({
  required List<SocialResource> resources,
  required Set<String> savedIds,
  required List<FavoriteGroup> favoriteGroups,
  required String selectedFavoriteGroupId,
  required String savedSelectedCategory,
  required String savedSearchQuery,
  required bool isFr,
  bool alreadySorted = false,
}) {
  final qSaved = stripDiacritics(savedSearchQuery.trim());
  Set<String>? groupMemberIds;
  if (selectedFavoriteGroupId != 'ALL') {
    final groupIndex =
        favoriteGroups.indexWhere((g) => g.id == selectedFavoriteGroupId);
    if (groupIndex != -1) {
      groupMemberIds = favoriteGroups[groupIndex].resourceIds.toSet();
    }
  }

  final list = resources.where((item) {
    if (!savedIds.contains(item.id)) return false;

    if (groupMemberIds != null && !groupMemberIds.contains(item.id)) {
      return false;
    }

    if (savedSelectedCategory == 'OTHER') {
      final matchesOther = item.categoryIds.contains('OTHER') ||
          item.categoryIds.contains('AUTRES') ||
          !item.categoryIds.any((c) => kKnownCategoryIds.contains(c));
      if (!matchesOther) return false;
    } else if (savedSelectedCategory != 'ALL' &&
        !item.categoryIds.contains(savedSelectedCategory)) {
      return false;
    }

    if (qSaved.isNotEmpty && !item.searchIndex.contains(qSaved)) {
      return false;
    }

    return true;
  }).toList();

  if (!alreadySorted) {
    list.sort((a, b) => a.sortKey(isFr).compareTo(b.sortKey(isFr)));
  }
  return list;
}

const Map<String, String> _htmlEntityMap = <String, String>{
  '&eacute;': 'é', '&Eacute;': 'É',
  '&egrave;': 'è', '&Egrave;': 'È',
  '&ecirc;': 'ê', '&Ecirc;': 'Ê',
  '&euml;': 'ë', '&Euml;': 'Ë',
  '&agrave;': 'à', '&Agrave;': 'À',
  '&acirc;': 'â', '&Acirc;': 'Â',
  '&auml;': 'ä', '&Auml;': 'Ä',
  '&icirc;': 'î', '&Icirc;': 'Î',
  '&iuml;': 'ï', '&Iuml;': 'Ï',
  '&ocirc;': 'ô', '&Ocirc;': 'Ô',
  '&ouml;': 'ö', '&Ouml;': 'Ö',
  '&ugrave;': 'ù', '&Ugrave;': 'Ù',
  '&ucirc;': 'û', '&Ucirc;': 'Û',
  '&uuml;': 'ü', '&Uuml;': 'Ü',
  '&yuml;': 'ÿ', '&Yuml;': 'Ÿ',
  '&ccedil;': 'ç', '&Ccedil;': 'Ç',
  '&aelig;': 'æ', '&AElig;': 'Æ',
  '&oelig;': 'œ', '&OElig;': 'Œ',
  '&amp;': '&',
  '&quot;': '"',
  '&apos;': "'",
  '&nbsp;': ' ',
  '&lt;': '<',
  '&gt;': '>',
  '&laquo;': '«',
  '&raquo;': '»',
  '&ndash;': '–',
  '&mdash;': '—',
  '&lsquo;': '‘',
  '&rsquo;': '’',
  '&ldquo;': '“',
  '&rdquo;': '”',
  '&#8217;': "'",
  '&#8216;': "'",
  '&#8211;': '–',
  '&#8212;': '—',
  '&#8220;': '“',
  '&#8221;': '”',
  '&#160;': ' ',
  '&#39;': "'",
};

final RegExp _htmlEntityRegExp = RegExp(r'&(?:#(\d+)|#x([0-9a-fA-F]+)|[a-zA-Z]+);');
final RegExp _htmlTagRegExp = RegExp(r'<[^>]*>');
final RegExp _whitespaceRegExp = RegExp(r'\s+');

bool _isSafeUnicodeScalar(int code) =>
    code == 0x09 ||
    code == 0x0A ||
    code == 0x0D ||
    (code >= 0x20 && code <= 0x10FFFF && (code < 0xD800 || code > 0xDFFF));

String decodeHtmlEntities(String input) {
  if (input.isEmpty || !input.contains('&')) return input;

  return input.replaceAllMapped(_htmlEntityRegExp, (match) {
    final full = match.group(0)!;
    final mapped = _htmlEntityMap[full];
    if (mapped != null) return mapped;

    final dec = match.group(1);
    if (dec != null) {
      final code = int.tryParse(dec);
      return (code != null && _isSafeUnicodeScalar(code)) ? String.fromCharCode(code) : full;
    }

    final hex = match.group(2);
    if (hex != null) {
      final code = int.tryParse(hex, radix: 16);
      return (code != null && _isSafeUnicodeScalar(code)) ? String.fromCharCode(code) : full;
    }

    return full;
  });
}

String _cleanRssDescription(String raw) {
  var desc = raw.replaceAll(_htmlTagRegExp, '').replaceAll(_whitespaceRegExp, ' ').trim();
  desc = decodeHtmlEntities(desc);
  if (desc.length <= 200) return desc;
  var cut = 200;
  final lastUnit = desc.codeUnitAt(cut - 1);
  if (lastUnit >= 0xD800 && lastUnit <= 0xDBFF) {
    cut--;
  }
  return '${desc.substring(0, cut)}...';
}

DateTime? parsePubDate(String rawDate) {
  if (rawDate.isEmpty) return null;

  final parsedIso = DateTime.tryParse(rawDate);
  if (parsedIso != null) return parsedIso;

  try {
    return HttpDate.parse(rawDate);
  } catch (_) {}

  return null;
}

List<RssArticle> parseRssXml(
  String xmlStr,
  String defaultSource, {
  int maxItems = 3,
}) {
  final articles = <RssArticle>[];
  try {
    final document = XmlDocument.parse(xmlStr);
    final items = document.findAllElements('item');

    if (items.isNotEmpty) {
      for (final node in items.take(maxItems)) {
        var title = node.findElements('title').firstOrNull?.innerText.trim() ?? '';
        title = decodeHtmlEntities(title);

        final rawLink = node.findElements('link').firstOrNull?.innerText.trim() ?? '';
        final link = sanitizeHttpUrl(rawLink);
        final pubDate = node.findElements('pubDate').firstOrNull?.innerText.trim() ??
            node.findElements('dc:date').firstOrNull?.innerText.trim() ??
            '';

        final rawDesc = node.findElements('description').firstOrNull?.innerText.trim() ??
            node.findElements('content:encoded').firstOrNull?.innerText.trim() ??
            '';
        final desc = _cleanRssDescription(rawDesc);
        final parsedDt = parsePubDate(pubDate);

        if (title.isNotEmpty) {
          articles.add(RssArticle(
            title: title,
            link: link,
            pubDate: pubDate,
            description: desc,
            sourceName: defaultSource,
            dateTime: parsedDt,
          ));
        }
      }
    } else {
      final entries = document.findAllElements('entry');
      for (final node in entries.take(maxItems)) {
        var title = node.findElements('title').firstOrNull?.innerText.trim() ?? '';
        title = decodeHtmlEntities(title);

        var rawLink = '';
        final linkNodes = node.findElements('link');
        for (final l in linkNodes) {
          final href = l.getAttribute('href');
          if (href != null && href.isNotEmpty) {
            rawLink = href;
            break;
          }
        }
        if (rawLink.isEmpty && linkNodes.isNotEmpty) {
          rawLink = linkNodes.first.innerText.trim();
        }
        final link = sanitizeHttpUrl(rawLink);

        final pubDate = node.findElements('updated').firstOrNull?.innerText.trim() ??
            node.findElements('published').firstOrNull?.innerText.trim() ??
            '';

        final rawDesc = node.findElements('summary').firstOrNull?.innerText.trim() ??
            node.findElements('content').firstOrNull?.innerText.trim() ??
            '';
        final desc = _cleanRssDescription(rawDesc);
        final parsedDt = parsePubDate(pubDate);

        if (title.isNotEmpty) {
          articles.add(RssArticle(
            title: title,
            link: link,
            pubDate: pubDate,
            description: desc,
            sourceName: defaultSource,
            dateTime: parsedDt,
          ));
        }
      }
    }
  } catch (e) {
    _logDebug('XML RSS PARSE ERROR ($defaultSource): $e');
  }
  return articles;
}

// ============================================================================
// STATEFUL DIALOGS WITH PROPER TEXTEDITINGCONTROLLER LIFECYCLE
// ============================================================================
class _CreateGroupDialog extends StatefulWidget {
  final bool isFr;
  final Color cardBg;
  final Color textPrimary;
  final Color textMuted;
  final Color accentText;
  final Color onAccent;

  const _CreateGroupDialog({
    required this.isFr,
    required this.cardBg,
    required this.textPrimary,
    required this.textMuted,
    required this.accentText,
    required this.onAccent,
  });

  @override
  State<_CreateGroupDialog> createState() => _CreateGroupDialogState();
}

class _CreateGroupDialogState extends State<_CreateGroupDialog> {
  late final TextEditingController _nameController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: widget.cardBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: Row(
        children: [
          Icon(Icons.create_new_folder_rounded, color: widget.accentText, size: 22),
          const SizedBox(width: 8),
          Text(
            widget.isFr ? 'Créer un groupe' : 'Create group',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: widget.textPrimary, fontFamily: 'sans-serif-condensed'),
          ),
        ],
      ),
      content: TextField(
        controller: _nameController,
        autofocus: true,
        style: TextStyle(color: widget.textPrimary, fontWeight: FontWeight.w800),
        decoration: InputDecoration(
          hintText: widget.isFr ? 'Nom du groupe (ex: Urgence Logement)' : 'Group name (e.g. Housing Aid)',
          hintStyle: TextStyle(color: widget.textMuted, fontSize: 13),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(widget.isFr ? 'Annuler' : 'Cancel', style: TextStyle(color: widget.textMuted, fontWeight: FontWeight.w800)),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: widget.accentText,
            foregroundColor: widget.onAccent,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          onPressed: () {
            final name = _nameController.text.trim();
            if (name.isNotEmpty) {
              Navigator.pop(context, name);
            }
          },
          child: Text(widget.isFr ? 'Créer' : 'Create', style: const TextStyle(fontWeight: FontWeight.w900)),
        ),
      ],
    );
  }
}

class _ReportIssueDialog extends StatefulWidget {
  final SocialResource item;
  final bool isFr;
  final Color bg;
  final Color cardBg;
  final Color cardBorder;
  final double cardBorderWidth;
  final Color textPrimary;
  final Color textMuted;
  final Color accentText;
  final Color onAccent;

  const _ReportIssueDialog({
    required this.item,
    required this.isFr,
    required this.bg,
    required this.cardBg,
    required this.cardBorder,
    required this.cardBorderWidth,
    required this.textPrimary,
    required this.textMuted,
    required this.accentText,
    required this.onAccent,
  });

  @override
  State<_ReportIssueDialog> createState() => _ReportIssueDialogState();
}

class _ReportIssueDialogState extends State<_ReportIssueDialog> {
  late final TextEditingController _issueController;

  @override
  void initState() {
    super.initState();
    _issueController = TextEditingController();
  }

  @override
  void dispose() {
    _issueController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: widget.cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: widget.cardBorder, width: widget.cardBorderWidth),
      ),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: CivicPalette.vermilion.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.report_problem_rounded, color: CivicPalette.vermilion, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              widget.isFr ? 'SIGNALER UN PROBLÈME' : 'REPORT AN ISSUE',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: widget.textPrimary),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: widget.bg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: widget.cardBorder, width: widget.cardBorderWidth),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline_rounded, size: 16, color: widget.accentText),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${widget.item.name(widget.isFr)} (ID: ${widget.item.id})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: widget.textPrimary),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            widget.isFr
                ? 'Décrivez l\'erreur (ex. numéro erroné, adresse changée, service fermé...) :'
                : 'Describe the issue (e.g. wrong number, address changed, closed service...):',
            style: TextStyle(fontSize: 12, color: widget.textMuted),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _issueController,
            maxLines: 3,
            style: TextStyle(fontSize: 13, color: widget.textPrimary, fontFamily: 'Roboto'),
            decoration: InputDecoration(
              hintText: widget.isFr ? 'Détails du problème rencontré...' : 'Details of the reported issue...',
              hintStyle: TextStyle(fontSize: 12, color: widget.textMuted),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(widget.isFr ? 'ANNULER' : 'CANCEL', style: TextStyle(color: widget.textMuted, fontWeight: FontWeight.w700)),
        ),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: widget.accentText,
            foregroundColor: widget.onAccent,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          ),
          onPressed: () => Navigator.pop(context, _issueController.text.trim()),
          icon: const Icon(Icons.send_rounded, size: 16),
          label: Text(widget.isFr ? 'ENVOYER' : 'SEND', style: const TextStyle(fontWeight: FontWeight.w900)),
        ),
      ],
    );
  }
}

class _EditNoteDialog extends StatefulWidget {
  final PersonalNote note;
  final bool isFr;
  final Color cardBg;
  final Color cardBorder;
  final double cardBorderWidth;
  final Color textPrimary;
  final Color textMuted;
  final Color accentText;
  final Color onAccent;

  const _EditNoteDialog({
    required this.note,
    required this.isFr,
    required this.cardBg,
    required this.cardBorder,
    required this.cardBorderWidth,
    required this.textPrimary,
    required this.textMuted,
    required this.accentText,
    required this.onAccent,
  });

  @override
  State<_EditNoteDialog> createState() => _EditNoteDialogState();
}

class _EditNoteDialogState extends State<_EditNoteDialog> {
  late final TextEditingController _titleController;
  late final TextEditingController _bodyController;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.note.title);
    _bodyController = TextEditingController(text: widget.note.content);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: widget.cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: widget.cardBorder, width: widget.cardBorderWidth),
      ),
      title: Text(
        widget.isFr ? 'MODIFIER LA NOTE' : 'EDIT NOTE',
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w900,
          color: widget.textPrimary,
          fontFamily: 'sans-serif-condensed',
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _titleController,
            style: TextStyle(color: widget.textPrimary, fontFamily: 'Roboto'),
            decoration: InputDecoration(
              labelText: widget.isFr ? 'Titre de la note' : 'Note Title',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _bodyController,
            maxLines: 4,
            style: TextStyle(color: widget.textPrimary, fontFamily: 'Roboto'),
            decoration: InputDecoration(
              labelText: widget.isFr ? 'Contenu de la note' : 'Note Content',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(
            widget.isFr ? 'ANNULER' : 'CANCEL',
            style: TextStyle(color: widget.textMuted, fontWeight: FontWeight.w700),
          ),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: widget.accentText,
            foregroundColor: widget.onAccent,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          ),
          onPressed: () {
            final newTitle = _titleController.text.trim();
            final newContent = _bodyController.text.trim();
            if (newTitle.isEmpty && newContent.isEmpty) return;
            Navigator.pop(context, (title: newTitle, content: newContent));
          },
          child: Text(
            widget.isFr ? 'ENREGISTRER' : 'SAVE',
            style: const TextStyle(fontWeight: FontWeight.w900),
          ),
        ),
      ],
    );
  }
}

// ============================================================================
// PRE-ENCRYPTION 5-SECOND VERTICAL FILL HOLD DIALOG & 4-DIGIT PIN KEYPAD
// ============================================================================
@visibleForTesting
class PreEncryptHoldDialog extends StatefulWidget {
  final bool isFr;
  final bool isFirstTimeSetup;
  final Color bg;
  final Color cardBg;
  final Color cardBorder;
  final double cardBorderWidth;
  final Color textPrimary;
  final Color textMuted;
  final Color accentText;
  final Color onAccent;

  const PreEncryptHoldDialog({
    super.key,
    required this.isFr,
    required this.isFirstTimeSetup,
    required this.bg,
    required this.cardBg,
    required this.cardBorder,
    required this.cardBorderWidth,
    required this.textPrimary,
    required this.textMuted,
    required this.accentText,
    required this.onAccent,
  });

  @override
  State<PreEncryptHoldDialog> createState() => _PreEncryptHoldDialogState();
}

class _PreEncryptHoldDialogState extends State<PreEncryptHoldDialog>
    with SingleTickerProviderStateMixin {
  static const int _holdDurationMs = 5000;
  late final AnimationController _holdController;
  bool _isHolding = false;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    _holdController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: _holdDurationMs),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && !_completed && mounted) {
          _completed = true;
          HapticFeedback.mediumImpact();
          Navigator.pop(context, true);
        }
      });
  }

  @override
  void dispose() {
    _holdController.dispose();
    super.dispose();
  }

  void _startHold() {
    if (_completed) return;
    setState(() => _isHolding = true);
    _holdController.forward();
  }

  void _cancelHold() {
    if (_completed) return;
    setState(() => _isHolding = false);
    _holdController.reverse(from: _holdController.value);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: widget.cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: widget.cardBorder, width: widget.cardBorderWidth),
      ),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: CivicPalette.vermilion.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.lock_rounded, color: CivicPalette.vermilion, size: 22),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              widget.isFr ? 'AVERTISSEMENT DE CHIFFREMENT' : 'ENCRYPTION WARNING',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w900,
                color: widget.textPrimary,
                fontFamily: 'sans-serif-condensed',
              ),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.isFr
                ? 'Le contenu et le mémo vocal de cette note seront chiffrés localement (AES-256) avec votre NIP à 4 chiffres. Le titre restera visible avec un cadenas.'
                : 'This note’s content and voice recording will be encrypted locally (AES-256) with your 4-digit PIN. The title will remain visible with a padlock icon.',
            style: TextStyle(fontSize: 13, color: widget.textPrimary, fontFamily: 'Roboto', height: 1.4),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: CivicPalette.vermilion.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: CivicPalette.vermilion.withValues(alpha: 0.55)),
            ),
            child: Text(
              widget.isFr
                  ? '⚠️ 100 % hors ligne, aucun compte : si vous oubliez votre NIP à 4 chiffres, AUCUNE récupération n’est possible. La seule option sera de supprimer définitivement toutes vos notes chiffrées.'
                  : '⚠️ 100% offline, no account: if you forget your 4-digit PIN, NO recovery is possible. The only option will be permanently deleting all encrypted notes and recordings.',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: widget.textPrimary,
                fontFamily: 'Roboto',
                height: 1.35,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Semantics(
            button: true,
            liveRegion: true,
            label: widget.isFr
                ? 'Maintenir 5 secondes pour confirmer le chiffrement local'
                : 'Press and hold for 5 seconds to confirm local encryption',
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (_) => _startHold(),
              onPointerUp: (_) => _cancelHold(),
              onPointerCancel: (_) => _cancelHold(),
              child: AnimatedBuilder(
              animation: _holdController,
              builder: (context, _) {
                final progress = _holdController.value;
                final remainingSec = ((1.0 - progress) * (_holdDurationMs / 1000)).clamp(0.0, 5.0);
                final labelColor = progress > 0.52 ? widget.onAccent : widget.textPrimary;

                return Container(
                  height: 76,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: widget.bg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: _isHolding ? widget.accentText : widget.cardBorder,
                      width: _isHolding ? 2.0 : widget.cardBorderWidth,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Positioned.fill(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: FractionallySizedBox(
                              widthFactor: progress,
                              heightFactor: 1.0,
                              child: Container(color: widget.accentText),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _isHolding ? Icons.touch_app_rounded : Icons.lock_clock_rounded,
                                size: 22,
                                color: labelColor,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _isHolding
                                    ? (widget.isFr
                                        ? 'MAINTENEZ... ${remainingSec.toStringAsFixed(1)}s'
                                        : 'KEEP HOLDING... ${remainingSec.toStringAsFixed(1)}s')
                                    : (widget.isFr
                                        ? 'MAINTENIR 5s POUR CONTINUER'
                                        : 'HOLD 5s TO CONTINUE'),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w900,
                                  color: labelColor,
                                  fontFamily: 'sans-serif-condensed',
                                  letterSpacing: 0.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(
            widget.isFr ? 'ANNULER' : 'CANCEL',
            style: TextStyle(color: widget.textMuted, fontWeight: FontWeight.w800),
          ),
        ),
      ],
    );
  }
}

@visibleForTesting
enum PinDialogMode { create, verify, change }

@visibleForTesting
class PinDialogResult {
  final String? pin;
  final String? oldPin;
  final Uint8List? dek;
  final bool forgotPin;

  const PinDialogResult({
    this.pin,
    this.oldPin,
    this.dek,
  }) : forgotPin = false;

  const PinDialogResult.forgot()
      : pin = null,
        oldPin = null,
        dek = null,
        forgotPin = true;
}

@visibleForTesting
class FourDigitPinDialog extends StatefulWidget {
  final PinDialogMode mode;
  final String title;
  final String? subtitle;
  final bool isFr;
  final Color bg;
  final Color cardBg;
  final Color cardBorder;
  final double cardBorderWidth;
  final Color textPrimary;
  final Color textMuted;
  final Color accentText;
  final Color onAccent;
  final int initialLockUntilEpochMs;
  final Future<Uint8List?> Function(String pin) onVerifyPin;
  final int Function() getLockUntilEpochMs;
  final int Function() getFailedAttempts;

  const FourDigitPinDialog({
    super.key,
    required this.mode,
    required this.title,
    required this.subtitle,
    required this.isFr,
    required this.bg,
    required this.cardBg,
    required this.cardBorder,
    required this.cardBorderWidth,
    required this.textPrimary,
    required this.textMuted,
    required this.accentText,
    required this.onAccent,
    required this.initialLockUntilEpochMs,
    required this.onVerifyPin,
    required this.getLockUntilEpochMs,
    required this.getFailedAttempts,
  });

  @override
  State<FourDigitPinDialog> createState() => _FourDigitPinDialogState();
}

class _FourDigitPinDialogState extends State<FourDigitPinDialog> {
  String _digits = '';
  String? _firstNewPin;
  String? _verifiedOldPin;
  int _step = 0; // create: 0=enter,1=confirm | verify: 0=verify | change: 0=old,1=new,2=confirm
  String? _errorMsg;
  bool _isWorking = false;
  Timer? _lockTimer;
  int _remainingLockSeconds = 0;

  @override
  void initState() {
    super.initState();
    _syncLockoutTimer();
  }

  @override
  void dispose() {
    _lockTimer?.cancel();
    super.dispose();
  }

  void _syncLockoutTimer() {
    _lockTimer?.cancel();
    final lockUntil = widget.getLockUntilEpochMs();
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    if (lockUntil > nowMs &&
        (widget.mode == PinDialogMode.verify || (widget.mode == PinDialogMode.change && _step == 0))) {
      _remainingLockSeconds = ((lockUntil - nowMs) / 1000).ceil();
      _lockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) {
          _lockTimer?.cancel();
          return;
        }
        final left = ((widget.getLockUntilEpochMs() - DateTime.now().millisecondsSinceEpoch) / 1000).ceil();
        if (left <= 0) {
          _lockTimer?.cancel();
          setState(() {
            _remainingLockSeconds = 0;
            _errorMsg = null;
          });
        } else {
          setState(() => _remainingLockSeconds = left);
        }
      });
    } else {
      _remainingLockSeconds = 0;
    }
  }

  String get _stepPrompt {
    if (widget.mode == PinDialogMode.create) {
      if (_step == 0) {
        return widget.isFr ? 'Entrez un NIP à 4 chiffres' : 'Enter a 4-digit PIN';
      }
      return widget.isFr ? 'Confirmez le NIP à 4 chiffres' : 'Confirm your 4-digit PIN';
    }
    if (widget.mode == PinDialogMode.change) {
      if (_step == 0) {
        return widget.isFr ? 'Étape 1/3 : NIP actuel' : 'Step 1/3: Current PIN';
      }
      if (_step == 1) {
        return widget.isFr ? 'Étape 2/3 : Nouveau NIP (4 chiffres)' : 'Step 2/3: New 4-digit PIN';
      }
      return widget.isFr ? 'Étape 3/3 : Confirmez le nouveau NIP' : 'Step 3/3: Confirm new PIN';
    }
    return widget.isFr ? 'Entrez votre NIP à 4 chiffres' : 'Enter your 4-digit PIN';
  }

  Future<void> _onDigitPressed(String d) async {
    if (_isWorking || _remainingLockSeconds > 0 || _digits.length >= 4) return;
    setState(() {
      _errorMsg = null;
      _digits += d;
    });
    if (_digits.length == 4) {
      await _handleFourDigitsEntered(_digits);
    }
  }

  void _onBackspace() {
    if (_isWorking || _digits.isEmpty) return;
    setState(() {
      _errorMsg = null;
      _digits = _digits.substring(0, _digits.length - 1);
    });
  }

  void _onClear() {
    if (_isWorking) return;
    setState(() {
      _errorMsg = null;
      _digits = '';
    });
  }

  Future<void> _handleFourDigitsEntered(String pin) async {
    if (widget.mode == PinDialogMode.create) {
      if (_step == 0) {
        setState(() {
          _firstNewPin = pin;
          _digits = '';
          _step = 1;
        });
      } else {
        if (pin == _firstNewPin) {
          Navigator.pop(context, PinDialogResult(pin: pin));
        } else {
          unawaited(HapticFeedback.heavyImpact());
          setState(() {
            _firstNewPin = null;
            _digits = '';
            _step = 0;
            _errorMsg = widget.isFr
                ? 'Les deux NIP ne correspondent pas. Réessayez.'
                : 'PINs do not match. Please try again.';
          });
        }
      }
      return;
    }

    if (widget.mode == PinDialogMode.verify) {
      setState(() => _isWorking = true);
      final dek = await widget.onVerifyPin(pin);
      if (!mounted) {
        NoteVaultCrypto.zeroize(dek);
        return;
      }
      if (dek != null) {
        Navigator.pop(context, PinDialogResult(pin: pin, dek: dek));
      } else {
        unawaited(HapticFeedback.heavyImpact());
        _syncLockoutTimer();
        setState(() {
          _isWorking = false;
          _digits = '';
          _errorMsg = _remainingLockSeconds > 0
              ? (widget.isFr
                  ? 'Trop de tentatives. Patientez ${_remainingLockSeconds}s.'
                  : 'Too many attempts. Wait ${_remainingLockSeconds}s.')
              : (widget.isFr
                  ? 'NIP incorrect (${widget.getFailedAttempts()} essai(s)).'
                  : 'Incorrect PIN (${widget.getFailedAttempts()} attempt(s)).');
        });
      }
      return;
    }

    // PinDialogMode.change
    if (_step == 0) {
      setState(() => _isWorking = true);
      final dek = await widget.onVerifyPin(pin);
      NoteVaultCrypto.zeroize(dek);
      if (!mounted) return;
      if (dek != null) {
        setState(() {
          _isWorking = false;
          _verifiedOldPin = pin;
          _digits = '';
          _step = 1;
        });
      } else {
        unawaited(HapticFeedback.heavyImpact());
        _syncLockoutTimer();
        setState(() {
          _isWorking = false;
          _digits = '';
          _errorMsg = _remainingLockSeconds > 0
              ? (widget.isFr
                  ? 'Trop de tentatives. Patientez ${_remainingLockSeconds}s.'
                  : 'Too many attempts. Wait ${_remainingLockSeconds}s.')
              : (widget.isFr ? 'NIP actuel incorrect.' : 'Current PIN is incorrect.');
        });
      }
    } else if (_step == 1) {
      setState(() {
        _firstNewPin = pin;
        _digits = '';
        _step = 2;
      });
    } else {
      if (pin == _firstNewPin) {
        Navigator.pop(context, PinDialogResult(oldPin: _verifiedOldPin, pin: pin));
      } else {
        unawaited(HapticFeedback.heavyImpact());
        setState(() {
          _firstNewPin = null;
          _digits = '';
          _step = 1;
          _errorMsg = widget.isFr
              ? 'Les nouveaux NIP ne correspondent pas.'
              : 'New PINs do not match.';
        });
      }
    }
  }

  Widget _buildKey(String label, {VoidCallback? onTap, IconData? icon, String? semanticLabel}) {
    final disabled = _isWorking || _remainingLockSeconds > 0;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Semantics(
          button: true,
          enabled: !disabled,
          label: semanticLabel ?? label,
          child: Material(
            color: widget.bg,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: widget.cardBorder, width: widget.cardBorderWidth),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: disabled ? null : onTap,
              child: SizedBox(
                height: 48,
                child: Center(
                  child: icon != null
                      ? Icon(icon, size: 20, color: disabled ? widget.textMuted : widget.textPrimary)
                      : Text(
                          label,
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w900,
                            color: disabled ? widget.textMuted : widget.textPrimary,
                            fontFamily: 'Roboto',
                          ),
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final showForgot = widget.mode == PinDialogMode.verify ||
        (widget.mode == PinDialogMode.change && _step == 0);

    return AlertDialog(
      backgroundColor: widget.cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: widget.cardBorder, width: widget.cardBorderWidth),
      ),
      title: Text(
        widget.title,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w900,
          color: widget.textPrimary,
          fontFamily: 'sans-serif-condensed',
        ),
      ),
      content: SizedBox(
        width: 280,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.subtitle != null) ...[
              Text(
                widget.subtitle!,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: widget.textMuted, fontFamily: 'Roboto'),
              ),
              const SizedBox(height: 10),
            ],
            Text(
              _stepPrompt,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: widget.accentText,
                fontFamily: 'Roboto',
              ),
            ),
            const SizedBox(height: 12),
            if (_isWorking)
              SizedBox(
                height: 24,
                width: 24,
                child: CircularProgressIndicator(strokeWidth: 2.5, color: widget.accentText),
              )
            else
              Semantics(
                liveRegion: true,
                label: widget.isFr
                    ? '${_digits.length} chiffres saisis sur 4'
                    : '${_digits.length} of 4 digits entered',
                child: ExcludeSemantics(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(4, (i) {
                      final filled = i < _digits.length;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 120),
                        margin: const EdgeInsets.symmetric(horizontal: 8),
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: filled ? widget.accentText : Colors.transparent,
                          border: Border.all(
                            color: filled ? widget.accentText : widget.textMuted,
                            width: 2,
                          ),
                        ),
                      );
                    }),
                  ),
                ),
              ),
            if (_remainingLockSeconds > 0) ...[
              const SizedBox(height: 10),
              Text(
                widget.isFr
                    ? 'Verrouillé temporairement : ${_remainingLockSeconds}s'
                    : 'Temporarily locked: ${_remainingLockSeconds}s',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: CivicPalette.vermilion,
                ),
              ),
            ] else if (_errorMsg != null) ...[
              const SizedBox(height: 10),
              Text(
                _errorMsg!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: CivicPalette.vermilion,
                ),
              ),
            ],
            const SizedBox(height: 14),
            Row(children: [
              _buildKey('1', onTap: () => _onDigitPressed('1')),
              _buildKey('2', onTap: () => _onDigitPressed('2')),
              _buildKey('3', onTap: () => _onDigitPressed('3')),
            ]),
            Row(children: [
              _buildKey('4', onTap: () => _onDigitPressed('4')),
              _buildKey('5', onTap: () => _onDigitPressed('5')),
              _buildKey('6', onTap: () => _onDigitPressed('6')),
            ]),
            Row(children: [
              _buildKey('7', onTap: () => _onDigitPressed('7')),
              _buildKey('8', onTap: () => _onDigitPressed('8')),
              _buildKey('9', onTap: () => _onDigitPressed('9')),
            ]),
            Row(children: [
              _buildKey(
                'C',
                onTap: _onClear,
                icon: Icons.clear_rounded,
                semanticLabel: widget.isFr ? 'Effacer tout' : 'Clear PIN',
              ),
              _buildKey('0', onTap: () => _onDigitPressed('0')),
              _buildKey(
                '<',
                onTap: _onBackspace,
                icon: Icons.backspace_outlined,
                semanticLabel: widget.isFr ? 'Supprimer un chiffre' : 'Backspace',
              ),
            ]),
            if (showForgot) ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: _isWorking ? null : () => Navigator.pop(context, const PinDialogResult.forgot()),
                child: Text(
                  widget.isFr ? 'NIP oublié ? Réinitialiser le coffre' : 'Forgot PIN? Reset encrypted vault',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: CivicPalette.vermilion,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isWorking ? null : () => Navigator.pop(context),
          child: Text(
            widget.isFr ? 'ANNULER' : 'CANCEL',
            style: TextStyle(color: widget.textMuted, fontWeight: FontWeight.w800),
          ),
        ),
      ],
    );
  }
}