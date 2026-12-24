import { getStorage } from "firebase-admin/storage";
import { AppError } from "../core/errors.js";

/** Where the finished pictures are kept. Every method is safe to repeat. */
export interface PhotoFiles {
  save(path: string, content: Buffer): Promise<void>;
  remove(path: string): Promise<void>;
  /** Nobody can open the worker's pictures until `show`. */
  hide(workerId: string): Promise<void>;
  show(workerId: string): Promise<void>;
}

/** The same bucket as in the app's google-services.json. */
const bucket = () =>
  getStorage().bucket(`${process.env["GCLOUD_PROJECT"] ?? ""}.firebasestorage.app`);

export const firebasePhotoFiles: PhotoFiles = {
  async save(path, content) {
    await bucket()
      .file(path)
      .save(content, {
        resumable: false,
        contentType: "image/jpeg",
        // A new picture always gets a new path, so phones may keep it.
        metadata: { cacheControl: "public, max-age=31536000, immutable" },
      });
  },
  async remove(path) {
    await bucket().file(path).delete({ ignoreNotFound: true });
  },
  hide: (workerId) => moveAll(`workers/${workerId}/`, `held/${workerId}/`),
  show: (workerId) => moveAll(`held/${workerId}/`, `workers/${workerId}/`),
};

/** Moves a folder. Running it again finishes what was interrupted. */
async function moveAll(from: string, to: string): Promise<void> {
  const [files] = await bucket().getFiles({ prefix: from });
  await Promise.all(
    files.map(async (file) => {
      await file.copy(bucket().file(to + file.name.slice(from.length)));
      await file.delete({ ignoreNotFound: true });
    }),
  );
}

export type PhotoPurpose = "profile" | "portfolio";

const SMALLEST_SIDE = 300;
const MAX_PIXELS = 40_000_000;

/**
 * Makes new, clean pictures. The original is never stored. Position, camera
 * and all other hidden details are lost on the way.
 */
export async function makePhotos(
  source: Buffer,
  purpose: PhotoPurpose,
): Promise<{ full: Buffer; thumb: Buffer }> {
  // Loaded only here, because it slows the start of every other function.
  const { default: sharp } = await import("sharp");
  const open = () => sharp(source, { limitInputPixels: MAX_PIXELS, failOn: "error" });
  try {
    const { format, width, height } = await open().metadata();
    if (
      !["jpeg", "png", "webp"].includes(format) ||
      Math.min(width, height) < SMALLEST_SIDE
    ) {
      throw new Error("Not a usable picture.");
    }
    const square = (size: number) =>
      ({ width: size, height: size, fit: "cover", position: "attention" }) as const;
    // rotate() without an angle turns the picture the way it was held.
    const [full, thumb] = await Promise.all([
      open()
        .rotate()
        .resize(
          purpose === "profile"
            ? square(800)
            : { width: 1280, height: 1280, fit: "inside", withoutEnlargement: true },
        )
        .flatten({ background: "#ffffff" })
        .jpeg({ quality: 78, mozjpeg: true })
        .toBuffer(),
      open()
        .rotate()
        .resize(square(320))
        .flatten({ background: "#ffffff" })
        .jpeg({ quality: 70, mozjpeg: true })
        .toBuffer(),
    ]);
    return { full, thumb };
  } catch {
    throw new AppError("invalid-input", { fields: ["image"] });
  }
}
