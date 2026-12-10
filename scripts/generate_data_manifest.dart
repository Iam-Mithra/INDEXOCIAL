import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart';

const List<String> _regionalFiles = [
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
  'added_resources.json',
];

String _toHex(List<int> bytes) {
  final sb = StringBuffer();
  for (final b in bytes) {
    sb.write(b.toRadixString(16).padLeft(2, '0'));
  }
  return sb.toString();
}

Future<void> main() async {
  final sha256 = Sha256();
  final filesMap = <String, Map<String, dynamic>>{};

  for (final fileName in _regionalFiles) {
    final file = File('assets/$fileName');
    if (!await file.exists()) {
      stderr.writeln('WARNING: Missing assets/$fileName');
      continue;
    }
    final bytes = await file.readAsBytes();
    final hash = await sha256.hash(bytes);
    filesMap[fileName] = {
      'sha256': _toHex(hash.bytes),
      'size': bytes.length,
    };
  }

  final extraPaths = <String, String>{
    'Rssfeed.json': 'assets/Rssfeed.json',
    'Privacy_policy.md': 'Privacy_policy.md',
  };
  for (final entry in extraPaths.entries) {
    final file = File(entry.value);
    if (await file.exists()) {
      final bytes = await file.readAsBytes();
      final hash = await sha256.hash(bytes);
      filesMap[entry.key] = {
        'sha256': _toHex(hash.bytes),
        'size': bytes.length,
      };
    }
  }

  final manifest = {
    'version': 1,
    'generatedAt': DateTime.now().toUtc().toIso8601String(),
    'files': filesMap,
  };

  final outFile = File('assets/data_manifest.json');
  const encoder = JsonEncoder.withIndent('  ');
  await outFile.writeAsString('${encoder.convert(manifest)}\n');
  stdout.writeln('Generated ${outFile.path} (${filesMap.length} files hashed).');
}
