import { en } from "@/text/en";
import { toAppError } from "./backend";
import { isEmulator } from "./firebase";

export function errorMessage(error: unknown): string {
  const { code, fields, reference } = toAppError(error);
  if (code === "offline" && isEmulator) return en.login.emulatorMissing;
  if (code === "unexpected" && reference) return `${en.errors[code]} ${en.errorCode(reference)}`;
  return code === "invalid-input" && fields.length > 0
    ? `${en.errors[code]} ${en.wrongFields(fields.join(", "))}`
    : en.errors[code];
}
