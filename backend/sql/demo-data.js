// Fills a Shifa database with realistic demo content for a presentation, through the
// real API, so every rule the app enforces also applies here.
//
//   1. Start the server (npm run dev).
//   2. npm run demo-data
//
// It creates demo accounts (all ending in @shifa.demo, password below), pharmacies with
// stock, orders in every status, prescriptions, ratings, complaints, a pharmacy application,
// donations, forum posts, reminders, a child's vaccinations and a home medicine box.
// Running it a second time does nothing: it stops if the demo administrator exists.
//
// Settings (backend/.env or the shell):
//   DEMO_API_URL   default http://localhost:3000/api
//   DEMO_PASSWORD  default ShifaDemo2026
require('dotenv').config();
const pool = require('../src/config/db');
const { palestineNow, addDays } = require('../src/services/time');

const BASE = process.env.DEMO_API_URL || 'http://localhost:3000/api';
const PASSWORD = process.env.DEMO_PASSWORD || 'ShifaDemo2026';
const today = palestineNow().date;

// A real 1x1 PNG, so photo checks (which read the file's first bytes) accept it.
const PNG = Buffer.from(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
  'base64',
);

async function call(method, route, { body, token, form } = {}) {
  const headers = {};
  if (token) headers.Authorization = `Bearer ${token}`;
  if (body !== undefined) headers['Content-Type'] = 'application/json';
  const response = await fetch(`${BASE}${route}`, {
    method,
    headers,
    body: form || (body === undefined ? undefined : JSON.stringify(body)),
  });
  let data = null;
  try {
    data = await response.json();
  } catch (_) {
    // 204 has no body
  }
  if (response.status >= 400) {
    throw new Error(`${method} ${route} -> ${response.status} ${JSON.stringify(data)}`);
  }
  return data;
}

async function account(name, email) {
  const r = await call('POST', '/auth/register', { body: { name, email, password: PASSWORD } });
  return { ...r.user, token: r.token };
}

const login = async (email) =>
  (await call('POST', '/auth/login', { body: { email, password: PASSWORD } })).token;

const MEDICINES = [
  // name, generic, strength, category, prescription
  ['بنادول إكسترا', 'Paracetamol + Caffeine', '500 ملغ · 24 قرص', 'مسكنات', false],
  ['بروفين', 'Ibuprofen', '400 ملغ · 20 قرص', 'مسكنات', false],
  ['أوميبرازول', 'Omeprazole', '20 ملغ · 14 كبسولة', 'جهاز هضمي', false],
  ['جلوكوفاج', 'Metformin', '850 ملغ · 30 قرص', 'سكري', true],
  ['نورفاسك', 'Amlodipine', '5 ملغ · 30 قرص', 'ضغط الدم', true],
  ['كلاريتين', 'Loratadine', '10 ملغ · 10 أقراص', 'حساسية', false],
  ['فنتولين بخاخ', 'Salbutamol', '100 ميكروغرام · 200 بخة', 'جهاز تنفسي', true],
  ['زيثروماكس', 'Azithromycin', '500 ملغ · 3 أقراص', 'مضادات حيوية', true],
  ['أوغمنتين', 'Amoxicillin + Clavulanic acid', '1 غ · 14 قرص', 'مضادات حيوية', true],
  ['فيتامين د3', 'Cholecalciferol', '1000 وحدة · 30 كبسولة', 'فيتامينات', false],
  ['زنك', 'Zinc', '25 ملغ · 30 قرص', 'فيتامينات', false],
  ['شراب سعال للأطفال', 'Dextromethorphan', '100 مل', 'جهاز تنفسي', false],
];

const PHARMACIES = [
  {
    name: 'صيدلية النور',
    area: 'نابلس',
    manager: ['سامر خليل', 'demo.pharmacy.nour@shifa.demo'],
    profile: { address: 'شارع فيصل، نابلس', phone: '09-238-1100', latitude: 32.2227, longitude: 35.2621, deliveryAvailable: true },
    zones: [{ area: 'نابلس', fee: 5 }, { area: 'رفيديا', fee: 7 }],
    services: ['blood_pressure', 'blood_sugar', 'night_duty'],
  },
  {
    name: 'صيدلية الحياة',
    area: 'رام الله',
    manager: ['رنا عودة', 'demo.pharmacy.hayat@shifa.demo'],
    profile: { address: 'دوار المنارة، رام الله', phone: '02-295-4400', latitude: 31.9038, longitude: 35.2042, deliveryAvailable: true },
    zones: [{ area: 'رام الله', fee: 5 }, { area: 'البيرة', fee: 8 }],
    services: ['blood_pressure', 'vaccines'],
  },
  {
    name: 'صيدلية القدس',
    area: 'الخليل',
    manager: ['يوسف الجعبري', 'demo.pharmacy.quds@shifa.demo'],
    profile: { address: 'شارع عين سارة، الخليل', phone: '02-222-7700', latitude: 31.5326, longitude: 35.0998, deliveryAvailable: false },
    zones: [],
    services: ['blood_sugar'],
  },
];

