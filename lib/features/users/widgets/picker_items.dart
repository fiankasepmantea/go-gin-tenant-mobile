import 'package:material_ui/material_ui.dart';

/// One entry of a picker.
class PickerChoice {
  const PickerChoice(this.id, this.text);

  final String id;
  final String text;
}

/// The items of a picker: [noneText] (when given), the [choices], and the [current] value when it is not among them.
/// That one is shown but cannot be chosen again, so the form tells the truth about the user.
List<DropdownMenuItem<String?>> pickerItems(List<PickerChoice> choices, List<PickerChoice> all, String? current, {String? noneText}) {
  return <DropdownMenuItem<String?>>[
    if (noneText != null) DropdownMenuItem<String?>(value: null, child: Text(noneText)),
    for (final choice in choices)
      DropdownMenuItem<String?>(value: choice.id, child: Text(choice.text, overflow: TextOverflow.ellipsis)),
    if (current != null && !choices.any((PickerChoice c) => c.id == current))
      for (final choice in all.where((PickerChoice c) => c.id == current))
        DropdownMenuItem<String?>(
          value: choice.id,
          enabled: false,
          child: Text(choice.text, overflow: TextOverflow.ellipsis),
        ),
  ];
}
