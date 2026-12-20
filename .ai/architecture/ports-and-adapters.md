# Ports and Adapters (Hexagonal Architecture) Standard

> **Scope:** Designing vendor-agnostic, testable boundaries for databases, payment gateways, queues, email/SMS, storage, KMS, search, and external HTTP APIs.  
> **Core Rule:** The **Application core defines the Port**; Infrastructure **implements the Adapter**.

---

## 1. Hexagonal Boundary Map

```text
   Driving Adapters (Primary)              Hexagon (App + Domain)              Driven Adapters (Secondary)
   --------------------------          ------------------------------          ---------------------------
   REST / HTTP Controller    ------->  [Inbound Port: Command/Query]           [Outbound Port: Repo]      ---> Postgres / MySQL / Mongo
   GraphQL Resolver          ------->                                          [Outbound Port: Payment]   ---> Stripe / Adyen / Razorpay
   CLI / Cron Job            ------->     Use Cases + Domain Model    -------> [Outbound Port: Storage]   ---> S3 / R2 / GCS
   Queue Consumer / Webhook  ------->                                          [Outbound Port: Mailer]    ---> SES / Postmark / Resend
   gRPC Handler              ------->                                          [Outbound Port: Clock/ID]  ---> System / Frozen Test Clock
```

- **Driving (Primary) Adapters** call into the hexagon (they depend on Inbound Ports / Use Cases).
- **Driven (Secondary) Adapters** are called by the hexagon (they implement Outbound Ports owned by `application/ports/`).

---

## 2. Outbound Port Design Rules

1. **Domain vocabulary only.**
   - Good: `ObjectStoragePort.putObject({ tenantId, key, body, contentType })`
   - Bad: `S3Service.uploadToBucket({ Bucket, Key, Body, ACL })`
2. **Never leak vendor exceptions.** Catch `StripeCardError`, `PrismaClientKnownRequestError`, or `S3ServiceException` **inside the adapter** and translate to domain/application errors (`PaymentDeclinedError`, `UniqueConstraintError`, `StorageUnavailableError`).
3. **Resilience belongs in the adapter.** Configure explicit timeouts, bounded retries with exponential backoff + jitter (only on idempotent operations), circuit breakers, and bulkhead limits inside driven adapters.
4. **Enforce tenant scoping in the contract.** Require `tenantId: TenantId` as an explicit parameter on storage, cache, search, and repository ports so adapters cannot accidentally drop tenant isolation.
5. **Version & webhook isolation.** Incoming webhook payloads (Stripe, Twilio, GitHub) are verified (HMAC signature + timestamp replay check) in the driving adapter before mapping into an internal Application command.

---

## 3. Canonical Port + Adapter Pattern (TypeScript)

```ts
// application/ports/payment-gateway.port.ts (owned by Application)
export interface ChargeRequest {
  readonly tenantId: TenantId;
  readonly idempotencyKey: string;
  readonly amount: Money;
  readonly paymentMethodToken: string;
  readonly description: string;
}

export interface ChargeReceipt {
  readonly providerReference: string;
  readonly authorizedAmount: Money;
  readonly chargedAt: Date;
}

export interface PaymentGatewayPort {
  charge(request: ChargeRequest): Promise<ChargeReceipt>;
  refund(tenantId: TenantId, providerReference: string, amount: Money, idempotencyKey: string): Promise<ChargeReceipt>;
}
```

```ts
// infrastructure/payments/stripe-payment.adapter.ts (owned by Infrastructure)
export class StripePaymentAdapter implements PaymentGatewayPort {
  constructor(private readonly client: Stripe, private readonly timeoutMs = 8_000) {}

  async charge(request: ChargeRequest): Promise<ChargeReceipt> {
    try {
      const intent = await this.client.paymentIntents.create(
        {
          amount: Number(request.amount.minorUnits),
          currency: request.amount.currency.toLowerCase(),
          payment_method: request.paymentMethodToken,
          confirm: true,
          description: request.description,
          metadata: { tenant_id: request.tenantId },
        },
        { idempotencyKey: request.idempotencyKey, timeout: this.timeoutMs },
      );
      return {
        providerReference: intent.id,
        authorizedAmount: Money.ofMinorUnits(BigInt(intent.amount), intent.currency),
        chargedAt: new Date(intent.created * 1000),
      };
    } catch (error) {
      throw mapStripeError(error); // Never leak raw Stripe error objects
    }
  }
  // ...refund()
}
```

---

## 4. Contract Testing Requirement (No Divergent Fakes)

Every outbound port that ships both a real adapter and an in-memory/test fake MUST have a **shared abstract contract test suite**:

```text
tests/contracts/payment-gateway.contract.ts
  - StripePaymentAdapter (sandbox/mocked HTTP wire via MSW/WireMock)
  - InMemoryPaymentGateway (used in fast unit/use-case tests)
```

Assertions verified identically across implementations:
- Same `idempotencyKey` returns same receipt (no double charge).
- Declined card throws `PaymentDeclinedError` (not generic `Error`).
- Timeout throws `ExternalTimeoutError` with retryability flag.
- Cross-tenant refund attempt is rejected.

---

## 5. Resilience Matrix for Driven Adapters

| Dependency Type | Connect/Request Timeout | Retry Policy | Circuit Breaker | Fallback |
|---|---|---|---|---|
| Primary OLTP DB | 2s connect / 5s query | Transient deadlock/serialization only (max 2, jitter) | Pool saturation shedding | Fail fast (`503`) |
| Payment / Financial API | 8s–10s | **Only** with identical `Idempotency-Key` | Trip on >50% 5xx in 30s | Queue for async retry / pending state |
| Email / SMS / Webhook Out | 5s | Async queue backoff (max 5–8 attempts) + DLQ | Yes | Durable outbox retry |
| Cache (Redis) | 500ms–1s | 0–1 retry | Bypass cache on open | Fall through to DB (rate-limited) |
| Object Storage (S3/R2) | 5s metadata / 30s stream | Exponential backoff on 500/503 | Optional | Fail fast or signed direct upload |

---

## 6. Verification Checklist

- [ ] Zero vendor SDK types, HTTP status codes, or SQL errors cross out of `infrastructure/`.
- [ ] All outbound HTTP/RPC calls declare explicit timeouts and bounded retries.
- [ ] Mutating external calls propagate deterministic `idempotencyKey`.
- [ ] Incoming webhooks verify cryptographic signature and timestamp window before entering Application layer.
- [ ] Critical ports have shared contract tests executed against both fake and real/wire-mocked adapters.
- [ ] Composition Root (`bootstrap/`) is the only place choosing concrete adapter implementations via validated env config.
