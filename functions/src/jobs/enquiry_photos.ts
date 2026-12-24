import { z } from "zod";
import { secureCallable } from "../core/callable.js";
import type { UserCallOptions } from "../core/secure_call.js";
import { firebasePhotoFiles, makePhotos, type PhotoFiles } from "../workers/photo_files.js";

const photoInput = z.strictObject({
  /** 3 MB as base64. The app sends about 200 KB. */
  image: z.base64().min(100).max(4_200_000),
});

/** Saves one picture before the enquiry itself is sent. */
export const saveEnquiryPhotoOptions = (files: PhotoFiles): UserCallOptions<typeof photoInput> => ({
  name: "saveEnquiryPhoto",
  access: "user",
  input: photoInput,
  rateLimit: "uploadImage",
  handler: async ({ input, uid, requestId }) => {
    const { full, thumb } = await makePhotos(Buffer.from(input.image, "base64"), "portfolio");
    // The random name is the key: only the two people of the enquiry learn it.
    const path = `enquiries/${uid}/${requestId}`;
    await Promise.all([files.save(`${path}.jpg`, full), files.save(`${path}_thumb.jpg`, thumb)]);
    return { photoId: requestId };
  },
});

export const saveEnquiryPhoto = secureCallable(saveEnquiryPhotoOptions(firebasePhotoFiles), {
  memory: "512MiB",
  timeoutSeconds: 120,
  concurrency: 8,
});
