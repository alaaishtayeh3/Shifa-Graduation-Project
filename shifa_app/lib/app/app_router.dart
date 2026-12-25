import 'package:flutter/material.dart';

import '../models/cart_item.dart';
import '../models/medicine.dart';
import '../models/vaccination.dart';
import '../screens/patient/support_screen.dart';
import '../screens/patient/privacy_screen.dart';
import '../screens/patient/services_screen.dart';
import '../screens/patient/health_assistant_screen.dart';
import '../screens/patient/checkpoints_screen.dart';
import '../screens/patient/meal_assistant_screen.dart';
import '../screens/patient/prescription_reader_screen.dart';
import '../screens/patient/pharmacy_application_screen.dart';
import '../screens/patient/home_screen.dart';
import '../screens/patient/account_screen.dart';
import '../screens/patient/assistant_screen.dart';
import '../screens/patient/checkout_screen.dart';
import '../screens/patient/order_detail_screen.dart';
import '../screens/patient/orders_screen.dart';
import '../screens/patient/pharmacy_detail_screen.dart';
import '../screens/patient/register_screen.dart';
import '../screens/patient/reminders_screen.dart';
import '../screens/patient/vaccinations_screen.dart';
import '../screens/patient/vaccine_assistant_screen.dart';
import '../screens/patient/forum_screen.dart';
import '../screens/patient/health_readings_screen.dart';
import '../screens/patient/health_report_screen.dart';
import '../screens/patient/home_medicines_screen.dart';
import '../models/home_medicine.dart';
import '../screens/patient/forum_post_screen.dart';
import '../models/forum.dart';
import '../screens/patient/family_medication_organizer_screen.dart';
import '../screens/patient/cart_screen.dart';
import '../screens/patient/cart_review_screen.dart';
import '../screens/patient/cart_comparison_screen.dart';
import '../screens/patient/cart_preview_screen.dart';
import '../screens/patient/delete_account_screen.dart';
import '../screens/patient/favorites_screen.dart';
import '../screens/patient/guidelines_screen.dart';
import '../screens/patient/health_products_screen.dart';
import '../screens/patient/interaction_check_screen.dart';
import '../screens/patient/login_screen.dart';
import '../screens/patient/medicine_comparison_screen.dart';
import '../screens/patient/medicine_detail_screen.dart';
import '../screens/patient/notifications_screen.dart';
import '../screens/patient/medicine_donation_screen.dart';
import '../screens/patient/medicines_screen.dart';
import '../screens/patient/pharmacy_directory_screen.dart';
import '../screens/patient/pharmacy_map_screen.dart';
import '../screens/patient/rewards_screen.dart';
import '../screens/patient/welcome_screen.dart';
import '../screens/pharmacy_admin/dashboard_screen.dart';
import '../screens/platform_admin/overview_screen.dart';
import 'app_routes.dart';

