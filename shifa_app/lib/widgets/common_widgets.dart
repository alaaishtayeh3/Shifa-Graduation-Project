import 'package:flutter/material.dart';

import '../app/app_routes.dart';
import '../l10n/app_locale.dart';
import '../services/app_theme.dart';
import '../services/api_client.dart';
import '../services/auth_session.dart';
import '../theme_tokens.dart';
import 'async_states.dart';

/// A white rounded card, the look used across the app: a hairline border and
/// a very soft shadow. Pass [onTap] to make the whole card pressable.
class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    required this.child,
    this.margin = const EdgeInsets.only(bottom: ShifaSpacing.sm),
    this.padding = const EdgeInsets.all(ShifaSpacing.md),
    this.color,
    this.borderColor,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry margin;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Color? borderColor;
  final VoidCallback? onTap;

  // A Material surface (not a coloured Container), so list tiles and switches inside the
  // card can paint their own background and ink splashes.
  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(ShifaRadii.card);
    final body = Padding(padding: padding, child: child);
    return Padding(
      padding: margin,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: ShifaShadows.card,
        ),
        child: Material(
          // A see-through fill would show the shadow behind it as a grey patch.
          color: Color.alphaBlend(
            color ?? ShifaColors.surface,
            ShifaColors.surface,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(color: borderColor ?? ShifaColors.border),
          ),
          clipBehavior: onTap == null ? Clip.none : Clip.antiAlias,
          child: onTap == null
              ? body
              : InkWell(onTap: onTap, child: body),
        ),
      ),
    );
  }
}

/// Cards in as many equal columns as fit: one on a phone, two or more on a
/// wide screen. Each card keeps its own margin underneath.
class CardGrid extends StatelessWidget {
  const CardGrid({super.key, required this.children, this.minWidth = 430});

  final List<Widget> children;
  final double minWidth;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      const gap = ShifaSpacing.sm;
      final fit = ((constraints.maxWidth + gap) / (minWidth + gap)).floor();
      final columns = fit < 1 ? 1 : fit;
      final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
      return Wrap(
        spacing: gap,
        children: [
          for (final child in children) SizedBox(width: width, child: child),
        ],
      );
    },
  );
}

/// A consistent, localized empty state with an optional next step.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    this.message,
    this.icon = Icons.inbox_outlined,
    this.actionLabel,
    this.onAction,
    this.inCard = false,
  });

  final String title;
  final String? message;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool inCard;

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: const EdgeInsets.all(ShifaSpacing.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          EmptyIllustration(icon: icon),
          const SizedBox(height: ShifaSpacing.sm),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: ShifaColors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (message != null) ...[
            const SizedBox(height: 6),
            Text(
              message!,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: ShifaColors.textSecondary, height: 1.5),
            ),
          ],
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: onAction,
              icon: const Icon(Icons.arrow_forward_rounded),
              label: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
    return inCard
        ? content
        : SectionCard(padding: EdgeInsets.zero, child: content);
  }
}

/// A small drawn picture for empty pages: an icon on soft overlapping circles.
class EmptyIllustration extends StatelessWidget {
  const EmptyIllustration({super.key, required this.icon, this.size = 104});

  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    final soft = ShifaColors.primaryContainer;
    return ExcludeSemantics(
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: soft.withValues(alpha: 0.55),
              ),
            ),
            Container(
              width: size * 0.72,
              height: size * 0.72,
              decoration: BoxDecoration(shape: BoxShape.circle, color: soft),
            ),
            Positioned(
              top: size * 0.08,
              right: size * 0.14,
              child: _Dot(size * 0.12, ShifaColors.primary),
            ),
            Positioned(
              bottom: size * 0.14,
              left: size * 0.06,
              child: _Dot(size * 0.09, ShifaColors.rating),
            ),
            Positioned(
              bottom: size * 0.04,
              right: size * 0.3,
              child: _Dot(size * 0.06, ShifaColors.info),
            ),
            Icon(icon, color: ShifaColors.primary, size: size * 0.34),
          ],
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot(this.size, this.color);

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: color.withValues(alpha: 0.85),
    ),
  );
}

/// The big title and short explanation at the top of a page.
class PageHeading extends StatelessWidget {
  const PageHeading({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: ShifaSpacing.md),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final heading = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                color: ShifaColors.textPrimary,
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: ShifaSpacing.xs),
              Text(
                subtitle!,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: ShifaColors.textSecondary, height: 1.5),
              ),
            ],
          ],
        );
        if (trailing == null) return heading;
        if (constraints.maxWidth < ShifaBreakpoints.compact) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              heading,
              const SizedBox(height: ShifaSpacing.sm),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: trailing,
              ),
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: heading),
            trailing!,
          ],
        );
      },
    ),
  );
}

/// A small coloured label such as an order status.
class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: ShifaSpacing.sm,
      vertical: ShifaSpacing.xxs,
    ),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(ShifaRadii.pill),
    ),
    child: Text(
      label,
      style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700),
    ),
  );
}

/// Stars, either just shown ([onChanged] null) or tappable.
class StarRating extends StatelessWidget {
  const StarRating({
    super.key,
    required this.stars,
    this.onChanged,
    this.size = 20,
  });

  final double stars;
  final ValueChanged<int>? onChanged;
  final double size;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 1; i <= 5; i++)
        InkResponse(
          onTap: onChanged == null ? null : () => onChanged!(i),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 1),
            child: Icon(
              stars >= i
                  ? Icons.star_rounded
                  : stars >= i - 0.5
                  ? Icons.star_half_rounded
                  : Icons.star_outline_rounded,
              size: size,
              color: ShifaColors.rating,
            ),
          ),
        ),
    ],
  );
}

