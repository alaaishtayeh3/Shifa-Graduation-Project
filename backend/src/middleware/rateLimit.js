// A small in-memory limiter: at most `max` requests per `windowMs` for each key.
// By default the key is the logged-in user, or the IP address when there is no user.
// A custom `key(req)` can return null to skip the limit for that request.
// State is per server process, which is enough for a single-server deployment.
function rateLimit({
  windowMs,
  max,
  key,
  message = 'Too many requests, please wait a moment and try again',
}) {
  const hits = new Map(); // key -> { count, resetAt }
  const keyOf = key || ((req) => (req.user ? `u${req.user.id}` : `ip${req.ip}`));

  return (req, res, next) => {
    const id = keyOf(req);
    if (id === null) return next();

    const now = Date.now();
    let entry = hits.get(id);
    if (!entry || entry.resetAt <= now) {
      entry = { count: 0, resetAt: now + windowMs };
      hits.set(id, entry);
    }
    entry.count += 1;

    if (hits.size > 10000) {
      for (const [k, v] of hits) if (v.resetAt <= now) hits.delete(k);
    }
    if (entry.count > max) {
      res.set('Retry-After', String(Math.ceil((entry.resetAt - now) / 1000)));
      return res.status(429).json({ error: message });
    }
    next();
  };
}

module.exports = rateLimit;
