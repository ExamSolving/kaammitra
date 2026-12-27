import type { Metadata } from "next";
import { PayLink } from "@/features/pay_link";

export const metadata: Metadata = { title: "प्लान का पेमेंट" };

export default function Page() {
  return <PayLink />;
}
