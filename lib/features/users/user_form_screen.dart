import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../core/api/api_exception.dart';
import '../../core/i18n/app_strings.dart';
import '../../core/media/avatar_picker.dart';
import '../../core/ui/user_avatar.dart';
import '../../core/ui/validators.dart';
import '../../core/ui/widgets.dart';
import '../groups/group.dart';
import '../positions/position.dart';
import '../units/unit.dart';
import 'user.dart';
import 'users_controller.dart';

/// Creates a user, or edits one when [userId] is given.
class UserFormScreen extends ConsumerStatefulWidget {
  const UserFormScreen({super.key, this.userId});

  final String? userId;

  @override
  ConsumerState<UserFormScreen> createState() => _UserFormScreenState();
}

class _UserFormScreenState extends ConsumerState<UserFormScreen> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final TextEditingController _name = TextEditingController();
  final TextEditingController _username = TextEditingController();
  final TextEditingController _email = TextEditingController();
  final TextEditingController _password = TextEditingController();
  final TextEditingController _rank = TextEditingController(text: '0');

  bool get _editing => widget.userId != null;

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

  Future<void> _submit() async {
    if (_submitting) return;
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
    final unitList = ref.read(unitsProvider).valueOrNull ?? const <Unit>[];
    final positionList = ref.read(positionsProvider).valueOrNull ?? const <Position>[];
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
        await repository.update(
          widget.userId!,
          name: _name.text.trim(),
          email: _email.text.trim(),
          groupId: _groupId,
          // The level goes with the request only when it differs: a position sets it by itself.
          groupRank: _rankTouched || int.tryParse(_rank.text.trim()) != _loaded?.groupRank ? int.tryParse(_rank.text.trim()) : null,
          unitId: _unitId,
          includeUnit: canPickUnit,
          positionId: _positionId,
          includePosition: canPickPosition,
          extraGroupIds: canPickExtra ? extra : null,
          // Nobody can deactivate their own account, so the status is not sent for them.
          isActive: isMe ? null : _isActive,
        );
      } else {
        final createdId = await repository.create(
          name: _name.text.trim(),
          username: _username.text.trim(),
          email: _email.text.trim(),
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
    final title = _editing ? s.t('users.editTitle') : s.t('users.addTitle');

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
    final selectable = groups.any((Group g) => g.id == _groupId) ? _groupId : null;
    final units = ref.watch(unitsProvider).valueOrNull ?? const <Unit>[];
    final positionList = ref.watch(positionsProvider).valueOrNull ?? const <Position>[];
    final selectablePosition = positionList.any((Position p) => p.id == _positionId) ? _positionId : null;
    final chosenPosition = positionList.where((Position p) => p.id == selectablePosition).firstOrNull;
    final selectableUnit = units.any((Unit u) => u.id == _unitId) ? _unitId : null;
    final isMe = _editing && ref.watch(meProvider).valueOrNull?.userId == widget.userId;

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: <Widget>[
          if (_editing)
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
                    _PictureRow(
                      userId: widget.userId ?? '',
                      name: _name.text,
                      fileId: _loaded?.avatarFileId,
                      picked: _picked,
                      busy: _pictureBusy,
                      onChoose: _choosePicture,
                      onRemove: _editing && _loaded?.avatarFileId != null ? _removePicture : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _name,
                      decoration: InputDecoration(labelText: s.t('users.name')),
                      textInputAction: TextInputAction.next,
                      textCapitalization: TextCapitalization.words,
                      forceErrorText: s.fieldError(_error, 'name'),
                      validator: v.name,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _username,
                      readOnly: _editing,
                      decoration: InputDecoration(labelText: s.t('form.username')),
                      textInputAction: TextInputAction.next,
                      autocorrect: false,
                      enableSuggestions: false,
                      forceErrorText: s.fieldError(_error, 'username'),
                      validator: _editing ? null : v.username,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _email,
                      decoration: InputDecoration(labelText: s.t('users.email')),
                      textInputAction: _editing ? TextInputAction.done : TextInputAction.next,
                      keyboardType: TextInputType.emailAddress,
                      autocorrect: false,
                      enableSuggestions: false,
                      forceErrorText: s.fieldError(_error, 'email'),
                      validator: v.email,
                    ),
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
                    // Without permission to read groups there is no list to choose from; the group the user already
                    // has stays as it is (it is sent back unchanged).
                    if (canReadGroups) ...<Widget>[
                      const SizedBox(height: 16),
                      LabeledDropdown<String?>(
                        label: s.t('users.group'),
                        value: selectable,
                        hint: _editing ? null : s.t('users.chooseGroup'),
                        items: <DropdownMenuItem<String?>>[
                          // Editing may still remove the group; a new user must have one.
                          if (_editing) DropdownMenuItem<String?>(value: null, child: Text(s.t('users.noGroup'))),
                          for (final group in groups)
                            DropdownMenuItem<String?>(
                              value: group.id,
                              child: Text(group.name, overflow: TextOverflow.ellipsis),
                            ),
                        ],
                        onChanged: (String? value) => setState(() {
                          _groupId = value;
                          _prefillRank(value, groups);
                        }),
                      ),
                    ],
                    if (canExtra && canReadGroups && groups.length > 1) ...<Widget>[
                      const SizedBox(height: 16),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(s.t('users.extraGroups')),
                        subtitle: Text(s.t('users.extraGroupsHelp')),
                        value: _extraOn,
                        onChanged: (bool v) => setState(() => _extraOn = v),
                      ),
                      if (_extraOn) Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: <Widget>[
                          for (final group in groups)
                            if (group.id != _groupId)
                              FilterChip(
                                label: Text(group.name),
                                selected: _extraGroupIds.contains(group.id),
                                onSelected: (bool on) => setState(() {
                                  if (on) {
                                    _extraGroupIds.add(group.id);
                                  } else {
                                    _extraGroupIds.remove(group.id);
                                  }
                                }),
                              ),
                        ],
                      ),
                    ],
                    if (units.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 16),
                      LabeledDropdown<String?>(
                        label: s.t('users.unit'),
                        value: selectableUnit,
                        hint: _editing ? null : s.t('users.chooseUnit'),
                        items: <DropdownMenuItem<String?>>[
                          // Editing may still remove the unit; a new user must have one.
                          if (_editing) DropdownMenuItem<String?>(value: null, child: Text(s.t('users.noUnit'))),
                          for (final unit in units)
                            DropdownMenuItem<String?>(
                              value: unit.id,
                              child: Text(unit.label, overflow: TextOverflow.ellipsis),
                            ),
                        ],
                        onChanged: (String? value) => setState(() => _unitId = value),
                      ),
                    ],
                    if (positionList.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 16),
                      LabeledDropdown<String?>(
                        label: s.t('users.position'),
                        value: selectablePosition,
                        hint: _editing ? null : s.t('users.choosePosition'),
                        items: <DropdownMenuItem<String?>>[
                          if (_editing) DropdownMenuItem<String?>(value: null, child: Text(s.t('users.noPosition'))),
                          for (final position in positionList)
                            DropdownMenuItem<String?>(
                              value: position.id,
                              child: Text(position.label, overflow: TextOverflow.ellipsis),
                            ),
                        ],
                        onChanged: (String? value) => setState(() {
                          _positionId = value;
                          _prefillFromPosition(value, positionList);
                        }),
                      ),
                    ],
                    const SizedBox(height: 16),
                    if (!_editing && canReadGroups) ...<Widget>[
                      Text(
                        chosenPosition != null
                            ? s.t('users.rankFromPosition', <String, Object>{'n': chosenPosition.level})
                            : (_groupId == null
                                ? s.t('users.rankPickGroup')
                                : s.t('users.rankFromGroup', <String, Object>{'n': groups.where((Group g) => g.id == _groupId).firstOrNull?.defaultRank ?? 0})) +
                            (ladder.isEmpty ? '' : '\n${s.t('users.rankLadder', <String, Object>{'list': ladder})}'),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(s.t('users.rankManual')),
                        value: _rankManual,
                        onChanged: _groupId == null ? null : (bool v) => setState(() => _rankManual = v),
                      ),
                    ],
                    if (_editing || _rankManual || !canReadGroups) TextFormField(
                      controller: _rank,
                      enabled: _editing || _groupId != null || !canReadGroups,
                      decoration: InputDecoration(
                        labelText: s.t('users.rank'),
                        helperText: _editing
                            ? s.t('users.rankHelp')
                            : (_groupId == null
                                ? s.t('users.rankPickGroup')
                                : s.t('users.rankFromGroup', <String, Object>{'n': groups.where((Group g) => g.id == _groupId).firstOrNull?.defaultRank ?? 0})) +
                            (ladder.isEmpty || _editing ? '' : '\n${s.t('users.rankLadder', <String, Object>{'list': ladder})}'),
                        helperMaxLines: 3,
                      ),
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.done,
                      onChanged: (String _) => _rankTouched = true,
                      forceErrorText: s.fieldError(_error, 'group_rank'),
                      validator: (String? value) {
                        final rank = int.tryParse((value ?? '').trim());
                        return rank == null || rank < 0 || rank > 1000 ? s.t('users.rankInvalid') : null;
                      },
                    ),
                    if (!isMe) ...<Widget>[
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

/// The picture of the user with the buttons to choose or remove it.
class _PictureRow extends StatelessWidget {
  const _PictureRow({
    required this.userId,
    required this.name,
    required this.fileId,
    required this.picked,
    required this.busy,
    required this.onChoose,
    required this.onRemove,
  });

  final String userId;
  final String name;
  final String? fileId;
  final PickedImage? picked;
  final bool busy;
  final VoidCallback onChoose;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final chosen = picked;
    final has = chosen != null || (fileId != null && fileId!.isNotEmpty);
    return Row(
      children: <Widget>[
        if (chosen != null)
          CircleAvatar(radius: 36, backgroundImage: MemoryImage(chosen.bytes))
        else
          UserAvatar(userId: userId, name: name, fileId: fileId, radius: 36),
        const SizedBox(width: 16),
        Expanded(
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            children: <Widget>[
              OutlinedButton.icon(
                onPressed: busy ? null : onChoose,
                icon: busy
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.photo_outlined),
                label: Text(has ? s.t('avatar.change') : s.t('avatar.choose')),
              ),
              if (onRemove != null)
                TextButton(onPressed: busy ? null : onRemove, child: Text(s.t('avatar.remove'))),
            ],
          ),
        ),
      ],
    );
  }
}
