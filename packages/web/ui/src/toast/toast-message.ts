export interface ToastMessage {
  readonly id: string;
  readonly title: string;
  readonly description?: string;
  readonly variant?: "default" | "destructive";
  readonly duration?: number;
  readonly action?: string;
}