// pharmacy index : medicine index pairs left out of stock, so prices differ by pharmacy.
const NOT_STOCKED = new Set(['0:3', '0:11', '1:4', '1:10', '2:1', '2:6', '2:8']);

const PRODUCTS = [
  ['واقي شمس SPF 50', 'skin', 45],
  ['شامبو للأطفال', 'baby', 22],
  ['علبة إسعافات أولية', 'firstAid', 35],
  ['أوميغا 3', 'vitamins', 60],
];

const PATIENTS = [
  ['ليلى حسن', 'demo.patient.layla@shifa.demo'],
  ['محمد ناصر', 'demo.patient.mohammad@shifa.demo'],
  ['هبة سليم', 'demo.patient.heba@shifa.demo'],
  ['أحمد يوسف', 'demo.patient.ahmad@shifa.demo'],
];

async function main() {
  const [[exists]] = await pool.query("SELECT id FROM users WHERE email = 'demo.admin@shifa.demo'");
  if (exists) {
    console.log('Demo data is already in this database; nothing to do.');
    return;
  }
  await call('GET', '/health').catch(() => {
    throw new Error(`The server does not answer at ${BASE}. Start it first (npm run dev).`);
  });

  // ---- accounts
  const admin = await account('مشرف شفاء', 'demo.admin@shifa.demo');
  await pool.query("UPDATE users SET role = 'platform_admin' WHERE id = ?", [admin.id]);
  const A = await login('demo.admin@shifa.demo');
  const patients = [];
  for (const [name, email] of PATIENTS) patients.push(await account(name, email));

  // ---- pharmacies and their managers
  const pharmacies = [];
  for (const p of PHARMACIES) {
    const manager = await account(...p.manager);
    const created = await call('POST', '/platform-admin/pharmacies', {
      token: A,
      body: { name: p.name, area: p.area, adminUserId: manager.id },
    });
    const M = await login(p.manager[1]);
    await call('PUT', '/pharmacy-admin/pharmacy', { token: M, body: p.profile });
    await call('PUT', '/pharmacy-admin/hours', {
      token: M,
      body: [0, 1, 2, 3, 4, 6].map((day) => ({ day, opens: '08:00', closes: day === 6 ? '14:00' : '22:00' })),
    });
    if (p.zones.length) await call('PUT', '/pharmacy-admin/delivery-zones', { token: M, body: p.zones });
    await call('PUT', '/pharmacy-admin/services', { token: M, body: { services: p.services } });
    pharmacies.push({ ...p, id: created.id, token: M, managerId: manager.id });
  }

  // ---- medicines and stock
  const medicines = [];
  for (const [name, genericName, strength, category, requiresPrescription] of MEDICINES) {
    medicines.push(await call('POST', '/medicines', {
      token: pharmacies[0].token,
      body: { name, genericName, strength, category, requiresPrescription },
    }));
  }
  const base = [9, 12, 18, 25, 30, 16, 38, 42, 55, 28, 20, 19];
  for (const [i, ph] of pharmacies.entries()) {
    for (const [j, med] of medicines.entries()) {
      if (NOT_STOCKED.has(`${i}:${j}`)) continue; // not every pharmacy has everything
      const lowStock = (i === 0 && j === 1) || (i === 1 && j === 6);
      const expiringSoon = (i === 0 && j === 5) || (i === 2 && j === 9);
      const expired = i === 1 && j === 11;
      await call('PUT', `/pharmacy-admin/inventory/${med.id}`, {
        token: ph.token,
        body: {
          price: Math.round((base[j] * (1 + i * 0.06)) * 2) / 2,
          available: true,
          quantity: lowStock ? 2 : 20 + ((i * 7 + j * 3) % 40),
          lowStockThreshold: 5,
          expiryDate: expired ? addDays(today, -10) : expiringSoon ? addDays(today, 20) : addDays(today, 300 + j * 15),
        },
      });
    }
    for (const [name, category, price] of PRODUCTS) {
      if ((i + name.length) % 3 === 0) continue;
      await call('POST', '/pharmacy-admin/products', { token: ph.token, body: { name, category, price } });
    }
  }

  // ---- orders in every status
  const [nour, hayat] = pharmacies;
  const order = (patient, pharmacy, items, fulfillment = 'pickup', extra = {}) =>
    call('POST', '/orders', {
      token: patient.token,
      body: { pharmacyId: pharmacy.id, fulfillment, items, ...extra },
    });
  const move = async (pharmacy, id, steps) => {
    for (const status of steps) {
      await call('PATCH', `/pharmacy-admin/orders/${id}/status`, { token: pharmacy.token, body: { status } });
    }
  };
  const item = (index, quantity = 1) => ({ medicineId: medicines[index].id, quantity });

  const done1 = await order(patients[0], nour, [item(0, 2), item(9)]);
  await move(nour, done1.id, ['confirmed', 'preparing', 'ready', 'completed']);
  await call('PUT', `/orders/${done1.id}/rating`, { token: patients[0].token, body: { stars: 5, comment: 'خدمة سريعة وتعامل محترم.' } });
  const done2 = await order(patients[1], nour, [item(5)]);
  await move(nour, done2.id, ['confirmed', 'preparing', 'ready', 'completed']);
  await call('PUT', `/orders/${done2.id}/rating`, { token: patients[1].token, body: { stars: 4, comment: 'جيد، لكن الانتظار كان طويلًا قليلًا.' } });
  const done3 = await order(patients[2], hayat, [item(2)]);
  await move(hayat, done3.id, ['confirmed', 'preparing', 'ready', 'completed']);
  await call('PUT', `/orders/${done3.id}/rating`, { token: patients[2].token, body: { stars: 5 } });

  const ready = await order(patients[2], nour, [item(10), item(0)]);
  await move(nour, ready.id, ['confirmed', 'preparing', 'ready']);
  const preparing = await order(patients[3], nour, [item(1)]);
  await move(nour, preparing.id, ['confirmed', 'preparing']);
  const confirmed = await order(patients[1], hayat, [item(1, 2)]);
  await move(hayat, confirmed.id, ['confirmed']);
  await order(patients[0], nour, [item(2), item(5)]);
  await order(patients[3], hayat, [item(9, 2)]);
  const rejected = await order(patients[1], nour, [item(10)]);
  await move(nour, rejected.id, ['rejected']);
  const cancelled = await order(patients[2], hayat, [item(0)]);
  await call('POST', `/orders/${cancelled.id}/cancel`, { token: patients[2].token });

  // An order that needs a prescription, with the photo waiting for the pharmacist.
  const rx = await order(patients[0], nour, [item(7), item(0)]);
  const form = new FormData();
  form.append('file', new Blob([PNG], { type: 'image/png' }), 'prescription.png');
  await call('POST', `/orders/${rx.id}/prescription`, { token: patients[0].token, form });

  // ---- support
  const complaint = await call('POST', '/complaints', {
    token: patients[1].token,
    body: { subject: 'تأخر تجهيز الطلب', body: 'انتظرت أكثر من ساعة في الصيدلية حتى جهزوا الطلب.', orderId: done2.id },
  });
  await call('PATCH', `/platform-admin/complaints/${complaint.id}`, {
    token: A,
    body: { status: 'in_progress', priority: 'normal', reply: 'تواصلنا مع الصيدلية وسنعود إليك.' },
  });
  await call('POST', '/complaints', {
    token: patients[3].token,
    body: { subject: 'سعر مختلف عن التطبيق', body: 'السعر في الصيدلية كان أعلى من السعر الظاهر في شفاء.' },
  });
  await call('POST', '/pharmacy-applications', {
    token: patients[3].token,
    body: { pharmacyName: 'صيدلية الريان', area: 'جنين', address: 'شارع حيفا، جنين', phone: '0599123456', licenseNumber: 'PH-2026-0417' },
  });
  await call('POST', '/donations', {
    token: patients[0].token,
    body: { medicineName: 'إنسولين لانتوس', strength: '100 وحدة/مل', form: 'قلم حقن', quantity: '3 أقلام', expiryDate: addDays(today, 200), approximateArea: 'نابلس', storageConditions: 'في الثلاجة' },
  });
  await call('POST', '/donations', {
    token: patients[2].token,
    body: { medicineName: 'شراب حديد للأطفال', strength: '50 ملغ/5 مل', form: 'شراب', quantity: 'علبتان', expiryDate: addDays(today, 150), approximateArea: 'رام الله' },
  });
  await call('POST', '/auth/password-reset-requests', {
    body: { email: PATIENTS[3][1], contact: '0599 222 333' },
  });
  await call('POST', '/platform-admin/announcements', {
    token: A,
    body: { audience: 'all', title: 'حملة فحص السكري المجانية', body: 'فحص مجاني لسكر الدم في الصيدليات المشاركة طوال هذا الأسبوع.' },
  });

  // ---- forum
  const tip = await call('POST', '/forum/posts', {
    token: nour.token,
    body: { title: 'كيف تحفظ الأدوية في الصيف؟', body: 'احفظ أغلب الأدوية بعيدًا عن الحرارة والرطوبة، ولا تتركها في السيارة. الإنسولين غير المفتوح مكانه الثلاجة.', category: 'medicines' },
  });
  const waiting = await call('POST', '/forum/posts', {
    token: patients[1].token,
    body: { title: 'نصائح لشرب الماء أثناء العمل', body: 'أضع زجاجة ماء على المكتب وأشرب كوبًا كل ساعة، وهذا ساعدني كثيرًا مع الصداع.', category: 'tips' },
  });
  const approved = await call('POST', '/forum/posts', {
    token: patients[2].token,
    body: { title: 'تجربتي مع تنظيم أدوية الضغط', body: 'استعمال تذكير الأدوية في التطبيق ساعدني ألا أنسى الجرعة المسائية. شاركوني طرقكم.', category: 'chronic' },
  });
  await call('POST', `/forum/admin/posts/${approved.id}/approve`, { token: A });
  await call('POST', `/forum/posts/${tip.id}/like`, { token: patients[0].token });
  await call('POST', `/forum/posts/${tip.id}/like`, { token: patients[2].token });
  await call('POST', `/forum/posts/${tip.id}/comments`, { token: patients[0].token, body: { body: 'معلومة مفيدة، شكرًا لكم.' } });
  await call('POST', `/forum/posts/${approved.id}/comments`, { token: patients[3].token, body: { body: 'أنا أضع الدواء بجانب فرشاة الأسنان حتى لا أنساه.' } });
  void waiting; // stays pending, for the administrator's review queue

  // ---- a patient's own health data
  const L = patients[0].token;
  await call('POST', '/reminders', {
    token: L,
    body: { medicineName: 'جلوكوفاج 850', dosage: 'قرص واحد', times: ['08:00', '20:00'], dosesRemaining: 5 },
  });
  await call('POST', '/reminders', {
    token: L,
    body: { medicineName: 'فيتامين د3', dosage: 'كبسولة', times: ['09:00'], endDate: addDays(today, 2) },
  });
  await call('POST', '/children', { token: L, body: { name: 'سلمى', birthDate: addDays(today, -75), sex: 'female' } });
  await call('POST', '/home-medicines', { token: L, body: { name: 'شراب سعال', expiryDate: addDays(today, -5) } });
  await call('POST', '/home-medicines', { token: L, body: { name: 'بنادول', strength: '500 ملغ', expiryDate: addDays(today, 18) } });
  await call('POST', '/home-medicines', { token: L, body: { name: 'كريم مرطب', expiryDate: addDays(today, 400) } });

  // Two weeks of home readings, so the chart has a line to draw.
  const readings = [
    [13, 'glucose', 96, null, 'fasting'], [11, 'glucose', 152, null, 'after_meal'], [9, 'glucose', 104, null, 'fasting'],
    [6, 'glucose', 128, null, 'fasting'], [3, 'glucose', 99, null, 'fasting'], [1, 'glucose', 171, null, 'after_meal'],
    [12, 'blood_pressure', 118, 76], [9, 'blood_pressure', 126, 81], [5, 'blood_pressure', 134, 86], [2, 'blood_pressure', 122, 79],
    [10, 'weight', 71.4], [3, 'weight', 70.8], [8, 'heart_rate', 74], [2, 'heart_rate', 81],
  ];
  for (const [ago, kind, value, value2, context] of readings) {
    await call('POST', '/health-readings', {
      token: L,
      body: { kind, value, value2: value2 ?? undefined, context: context ?? undefined, measuredAt: `${addDays(today, -ago)}T08:00` },
    });
  }

  console.log('Demo data added. Sign in with any of these, password', PASSWORD);
  console.log('  platform admin   demo.admin@shifa.demo');
  for (const p of PHARMACIES) console.log(`  pharmacy (${p.name})`.padEnd(28), p.manager[1]);
  for (const [name, email] of PATIENTS) console.log(`  patient (${name})`.padEnd(28), email);
}

main()
  .catch((err) => {
    console.error(err.message);
    process.exitCode = 1;
  })
  .finally(() => pool.end());