class AppRouter {
  AppRouter._();

  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    final Widget page = switch (settings.name) {
      AppRoutes.welcome => const WelcomeScreen(),
      AppRoutes.patientHome => const HomeScreen(),
      AppRoutes.patientMedicines => MedicinesScreen(
        query: settings.arguments is String
            ? settings.arguments! as String
            : '',
      ),
      AppRoutes.patientMedicineComparison =>
        settings.arguments is Medicine
            ? MedicineComparisonScreen(
                medicine: settings.arguments! as Medicine,
              )
            : const _RouteErrorScreen(
                message: 'لم يتم تحديد الدواء المطلوب للمقارنة.',
              ),
      AppRoutes.patientMedicineDetail =>
        settings.arguments is Medicine
            ? MedicineDetailScreen(medicine: settings.arguments! as Medicine)
            : const _RouteErrorScreen(message: 'لم يتم تحديد الدواء المطلوب.'),
      AppRoutes.patientNotifications => const NotificationsScreen(),
      AppRoutes.patientPharmacies => const PharmacyDirectoryScreen(),
      AppRoutes.patientPharmacyMap => PharmacyMapScreen(
        initialArea: settings.arguments is String
            ? settings.arguments! as String
            : null,
      ),
      AppRoutes.patientMedicineDonation => MedicineDonationScreen(
        prefill: settings.arguments is HomeMedicine
            ? settings.arguments! as HomeMedicine
            : null,
      ),
      AppRoutes.patientFamilyOrganizer =>
        const FamilyMedicationOrganizerScreen(),
      AppRoutes.patientRewards => const RewardsScreen(),
      AppRoutes.patientAccount => const PatientAccountScreen(),
      AppRoutes.patientCart => const CartScreen(),
      AppRoutes.patientCartReview => const CartReviewScreen(),
      AppRoutes.patientCartComparison =>
        settings.arguments is List<CartItem>
            ? CartComparisonScreen(items: settings.arguments! as List<CartItem>)
            : const _RouteErrorScreen(message: 'لا توجد عناصر لمقارنتها.'),
      AppRoutes.cartDesignPreview => const CartPreviewScreen(),
      AppRoutes.patientCheckout =>
        settings.arguments is List<CartItem>
            ? CheckoutScreen(items: settings.arguments! as List<CartItem>)
            : const _RouteErrorScreen(message: 'لا توجد أدوية لإتمام الطلب.'),
      AppRoutes.patientOrders => const OrdersScreen(),
      AppRoutes.patientOrderDetail =>
        settings.arguments is int
            ? OrderDetailScreen(orderId: settings.arguments! as int)
            : const _RouteErrorScreen(message: 'لم يتم تحديد الطلب.'),
      AppRoutes.patientReminders => const RemindersScreen(),
      AppRoutes.patientVaccinations => const VaccinationsScreen(),
      AppRoutes.patientForum => const ForumScreen(),
      AppRoutes.patientHomeMedicines => const HomeMedicinesScreen(),
      AppRoutes.patientHealthReadings => const HealthReadingsScreen(),
      AppRoutes.patientHealthReport => const HealthReportScreen(),
      AppRoutes.patientForumPost => switch (settings.arguments) {
        final ForumPost post => ForumPostScreen(postId: post.id, initial: post),
        final int id => ForumPostScreen(postId: id),
        _ => const _RouteErrorScreen(message: 'لم يتم تحديد المنشور.'),
      },
      // Arguments: the Child, or (Child, whether the schedule is official).
      AppRoutes.patientVaccineAssistant => switch (settings.arguments) {
        final Child child => VaccineAssistantScreen(child: child),
        (final Child child, final bool official) => VaccineAssistantScreen(
          child: child,
          officialSchedule: official,
        ),
        _ => const _RouteErrorScreen(message: 'لم يتم تحديد الطفل.'),
      },
      AppRoutes.patientVaccinationPlan =>
        settings.arguments is Child
            ? VaccinationPlanScreen(child: settings.arguments! as Child)
            : const _RouteErrorScreen(message: 'لم يتم تحديد الطفل.'),
      AppRoutes.patientAssistant => AssistantScreen(
        initialMedicine: settings.arguments is Medicine
            ? settings.arguments! as Medicine
            : null,
      ),
      AppRoutes.patientPharmacyDetail =>
        settings.arguments is int
            ? PharmacyDetailScreen(pharmacyId: settings.arguments! as int)
            : const _RouteErrorScreen(message: 'لم يتم تحديد الصيدلية.'),
      AppRoutes.patientGuidelines => const GuidelinesScreen(),
      AppRoutes.patientHealthProducts => const HealthProductsScreen(),
      AppRoutes.patientInteractionCheck => const InteractionCheckScreen(),
      AppRoutes.patientFavorites => const FavoritesScreen(),
      AppRoutes.patientDeleteAccount => const DeleteAccountScreen(),
      AppRoutes.patientSupport => const SupportScreen(),
      AppRoutes.privacy => const PrivacyScreen(),
      AppRoutes.patientServices => const ServicesScreen(),
      AppRoutes.patientHealthAssistant => const HealthAssistantScreen(),
      AppRoutes.patientCheckpoints => const CheckpointsScreen(),
      AppRoutes.patientMealAssistant => const MealAssistantScreen(),
      AppRoutes.patientPrescriptionReader => const PrescriptionReaderScreen(),
      AppRoutes.patientPharmacyApplication => const PharmacyApplicationScreen(),
      AppRoutes.login => const LoginScreen(),
      AppRoutes.staffLogin => const LoginScreen(staff: true),
      AppRoutes.register => const RegisterScreen(),
      AppRoutes.pharmacyAdminDashboard => const PharmacistDashboardScreen(),
      AppRoutes.platformAdminOverview => const PlatformAdminOverviewScreen(),
      _ => const _RouteErrorScreen(message: 'الصفحة المطلوبة غير متاحة.'),
    };
    return MaterialPageRoute<void>(builder: (_) => page, settings: settings);
  }
}

class _RouteErrorScreen extends StatelessWidget {
  const _RouteErrorScreen({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('شفاء')),
    body: Center(child: Text(message, textDirection: TextDirection.rtl)),
  );
}
