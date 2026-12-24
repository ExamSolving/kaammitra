import { TextField } from "@/components/field";
import { en } from "@/text/en";

export const CodeField = ({ value, onChange }: { value: string; onChange: (code: string) => void }) => (
  <TextField
    label={en.login.code}
    inputMode="numeric"
    autoComplete="one-time-code"
    autoFocus
    required
    value={value}
    onChange={(event) => onChange(event.target.value.replace(/\D/g, "").slice(0, 6))}
  />
);
