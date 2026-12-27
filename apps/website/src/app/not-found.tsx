"use client";

import { Narrow } from "@/components/frame";
import { Note } from "@/components/ui";
import { useText } from "@/text/text";

export default function NotFound() {
  const { text } = useText();
  return (
    <Narrow>
      <Note kind="warning">{text.notFound}</Note>
    </Narrow>
  );
}
