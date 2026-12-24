export function staffUid(email: string): string;
export function createFirstAdmin(options: {
  email: string;
  name: string;
  token: string;
  send?: (url: string, init: { method: string; body?: string }) => Promise<Response>;
  now?: Date;
}): Promise<string>;
