const jwt = require('jsonwebtoken');

// A token carries the account's token_version. Raising that number (sign out
// everywhere, a new password from the administrator) makes every older token fail.
function signToken(user) {
  return jwt.sign(
    { id: user.id, role: user.role, v: Number(user.token_version ?? user.tokenVersion ?? 0) },
    process.env.JWT_SECRET,
    { expiresIn: '7d' },
  );
}

module.exports = { signToken };
