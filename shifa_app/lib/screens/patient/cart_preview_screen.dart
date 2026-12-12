import 'package:flutter/material.dart';

import '../../models/cart_item.dart';
import '../../models/medicine.dart';
import '../../services/cart_store.dart';
import '../../theme_tokens.dart';
import 'cart_comparison_screen.dart';
import 'cart_screen.dart';

final _previewItems = <CartItem>[
  const CartItem(
    medicine: Medicine(
      id: 'preview-paracetamol',
      name: 'باراسيتامول',
      genericName: 'Paracetamol',
      strength: '500 mg · 20 قرصًا',
      category: 'مسكنات',
      requiresPrescription: false,
    ),
    unitPrice: 8.50,
    pharmacyName: 'صيدلية الندى · بيانات تجريبية',
    pharmacyArea: 'رام الله',
    quantity: 2,
  ),
  const CartItem(
    medicine: Medicine(
      id: 'preview-vitamin-c',
      name: 'فيتامين C',
      genericName: 'Vitamin C',
      strength: '1000 mg · 10 أقراص فوّارة',
      category: 'فيتامينات',
      requiresPrescription: false,
    ),
    unitPrice: 12.00,
    pharmacyName: 'صيدلية الندى · بيانات تجريبية',
    pharmacyArea: 'رام الله',
    quantity: 1,
  ),
  const CartItem(
    medicine: Medicine(
      id: 'preview-ibuprofen',
      name: 'إيبوبروفين',
      genericName: 'Ibuprofen',
      strength: '200 mg · 24 قرصًا',
      category: 'مسكنات',
      requiresPrescription: false,
    ),
    unitPrice: 10.25,
    pharmacyName: 'صيدلية الشفاء · بيانات تجريبية',
    pharmacyArea: 'البيرة',
    quantity: 1,
  ),
];

final _previewStore = CartStore.preview(_previewItems);

final _previewOffers = <String, List<Map<String, dynamic>>>{
  'preview-paracetamol': [
    {
      'pharmacyName': 'صيدلية الندى · بيانات تجريبية',
      'area': 'رام الله',
      'price': 8.50,
      'currency': '₪',
      'available': true,
      'stockQuantity': 12,
    },
    {
      'pharmacyName': 'صيدلية الشفاء · بيانات تجريبية',
      'area': 'البيرة',
      'price': 9.25,
      'currency': '₪',
      'available': true,
    },
  ],
  'preview-vitamin-c': [
    {
      'pharmacyName': 'صيدلية الندى · بيانات تجريبية',
      'area': 'رام الله',
      'price': 12.00,
      'currency': '₪',
      'available': true,
    },
  ],
  'preview-ibuprofen': [
    {
      'pharmacyName': 'صيدلية الشفاء · بيانات تجريبية',
      'area': 'البيرة',
      'price': 10.25,
      'currency': '₪',
      'available': null,
      'stockQuantity': 4,
    },
  ],
};

class CartPreviewScreen extends StatelessWidget {
  const CartPreviewScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('معاينة تصميم السلة')),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: ShifaColors.primaryContainer,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                'هذه معاينة محلية منفصلة. الأدوية والأسعار والصيدليات المعروضة أمثلة تجريبية وليست بيانات حقيقية.',
                style: TextStyle(color: shifaDeepGreen, height: 1.5),
              ),
            ),
            const SizedBox(height: 18),
            _PreviewAction(
              title: 'السلة ببيانات تجريبية',
              subtitle: '٣ أسطر من صيدليتين، مع الكميات والمجاميع.',
              icon: Icons.shopping_basket_outlined,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => CartScreen(
                    previewStore: _previewStore,
                    previewOffers: _previewOffers,
                  ),
                ),
              ),
            ),
            _PreviewAction(
              title: 'مقارنة بعروض تجريبية',
              subtitle: 'أسعار وتوفر معروض لكل دواء على حدة.',
              icon: Icons.compare_arrows_rounded,
              onTap: () => _openComparison(context),
            ),
            _PreviewAction(
              title: 'حالة عدم وجود عروض',
              subtitle: 'لمعاينة الحالة الفارغة في نتائج المقارنة.',
              icon: Icons.search_off_rounded,
              onTap: () => _openComparison(context, noOffers: true),
            ),
            _PreviewAction(
              title: 'حالة الخطأ وإعادة المحاولة',
              subtitle: 'خطأ تجريبي محلي؛ زر إعادة المحاولة يعيد تحميل الحالة.',
              icon: Icons.error_outline_rounded,
              onTap: () => _openComparison(context, error: true),
            ),
            _PreviewAction(
              title: 'حالة التحميل',
              subtitle: 'تبقى ظاهرة ١٠ ثوانٍ ثم تعرض النتائج التجريبية.',
              icon: Icons.hourglass_empty_rounded,
              onTap: () =>
                  _openComparison(context, delay: const Duration(seconds: 10)),
            ),
          ],
        ),
      ),
    ),
  );

  void _openComparison(
    BuildContext context, {
    bool noOffers = false,
    bool error = false,
    Duration delay = const Duration(milliseconds: 650),
  }) {
    final offers = noOffers
        ? {
            for (final item in _previewItems)
              item.medicine.id: <Map<String, dynamic>>[],
          }
        : _previewOffers;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CartComparisonScreen(
          items: _previewItems,
          previewOffers: offers,
          previewError: error,
          previewDelay: delay,
        ),
      ),
    );
  }
}

class _PreviewAction extends StatelessWidget {
  const _PreviewAction({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    color: ShifaColors.surface,
    elevation: 0,
    margin: const EdgeInsets.only(bottom: 10),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: ShifaColors.border),
    ),
    child: ListTile(
      leading: Icon(icon, color: shifaGreen),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_left_rounded),
      onTap: onTap,
    ),
  );
}
