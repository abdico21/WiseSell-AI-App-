export const ORDER_ISSUE_CATEGORIES = [
  "delivery_delay",
  "damaged_item",
  "missing_item",
  "wrong_item",
  "buyer_unavailable",
  "address_problem",
  "other",
] as const;

export type OrderIssueCategory = typeof ORDER_ISSUE_CATEGORIES[number];

export function parseOrderIssue(
  category: unknown,
  message: unknown,
): { category: OrderIssueCategory; message: string } | null {
  if (typeof category !== "string" ||
      !ORDER_ISSUE_CATEGORIES.includes(category as OrderIssueCategory) ||
      typeof message !== "string") return null;
  const normalizedMessage = message.trim();
  if (normalizedMessage.length < 10 || normalizedMessage.length > 1000) return null;
  return { category: category as OrderIssueCategory, message: normalizedMessage };
}

export function canTransitionOrderIssue(currentStatus: unknown, nextStatus: unknown): boolean {
  return (currentStatus === "open" && nextStatus === "under_review") ||
    (currentStatus === "under_review" && nextStatus === "resolved");
}

export function parseResolutionNote(value: unknown): string | null {
  if (typeof value !== "string") return null;
  const note = value.trim();
  return note.length >= 10 && note.length <= 1000 ? note : null;
}
