<?php

declare(strict_types=1);

namespace App\Module\Infrastructure;

use App\Module\Domain\Dto\ResourceResponseDto;
use PDO;
use PDOException;
use RuntimeException;

/**
 * Hardened PDO Repository Template (PHP 8.3+):
 * - Enforces PDO::ATTR_EMULATE_PREPARES => false & PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION
 * - 100% bound parameters (zero string interpolation)
 * - Every query strictly scoped by `tenant_id`
 */
final readonly class ResourceRepository
{
    public function __construct(private PDO $pdo)
    {
        // Defensive guard in case a caller passed a misconfigured PDO handle.
        $this->pdo->setAttribute(PDO::ATTR_ERRMODE, PDO::ERRMODE_EXCEPTION);
        $this->pdo->setAttribute(PDO::ATTR_EMULATE_PREPARES, false);
        $this->pdo->setAttribute(PDO::ATTR_DEFAULT_FETCH_MODE, PDO::FETCH_ASSOC);
    }

    public static function createPdo(string $dsn, string $username, string $password): PDO
    {
        return new PDO($dsn, $username, $password, [
            PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
            PDO::ATTR_EMULATE_PREPARES => false,
            PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
        ]);
    }

    public function insert(
        string $id,
        string $tenantId,
        string $externalRef,
        string $name,
        int $amountMinor,
        string $currency,
        string $actorId,
    ): ResourceResponseDto {
        $sql = <<<'SQL'
            INSERT INTO resources (
                id, tenant_id, external_ref, name, status, amount_minor, currency, version, created_by, updated_by
            ) VALUES (
                :id, :tenant_id, :external_ref, :name, 'draft', :amount_minor, :currency, 1, :actor_id, :actor_id
            )
            RETURNING id, external_ref, name, status, amount_minor, currency, version, created_at, updated_at
        SQL;

        try {
            $stmt = $this->pdo->prepare($sql);
            $stmt->bindValue(':id', $id, PDO::PARAM_STR);
            $stmt->bindValue(':tenant_id', $tenantId, PDO::PARAM_STR);
            $stmt->bindValue(':external_ref', $externalRef, PDO::PARAM_STR);
            $stmt->bindValue(':name', $name, PDO::PARAM_STR);
            $stmt->bindValue(':amount_minor', $amountMinor, PDO::PARAM_INT);
            $stmt->bindValue(':currency', $currency, PDO::PARAM_STR);
            $stmt->bindValue(':actor_id', $actorId, PDO::PARAM_STR);
            $stmt->execute();

            /** @var array<string, mixed>|false $row */
            $row = $stmt->fetch();
            if ($row === false) {
                throw new RuntimeException('INSERT did not return created resource row.');
            }

            return $this->mapRow($row);
        } catch (PDOException $e) {
            if ($e->getCode() === '23505' || $e->getCode() === '23000') {
                throw new RuntimeException('Duplicate resource reference.', 409, $e);
            }
            throw $e;
        }
    }

    public function findById(string $tenantId, string $id): ?ResourceResponseDto
    {
        $sql = <<<'SQL'
            SELECT id, external_ref, name, status, amount_minor, currency, version, created_at, updated_at
            FROM resources
            WHERE tenant_id = :tenant_id
              AND id = :id
              AND deleted_at IS NULL
            LIMIT 1
        SQL;

        $stmt = $this->pdo->prepare($sql);
        $stmt->bindValue(':tenant_id', $tenantId, PDO::PARAM_STR);
        $stmt->bindValue(':id', $id, PDO::PARAM_STR);
        $stmt->execute();

        /** @var array<string, mixed>|false $row */
        $row = $stmt->fetch();

        return $row === false ? null : $this->mapRow($row);
    }

    public function softDelete(
        string $tenantId,
        string $id,
        int $expectedVersion,
        string $actorId,
    ): bool {
        $sql = <<<'SQL'
            UPDATE resources
            SET deleted_at = NOW(),
                status = 'archived',
                version = version + 1,
                updated_by = :actor_id
            WHERE tenant_id = :tenant_id
              AND id = :id
              AND version = :expected_version
              AND deleted_at IS NULL
        SQL;

        $stmt = $this->pdo->prepare($sql);
        $stmt->bindValue(':tenant_id', $tenantId, PDO::PARAM_STR);
        $stmt->bindValue(':id', $id, PDO::PARAM_STR);
        $stmt->bindValue(':expected_version', $expectedVersion, PDO::PARAM_INT);
        $stmt->bindValue(':actor_id', $actorId, PDO::PARAM_STR);
        $stmt->execute();

        return $stmt->rowCount() === 1;
    }

    /**
     * @param array<string, mixed> $row
     */
    private function mapRow(array $row): ResourceResponseDto
    {
        return new ResourceResponseDto(
            id: $this->requireString($row, 'id'),
            externalRef: $this->requireString($row, 'external_ref'),
            name: $this->requireString($row, 'name'),
            status: $this->requireString($row, 'status'),
            amountMinor: $this->requireInt($row, 'amount_minor'),
            currency: $this->requireString($row, 'currency'),
            version: $this->requireInt($row, 'version'),
            createdAt: $this->requireString($row, 'created_at'),
            updatedAt: $this->requireString($row, 'updated_at'),
        );
    }

    /**
     * @param array<string, mixed> $row
     */
    private function requireString(array $row, string $key): string
    {
        $val = $row[$key] ?? null;
        if (!is_string($val)) {
            throw new RuntimeException("Expected string column '{$key}'.");
        }
        return $val;
    }

    /**
     * @param array<string, mixed> $row
     */
    private function requireInt(array $row, string $key): int
    {
        $val = $row[$key] ?? null;
        if (is_int($val)) {
            return $val;
        }
        if (is_string($val) && preg_match('/^-?\d+$/', $val) === 1) {
            return (int) $val;
        }
        throw new RuntimeException("Expected integer column '{$key}'.");
    }
}
