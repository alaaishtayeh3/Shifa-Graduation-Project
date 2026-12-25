// When will each medicine run out at this pharmacy? From the stock the pharmacist recorded and
// how much patients ordered recently. Stock is not taken off by orders in Shifa, so the
// estimate assumes the recorded quantity is today's.

const WINDOW_DAYS = 30;
const RECENT_DAYS = 7;
const CRITICAL_DAYS = 7;
const SOON_DAYS = 14;
// How many days of stock a reorder suggestion aims for.
const COVER_DAYS = 30;

// rows: { medicineId, name, strength, quantity, lowStockThreshold, available, sold7, sold30 }
// today: YYYY-MM-DD. Returns the rows with the estimate, the most urgent first.
function forecast(rows, today, addDays) {
  const order = { out: 0, critical: 1, soon: 2, unknown: 3, ok: 4, no_demand: 5 };
  return rows
    .map((r) => {
      const sold7 = Number(r.sold7) || 0;
      const sold30 = Number(r.sold30) || 0;
      // A recent rush counts as much as the whole month, so a spike shows up quickly.
      const dailyRate = Math.round(((sold7 / RECENT_DAYS + sold30 / WINDOW_DAYS) / 2) * 100) / 100;
      const quantity = r.quantity === null || r.quantity === undefined ? null : Number(r.quantity);
      let level;
      let daysLeft = null;
      if (quantity !== null && quantity <= 0) level = 'out';
      else if (dailyRate === 0) level = 'no_demand';
      else if (quantity === null) level = 'unknown';
      else {
        daysLeft = Math.floor(quantity / dailyRate);
        level = daysLeft <= CRITICAL_DAYS ? 'critical' : daysLeft <= SOON_DAYS ? 'soon' : 'ok';
      }
      const trend = sold7 >= 3 && sold7 / RECENT_DAYS > 1.5 * (sold30 / WINDOW_DAYS) ? 'rising' : 'steady';
      const reorder = dailyRate > 0 && quantity !== null ? Math.max(0, Math.ceil(dailyRate * COVER_DAYS - quantity)) : null;
      return {
        medicineId: r.medicineId,
        name: r.name,
        strength: r.strength || null,
        available: !!r.available,
        quantity,
        lowStockThreshold: r.lowStockThreshold === undefined ? null : r.lowStockThreshold,
        sold7,
        sold30,
        dailyRate,
        daysLeft,
        runOutDate: daysLeft === null ? null : addDays(today, daysLeft),
        trend,
        suggestedReorder: reorder,
        level,
      };
    })
    .sort((a, b) => order[a.level] - order[b.level]
      || (a.daysLeft ?? Infinity) - (b.daysLeft ?? Infinity)
      || b.sold30 - a.sold30
      || String(a.name).localeCompare(String(b.name)));
}

module.exports = { WINDOW_DAYS, RECENT_DAYS, CRITICAL_DAYS, SOON_DAYS, COVER_DAYS, forecast };
