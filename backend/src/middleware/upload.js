const crypto = require('crypto');
const fs = require('fs');
const path = require('path');
const multer = require('multer');

const uploadsRoot = path.join(__dirname, '..', '..', 'uploads');

const TYPES = {
  'image/jpeg': '.jpg',
  'image/png': '.png',
  'application/pdf': '.pdf',
};

// One file in `field`, saved under uploads/<folder> with a random name (the original
// filename is never used on disk). `allowed` lists the accepted MIME types.
function singleFileUpload(folder, field, allowed) {
  const dir = path.join(uploadsRoot, folder);
  fs.mkdirSync(dir, { recursive: true });
  return {
    dir,
    middleware: multer({
      storage: multer.diskStorage({
        destination: dir,
        filename: (req, file, cb) => cb(null, crypto.randomUUID() + TYPES[file.mimetype]),
      }),
      limits: { fileSize: 5 * 1024 * 1024, files: 1 },
      fileFilter: (req, file, cb) => {
        if (allowed.includes(file.mimetype)) return cb(null, true);
        const err = new Error(
          `Only ${allowed.map((t) => TYPES[t].slice(1).toUpperCase()).join(', ')} files are allowed`,
        );
        err.status = 400;
        cb(err);
      },
    }).single(field),
  };
}

const prescriptions = singleFileUpload('prescriptions', 'file', Object.keys(TYPES));
const donations = singleFileUpload('donations', 'photo', ['image/jpeg', 'image/png']);

function discard(file) {
  if (file) fs.unlink(file.path, () => {});
}

module.exports = {
  prescriptionUpload: prescriptions.middleware,
  uploadDir: prescriptions.dir,
  donationUpload: donations.middleware,
  donationDir: donations.dir,
  discard,
};
