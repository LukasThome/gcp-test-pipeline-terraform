// Contract between payments (provider) and checkout (consumer).
export interface ChargeRequest {
  orderId: string;
  amountCents: number;
  currency: "BRL" | "EUR" | "USD";
}
