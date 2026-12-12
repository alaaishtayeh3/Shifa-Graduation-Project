// Names shared by the patient pages and the pharmacy manager's pages.

/// Extra services a pharmacy can offer, as (Arabic, English).
const pharmacyServices = <String, (String, String)>{
  'blood_pressure': ('قياس الضغط', 'Blood pressure'),
  'blood_sugar': ('فحص السكر', 'Blood sugar test'),
  'vaccines': ('مطاعيم', 'Vaccines'),
  'night_duty': ('مناوبة ليلية', 'Night duty'),
};

/// Kinds of non-medicine products, as (Arabic, English).
const productCategories = <String, (String, String)>{
  'skin': ('عناية بالبشرة', 'Skin care'),
  'hair': ('عناية بالشعر', 'Hair care'),
  'vitamins': ('فيتامينات ومكملات', 'Vitamins and supplements'),
  'baby': ('الأم والطفل', 'Mother and baby'),
  'firstAid': ('إسعافات وأجهزة', 'First aid and devices'),
};
