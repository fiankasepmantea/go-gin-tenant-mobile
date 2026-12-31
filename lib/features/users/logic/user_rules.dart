import 'package:go_gin_tenant_mobile/features/groups/data/group.dart';
import 'package:go_gin_tenant_mobile/features/positions/data/position.dart';
import 'package:go_gin_tenant_mobile/features/units/data/unit.dart';

/// Where the signed-in user stands, for the pickers of the user forms: the level and the code of the unit. A rank
/// of 0 means "not known" (or no level at all): then nothing is filtered and the API decides.
class MyStanding {
  const MyStanding({this.rank = 0, this.unitCode});

  final int rank;
  final String? unitCode;

  static const MyStanding unknown = MyStanding();
}

/// The groups a user may be given: for somebody who does not decide permissions, only the groups strictly below
/// their own level (a group has the level `defaultRank`). When that leaves nothing (a tenant without a ladder of
/// levels), the whole list stays: the API decides.
List<Group> selectableGroups(List<Group> groups, {required bool tenantWide, required MyStanding me}) {
  if (tenantWide || me.rank <= 0) return groups;
  final below = groups.where((Group g) => g.defaultRank > 0 && g.defaultRank < me.rank).toList();
  return below.isEmpty ? groups : below;
}

/// The positions a user may be given: only those with a level below the level of the signed-in user.
List<Position> selectablePositions(List<Position> positions, {required bool tenantWide, required MyStanding me}) {
  if (tenantWide || me.rank <= 0) return positions;
  return positions.where((Position p) => p.level < me.rank).toList();
}

/// The units a user may be put in: the own unit and the units below it (their codes start with the own code).
List<Unit> selectableUnits(List<Unit> units, {required bool tenantWide, required MyStanding me}) {
  final code = me.unitCode;
  if (tenantWide || code == null || code.isEmpty) return units;
  return units.where((Unit u) => u.code.startsWith(code)).toList();
}

/// The group whose level is [level] (a position of level 40 belongs to the group that starts at 40), or null.
Group? groupForLevel(List<Group> groups, int level) {
  if (level <= 0) return null;
  for (final group in groups) {
    if (group.defaultRank == level) return group;
  }
  return null;
}

/// What is wrong with the new level of a promotion or a demotion, if anything.
enum LevelProblem { none, notHigher, notLower, notBelowMine }

LevelProblem levelProblem({
  required int level,
  required int current,
  required bool promote,
  required MyStanding me,
  required bool tenantWide,
}) {
  if (promote && level <= current) return LevelProblem.notHigher;
  if (!promote && level >= current) return LevelProblem.notLower;
  if (!tenantWide && me.rank > 0 && level >= me.rank) return LevelProblem.notBelowMine;
  return LevelProblem.none;
}
