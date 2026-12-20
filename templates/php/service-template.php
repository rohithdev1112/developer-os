<?php

declare(strict_types=1);

namespace App\Module\Application;

use App\Module\Domain\Dto\AuthContextDto;
use App\Module\Domain\Dto\CreateResourceDto;
use App\Module\Domain\Dto\ResourceResponseDto;
use App\Module\Infrastructure\ResourceRepository;
use PDO;
use RuntimeException;
use Throwable;

/**
 * Clean PHP 8.3+ Domain Service:
 * - Enforces RBAC permission & tenant scope at use-case boundary
 * - Coordinates PDO transactions cleanly with guaranteed rollback on failure
 * - Emits domain exceptions with explicit HTTP-mappable error codes
 */
final readonly class ResourceService
{
    public function __construct(
        private PDO $pdo,
        private ResourceRepository $repository,
    ) {}

    public function create(AuthContextDto $ctx, CreateResourceDto $input): ResourceResponseDto
    {
        if (!$ctx->hasPermission('resources:create')) {
            throw new RuntimeException('Forbidden: missing resources:create permission.', 403);
        }

        $id = $this->generateUuidV4();
        $startedTransaction = !$this->pdo->inTransaction();

        if ($startedTransaction) {
            $this->pdo->beginTransaction();
        }

        try {
            // Optional PostgreSQL RLS defense-in-depth inside transaction:
            // $rls = $this->pdo->prepare("SELECT set_config('app.current_tenant_id', :tenant_id, true)");
            // $rls->execute([':tenant_id' => $ctx->tenantId]);

            $created = $this->repository->insert(
                id: $id,
                tenantId: $ctx->tenantId,
                externalRef: $input->externalRef,
                name: $input->name,
                amountMinor: $input->amountMinor,
                currency: $input->currency,
                actorId: $ctx->actorId,
            );

            if ($startedTransaction) {
                $this->pdo->commit();
            }

            return $created;
        } catch (Throwable $e) {
            if ($startedTransaction && $this->pdo->inTransaction()) {
                $this->pdo->rollBack();
            }
            throw $e;
        }
    }

    public function getById(AuthContextDto $ctx, string $id): ResourceResponseDto
    {
        if (!$ctx->hasPermission('resources:read')) {
            throw new RuntimeException('Forbidden: missing resources:read permission.', 403);
        }

        $record = $this->repository->findById($ctx->tenantId, $id);
        if ($record === null) {
            throw new RuntimeException('Resource not found.', 404);
        }

        return $record;
    }

    public function archive(AuthContextDto $ctx, string $id, int $expectedVersion): void
    {
        if (!$ctx->hasPermission('resources:delete')) {
            throw new RuntimeException('Forbidden: missing resources:delete permission.', 403);
        }

        $updated = $this->repository->softDelete(
            tenantId: $ctx->tenantId,
            id: $id,
            expectedVersion: $expectedVersion,
            actorId: $ctx->actorId,
        );

        if (!$updated) {
            throw new RuntimeException('Resource not found or version conflict.', 409);
        }
    }

    private function generateUuidV4(): string
    {
        $bytes = random_bytes(16);
        $bytes[6] = chr((ord($bytes[6]) & 0x0f) | 0x40);
        $bytes[8] = chr((ord($bytes[8]) & 0x3f) | 0x80);

        return vsprintf('%s%s-%s-%s-%s-%s%s%s', str_split(bin2hex($bytes), 4));
    }
}
