const multer = require("multer");
const path = require("path");
const fs = require("fs");
const os = require("os");
const crypto = require("crypto");

// Use writable /tmp storage on serverless platforms (e.g. Vercel /var/task is read-only)
const defaultUploadDir = path.join(__dirname, "../uploads/documents");
const serverlessUploadDir = path.join(os.tmpdir(), "uploads", "documents");
const isServerless = Boolean(process.env.VERCEL || process.env.AWS_LAMBDA_FUNCTION_NAME);

const resolveUploadDir = () => {
  if (isServerless) {
    return serverlessUploadDir;
  }

  try {
    if (!fs.existsSync(defaultUploadDir)) {
      fs.mkdirSync(defaultUploadDir, { recursive: true });
    }
    return defaultUploadDir;
  } catch (err) {
    if (err.code === "EROFS" || err.code === "EACCES" || err.code === "EPERM") {
      return serverlessUploadDir;
    }
    throw err;
  }
};

const uploadDir = resolveUploadDir();

const ensureUploadDir = () => {
  if (!fs.existsSync(uploadDir)) {
    fs.mkdirSync(uploadDir, { recursive: true });
  }
  return uploadDir;
};

// Allowed MIME types and extensions
const ALLOWED_MIME_TYPES = new Set([
  "application/pdf",
  "image/jpeg",
  "image/png",
  "image/webp",
]);

const ALLOWED_EXTENSIONS = new Set([
  ".pdf",
  ".jpg",
  ".jpeg",
  ".png",
  ".webp",
]);

// 10 MB maximum file size
const MAX_FILE_SIZE = 10 * 1024 * 1024;

const storage = multer.diskStorage({
  destination: function (req, file, cb) {
    try {
      cb(null, ensureUploadDir());
    } catch (err) {
      cb(err);
    }
  },
  filename: function (req, file, cb) {
    const ext = path.extname(file.originalname).toLowerCase();
    const safeExt = ALLOWED_EXTENSIONS.has(ext) ? ext : ".bin";
    const uniqueSuffix = `${Date.now()}-${crypto.randomBytes(8).toString("hex")}`;
    const safeStoredName = `doc-${uniqueSuffix}${safeExt}`;
    cb(null, safeStoredName);
  },
});

const fileFilter = (req, file, cb) => {
  const ext = path.extname(file.originalname).toLowerCase();

  if (!ALLOWED_EXTENSIONS.has(ext) || !ALLOWED_MIME_TYPES.has(file.mimetype)) {
    const error = new Error(
      "Unsupported file format. Only PDF, JPG, PNG, and WebP files are allowed."
    );
    error.code = "INVALID_FILE_TYPE";
    return cb(error, false);
  }

  cb(null, true);
};

const upload = multer({
  storage,
  limits: {
    fileSize: MAX_FILE_SIZE,
    files: 1,
  },
  fileFilter,
});

// Middleware wrapper with graceful error handling
const handleDocumentUpload = (fieldName = "file") => {
  const uploadSingle = upload.single(fieldName);

  return (req, res, next) => {
    uploadSingle(req, res, (err) => {
      if (err) {
        if (err.code === "LIMIT_FILE_SIZE") {
          return res.status(400).json({
            success: false,
            message: "File size exceeds the 10MB limit. Please upload a smaller document.",
          });
        }

        if (err.code === "INVALID_FILE_TYPE") {
          return res.status(400).json({
            success: false,
            message: err.message,
          });
        }

        return res.status(400).json({
          success: false,
          message: err.message || "File upload failed.",
        });
      }

      next();
    });
  };
};

module.exports = {
  handleDocumentUpload,
  uploadDir,
  ALLOWED_MIME_TYPES,
  ALLOWED_EXTENSIONS,
  MAX_FILE_SIZE,
};
