const { Router } = require('express');

const rateLimit = require('../middleware/rateLimit');
const roads = require('../services/aweenRayeh');
const roadMap = require('../services/roadMap');

// Road and checkpoint information for the map. Open to visitors too: it holds nothing personal.
const router = Router();

router.get('/checkpoints', rateLimit({ windowMs: 60 * 1000, max: 60 }), async (req, res) => {
  try {
    res.json(await roads.checkpoints());
  } catch (err) {
    if (err instanceof roads.RoadDataError) return res.status(err.status).json({ error: err.message });
    throw err;
  }
});

// Checkpoints with positions across the West Bank, for the map.
router.get('/map', rateLimit({ windowMs: 60 * 1000, max: 60 }), async (req, res) => {
  try {
    res.json(await roadMap.mapCheckpoints());
  } catch (err) {
    if (err instanceof roadMap.MapDataError) {
      return res.status(503).json({ error: 'Checkpoint positions are not available right now' });
    }
    throw err;
  }
});

module.exports = router;
