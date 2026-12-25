// How the codes the server uses read to people.
import 'package:flutter/material.dart';

import '../l10n/app_locale.dart';
import '../theme_tokens.dart';

String complaintStatusLabel(BuildContext context, String status) =>
    switch (status) {
      'open' => context.tr('مفتوحة', 'Open'),
      'in_progress' => context.tr('قيد المعالجة', 'In progress'),
      'closed' => context.tr('مغلقة', 'Closed'),
      _ => status,
    };

Color complaintStatusColor(String status) => switch (status) {
  'open' => ShifaColors.warning,
  'in_progress' => ShifaColors.info,
  _ => ShifaColors.success,
};

String priorityLabel(BuildContext context, String priority) =>
    switch (priority) {
      'high' => context.tr('عالية', 'High'),
      'low' => context.tr('منخفضة', 'Low'),
      _ => context.tr('عادية', 'Normal'),
    };

String applicationStatusLabel(BuildContext context, String status) =>
    switch (status) {
      'pending' => context.tr('قيد المراجعة', 'Pending'),
      'approved' => context.tr('مقبول', 'Approved'),
      'rejected' => context.tr('مرفوض', 'Rejected'),
      _ => status,
    };

Color applicationStatusColor(String status) => switch (status) {
  'approved' => ShifaColors.success,
  'rejected' => ShifaColors.error,
  _ => ShifaColors.warning,
};

String ruleLabel(BuildContext context, String rule) => switch (rule) {
  'acceptApplications' => context.tr(
    'استقبال طلبات انضمام الصيدليات',
    'Take pharmacy applications',
  ),
  'deliveryEnabled' => context.tr(
    'التوصيل مفعّل في المنصة',
    'Delivery enabled',
  ),
  'donationsOpen' => context.tr('قبول التبرعات الجديدة', 'Accept donations'),
  'maintenanceMode' => context.tr('وضع الصيانة', 'Maintenance mode'),
  _ => rule,
};

String auditActionLabel(BuildContext context, String action) {
  final (arabic, english) = switch (action) {
    'user_created' => ('أنشأ حسابًا', 'Created an account'),
    'user_suspended' => ('أوقف حسابًا', 'Suspended an account'),
    'user_restored' => ('أعاد تفعيل حساب', 'Restored an account'),
    'user_deleted' => ('حذف حسابًا', 'Deleted an account'),
    'self_deleted' => ('حذف حسابه بنفسه', 'Deleted their own account'),
    'password_reset' => ('أعاد تعيين كلمة مرور', 'Reset a password'),
    'role_patient' => ('حوّل الحساب إلى مريض', 'Made the account a patient'),
    'role_platform_admin' => (
      'منح صلاحية مدير النظام',
      'Made an administrator',
    ),
    'pharmacy_created' => ('أنشأ صيدلية', 'Created a pharmacy'),
    'pharmacy_edited' => ('عدّل صيدلية', 'Edited a pharmacy'),
    'pharmacy_suspended' => ('أوقف صيدلية', 'Suspended a pharmacy'),
    'pharmacy_restored' => ('أعاد تفعيل صيدلية', 'Restored a pharmacy'),
    'manager_assigned' => ('عيّن مدير صيدلية', 'Assigned a manager'),
    'manager_removed' => ('أزال مدير صيدلية', 'Removed a manager'),
    'application_approved' => ('قبل طلب انضمام', 'Approved an application'),
    'application_rejected' => ('رفض طلب انضمام', 'Rejected an application'),
    'medicine_edited' => ('عدّل دواءً', 'Edited a medicine'),
    'medicine_deleted' => ('حذف دواءً', 'Deleted a medicine'),
    'order_cancelled' => ('ألغى طلبًا', 'Cancelled an order'),
    'announcement_sent' => ('أرسل إعلانًا', 'Sent an announcement'),
    'announcement_deleted' => ('حذف إعلانًا', 'Deleted an announcement'),
    'video_added' => ('أضاف فيديو', 'Added a video'),
    'video_deleted' => ('حذف فيديو', 'Deleted a video'),
    'rating_deleted' => ('حذف تقييمًا', 'Deleted a review'),
    'complaint_updated' => ('حدّث شكوى', 'Updated a complaint'),
    'donation_under_review' => ('بدأ مراجعة تبرع', 'Started a donation review'),
    'donation_preliminarily_accepted' => (
      'قبل تبرعًا مبدئيًا',
      'Accepted a donation',
    ),
    'donation_rejected' => ('رفض تبرعًا', 'Rejected a donation'),
    'forum_post_approved' || 'Approved a forum post' => (
      'وافق على منشور في المنتدى',
      'Approved a forum post',
    ),
    'forum_post_rejected' || 'Rejected a forum post' => (
      'رفض منشورًا في المنتدى',
      'Rejected a forum post',
    ),
    'forum_post_removed' || 'Removed a forum post' => (
      'حذف منشورًا من المنتدى',
      'Removed a forum post',
    ),
    'forum_comment_removed' || 'Removed a forum comment' => (
      'حذف تعليقًا من المنتدى',
      'Removed a forum comment',
    ),
    'setting_on' => ('فعّل إعدادًا', 'Turned a rule on'),
    'setting_off' => ('أوقف إعدادًا', 'Turned a rule off'),
    _ => (action, action),
  };
  return context.tr(arabic, english);
}
