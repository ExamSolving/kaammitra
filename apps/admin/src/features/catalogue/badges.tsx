import { Badge } from "@/components/badge";
import { en } from "@/text/en";

export const ActiveBadge = ({ isActive }: { isActive: boolean }) => (
  <Badge kind={isActive ? "success" : "neutral"}>{isActive ? en.active : en.inactive}</Badge>
);

export const SourceBadge = ({ isOnline }: { isOnline: boolean }) => (
  <Badge kind={isOnline ? "info" : "warning"}>
    {isOnline ? en.catalogue.online : en.catalogue.onlyInApp}
  </Badge>
);