/// What to show for a failed request: the Arabic explanation, or a general message.
String errorText(BuildContext context, Object error) => error is ApiException
    ? error.message
    : context.tr('حدث خطأ غير متوقع.', 'Something went wrong.');

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

void showError(BuildContext context, Object error) =>
    showMessage(context, errorText(context, error));

/// Loads something when the page opens and shows a spinner, an error with a retry button, or
/// the content. Call [AsyncPageState.reload] (through a key) or just rebuild the parent to refresh.
class AsyncSection<T> extends StatefulWidget {
  const AsyncSection({
    super.key,
    required this.load,
    required this.builder,
    this.errorBuilder,
  });

  final Future<T> Function() load;
  final Widget Function(
    BuildContext context,
    T data,
    Future<void> Function() reload,
  )
  builder;
  final Widget Function(
    BuildContext context,
    Object error,
    Future<void> Function() reload,
  )?
  errorBuilder;

  @override
  State<AsyncSection<T>> createState() => AsyncPageState<T>();
}

class AsyncPageState<T> extends State<AsyncSection<T>> {
  late Future<T> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.load();
  }

  Future<void> reload() async {
    final next = widget.load();
    setState(() {
      _future = next;
    });
    try {
      await next;
    } catch (_) {
      // The error is shown by the builder below.
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
    future: _future,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const LoadingBlock();
      }
      if (snapshot.hasError) {
        if (widget.errorBuilder case final errorBuilder?) {
          return errorBuilder(context, snapshot.error!, reload);
        }
        return ErrorBlock(
          message: errorText(context, snapshot.error!),
          onRetry: reload,
        );
      }
      return widget.builder(context, snapshot.data as T, reload);
    },
  );
}

/// Shows [builder] only to a signed-in user (optionally with one of [roles]); otherwise a
/// card asks them to sign in or explains that the page is for another kind of account.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key, required this.builder, this.roles, this.session});

  final WidgetBuilder builder;

  /// Allowed roles, or null for any signed-in user.
  final Set<String>? roles;
  final AuthSession? session;

  @override
  Widget build(BuildContext context) {
    final auth = session ?? AuthSession.instance;
    return AnimatedBuilder(
      animation: auth,
      builder: (context, _) {
        final user = auth.user;
        if (user == null && auth.status == AuthSessionStatus.restoring) {
          return const LoadingBlock();
        }
        if (user == null) return const _SignInCard();
        if (roles != null && !roles!.contains(user.role)) {
          return SectionCard(
            child: Column(
              children: [
                Icon(Icons.lock_outline_rounded, color: shifaMuted, size: 36),
                const SizedBox(height: 10),
                Text(
                  context.tr(
                    'هذه الصفحة غير متاحة لنوع حسابك الحالي.',
                    'This page is not available for your type of account.',
                  ),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: shifaMuted, height: 1.5),
                ),
              ],
            ),
          );
        }
        return builder(context);
      },
    );
  }
}

class _SignInCard extends StatelessWidget {
  const _SignInCard();

  @override
  Widget build(BuildContext context) => SectionCard(
    padding: const EdgeInsets.all(24),
    child: Column(
      children: [
        const Icon(Icons.person_outline_rounded, color: shifaGreen, size: 40),
        const SizedBox(height: 12),
        Text(
          context.tr('سجّل الدخول للمتابعة', 'Sign in to continue'),
          style: TextStyle(
            color: shifaInk,
            fontWeight: FontWeight.w800,
            fontSize: 17,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          context.tr(
            'تحتاج إلى حساب لاستخدام هذه الميزة.',
            'You need an account to use this feature.',
          ),
          textAlign: TextAlign.center,
          style: TextStyle(color: shifaMuted, height: 1.5),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            FilledButton.icon(
              onPressed: () => Navigator.of(context).pushNamed(AppRoutes.login),
              icon: const Icon(Icons.login_rounded),
              label: Text(context.tr('تسجيل الدخول', 'Sign in')),
            ),
            OutlinedButton.icon(
              onPressed: () =>
                  Navigator.of(context).pushNamed(AppRoutes.register),
              icon: const Icon(Icons.person_add_alt_1_rounded),
              label: Text(context.tr('إنشاء حساب', 'Create account')),
            ),
          ],
        ),
      ],
    ),
  );
}

/// Asks the user to confirm something; true if they agree.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(dialogContext.tr('تراجع', 'Cancel')),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// Switches between Arabic and English. [compact] shows just a globe icon (for app bars).
class LanguageToggle extends StatelessWidget {
  const LanguageToggle({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final arabic = context.isArabic;
    if (compact) {
      return IconButton(
        tooltip: arabic ? 'Switch to English' : 'التبديل إلى العربية',
        onPressed: () => AppLocale.instance.setLanguage(arabic ? 'en' : 'ar'),
        icon: const Icon(Icons.language_rounded),
      );
    }
    return TextButton.icon(
      onPressed: () => AppLocale.instance.setLanguage(arabic ? 'en' : 'ar'),
      icon: const Icon(Icons.language_rounded, size: 18),
      label: Text(arabic ? 'English' : 'العربية'),
    );
  }
}

/// Switches between the light and the dark theme.
class ThemeToggle extends StatelessWidget {
  const ThemeToggle({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: AppTheme.instance,
    builder: (context, _) {
      final dark = AppTheme.instance.isDark;
      return IconButton(
        tooltip: dark
            ? context.tr('الوضع الفاتح', 'Light mode')
            : context.tr('الوضع الداكن', 'Dark mode'),
        onPressed: () => AppTheme.instance.setDark(!dark),
        icon: Icon(dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
      );
    },
  );
}
