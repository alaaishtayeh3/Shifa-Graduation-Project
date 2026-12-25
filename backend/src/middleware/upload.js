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

// One file in field "photo", kept in memory for the one request and never saved: for the
// assistants that only read a picture.
function memoryUpload(allowed) {
  return multer({
    storage: multer.memoryStorage(),
    limits: { fileSize: 5 * 1024 * 1024, files: 1, fields: 5 },
    fileFilter: (req, file, cb) => {
      if (allowed.includes(file.mimetype)) return cb(null, true);
      const err = new Error(`Only ${allowed.map((t) => TYPES[t].slice(1).toUpperCase()).join(', ')} files are allowed`);
      err.status = 400;
      cb(err);
    },
  }).single('photo');
}

// Is this really the type it claims? (The browser's stated type can be wrong.)
function looksLike(buffer, mimeType) {
  if (!buffer || buffer.length < 8) return false;
  if (mimeType === 'image/jpeg') return buffer[0] === 0xff && buffer[1] === 0xd8 && buffer[2] === 0xff;
  if (mimeType === 'image/png') return buffer.subarray(0, 8).equals(Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]));
  if (mimeType === 'application/pdf') return buffer.subarray(0, 5).toString('latin1') === '%PDF-';
  return false;
}

// A meal photo for the meal assistant.
const mealPhotoUpload = memoryUpload(['image/jpeg', 'image/png']);
// A prescription to read: a photo or a PDF.
const prescriptionReadUpload = memoryUpload(['image/jpeg', 'image/png', 'application/pdf']);

function discard(file) {
  if (file) fs.unlink(file.path, () => {});
}

module.exports = {
  prescriptionUpload: prescriptions.middleware,
  uploadDir: prescriptions.dir,
  donationUpload: donations.middleware,
  donationDir: donations.dir,
  mealPhotoUpload,
  prescriptionReadUpload,
  looksLike,
  discard,
};
