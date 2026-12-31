import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:go_gin_tenant_mobile/core/api/api_exception.dart';
import 'package:go_gin_tenant_mobile/core/i18n/app_strings.dart';
import 'package:go_gin_tenant_mobile/core/media/avatar_picker.dart';
import 'package:go_gin_tenant_mobile/core/validation/validators.dart';
import 'package:go_gin_tenant_mobile/core/widgets/error_view.dart';
import 'package:go_gin_tenant_mobile/core/widgets/feedback.dart';
import 'package:go_gin_tenant_mobile/core/widgets/notice_banner.dart';
import 'package:go_gin_tenant_mobile/core/widgets/password_field.dart';
import 'package:go_gin_tenant_mobile/features/auth/logic/auth_providers.dart';
import 'package:go_gin_tenant_mobile/features/groups/data/group.dart';
import 'package:go_gin_tenant_mobile/features/groups/logic/groups_providers.dart';
import 'package:go_gin_tenant_mobile/features/positions/data/position.dart';
import 'package:go_gin_tenant_mobile/features/positions/logic/positions_providers.dart';
import 'package:go_gin_tenant_mobile/features/units/data/unit.dart';
import 'package:go_gin_tenant_mobile/features/units/logic/units_providers.dart';
import 'package:go_gin_tenant_mobile/features/users/data/user.dart';
import 'package:go_gin_tenant_mobile/features/users/logic/user_form_mode.dart';
import 'package:go_gin_tenant_mobile/features/users/logic/user_rules.dart';
import 'package:go_gin_tenant_mobile/features/users/logic/users_controller.dart';
import 'package:go_gin_tenant_mobile/features/users/logic/users_providers.dart';
import 'package:go_gin_tenant_mobile/features/users/widgets/user_group_fields.dart';
import 'package:go_gin_tenant_mobile/features/users/widgets/user_picture_row.dart';
import 'package:go_gin_tenant_mobile/features/users/widgets/user_placement_fields.dart';
import 'package:go_gin_tenant_mobile/features/users/widgets/user_profile_fields.dart';
import 'package:go_gin_tenant_mobile/features/users/widgets/user_rank_fields.dart';

/// Creates a user, or changes one when [userId] is given (see [UserFormMode]).
class UserFormScreen extends ConsumerStatefulWidget {
  const UserFormScreen({super.key, this.userId, this.mode = UserFormMode.add});

  final String? userId;
  final UserFormMode mode;

  @override
  ConsumerState<UserFormScreen> createState() => _UserFormScreenState();
}

