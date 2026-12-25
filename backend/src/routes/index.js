const { Router } = require('express');

const pool = require('../config/db');
const alerts = require('./alerts');
const assistant = require('./assistant');
const children = require('./children');
const complaints = require('./complaints');
const content = require('./content');
const auth = require('./auth');
const donationReview = require('./donationReview');
const donations = require('./donations');
const forum = require('./forum');
const healthAssistant = require('./healthAssistant');
const homeMedicines = require('./homeMedicines');
const healthReadings = require('./healthReadings');
const healthReport = require('./healthReport');
const watches = require('./watches');
const reminders = require('./reminders');
const roads = require('./roads');
const rewards = require('./rewards');
const medicines = require('./medicines');
const orders = require('./orders');
const pharmacies = require('./pharmacies');
const prescriptions = require('./prescriptions');
const pharmacyAdmin = require('./pharmacyAdmin');
const platformAdmin = require('./platformAdmin');
const pharmacyApplications = require('./pharmacyApplications');
const profile = require('./profile');

const router = Router();

router.get('/health', async (req, res) => {
  try {
    await pool.query('SELECT 1');
    res.json({ status: 'ok', database: 'up' });
  } catch (err) {
    res.status(503).json({ status: 'degraded', database: 'down' });
  }
});

router.use('/auth', auth);
router.use('/profile', profile);
router.use('/medicines', medicines);
router.use('/pharmacies', pharmacies);
router.use('/orders', orders);
router.use('/reminders', reminders);
router.use('/rewards', rewards);
router.use('/assistant', assistant);
router.use('/health-assistant', healthAssistant);
router.use('/donations', donations);
router.use('/donation-review', donationReview);
router.use('/alerts', alerts);
router.use('/prescriptions', prescriptions);
router.use('/pharmacy-admin', pharmacyAdmin);
router.use('/platform-admin', platformAdmin);
router.use('/children', children);
router.use('/forum', forum);
router.use('/home-medicines', homeMedicines);
router.use('/health-readings', healthReadings);
router.use('/health-report', healthReport);
router.use('/watches', watches);
router.use('/roads', roads);
router.use('/complaints', complaints);
router.use('/pharmacy-applications', pharmacyApplications);
router.use('/', content);

module.exports = router;
