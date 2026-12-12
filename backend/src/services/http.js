// Small helpers shared by the route files.

// Runs an async handler and passes any error to Express.
const handle = (fn) => (req, res, next) => Promise.resolve(fn(req, res, next)).catch(next);

// A trimmed, length-limited string, or null when missing or empty.
function text(value, max) {
  return typeof value === 'string' && value.trim() ? value.trim().slice(0, max) : null;
}

// A positive integer from a path or body value, or null.
function positiveId(value) {
  const id = Number(value);
  return Number.isInteger(id) && id > 0 ? id : null;
}

// Runs work in a transaction. The work returns [status, body]; any status of 400 or
// more rolls back.
async function transaction(pool, res, work) {
  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();
    const [status, body] = await work(conn);
    if (status >= 400) await conn.rollback();
    else await conn.commit();
    if (status === 204) return res.status(204).end();
    return res.status(status).json(body);
  } catch (err) {
    await conn.rollback();
    throw err;
  } finally {
    conn.release();
  }
}

module.exports = { handle, text, positiveId, transaction };
