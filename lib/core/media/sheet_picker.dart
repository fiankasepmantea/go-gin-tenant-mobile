import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

/// A spreadsheet the user chose.
class PickedSheet {
  const PickedSheet({required this.bytes, required this.name});

  final Uint8List bytes;
  final String name;
}

/// Chooses an Excel file. A function, so a test can replace it (see [spreadsheetPickerProvider]).
typedef SpreadsheetPicker = Future<PickedSheet?> Function();

/// The file chooser of the phone, limited to `.xlsx`. The system chooser needs no storage permission.
Future<PickedSheet?> pickSpreadsheet() async {
  final result = await FilePicker.platform.pickFiles(
    type: FileType.custom,
    allowedExtensions: <String>['xlsx'],
    withData: true,
  );
  if (result == null || result.files.isEmpty) return null;
  final file = result.files.first;
  final bytes = file.bytes;
  if (bytes == null) return null;
  return PickedSheet(bytes: bytes, name: file.name);
}
