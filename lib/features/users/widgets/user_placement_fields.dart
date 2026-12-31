import 'package:material_ui/material_ui.dart';

import 'package:go_gin_tenant_mobile/core/i18n/app_strings.dart';
import 'package:go_gin_tenant_mobile/core/widgets/labeled_dropdown.dart';
import 'package:go_gin_tenant_mobile/features/positions/data/position.dart';
import 'package:go_gin_tenant_mobile/features/units/data/unit.dart';
import 'package:go_gin_tenant_mobile/features/users/logic/user_form_mode.dart';
import 'package:go_gin_tenant_mobile/features/users/widgets/picker_items.dart';

/// The unit and the position pickers of the user form. A picker is left out when the tenant has none of it, or when
/// the mode does not change it.
class UserPlacementFields extends StatelessWidget {
  const UserPlacementFields({
    super.key,
    required this.mode,
    required this.units,
    required this.unitChoices,
    required this.unitId,
    required this.onUnitChanged,
    required this.positions,
    required this.positionChoices,
    required this.positionId,
    required this.onPositionChanged,
  });

  final UserFormMode mode;
  final List<Unit> units;

  /// The units the signed-in user may hand out.
  final List<Unit> unitChoices;
  final String? unitId;
  final ValueChanged<String?> onUnitChanged;
  final List<Position> positions;

  /// The positions the signed-in user may hand out.
  final List<Position> positionChoices;
  final String? positionId;
  final ValueChanged<String?> onPositionChanged;

  bool get _levelMode => mode == UserFormMode.promote || mode == UserFormMode.demote;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final selectableUnit = units.any((Unit u) => u.id == unitId) ? unitId : null;
    final selectablePosition = positions.any((Position p) => p.id == positionId) ? positionId : null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (units.isNotEmpty && (mode == UserFormMode.add || mode == UserFormMode.transfer)) ...<Widget>[
          const SizedBox(height: 16),
          LabeledDropdown<String?>(
            label: s.t('users.unit'),
            value: selectableUnit,
            hint: s.t('users.chooseUnit'),
            items: pickerItems(
              <PickerChoice>[for (final unit in unitChoices) PickerChoice(unit.id, unit.label)],
              <PickerChoice>[for (final unit in units) PickerChoice(unit.id, unit.label)],
              unitId,
            ),
            onChanged: onUnitChanged,
          ),
        ],
        if (positions.isNotEmpty && (mode == UserFormMode.add || _levelMode)) ...<Widget>[
          const SizedBox(height: 16),
          LabeledDropdown<String?>(
            label: s.t('users.position'),
            value: selectablePosition,
            hint: s.t('users.choosePosition'),
            items: pickerItems(
              <PickerChoice>[for (final position in positionChoices) PickerChoice(position.id, position.label)],
              <PickerChoice>[for (final position in positions) PickerChoice(position.id, position.label)],
              positionId,
            ),
            onChanged: onPositionChanged,
          ),
        ],
      ],
    );
  }
}
