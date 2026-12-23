import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/app_locale.dart';
import '../../models/admin_models.dart';
import '../../models/json_helpers.dart';
import '../../services/admin_api.dart';
import '../../services/auth_session.dart';
import '../../theme_tokens.dart';
import '../../widgets/admin/admin_ui.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/form_dialog.dart';
import 'admin_sections.dart';

Color _roleColor(String role) => switch (role) {
  'platform_admin' => ShifaColors.warning,
  'pharmacy_admin' => ShifaColors.info,
  _ => ShifaColors.primaryDark,
};

class AdminUsersPage extends StatefulWidget {
  const AdminUsersPage({super.key});

  @override
  State<AdminUsersPage> createState() => _AdminUsersPageState();
}

class _AdminUsersPageState extends State<AdminUsersPage> {
  int _version = 0;
  String _role = '';
  late final TextEditingController _search;

  @override
  void initState() {
    super.initState();
    _search = TextEditingController(
      text: takeRequestedSearch(AdminSection.users),
    );
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _changeRole(AdminUser user, String role) async {
    if (role == user.role) return;
    final ok = await confirmAction(
      context,
      title: context.tr('تغيير نوع الحساب', 'Change account type'),
      message: context.tr(
        'تغيير ${user.name} إلى «${roleLabel(context, role)}»؟ يسري التغيير فورًا.',
        'Change ${user.name} to "${roleLabel(context, role)}"? It takes effect immediately.',
      ),
      confirmLabel: context.tr('تغيير', 'Change'),
    );
    if (!ok || !mounted) return;
    try {
      await PlatformAdminApi.setRole(user.id, role);
      if (mounted) {
        showMessage(
          context,
          context.tr(
            'تم تحديث نوع الحساب وتعيين الصيدلية.',
            'The account role and pharmacy assignment were updated.',
          ),
        );
        setState(() => _version++);
      }
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  void _details(AdminUser user) => showDialog<void>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Row(
        children: [
          InitialsAvatar(user.name, color: _roleColor(user.role)),
          const SizedBox(width: ShifaSpacing.sm),
          Expanded(child: Text(user.name)),
        ],
      ),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DetailRow(context.tr('رقم الحساب', 'Account no.'), '${user.id}'),
            DetailRow(context.tr('البريد', 'Email'), user.email),
            DetailRow(
              context.tr('النوع', 'Type'),
              roleLabel(context, user.role),
            ),
            DetailRow(
              context.tr('تاريخ التسجيل', 'Joined'),
              formatDate(user.createdAt),
            ),
          ],
        ),
      ),
      actions: [
        TextButton.icon(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: user.email));
            if (dialog.mounted) Navigator.of(dialog).pop();
            if (mounted) {
              showMessage(context, context.tr('تم النسخ.', 'Copied.'));
            }
          },
          icon: const Icon(Icons.copy_rounded, size: 17),
          label: Text(context.tr('نسخ البريد', 'Copy email')),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialog).pop(),
          child: Text(context.tr('إغلاق', 'Close')),
        ),
      ],
    ),
  );

  /// Runs a change, then reloads the list and says it was done.
  Future<void> _apply(Future<void> Function() change, String done) async {
    try {
      await change();
      if (!mounted) return;
      showMessage(context, done);
      setState(() => _version++);
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  Future<void> _suspend(AdminUser user) async {
    final suspend = !user.suspended;
    final ok = await confirmAction(
      context,
      title: suspend
          ? context.tr('إيقاف الحساب', 'Suspend account')
          : context.tr('إعادة تفعيل الحساب', 'Restore account'),
      message: suspend
          ? context.tr(
              'لن يستطيع ${user.name} الدخول حتى تعيد تفعيله.',
              '${user.name} will not be able to sign in until you restore the account.',
            )
          : context.tr(
              'سيستطيع ${user.name} الدخول من جديد.',
              '${user.name} will be able to sign in again.',
            ),
      confirmLabel: suspend
          ? context.tr('إيقاف', 'Suspend')
          : context.tr('تفعيل', 'Restore'),
    );
    if (!ok || !mounted) return;
    await _apply(
      () => PlatformAdminApi.setUserSuspended(user.id, suspend),
      suspend
          ? context.tr('أوقفنا الحساب.', 'The account was suspended.')
          : context.tr('أعدنا تفعيل الحساب.', 'The account was restored.'),
    );
  }

  Future<void> _resetPassword(AdminUser user) async {
    final ok = await confirmAction(
      context,
      title: context.tr('إعادة تعيين كلمة المرور', 'Reset password'),
      message: context.tr(
        'ستتوقف كلمة مرور ${user.name} الحالية، وتظهر لك كلمة مؤقتة تسلّمها لصاحب الحساب.',
        "${user.name}'s password will stop working, and you will get a temporary one to hand over.",
      ),
      confirmLabel: context.tr('إعادة تعيين', 'Reset'),
    );
    if (!ok || !mounted) return;
    try {
      final password = await PlatformAdminApi.resetPassword(user.id);
      if (!mounted) return;
      // The new password also closes the person's open request, if any.
      setState(() => _version++);
      await showDialog<void>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(context.tr('كلمة المرور المؤقتة', 'Temporary password')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SelectableText(
                password,
                textDirection: TextDirection.ltr,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: ShifaSpacing.sm),
              Text(
                context.tr(
                  'لن تظهر مرة أخرى. أعطها لصاحب الحساب واطلب منه تغييرها.',
                  'It is shown only now. Give it to the owner and ask them to change it.',
                ),
              ),
            ],
          ),
          actions: [
            TextButton.icon(
              onPressed: () => Clipboard.setData(ClipboardData(text: password)),
              icon: const Icon(Icons.copy_rounded, size: 17),
              label: Text(context.tr('نسخ', 'Copy')),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialog).pop(),
              child: Text(context.tr('تم', 'Done')),
            ),
          ],
        ),
      );
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  Future<void> _delete(AdminUser user) async {
    final ok = await confirmAction(
      context,
      title: context.tr('حذف الحساب', 'Delete account'),
      message: context.tr(
        'ستُمحى بيانات ${user.name} الشخصية ولن يستطيع الدخول. تبقى طلباته السابقة في سجلات الصيدليات. لا يمكن التراجع.',
        "${user.name}'s personal details will be erased and sign-in stops. Past orders stay in pharmacy records. This cannot be undone.",
      ),
      confirmLabel: context.tr('حذف', 'Delete'),
    );
    if (!ok || !mounted) return;
    await _apply(
      () => PlatformAdminApi.deleteUser(user.id),
      context.tr('حُذف الحساب.', 'The account was deleted.'),
    );
  }

  Future<void> _addUser() async {
    final added = await showFormDialog(
      context,
      title: context.tr('إضافة مستخدم', 'Add user'),
      submitLabel: context.tr('إضافة', 'Add'),
      fields: [
        FieldSpec('name', context.tr('الاسم', 'Name')),
        FieldSpec(
          'email',
          context.tr('البريد الإلكتروني', 'Email'),
          keyboard: TextInputType.emailAddress,
          leftToRight: true,
        ),
        FieldSpec(
          'password',
          context.tr('كلمة مرور أولية', 'First password'),
          obscure: true,
          leftToRight: true,
          validator: (value) => value.length < 8
              ? context.tr('8 أحرف على الأقل.', 'At least 8 characters.')
              : null,
        ),
      ],
      onSubmit: (values) => PlatformAdminApi.createUser(
        name: values['name']!,
        email: values['email']!,
        password: values['password']!,
      ),
    );
    if (added && mounted) {
      showMessage(context, context.tr('أُنشئ الحساب.', 'Account created.'));
      setState(() => _version++);
    }
  }

  Widget _menu(BuildContext context, AdminUser user) {
    // Your own account and other administrators cannot be suspended or deleted.
    final protected =
        user.role == 'platform_admin' ||
        user.id == int.tryParse(AuthSession.instance.user?.id ?? '');
    return PopupMenuButton<String>(
      tooltip: context.tr('إجراءات', 'Actions'),
      onSelected: (action) => switch (action) {
        'details' => _details(user),
        'suspend' => _suspend(user),
        'reset' => _resetPassword(user),
        _ => _delete(user),
      },
      itemBuilder: (context) => [
        PopupMenuItem(
          value: 'details',
          child: Text(context.tr('عرض التفاصيل', 'View details')),
        ),
        if (!protected) ...[
          PopupMenuItem(
            value: 'suspend',
            child: Text(
              user.suspended
                  ? context.tr('إعادة تفعيل الحساب', 'Restore account')
                  : context.tr('إيقاف الحساب', 'Suspend account'),
            ),
          ),
          PopupMenuItem(
            value: 'reset',
            child: Text(
              context.tr('إعادة تعيين كلمة المرور', 'Reset password'),
            ),
          ),
          PopupMenuItem(
            value: 'delete',
            child: Text(context.tr('حذف الحساب', 'Delete account')),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) => AsyncSection<List<AdminUser>>(
    key: ValueKey('users$_version'),
    load: PlatformAdminApi.users,
    builder: (context, users, _) => _body(context, users),
  );

  Widget _body(BuildContext context, List<AdminUser> users) {
    final me = int.tryParse(AuthSession.instance.user?.id ?? '');
    final query = searchKey(_search.text);
    final shown = users
        .where(
          (u) =>
              (_role.isEmpty || u.role == _role) &&
              (query.isEmpty ||
                  searchKey(u.name).contains(query) ||
                  u.email.toLowerCase().contains(query)),
        )
        .toList();
    int count(String role) => users.where((u) => u.role == role).length;
    final filtered = query.isNotEmpty || _role.isNotEmpty;

    Widget tile(String label, String role, IconData icon) => StatTile(
      label: label,
      value: '${role.isEmpty ? users.length : count(role)}',
      icon: icon,
      color: _roleColor(role),
      onTap: () => setState(() => _role = role),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminPageHeader(
          title: context.tr('المستخدمون', 'Users'),
          subtitle: context.tr(
            'لتعيين مدير صيدلية استخدم قسم «الصيدليات».',
            'To make someone a pharmacy manager, use the "Pharmacies" section.',
          ),
          actions: [
            ExportButton(
              fileName: 'shifa-users',
              headers: [
                'ID',
                context.tr('الاسم', 'Name'),
                context.tr('البريد', 'Email'),
                context.tr('النوع', 'Type'),
                context.tr('تاريخ التسجيل', 'Joined'),
              ],
              rows: () => [
                for (final u in shown)
                  [
                    u.id,
                    u.name,
                    u.email,
                    roleLabel(context, u.role),
                    formatDate(u.createdAt),
                  ],
              ],
            ),
            FilledButton.icon(
              onPressed: _addUser,
              icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
              label: Text(context.tr('إضافة مستخدم', 'Add user')),
            ),
          ],
        ),
        AdminTileGrid(
          children: [
            tile(
              context.tr('كل الحسابات', 'All accounts'),
              '',
              Icons.people_outline_rounded,
            ),
            tile(
              context.tr('المرضى', 'Patients'),
              'patient',
              Icons.personal_injury_outlined,
            ),
            tile(
              context.tr('مدراء الصيدليات', 'Pharmacy managers'),
              'pharmacy_admin',
              Icons.storefront_outlined,
            ),
            tile(
              context.tr('مشرفو النظام', 'Administrators'),
              'platform_admin',
              Icons.shield_outlined,
            ),
          ],
        ),
        _ResetRequests(
          key: ValueKey('resets$_version'),
          onReset: _resetPassword,
        ),
        AdminSearchField(
          controller: _search,
          hint: context.tr('ابحث بالاسم أو البريد', 'Search by name or email'),
          onChanged: () => setState(() {}),
        ),
        const SizedBox(height: ShifaSpacing.sm),
        if (shown.isEmpty)
          EmptyState(
            icon: Icons.people_outline_rounded,
            title: filtered
                ? context.tr('لا توجد نتائج مطابقة.', 'No matching users.')
                : context.tr('لا يوجد مستخدمون بعد.', 'No users yet.'),
            message: filtered
                ? context.tr(
                    'تحقق من الاسم أو البريد الإلكتروني.',
                    'Check the name or email address.',
                  )
                : null,
            actionLabel: filtered
                ? context.tr('مسح البحث', 'Clear search')
                : null,
            onAction: filtered
                ? () => setState(() {
                    _search.clear();
                    _role = '';
                  })
                : null,
          )
        else
          AdminTable<AdminUser>(
            // A new filter starts again from the first page.
            key: ValueKey('$_role|$query'),
            rows: shown,
            columns: [
              AdminColumn(
                context.tr('المستخدم', 'User'),
                flex: 4,
                sortBy: (u) => searchKey(u.name),
                cell: (context, u) => Row(
                  children: [
                    InitialsAvatar(u.name, color: _roleColor(u.role)),
                    const SizedBox(width: ShifaSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            u.name,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          if (u.suspended)
                            Pill(
                              label: context.tr('موقوف', 'Suspended'),
                              color: ShifaColors.error,
                            ),
                          Text(
                            u.email,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: ShifaColors.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              AdminColumn(
                context.tr('تاريخ التسجيل', 'Joined'),
                sortBy: (u) => u.createdAt?.millisecondsSinceEpoch ?? 0,
                cell: (context, u) => Text(
                  u.createdAt == null ? '—' : formatDate(u.createdAt),
                  style: const TextStyle(fontSize: 12.5),
                ),
              ),
              AdminColumn(
                context.tr('النوع', 'Type'),
                flex: 3,
                sortBy: (u) => u.role,
                cell: (context, u) => DropdownButton<String>(
                  value: u.role,
                  isDense: true,
                  isExpanded: true,
                  underline: const SizedBox.shrink(),
                  // You cannot remove your own admin role, so it is locked.
                  onChanged: u.id == me
                      ? null
                      : (role) => role == null ? null : _changeRole(u, role),
                  items: [
                    for (final role in <String>{
                      'patient',
                      'platform_admin',
                      u.role,
                    })
                      DropdownMenuItem(
                        value: role,
                        child: Text(
                          roleLabel(context, role),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                ),
              ),
              AdminColumn('', flex: 1, cell: _menu),
            ],
          ),
      ],
    );
  }
}

/// "I forgot my password" requests. Hidden when there are none.
class _ResetRequests extends StatefulWidget {
  const _ResetRequests({super.key, required this.onReset});

  final Future<void> Function(AdminUser user) onReset;

  @override
  State<_ResetRequests> createState() => _ResetRequestsState();
}

class _ResetRequestsState extends State<_ResetRequests> {
  late Future<List<PasswordResetRequest>> _load =
      PlatformAdminApi.passwordResetRequests();

  Future<void> _dismiss(PasswordResetRequest request) async {
    try {
      await PlatformAdminApi.dismissPasswordResetRequest(request.id);
      if (mounted) {
        setState(() => _load = PlatformAdminApi.passwordResetRequests());
      }
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) =>
      FutureBuilder<List<PasswordResetRequest>>(
        future: _load,
        builder: (context, snapshot) {
          final requests = snapshot.data ?? const <PasswordResetRequest>[];
          if (requests.isEmpty) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(bottom: ShifaSpacing.sm),
            child: SectionCard(
              color: ShifaColors.warningContainer,
              borderColor: ShifaColors.warning.withValues(alpha: .35),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Icons.lock_reset_rounded, color: ShifaColors.warning),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          context.tr(
                            'طلبات استعادة كلمة المرور (${requests.length})',
                            'Password reset requests (${requests.length})',
                          ),
                          style: TextStyle(
                            color: shifaInk,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    context.tr(
                      'تأكد من هوية صاحب الحساب عند التواصل معه، ثم أعطه كلمة مؤقتة.',
                      'Check that you are talking to the account owner, then give them a temporary password.',
                    ),
                    style: TextStyle(color: shifaMuted, fontSize: 12.5),
                  ),
                  for (final request in requests) ...[
                    const Divider(height: 20),
                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        ConstrainedBox(
                          constraints: const BoxConstraints(minWidth: 220),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                request.user.name,
                                style: TextStyle(
                                  color: shifaInk,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                [
                                  request.user.email,
                                  ?request.contact,
                                  if (request.phone != null &&
                                      request.phone != request.contact)
                                    request.phone!,
                                  formatDateTime(request.createdAt),
                                ].join(' · '),
                                style: TextStyle(
                                  color: shifaMuted,
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Wrap(
                          spacing: 8,
                          children: [
                            TextButton(
                              onPressed: () => _dismiss(request),
                              child: Text(context.tr('إغلاق', 'Dismiss')),
                            ),
                            FilledButton.icon(
                              onPressed: () => widget.onReset(request.user),
                              icon: const Icon(Icons.key_rounded, size: 17),
                              label: Text(
                                context.tr('كلمة مؤقتة', 'Temporary password'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      );
}
