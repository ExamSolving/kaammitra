import { formatPhone } from "@/features/workers/worker";

export const PhoneLink = ({ phone }: { phone: string | null }) =>
  phone ? (
    <a className="font-semibold whitespace-nowrap text-primary underline" href={`tel:${phone}`}>
      {formatPhone(phone)}
    </a>
  ) : (
    <>–</>
  );
