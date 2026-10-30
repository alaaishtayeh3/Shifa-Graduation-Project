const crypto = require('crypto');
const fs = require('fs');
const path = require('path');
const multer = require('multer');

const uploadDir = path.join(__dirname, '..', '..', 'uploads', 'prescriptions');
fs.mkdirSync(uploadDir, { recursive: true });

const EXTENSIONS = {
  'image/jpeg': '.jpg',
  'image/png': '.png',
  'application/pdf': '.pdf',
};

const prescriptionUpload = multer({
  storage: multer.diskStorage({
    destination: uploadDir,
    // Random name: the original filename is never used on disk.
    filename: (req, file, cb) =>
      cb(null, crypto.randomUUID() + EXTENSIONS[file.mimetype]),
  }),
  limits: { fileSize: 5 * 1024 * 1024, files: 1 },
  fileFilter: (req, file, cb) => {
    if (EXTENSIONS[file.mimetype]) return cb(null, true);
    const err = new Error('Only JPG, PNG or PDF files are allowed');
    err.status = 400;
    cb(err);
  },
}).single('file');

module.exports = { prescriptionUpload, uploadDir };
