export type SellerApplicationDecision = "approved" | "rejected";

export function parseSellerApplicationDecision(value: unknown): SellerApplicationDecision | null {
  return value === "approved" || value === "rejected" ? value : null;
}

export function parseSellerReviewNote(value: unknown): string | null {
  if (typeof value !== "string") return null;
  const note = value.trim();
  return note.length >= 10 && note.length <= 1000 ? note : null;
}

export function canReviewSellerApplication(currentStatus: unknown, nextStatus: unknown): boolean {
  return currentStatus === "pending" &&
    (nextStatus === "approved" || nextStatus === "rejected");
}
