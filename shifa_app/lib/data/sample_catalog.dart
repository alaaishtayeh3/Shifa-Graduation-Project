import '../models/medicine.dart';

/// Fictional examples for interface previews only. Not pharmacy inventory.
const sampleMedicines = <Medicine>[
  Medicine(
    id: 'm1',
    name: 'باراسيتامول',
    genericName: 'Paracetamol',
    strength: '500 ملغ · 20 قرص',
    category: 'مسكنات',
    requiresPrescription: false,
  ),
  Medicine(
    id: 'm2',
    name: 'فيتامين C',
    genericName: 'Vitamin C',
    strength: '1000 ملغ · 10 أقراص فوارة',
    category: 'فيتامينات',
    requiresPrescription: false,
  ),
  Medicine(
    id: 'm3',
    name: 'أموكسيسيلين',
    genericName: 'Amoxicillin',
    strength: '500 ملغ · 12 كبسولة',
    category: 'مضادات حيوية',
    requiresPrescription: true,
  ),
];

const sampleOffers = <String, List<PharmacyOffer>>{
  'm1': [
    PharmacyOffer(
      pharmacyName: 'صيدلية الأمل (تجريبية)',
      area: 'رام الله',
      price: 8.5,
      available: true,
    ),
    PharmacyOffer(
      pharmacyName: 'صيدلية الشفاء (تجريبية)',
      area: 'البيرة',
      price: 9.0,
      available: true,
    ),
    PharmacyOffer(
      pharmacyName: 'صيدلية الندى (تجريبية)',
      area: 'نابلس',
      price: 8.0,
      available: false,
    ),
  ],
  'm2': [
    PharmacyOffer(
      pharmacyName: 'صيدلية الأمل (تجريبية)',
      area: 'رام الله',
      price: 14.0,
      available: true,
    ),
    PharmacyOffer(
      pharmacyName: 'صيدلية الشفاء (تجريبية)',
      area: 'البيرة',
      price: 13.5,
      available: true,
    ),
  ],
  'm3': [
    PharmacyOffer(
      pharmacyName: 'صيدلية الندى (تجريبية)',
      area: 'نابلس',
      price: 22.0,
      available: true,
    ),
    PharmacyOffer(
      pharmacyName: 'صيدلية الأمل (تجريبية)',
      area: 'رام الله',
      price: 23.5,
      available: false,
    ),
  ],
};

const samplePharmacies = <PharmacyOffer>[
  PharmacyOffer(
    pharmacyName: 'صيدلية الأمل (تجريبية)',
    area: 'رام الله',
    price: 0,
    available: true,
  ),
  PharmacyOffer(
    pharmacyName: 'صيدلية الشفاء (تجريبية)',
    area: 'البيرة',
    price: 0,
    available: true,
  ),
  PharmacyOffer(
    pharmacyName: 'صيدلية الندى (تجريبية)',
    area: 'نابلس',
    price: 0,
    available: true,
  ),
];
