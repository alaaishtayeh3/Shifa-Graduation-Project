import 'package:flutter/material.dart';

import '../../models/medicine.dart';
import '../../services/api_client.dart';
import '../../theme_tokens.dart';
import '../../widgets/async_states.dart';
import '../../widgets/navigation/patient_shell.dart';

class PharmacyDirectoryScreen extends StatefulWidget {
  const PharmacyDirectoryScreen({super.key});

  @override
  State<PharmacyDirectoryScreen> createState() =>
      _PharmacyDirectoryScreenState();
}

class _PharmacyDirectoryScreenState extends State<PharmacyDirectoryScreen> {
  late Future<List<PharmacyOffer>> _pharmacies;

  @override
  void initState() {
    super.initState();
    _pharmacies = ApiClient.fetchPharmacies();
  }

  void _reload() => setState(() => _pharmacies = ApiClient.fetchPharmacies());

  @override
  Widget build(BuildContext context) => PatientShell(
    title: 'دليل الصيدليات',
    selectedIndex: 2,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'دليل الصيدليات',
          style: Theme.of(context).textTheme.headlineMedium
              ?.copyWith(color: shifaInk, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        const Text(
          'الصيدليات المسجلة في شفاء حسب المنطقة.',
          style: TextStyle(color: shifaMuted),
        ),
        const SizedBox(height: 18),
        FutureBuilder<List<PharmacyOffer>>(
          future: _pharmacies,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const LoadingBlock();
            }
            if (snapshot.hasError) {
              return ErrorBlock(
                message: snapshot.error.toString(),
                onRetry: _reload,
              );
            }
            final pharmacies = snapshot.data!;
            if (pharmacies.isEmpty) {
              return const Text('لا توجد صيدليات مسجلة بعد.');
            }
            return Column(
              children: [
                for (final pharmacy in pharmacies)
                  _PharmacyTile(pharmacy: pharmacy),
              ],
            );
          },
        ),
      ],
    ),
  );
}

class _PharmacyTile extends StatelessWidget {
  const _PharmacyTile({required this.pharmacy});
  final PharmacyOffer pharmacy;

  @override
  Widget build(BuildContext context) => Card(
    color: Colors.white,
    elevation: 0,
    margin: const EdgeInsets.only(bottom: 12),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: const BorderSide(color: Color(0xFFE9F0EC)),
    ),
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      leading: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: const Color(0xFFEAF6F0),
          borderRadius: BorderRadius.circular(15),
        ),
        child: const Icon(Icons.local_pharmacy_outlined, color: shifaGreen),
      ),
      title: Text(
        pharmacy.pharmacyName,
        style: const TextStyle(color: shifaInk, fontWeight: FontWeight.w700),
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 5),
        child: Text(
          'المنطقة: ${pharmacy.area}',
          style: const TextStyle(color: shifaMuted),
        ),
      ),
      trailing: const Icon(Icons.location_on_outlined, color: shifaGreen),
    ),
  );
}
