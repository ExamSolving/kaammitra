import { TextField } from "@/components/field";
import { en } from "@/text/en";
import { isHindi, type Label } from "./catalogue";

const text = en.catalogue;

export const isNameComplete = (name: Label) => name.en.trim() !== "" && isHindi(name.hi);

export function NameFields({
  value,
  onChange,
  error,
  maxLength,
}: {
  value: Label;
  onChange: (name: Label) => void;
  error?: string | null;
  maxLength: number;
}) {
  const needsHindi = value.hi.trim() !== "" && !isHindi(value.hi);
  return (
    <div className="grid gap-5 sm:grid-cols-2">
      <TextField
        label={text.nameEn}
        error={error}
        required
        maxLength={maxLength}
        value={value.en}
        onChange={(event) => onChange({ ...value, en: event.target.value })}
      />
      <TextField
        label={text.nameHi}
        lang="hi"
        error={needsHindi ? text.needsHindi : null}
        required
        maxLength={maxLength}
        value={value.hi}
        onChange={(event) => onChange({ ...value, hi: event.target.value })}
      />
    </div>
  );
}
