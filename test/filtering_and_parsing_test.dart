import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:indexocial/main.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  SocialResource buildResource({
    required String id,
    required String nameFr,
    String? nameEn,
    List<String> categoryIds = const ['HEALTH'],
    String region = 'PROVINCIAL (TOUT LE QUÉBEC)',
    String descFr = 'Description FR',
    String descEn = 'Description EN',
    String address = 'Montréal, QC',
    List<String> tags = const [],
    bool isCustom = false,
  }) {
    return SocialResource(
      id: id,
      nameFr: nameFr,
      nameEn: nameEn ?? nameFr,
      categoryIds: categoryIds,
      region: region,
      phone: '514-555-0100',
      website: 'https://example.org',
      address: address,
      descFr: descFr,
      descEn: descEn,
      tags: tags,
      isCustom: isCustom,
    );
  }

  group('Text & category parsing utilities', () {
    test('stripDiacritics normalizes French accents and ligatures', () {
      expect(stripDiacritics('Montréal Québec'), 'montreal quebec');
      expect(stripDiacritics('Aînés & Santé mentale'), 'aines & sante mentale');
      expect(stripDiacritics('Cœur Æther Façade Noël'), 'coeur aether facade noel');
      expect(stripDiacritics(''), '');
    });

    test('SocialResource.sortKey orders alphabetic before numeric before symbolic', () {
      final alpha = buildResource(id: 'a', nameFr: 'Écoute Entraide').sortKey(true);
      final numeric = buildResource(id: 'n', nameFr: '211 Québec').sortKey(true);
      final symbolic = buildResource(id: 's', nameFr: '(Urgence)').sortKey(true);
      expect(alpha, '0_ecouteentraide');
      expect(numeric, '1_211quebec');
      expect(symbolic, '2_urgence');
      expect(alpha.compareTo(numeric), lessThan(0));
      expect(numeric.compareTo(symbolic), lessThan(0));
    });

    test('SocialResource.fromJson normalizes French and English categories', () {
      String mapCat(String raw) => SocialResource.fromJson({
            'id': 'TEST',
            'nameFr': 'Test',
            'categoryId': raw,
          }).categoryIds.first;

      expect(mapCat('Crise / Suicide'), 'CRISIS');
      expect(mapCat('Santé mentale'), 'HEALTH');
      expect(mapCat('Aide alimentaire'), 'FOOD');
      expect(mapCat('Logement & Refuge'), 'HOUSING');
      expect(mapCat('Violence conjugale'), 'VIOLENCE');
      expect(mapCat('Premières Nations'), 'INDIGENOUS');
      expect(mapCat('Aînés'), 'SENIORS');
      expect(mapCat('Aide juridique'), 'LEGAL');
      expect(mapCat('Inconnu'), 'OTHER');
    });

    test('decodeHtmlEntities decodes named, decimal, and hex entities', () {
      expect(
        decodeHtmlEntities('Sant&eacute; &amp; &laquo;Qu&eacute;bec&raquo;'),
        'Santé & «Québec»',
      );
      expect(
        decodeHtmlEntities('L&#8217;&eacute;t&eacute; &#39;2025&#39; &#x2014; test'),
        "L'été '2025' — test",
      );
    });

    test('parsePubDate parses ISO-8601 and RFC-1123 dates', () {
      final iso = parsePubDate('2025-04-10T14:30:00Z');
      expect(iso, isNotNull);
      expect(iso!.year, 2025);

      final httpDate = parsePubDate('Thu, 10 Apr 2025 14:30:00 GMT');
      expect(httpDate, isNotNull);
      expect(httpDate!.month, 4);

      expect(parsePubDate('invalid'), isNull);
    });

    test('CivicPalette.onAccentColor chooses high-contrast foreground', () {
      expect(CivicPalette.onAccentColor(CivicPalette.signalYellow), CivicPalette.darkBg);
      expect(CivicPalette.onAccentColor(const Color(0xFF2B6CB0)), Colors.white);
    });
  });

  group('JSON resource parsing & deduplication', () {
    test('parseSocialResourcesJson parses valid items and skips malformed entries', () {
      final raw = jsonEncode([
        {
          'id': 'R1',
          'nameFr': 'Maison d’hébergement',
          'nameEn': 'Shelter House',
          'categoryId': 'Logement',
          'region': '06 - MONTRÉAL',
          'phone': '514-555-1234',
          'website': 'https://shelter.qc.ca',
          'address': '123 Rue Principale',
          'descFr': 'Refuge 24/7',
          'descEn': '24/7 shelter',
          'tags': ['nuit', 'urgence'],
        },
        'not-a-map',
      ]);

      final parsed = parseSocialResourcesJson(raw);
      expect(parsed, hasLength(1));
      expect(parsed.first.id, 'R1');
      expect(parsed.first.categoryIds, ['HOUSING']);
      expect(parsed.first.tags, ['nuit', 'urgence']);
      expect(parseSocialResourcesJson('{invalid'), isEmpty);
    });

    test('mergeDeduplicatedResources preserves custom > priority > base order without duplicates', () {
      final merged = mergeDeduplicatedResources(
        customResources: [buildResource(id: 'R1', nameFr: 'Custom R1', isCustom: true)],
        priorityResources: [
          buildResource(id: 'R1', nameFr: 'Priority R1'),
          buildResource(id: 'R2', nameFr: 'Priority R2'),
        ],
        baseResources: [
          buildResource(id: 'R2', nameFr: 'Base R2'),
          buildResource(id: 'R3', nameFr: 'Base R3'),
        ],
      );

      expect(merged.map((r) => '${r.id}:${r.nameFr}').toList(), [
        'R1:Custom R1',
        'R2:Priority R2',
        'R3:Base R3',
      ]);
    });
  });

  group('Directory & Saved filtering', () {
    final resources = [
      buildResource(
        id: '1',
        nameFr: 'Écoute Montréal',
        nameEn: 'Zurich Line',
        categoryIds: ['HEALTH'],
        region: '06 - MONTRÉAL',
      ),
      buildResource(
        id: '2',
        nameFr: 'Banque Alimentaire Québec',
        nameEn: 'Quebec Food Bank',
        categoryIds: ['FOOD'],
        region: '03 - CAPITALE-NATIONALE',
      ),
      buildResource(
        id: '3',
        nameFr: 'Ligne Provinciale 988',
        nameEn: 'Provincial Line 988',
        categoryIds: ['CRISIS'],
        region: kQuebecRegions.first,
      ),
      buildResource(
        id: '4',
        nameFr: 'Service Spécial',
        nameEn: 'Special Service',
        categoryIds: ['OTHER'],
        region: '06 - MONTRÉAL',
      ),
    ];

    test('filters directory by category, OTHER bucket, region + provincial, and diacritics', () {
      expect(
        filterDirectoryResources(
          resources: resources,
          searchQuery: '',
          selectedCategory: 'FOOD',
          wizardCatIds: {},
          wizardRegions: {},
          isFr: true,
        ).map((r) => r.id).toList(),
        ['2'],
      );

      expect(
        filterDirectoryResources(
          resources: resources,
          searchQuery: '',
          selectedCategory: 'OTHER',
          wizardCatIds: {},
          wizardRegions: {},
          isFr: true,
        ).map((r) => r.id).toList(),
        ['4'],
      );

      expect(
        filterDirectoryResources(
          resources: resources,
          searchQuery: '',
          selectedCategory: 'ALL',
          wizardCatIds: {},
          wizardRegions: {'06 - MONTRÉAL'},
          isFr: true,
        ).map((r) => r.id).toSet(),
        {'1', '3', '4'},
      );

      expect(
        filterDirectoryResources(
          resources: resources,
          searchQuery: 'ecoute montreal',
          selectedCategory: 'ALL',
          wizardCatIds: {},
          wizardRegions: {},
          isFr: true,
        ).map((r) => r.id).toList(),
        ['1'],
      );
    });

    test('filters saved resources by savedIds and favorite group', () {
      final group = FavoriteGroup(id: 'G1', name: 'Urgences', resourceIds: ['1', '3']);
      final filtered = filterSavedResources(
        resources: resources,
        savedIds: {'1', '2'},
        favoriteGroups: [group],
        selectedFavoriteGroupId: 'G1',
        savedSelectedCategory: 'ALL',
        savedSearchQuery: '',
        isFr: true,
      );
      expect(filtered.map((r) => r.id).toList(), ['1']);
    });
  });

  group('RSS / Atom parsing', () {
    test('parses RSS 2.0 and Atom XML feeds safely', () {
      const rssXml = '''
<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0">
  <channel>
    <item>
      <title>Aide &amp; Sant&eacute;</title>
      <link>https://example.ca/1</link>
      <pubDate>Thu, 10 Apr 2025 14:30:00 GMT</pubDate>
      <description>&lt;p&gt;Contenu &lt;b&gt;important&lt;/b&gt;.&lt;/p&gt;</description>
    </item>
  </channel>
</rss>
''';
      final rss = parseRssXml(rssXml, 'SRC');
      expect(rss, hasLength(1));
      expect(rss.first.title, 'Aide & Santé');
      expect(rss.first.description, 'Contenu important.');
      expect(rss.first.dateTime, isNotNull);

      const atomXml = '''
<?xml version="1.0" encoding="utf-8"?>
<feed xmlns="http://www.w3.org/2005/Atom">
  <entry>
    <title>Alerte M&eacute;t&eacute;o</title>
    <link rel="alternate" href="https://meteo.gc.ca/1" />
    <updated>2025-05-01T12:00:00Z</updated>
    <summary>Neige abondante.</summary>
  </entry>
</feed>
''';
      final atom = parseRssXml(atomXml, 'ECCC');
      expect(atom, hasLength(1));
      expect(atom.first.title, 'Alerte Météo');
      expect(atom.first.link, 'https://meteo.gc.ca/1');

      expect(parseRssXml('<broken', 'ERR'), isEmpty);
    });
  });

  group('Security & hostile-input regression matrix', () {
    test('sanitizeLaunchUri blocks hostile schemes/injection and normalizes tel/www', () {
      expect(sanitizeLaunchUri('javascript:alert(1)'), isNull);
      expect(sanitizeLaunchUri('file:///etc/passwd'), isNull);
      expect(sanitizeLaunchUri('intent:#Intent;end'), isNull);
      expect(sanitizeLaunchUri('https://211qc.ca\r\nX-Injected: 1'), isNull);
      expect(sanitizeLaunchUri('https://'), isNull);
      expect(sanitizeLaunchUri('tel:not-a-number'), isNull);

      final normalizedWeb = sanitizeLaunchUri('www.211qc.ca');
      expect(normalizedWeb?.toString(), 'https://www.211qc.ca');

      final normalizedTel = sanitizeLaunchUri('  TEL:+1 (514) 555-0100  ');
      expect(normalizedTel?.scheme, 'tel');
      expect(normalizedTel?.path, '+15145550100');
      expect(normalizedTel?.toString(), 'tel:+15145550100');

      expect(sanitizeLaunchUri('mailto:?subject=Hi&body=Test'), isNotNull);
      expect(sanitizeLaunchUri('sms:?body=Test'), isNotNull);
    });

    test('SocialResource.toVCard neutralizes CRLF injection, escapes delimiters, and filters URLs', () {
      final hostile = SocialResource(
        id: 'SEC-1',
        nameFr: 'Centre;Aide,QC\\Nord\r\nROLE:ADMIN',
        nameEn: 'Aid Center',
        categoryIds: const ['CRISIS'],
        region: '06 - MONTRÉAL',
        phone: '514-555-0100',
        website: 'https://example.org\r\nTEL:999',
        address: '100 Rue;Principale, Montréal',
        descFr: '',
        descEn: '',
        tags: const [],
      );

      final vcard = hostile.toVCard(true);
      expect(vcard, contains(r'FN:Centre\;Aide\,QC\\Nord ROLE:ADMIN'));
      expect(vcard, contains(r'ADR;TYPE=WORK:;;100 Rue\;Principale\, Montréal;;;;'));
      expect(vcard, isNot(contains('\r\nROLE:ADMIN')));
      expect(vcard, isNot(contains('TEL:999')));
      expect(vcard, isNot(contains('URL:')));

      final safe = buildResource(id: 'SEC-2', nameFr: 'Aide');
      expect(safe.toVCard(true), contains('URL:https://example.org'));
    });

    test('PersonalNote, FavoriteGroup, and parseRssSourcesJson resist hostile JSON shapes', () {
      final note = PersonalNote.fromJson({
        'id': 42,
        'title': 999,
        'content': null,
        'dateStr': 2025,
        'audioPath': null,
      });
      expect(note.id, '42');
      expect(note.title, '999');
      expect(note.content, '');
      expect(note.audioPath, isNull);

      final groupWithBadList = FavoriteGroup.fromJson({
        'id': 7,
        'name': 'Urgences',
        'iconName': null,
        'resourceIds': ['R1', null, 123, ''],
      });
      expect(groupWithBadList.id, '7');
      expect(groupWithBadList.iconName, 'folder');
      expect(groupWithBadList.resourceIds, ['R1', '123']);

      final groupWithScalarList = FavoriteGroup.fromJson({
        'id': 'G2',
        'name': 'Test',
        'resourceIds': 'corrupted',
      });
      expect(groupWithScalarList.resourceIds, isEmpty);

      expect(parseRssSourcesJson('{"not":"a list"}'), isEmpty);
      final sources = parseRssSourcesJson(jsonEncode([
        'bad-entry',
        {'source': 'EVIL', 'urlFr': 'javascript:alert(1)', 'urlEn': 'file:///etc/passwd'},
        {'source': 'QC', 'urlFr': 'https://quebec.ca/rss.xml', 'urlEn': 'file:///bad'},
      ]));
      expect(sources, hasLength(1));
      expect(sources.first.source, 'QC');
      expect(sources.first.urlFr, 'https://quebec.ca/rss.xml');
      expect(sources.first.urlEn, '');
    });

    test('decodeHtmlEntities resists out-of-range numeric entities, surrogates, and double-unescaping', () {
      expect(decodeHtmlEntities('&#9999999999; &#xFFFFFF; &#0; &#xD800;'), '&#9999999999; &#xFFFFFF; &#0; &#xD800;');
      expect(decodeHtmlEntities('&amp;lt;script&amp;gt;'), '&lt;script&gt;');
      expect(decodeHtmlEntities('No entities here'), 'No entities here');
    });

    test('parseRssXml strips hostile article links and truncates descriptions on surrogate boundaries', () {
      final padded = '${'a' * 199}🚨tail';
      final rssXml = '''
<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0">
  <channel>
    <item>
      <title>Alerte &#9999999999;</title>
      <link>javascript:alert(1)</link>
      <description>$padded</description>
    </item>
  </channel>
</rss>
''';
      final parsed = parseRssXml(rssXml, 'SRC');
      expect(parsed, hasLength(1));
      expect(parsed.first.link, '');
      expect(parsed.first.title, 'Alerte &#9999999999;');
      expect(parsed.first.description, '${'a' * 199}...');
    });
  });

  group('Per-note 4-digit PIN vault encryption', () {
    test('NoteVaultCrypto validates 4-digit PINs strictly', () {
      expect(NoteVaultCrypto.isValidPin('0000'), isTrue);
      expect(NoteVaultCrypto.isValidPin('4829'), isTrue);
      expect(NoteVaultCrypto.isValidPin('123'), isFalse);
      expect(NoteVaultCrypto.isValidPin('12345'), isFalse);
      expect(NoteVaultCrypto.isValidPin('12ab'), isFalse);
      expect(NoteVaultCrypto.isValidPin(''), isFalse);
    });

    test('encrypt/decrypt round-trip for notes and audio bytes + wrong PIN & tamper rejection', () async {
      final meta = await NoteVaultCrypto.createVaultMeta('2580', iterations: 10000);
      expect(await NoteVaultCrypto.unwrapVaultKey('0000', meta), isNull);

      final dek = await NoteVaultCrypto.unwrapVaultKey('2580', meta);
      expect(dek, isNotNull);
      expect(dek!.length, 32);

      const secretBody = 'Dossier #42 — Rendez-vous à Montréal 🔒';
      final cipherText = await NoteVaultCrypto.encryptText(secretBody, dek);
      expect(cipherText, isNot(contains('Montréal')));
      expect(await NoteVaultCrypto.decryptText(cipherText, dek), secretBody);

      // Tampering must fail closed
      final tampered = '${cipherText.substring(0, cipherText.length - 2)}AA';
      expect(await NoteVaultCrypto.decryptText(tampered, dek), isNull);

      // Binary voice recording round-trip
      final fakeAudio = Uint8List.fromList([0, 0, 0, 24, 102, 116, 121, 112, 77, 52, 65, 32, 99, 100]);
      final encAudio = await NoteVaultCrypto.encryptBytes(fakeAudio, dek);
      expect(encAudio, isNot(equals(fakeAudio)));
      final decAudio = await NoteVaultCrypto.decryptBytes(encAudio, dek);
      expect(decAudio, equals(fakeAudio));

      // Re-wrapping vault with new PIN preserves access to existing ciphertexts and invalidates old PIN
      final newMeta = await NoteVaultCrypto.rewrapVaultMeta(
        oldPin: '2580',
        newPin: '7391',
        currentMeta: meta,
        iterations: 10000,
      );
      expect(newMeta, isNotNull);
      expect(await NoteVaultCrypto.unwrapVaultKey('2580', newMeta!), isNull);

      final dekAfterChange = await NoteVaultCrypto.unwrapVaultKey('7391', newMeta);
      expect(dekAfterChange, isNotNull);
      expect(await NoteVaultCrypto.decryptText(cipherText, dekAfterChange!), secretBody);

      NoteVaultCrypto.zeroize(dek);
      NoteVaultCrypto.zeroize(dekAfterChange);
      expect(dek.every((b) => b == 0), isTrue);
    });

    test('PersonalNote preserves encrypted fields and defaults isEncrypted to false', () {
      final legacy = PersonalNote.fromJson({
        'id': '1',
        'title': 'RDV',
        'content': 'Clinique',
        'dateStr': '2026-12-09 10:00',
      });
      expect(legacy.isEncrypted, isFalse);
      expect(legacy.encryptedContent, isNull);

      const locked = PersonalNote(
        id: '2',
        title: 'Confidentiel',
        content: '',
        dateStr: '2026-12-09 10:05',
        audioPath: '/tmp/memo_1.m4a.enc',
        isEncrypted: true,
        encryptedContent: 'base64payload==',
      );
      final roundTrip = PersonalNote.fromJson(locked.toJson());
      expect(roundTrip.isEncrypted, isTrue);
      expect(roundTrip.title, 'Confidentiel');
      expect(roundTrip.content, '');
      expect(roundTrip.encryptedContent, 'base64payload==');
      expect(roundTrip.audioPath, '/tmp/memo_1.m4a.enc');
    });

    test('Argon2id v2 vault creation, unwrap, and upgrade from legacy v1 PBKDF2', () async {
      // Explicit Argon2id v2 creation with fast test parameters
      final argonMeta = await NoteVaultCrypto.createVaultMeta(
        '4291',
        useArgon2id: true,
        memoryKiB: 4096,
        argon2Passes: 1,
        parallelism: 1,
      );
      expect(argonMeta['v'], 2);
      expect(argonMeta['kdf'], 'argon2id');
      expect(await NoteVaultCrypto.unwrapVaultKey('0000', argonMeta), isNull);

      final dek = await NoteVaultCrypto.unwrapVaultKey('4291', argonMeta);
      expect(dek, isNotNull);
      final cipher = await NoteVaultCrypto.encryptText('Secret Argon2id', dek!);
      expect(await NoteVaultCrypto.decryptText(cipher, dek), 'Secret Argon2id');
      NoteVaultCrypto.zeroize(dek);

      // Legacy v1 PBKDF2 meta (without explicit 'kdf' field) still unwraps and upgrades to Argon2id on PIN change
      final legacyV1Meta = await NoteVaultCrypto.createVaultMeta('1111', iterations: 10000);
      legacyV1Meta.remove('kdf');
      final legacyDek = await NoteVaultCrypto.unwrapVaultKey('1111', legacyV1Meta);
      expect(legacyDek, isNotNull);
      final legacyCipher = await NoteVaultCrypto.encryptText('Legacy note', legacyDek!);
      NoteVaultCrypto.zeroize(legacyDek);

      final upgradedMeta = await NoteVaultCrypto.rewrapVaultMeta(
        oldPin: '1111',
        newPin: '9999',
        currentMeta: legacyV1Meta,
        useArgon2id: true,
        memoryKiB: 4096,
        argon2Passes: 1,
        parallelism: 1,
      );
      expect(upgradedMeta, isNotNull);
      expect(upgradedMeta!['v'], 2);
      expect(upgradedMeta['kdf'], 'argon2id');

      final upgradedDek = await NoteVaultCrypto.unwrapVaultKey('9999', upgradedMeta);
      expect(upgradedDek, isNotNull);
      expect(await NoteVaultCrypto.decryptText(legacyCipher, upgradedDek!), 'Legacy note');
      NoteVaultCrypto.zeroize(upgradedDek);
    });
  });

  group('Cloudflare R2 delta sync manifest parsing', () {
    test('parseDataManifestHashes extracts sha256 hashes safely and ignores malformed entries', () {
      const raw = '''
{
  "version": 1,
  "generatedAt": "2026-12-09T12:00:00Z",
  "files": {
    "06_montreal.json": {"sha256": "abc123", "size": 100},
    "added_resources.json": "def456",
    "broken.json": {"size": 10}
  }
}
''';
      final hashes = parseDataManifestHashes(raw);
      expect(hashes, {'06_montreal.json': 'abc123', 'added_resources.json': 'def456'});
      expect(parseDataManifestHashes('not json'), isEmpty);
      expect(parseDataManifestHashes(''), isEmpty);
    });
  });
}
