"use client";

import { useState } from "react";
import { ChangeForm } from "@/components/change_form";
import { Dialog } from "@/components/dialog";
import { SelectField, TextArea } from "@/components/field";
import { en } from "@/text/en";
import { useModerateReview } from "./api";
import { REMOVE_REASONS, type Review, type ReviewDecision } from "./review";

const text = en.reviews;

export function ReviewDialog({
  decision,
  review,
  onClose,
}: {
  decision: ReviewDecision;
  review: Review;
  onClose: () => void;
}) {
  const moderate = useModerateReview();
  const [reasonCode, setReasonCode] = useState("");
  const [note, setNote] = useState("");
  const words = text.decisions[decision];
  const asksReason = decision === "remove";

  return (
    <Dialog title={words.label} onClose={onClose}>
      <ChangeForm
        hasReason={false}
        canSave={note.trim().length >= 3 && (!asksReason || reasonCode !== "")}
        isDanger={decision !== "publish"}
        saveLabel={words.label}
        savedNotice={words.saved}
        onSave={() =>
          moderate({ action: decision, reviewId: review.id, note: note.trim(), ...(asksReason && { reasonCode }) })
        }
        onClose={onClose}
      >
        <p>{words.intro}</p>
        <blockquote className="border-l-4 border-border pl-4">
          {text.stars(review.rating)}
          <span className="block whitespace-pre-wrap">
            {(decision === "remove_reply" ? review.reply : review.comment) ?? text.noComment}
          </span>
        </blockquote>
        {asksReason && (
          <SelectField
            label={text.reason}
            hint={text.reasonHint}
            value={reasonCode}
            onChange={(event) => setReasonCode(event.target.value)}
          >
            <option value="">–</option>
            {REMOVE_REASONS.map((code) => (
              <option key={code} value={code}>
                {text.reasons[code] ?? code}
              </option>
            ))}
          </SelectField>
        )}
        <TextArea
          label={text.note}
          hint={text.noteHint}
          maxLength={500}
          value={note}
          onChange={(event) => setNote(event.target.value)}
        />
      </ChangeForm>
    </Dialog>
  );
}
