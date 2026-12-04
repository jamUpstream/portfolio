export type ActionResult = {
  ok: boolean;
  message: string;
  fields?: Partial<Record<string, string[]>>;
  redirectTo?: string;
  upload?: { url: string; path: string };
};
export type FormAction = (form: FormData) => Promise<ActionResult>;
