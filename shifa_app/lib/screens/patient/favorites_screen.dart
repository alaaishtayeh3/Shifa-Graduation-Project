import 'package:flutter/material.dart';

import '../../app/app_routes.dart';
import '../../l10n/app_locale.dart';
import '../../services/favorites_store.dart';
import '../../theme_tokens.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/navigation/patient_shell.dart';

class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context) => PatientShell(
    title: context.tr('الأدوية المفضلة', 'Favorite medicines'),
    selectedIndex: 6,
    child: ListenableBuilder(
      listenable: FavoritesStore.instance,
      builder: (context, _) {
        final medicines = FavoritesStore.instance.medicines;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PageHeading(
              title: context.tr('الأدوية المفضلة', 'Favorite medicines'),
              subtitle: context.tr(
                'محفوظة على هذا الجهاز فقط.',
                'Saved on this device only.',
              ),
            ),
            if (medicines.isEmpty)
              EmptyState(
                icon: Icons.favorite_border_rounded,
                title: context.tr(
                  'لا توجد أدوية مفضلة بعد.',
                  'No favorite medicines yet.',
                ),
                actionLabel: context.tr('تصفّح الأدوية', 'Browse medicines'),
                onAction: () =>
                    Navigator.of(context).pushNamed(AppRoutes.patientMedicines),
              ),
            for (final medicine in medicines)
              SectionCard(
                padding: EdgeInsets.zero,
                child: ListTile(
                  leading: const Icon(
                    Icons.medication_outlined,
                    color: ShifaColors.primary,
                  ),
                  title: Text(medicine.name),
                  subtitle: Text(
                    '${medicine.genericName} · ${medicine.strength}',
                  ),
                  trailing: IconButton(
                    tooltip: context.tr('إزالة من المفضلة', 'Remove'),
                    onPressed: () =>
                        FavoritesStore.instance.toggleMedicine(medicine),
                    icon: Icon(
                      Icons.favorite_rounded,
                      color: ShifaColors.error,
                    ),
                  ),
                  onTap: () => Navigator.of(context).pushNamed(
                    AppRoutes.patientMedicineDetail,
                    arguments: medicine,
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );
}
