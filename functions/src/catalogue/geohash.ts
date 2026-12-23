const ALPHABET = "0123456789bcdefghjkmnpqrstuvwxyz";

/** Standard geohash. Nearby places usually share the first letters. */
export function geohash(latitude: number, longitude: number, length = 7): string {
  const lat: [number, number] = [-90, 90];
  const lng: [number, number] = [-180, 180];
  let hash = "";
  let bits = 0;
  let value = 0;
  for (let useLng = true; hash.length < length; useLng = !useLng) {
    const range = useLng ? lng : lat;
    const middle = (range[0] + range[1]) / 2;
    const isUpper = (useLng ? longitude : latitude) >= middle;
    range[isUpper ? 0 : 1] = middle;
    value = value * 2 + (isUpper ? 1 : 0);
    bits += 1;
    if (bits === 5) {
      hash += ALPHABET.charAt(value);
      bits = 0;
      value = 0;
    }
  }
  return hash;
}
