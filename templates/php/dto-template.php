<?php

declare(strict_types=1);

namespace App\Module\Domain\Dto;

use InvalidArgumentException;

/**
 * Immutable PHP 8.3+ DTOs for request input, filter queries, and API responses.
 * SECURITY:
 * - Tenant ID and actor ID live in AuthContextDto (derived from verified auth),
 *   NEVER accepted from untrusted client request payloads.
 * - Monetary values use integer minor units (never float).
 */
final readonly class AuthContextDto
{
    /**
     * @param list<string> $permissions
     */
    public function __construct(
        public string $tenantId,
        public string $actorId,
        public array $permissions,
        public string $requestId,
    ) {
        if ($this->tenantId === '' || $this->actorId === '') {
            throw new InvalidArgumentException('Authenticated context requires tenantId and actorId.');
        }
    }

    public function hasPermission(string $permission): bool
    {
        return in_array($permission, $this->permissions, true);
    }
}

final readonly class CreateResourceDto
{
    public function __construct(
        public string $externalRef,
        public string $name,
        public int $amountMinor,
        public string $currency,
        public ?string $idempotencyKey = null,
    ) {
        if (trim($this->externalRef) === '' || mb_strlen($this->externalRef) > 128) {
            throw new InvalidArgumentException('externalRef must be between 1 and 128 characters.');
        }
        if (trim($this->name) === '' || mb_strlen($this->name) > 200) {
            throw new InvalidArgumentException('name must be between 1 and 200 characters.');
        }
        if ($this->amountMinor < 0) {
            throw new InvalidArgumentException('amountMinor must be a non-negative integer.');
        }
        if (preg_match('/^[A-Z]{3}$/', $this->currency) !== 1) {
            throw new InvalidArgumentException('currency must be a 3-letter uppercase ISO-4217 code.');
        }
    }

    /**
     * @param array<string, mixed> $payload
     */
    public static function fromArray(array $payload, ?string $idempotencyKey = null): self
    {
        $externalRef = is_string($payload['externalRef'] ?? null) ? trim($payload['externalRef']) : '';
        $name = is_string($payload['name'] ?? null) ? trim($payload['name']) : '';
        $amountMinor = is_int($payload['amountMinor'] ?? null) ? $payload['amountMinor'] : -1;
        $currency = is_string($payload['currency'] ?? null) ? trim($payload['currency']) : '';

        return new self(
            externalRef: $externalRef,
            name: $name,
            amountMinor: $amountMinor,
            currency: $currency,
            idempotencyKey: $idempotencyKey !== null && trim($idempotencyKey) !== ''
                ? trim($idempotencyKey)
                : null,
        );
    }
}

final readonly class ResourceResponseDto
{
    public function __construct(
        public string $id,
        public string $externalRef,
        public string $name,
        public string $status,
        public int $amountMinor,
        public string $currency,
        public int $version,
        public string $createdAt,
        public string $updatedAt,
    ) {}

    /**
     * Explicit response allowlist (never expose internal tenant_id or soft-delete fields unintentionally).
     *
     * @return array<string, string|int>
     */
    public function toArray(): array
    {
        return [
            'id' => $this->id,
            'externalRef' => $this->externalRef,
            'name' => $this->name,
            'status' => $this->status,
            'amountMinor' => $this->amountMinor,
            'currency' => $this->currency,
            'version' => $this->version,
            'createdAt' => $this->createdAt,
            'updatedAt' => $this->updatedAt,
        ];
    }
}
