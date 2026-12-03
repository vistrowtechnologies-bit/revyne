import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

import 'deletion_repository.dart';

/// No share_plus / path_provider in pubspec, so the JSON goes through the same
/// share sheet the posters use (Printing.sharePdf, with a .json filename).
final exportSharerProvider = Provider<ExportSharer>(
  (ref) => (json, filename) => Printing.sharePdf(bytes: utf8.encode(json), filename: filename),
);

/// Fetches the export and shares it; falls back to copying the JSON. Returns a message to show.
Future<String> shareAccountExport(WidgetRef ref) async {
  final String json;
  try {
    json = await ref.read(accountDeletionRepositoryProvider).export();
  } catch (_) {
    return 'Could not prepare your data. Please try again.';
  }
  try {
    await ref.read(exportSharerProvider)(json, 'revyne-data-export.json');
    return 'Your data export is ready.';
  } catch (_) {
    await Clipboard.setData(ClipboardData(text: json));
    return 'Could not open the share sheet, so your data was copied instead.';
  }
}