class _UserFormScreenState extends ConsumerState<UserFormScreen> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final TextEditingController _name = TextEditingController();
  final TextEditingController _username = TextEditingController();
  final TextEditingController _email = TextEditingController();
  final TextEditingController _phone = TextEditingController();
  final TextEditingController _password = TextEditingController();
  final TextEditingController _rank = TextEditingController(text: '0');

  bool get _editing => widget.userId != null;
  UserFormMode get _mode => widget.mode;

  /// The profile fields (name, e-mail, picture, status) belong to adding and editing only.
  bool get _profileFields => _mode == UserFormMode.add || _mode == UserFormMode.edit;

  /// A promotion or a demotion: the position, the group and the new level.
  bool get _levelMode => _mode == UserFormMode.promote || _mode == UserFormMode.demote;

  User? _loaded;
  Object? _loadError;
  bool _loading = false;
  bool _submitting = false;
  Object? _error;
  String? _groupId;
  String? _unitId;
  String? _positionId;
  final Set<String> _extraGroupIds = <String>{};
  bool _isActive = true;
  // The level starts with the default of the chosen group; once it was typed by hand, choosing another group no
  // longer overwrites it.
  bool _rankTouched = false;
  // Adding: the level comes from the group; typing one is an explicit exception (the switch).
  bool _rankManual = false;

  /// The switch of the extra groups: off hides the list and sends no extra group.
  bool _extraOn = false;
  // A picture chosen while adding: it is sent right after the user was created.
  PickedImage? _picked;
  bool _pictureBusy = false;

  @override
  void initState() {
    super.initState();
    if (_editing) _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _username.dispose();
    _email.dispose();
    _phone.dispose();
    _password.dispose();
    _rank.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final user = await ref.read(usersRepositoryProvider).get(widget.userId!);
      if (!mounted) return;
      setState(() {
        _loaded = user;
        _name.text = user.name;
        _username.text = user.username;
        _email.text = user.email;
        _phone.text = user.phone ?? '';
        _groupId = user.groupId;
        _unitId = user.unitId;
        _positionId = user.positionId;
        _extraGroupIds
          ..clear()
          ..addAll(user.extraGroups.map((GroupRef g) => g.id));
        _extraOn = user.extraGroups.isNotEmpty;
        _rank.text = '${user.groupRank}';
        _isActive = user.isActive;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadError = error;
        _loading = false;
      });
    }
  }

  /// Chooses a picture. When editing it is saved at once (it is its own request), when adding it waits for Save.
  Future<void> _choosePicture() async {
    if (_pictureBusy) return;
    final picked = await ref.read(avatarPickerProvider)();
    if (picked == null || !mounted) return;
    if (!_editing) {
      setState(() => _picked = picked);
      return;
    }
    await _savePicture(() => ref.read(usersRepositoryProvider).setAvatar(widget.userId!, picked.bytes, filename: picked.name));
  }

  Future<void> _removePicture() => _savePicture(() => ref.read(usersRepositoryProvider).removeAvatar(widget.userId!));

  Future<void> _savePicture(Future<void> Function() job) async {
    setState(() => _pictureBusy = true);
    try {
      await job();
      final fresh = await ref.read(usersRepositoryProvider).get(widget.userId!);
      if (!mounted) return;
      setState(() => _loaded = fresh);
      ref.invalidate(profileProvider);
      await ref.read(usersControllerProvider.notifier).refresh(silent: true);
    } catch (error) {
      if (mounted) showMessage(context, context.s.errorText(error));
    } finally {
      if (mounted) setState(() => _pictureBusy = false);
    }
  }

  /// The level a new member of [groupId] starts with, unless one was typed by hand.
  void _prefillRank(String? groupId, List<Group> groups) {
    if (_rankTouched || groupId == _loaded?.groupId) return;
    final group = groups.where((Group g) => g.id == groupId).firstOrNull;
    _rank.text = '${group?.defaultRank ?? 0}';
  }

  /// The level of a position: it fills the level field unless one was typed by hand.
  void _prefillFromPosition(String? positionId, List<Position> positions) {
    if (_rankTouched) return;
    final position = positions.where((Position p) => p.id == positionId).firstOrNull;
    if (position != null) _rank.text = '${position.level}';
  }

  /// The group that starts at the level of the chosen position, when the choices have one (promotion, demotion).
  void _suggestGroup(String? positionId, List<Position> positions, List<Group> choices) {
    final position = positions.where((Position p) => p.id == positionId).firstOrNull;
    if (position == null) return;
    final group = groupForLevel(choices, position.level);
    if (group != null) _groupId = group.id;
  }

  /// A transfer, a promotion or a demotion: only the fields of that action are sent, so the history says what it was.
  Future<void> _submitChange() async {
    if (_submitting) return;
    if (_error != null) {
      setState(() => _error = null);
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
    }
    if (!(_form.currentState?.validate() ?? false)) return;
    final user = _loaded;
    if (user == null) return;
    final s = context.s;
    final fields = <String, dynamic>{};
    final canReadGroups = ref.read(canReadGroupsProvider);
    if (_mode == UserFormMode.transfer) {
      final unitList = ref.read(unitsProvider).valueOrNull ?? const <Unit>[];
      if (_unitId == null && unitList.isNotEmpty) {
        showMessage(context, s.t('users.unitRequired'));
        return;
      }
      if (_unitId != user.unitId) fields['unit_id'] = _unitId ?? '';
      if (canReadGroups && _groupId != user.groupId) fields['group_id'] = _groupId ?? '';
    } else {
      // The level follows the position, so a position is needed (and it must be another one).
      final positions = ref.read(positionsProvider).valueOrNull ?? const <Position>[];
      final chosen = positions.where((Position p) => p.id == _positionId).firstOrNull;
      if (chosen == null || _positionId == user.positionId) {
        showMessage(context, s.t('users.positionRequired'));
        return;
      }
      final level = chosen.level;
      final tenantWide = ref.read(permissionsProvider).valueOrNull?.can('GET', 'rbac/endpoints') ?? false;
      final me = ref.read(myStandingProvider);
      final problem = levelProblem(
        level: level,
        current: user.groupRank,
        promote: _mode == UserFormMode.promote,
        me: me,
        tenantWide: tenantWide,
      );
      if (problem != LevelProblem.none) {
        final text = switch (problem) {
          LevelProblem.notHigher => s.t('users.levelHigher', <String, Object>{'n': user.groupRank}),
          LevelProblem.notLower => s.t('users.levelLower', <String, Object>{'n': user.groupRank}),
          LevelProblem.notBelowMine => s.t('users.levelBelowYours', <String, Object>{'n': me.rank}),
          LevelProblem.none => '',
        };
        showMessage(context, text);
        return;
      }
      fields['position_id'] = chosen.id;
      if (canReadGroups && _groupId != null && _groupId != user.groupId) fields['group_id'] = _groupId;
    }
    if (fields.isEmpty) {
      showMessage(context, s.t('users.nothingChanged'));
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final repo = ref.read(usersRepositoryProvider);
      if (_mode == UserFormMode.transfer) {
        await repo.transfer(widget.userId!, fields);
      } else {
        await repo.changeLevel(
          widget.userId!,
          promote: _mode == UserFormMode.promote,
          positionId: fields['position_id'] as String,
          groupId: fields['group_id'] as String?,
        );
      }
      if (!mounted) return;
      await ref.read(usersControllerProvider.notifier).refresh(silent: true);
      if (!mounted) return;
      showMessage(context, context.s.t('form.saved'));
      context.pop();
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (_mode == UserFormMode.transfer || _levelMode) return _submitChange();
    if (_error != null) {
      // Drop the server's field messages first (forceErrorText would make validate() fail again).
      setState(() => _error = null);
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
    }
    if (!(_form.currentState?.validate() ?? false)) return;
    // A new user always gets a group: it decides the permissions and the starting level. Without permission to
    // read groups there is no list to choose from, so the check is skipped there.
    if (!_editing && _groupId == null && ref.read(canReadGroupsProvider)) {
      showMessage(context, context.s.t('users.groupRequired'));
      return;
    }
    // The same for the unit when the organisation has units (the API stays tolerant; the form is strict).
    final wide = ref.read(permissionsProvider).valueOrNull?.can('GET', 'rbac/endpoints') ?? false;
    final standing = ref.read(myStandingProvider);
    final unitList = selectableUnits(ref.read(unitsProvider).valueOrNull ?? const <Unit>[], tenantWide: wide, me: standing);
    final positionList =
        selectablePositions(ref.read(positionsProvider).valueOrNull ?? const <Position>[], tenantWide: wide, me: standing);
    if (!_editing && _positionId == null && positionList.isNotEmpty) {
      showMessage(context, context.s.t('users.positionRequired'));
      return;
    }
    if (!_editing && _unitId == null && unitList.isNotEmpty) {
      showMessage(context, context.s.t('users.unitRequired'));
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    final repository = ref.read(usersRepositoryProvider);
    final isMe = _editing && ref.read(meProvider).valueOrNull?.userId == widget.userId;
    // The unit is only sent when the picker could show it: without the list of units (no permission to read them)
    // the unit of the user stays as it is.
    final units = ref.read(unitsProvider).valueOrNull ?? const <Unit>[];
    final positions = ref.read(positionsProvider).valueOrNull ?? const <Position>[];
    final canPickPosition = positions.isNotEmpty && (_positionId == null || positions.any((Position p) => p.id == _positionId));
    final canPickUnit = units.isNotEmpty && (_unitId == null || units.any((Unit u) => u.id == _unitId));
    // The extra groups are only sent when the picker could show all of them (the groups may not be readable).
    final groups = ref.read(groupsProvider).valueOrNull ?? const <Group>[];
    final canExtra = ref.read(permissionsProvider).valueOrNull?.can('GET', 'rbac/endpoints') ?? false;
    final canPickExtra = canExtra && groups.length > 1 && _extraGroupIds.every((String id) => groups.any((Group g) => g.id == id));
    // With the switch off no extra group is sent; editing sends an empty list, which removes the old ones.
    final extra = _extraOn ? _extraGroupIds.where((String id) => id != _groupId).toList() : <String>[];
    var pictureFailed = false;
    try {
      if (_editing) {
        // The group, unit, position and level are not part of editing: they change with Transfer, Promote and Demote.
        await repository.updateProfile(
          widget.userId!,
          name: _name.text.trim(),
          email: _email.text.trim(),
          phone: _phone.text.trim(),
          extraGroupIds: canPickExtra ? extra : null,
          // Nobody can deactivate their own account, so the status is not sent for them.
          isActive: isMe ? null : _isActive,
        );
      } else {
        final createdId = await repository.create(
          name: _name.text.trim(),
          username: _username.text.trim(),
          email: _email.text.trim(),
          phone: _phone.text.trim(),
          password: _password.text,
          isActive: _isActive,
          groupId: _groupId,
          groupRank: _rankManual ? int.tryParse(_rank.text.trim()) : null,
          unitId: canPickUnit ? _unitId : null,
          positionId: canPickPosition ? _positionId : null,
          extraGroupIds: canPickExtra ? extra : null,
        );
        final picked = _picked;
        if (picked != null && createdId != null) {
          // The user exists now: a picture that fails does not undo that. It is said, and can be added by editing.
          try {
            await repository.setAvatar(createdId, picked.bytes, filename: picked.name);
          } catch (_) {
            pictureFailed = true;
          }
        }
      }
      if (!mounted) return;
      await ref.read(usersControllerProvider.notifier).refresh(silent: true);
      if (!mounted) return;
      showMessage(context, context.s.t(pictureFailed ? 'avatar.failedAfterCreate' : 'form.saved'));
      context.pop();
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final v = Validators(s);
    final title = switch (_mode) {
      UserFormMode.add => s.t('users.addTitle'),
      UserFormMode.edit => s.t('users.editTitle'),
      UserFormMode.transfer => s.t('users.transferTitle'),
      UserFormMode.promote => s.t('users.promoteTitle'),
      UserFormMode.demote => s.t('users.demoteTitle'),
    };

    if (_editing && _loading) {
      return Scaffold(appBar: AppBar(title: Text(title)), body: const Center(child: CircularProgressIndicator()));
    }
    if (_editing && _loaded == null) {
      return Scaffold(
        appBar: AppBar(title: Text(title)),
        body: ErrorView(error: _loadError ?? const ApiException.unexpected(), onRetry: _load),
      );
    }

    final groups = ref.watch(groupsProvider).valueOrNull ?? const <Group>[];
    // Where each role starts, lowest first (for example "Staff 10 · Head 30"): it shows how the levels are used.
    final ranked = groups.where((Group g) => g.defaultRank > 0).toList()
      ..sort((Group a, Group b) => a.defaultRank.compareTo(b.defaultRank));
    final ladder = ranked.map((Group g) => '${g.name} ${g.defaultRank}').join(' · ');
    final canReadGroups = ref.watch(canReadGroupsProvider);
    // More groups mean more permissions: only the users who decide permissions hand them out.
    final canExtra = ref.watch(permissionsProvider).valueOrNull?.can('GET', 'rbac/endpoints') ?? false;
    final units = ref.watch(unitsProvider).valueOrNull ?? const <Unit>[];
    final positionList = ref.watch(positionsProvider).valueOrNull ?? const <Position>[];
    final selectablePosition = positionList.any((Position p) => p.id == _positionId) ? _positionId : null;
    final chosenPosition = positionList.where((Position p) => p.id == selectablePosition).firstOrNull;
    final isMe = _editing && ref.watch(meProvider).valueOrNull?.userId == widget.userId;
    // Somebody who does not decide permissions only picks what is below their own level and unit (the API says no
    // to the rest): the pickers do not offer it.
    final standing = ref.watch(myStandingProvider);
    final groupChoices = selectableGroups(groups, tenantWide: canExtra, me: standing);
    final unitChoices = selectableUnits(units, tenantWide: canExtra, me: standing);
    final positionChoices = selectablePositions(positionList, tenantWide: canExtra, me: standing);
    final showRankField = (_mode == UserFormMode.add && (_rankManual || !canReadGroups)) || _levelMode;
    final loaded = _loaded;
    final current = loaded == null
        ? ''
        : <String>[
            loaded.displayName,
            if (loaded.unitName != null) loaded.unitName!,
            if (loaded.groupName != null) loaded.groupName!,
            if (loaded.positionName != null) loaded.positionName!,
            '${s.t('users.rankShort')} ${loaded.groupRank}',
          ].join('  ·  ');
    final rankHelper = _levelMode
        ? s.t(_mode == UserFormMode.promote ? 'users.promoteHelp' : 'users.demoteHelp', <String, Object>{'n': loaded?.groupRank ?? 0}) +
            (standing.rank > 0 && !canExtra ? '\n${s.t('users.levelBelowYours', <String, Object>{'n': standing.rank})}' : '')
        : _editing
            ? s.t('users.rankHelp')
            : (_groupId == null
                    ? s.t('users.rankPickGroup')
                    : s.t('users.rankFromGroup', <String, Object>{'n': groups.where((Group g) => g.id == _groupId).firstOrNull?.defaultRank ?? 0})) +
                (ladder.isEmpty ? '' : '\n${s.t('users.rankLadder', <String, Object>{'list': ladder})}');

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: <Widget>[
          if (_mode == UserFormMode.edit)
            IconButton(
              tooltip: s.t('users.history'),
              onPressed: () => context.push('/users/history/${widget.userId}'),
              icon: const Icon(Icons.history),
            ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (_error != null) ...<Widget>[
                      NoticeBanner(text: s.errorText(_error!), isError: true),
                      const SizedBox(height: 16),
                    ],
                    // A transfer, a promotion or a demotion shows who it is about and where the user stands now.
                    if (!_profileFields) ...<Widget>[
                      Text(s.t('users.currentState', <String, Object>{'text': current}), style: Theme.of(context).textTheme.bodyMedium),
                      const SizedBox(height: 16),
                    ],
                    if (_profileFields) ...<Widget>[
                      UserPictureRow(
                        userId: widget.userId ?? '',
                        name: _name.text,
                        fileId: _loaded?.avatarFileId,
                        picked: _picked,
                        busy: _pictureBusy,
                        onChoose: _choosePicture,
                        onRemove: _editing && _loaded?.avatarFileId != null ? _removePicture : null,
                      ),
                      const SizedBox(height: 16),
                      UserProfileFields(
                        name: _name,
                        username: _username,
                        email: _email,
                        phone: _phone,
                        editing: _editing,
                        error: _error,
                      ),
                    ],
                    if (!_editing) ...<Widget>[
                      const SizedBox(height: 16),
                      PasswordField(
                        controller: _password,
                        label: s.t('form.password'),
                        autofillHints: const <String>[AutofillHints.newPassword],
                        textInputAction: TextInputAction.done,
                        serverError: s.fieldError(_error, 'password'),
                        validator: v.password,
                      ),
                    ],
                    UserGroupFields(
                      mode: _mode,
                      groups: groups,
                      groupChoices: groupChoices,
                      groupId: _groupId,
                      canReadGroups: canReadGroups,
                      canExtra: canExtra,
                      extraOn: _extraOn,
                      extraGroupIds: _extraGroupIds,
                      onGroupChanged: (String? value) => setState(() {
                        _groupId = value;
                        if (_mode != UserFormMode.transfer) _prefillRank(value, groups);
                      }),
                      onExtraToggled: (bool value) => setState(() => _extraOn = value),
                      onExtraSelected: (String id, bool on) => setState(() {
                        if (on) {
                          _extraGroupIds.add(id);
                        } else {
                          _extraGroupIds.remove(id);
                        }
                      }),
                    ),
                    UserPlacementFields(
                      mode: _mode,
                      units: units,
                      unitChoices: unitChoices,
                      unitId: _unitId,
                      onUnitChanged: (String? value) => setState(() => _unitId = value),
                      positions: positionList,
                      positionChoices: positionChoices,
                      positionId: _positionId,
                      onPositionChanged: (String? value) => setState(() {
                        _positionId = value;
                        _prefillFromPosition(value, positionList);
                        if (_levelMode) _suggestGroup(value, positionList, groupChoices);
                      }),
                    ),
                    const SizedBox(height: 16),
                    UserRankFields(
                      mode: _mode,
                      editing: _editing,
                      controller: _rank,
                      groups: groups,
                      groupId: _groupId,
                      chosenPosition: chosenPosition,
                      ladder: ladder,
                      canReadGroups: canReadGroups,
                      showField: showRankField,
                      manual: _rankManual,
                      onManualChanged: (bool value) => setState(() => _rankManual = value),
                      onTouched: () => _rankTouched = true,
                      helper: rankHelper,
                      error: _error,
                    ),
                    if (!isMe && _profileFields) ...<Widget>[
                      const SizedBox(height: 8),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(s.t('form.isActive')),
                        value: _isActive,
                        onChanged: (bool value) => setState(() => _isActive = value),
                      ),
                    ],
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: _submitting ? null : _submit,
                      child: _submitting
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                          : Text(s.t('form.save')),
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
}
