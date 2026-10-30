const { Router } = require('express');

const pool = require('../config/db');
const auth = require('./auth');
const medicines = require('./medicines');
const orders = require('./orders');
const pharmacies = require('./pharmacies');
const prescriptions = require('./prescriptions');
const pharmacyAdmin = require('./pharmacyAdmin');
const platformAdmin = require('./platformAdmin');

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
router.use('/medicines', medicines);
router.use('/pharmacies', pharmacies);
router.use('/orders', orders);
router.use('/prescriptions', prescriptions);
router.use('/pharmacy-admin', pharmacyAdmin);
router.use('/platform-admin', platformAdmin);

module.exports = router;
