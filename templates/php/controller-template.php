<?php

declare(strict_types=1);

namespace App\Module\Http;

use App\Module\Application\ResourceService;
use App\Module\Domain\Dto\AuthContextDto;
use App\Module\Domain\Dto\CreateResourceDto;
use InvalidArgumentException;
use JsonException;
use RuntimeException;
use Throwable;

/**
 * Clean PHP 8.3+ REST Controller emitting strict JSON & RFC 9457 Problem Details.
 * Adapt input/output adapter to your PSR-7 / Laravel / Symfony router.
 */
final readonly class ResourceController
{
    private const PROBLEM_BASE_URI = 'https://errors.example.com';

    public function __construct(private ResourceService $service) {}

    /**
     * @return array{status: int, headers: array<string, string>, body: string}
     */
    public function create(AuthContextDto $ctx, string $rawBody, ?string $idempotencyKey): array
    {
        try {
            $decoded = json_decode($rawBody, true, 16, JSON_THROW_ON_ERROR);
            if (!is_array($decoded)) {
                return $this->problem(
                    status: 400,
                    type: self::PROBLEM_BASE_URI . '/validation-error',
                    title: 'Validation Failed',
                    detail: 'Request body must be a JSON object.',
                    requestId: $ctx->requestId,
                );
            }

            /** @var array<string, mixed> $decoded */
            $dto = CreateResourceDto::fromArray($decoded, $idempotencyKey);
            $created = $this->service->create($ctx, $dto);

            return $this->json(
                status: 201,
                payload: ['data' => $created->toArray(), 'meta' => ['requestId' => $ctx->requestId]],
                extraHeaders: ['Location' => '/api/v1/resources/' . $created->id],
            );
        } catch (JsonException) {
            return $this->problem(
                status: 400,
                type: self::PROBLEM_BASE_URI . '/malformed-json',
                title: 'Malformed JSON Body',
                detail: 'Request body could not be parsed as valid JSON.',
                requestId: $ctx->requestId,
            );
        } catch (InvalidArgumentException $e) {
            return $this->problem(
                status: 400,
                type: self::PROBLEM_BASE_URI . '/validation-error',
                title: 'Validation Failed',
                detail: $e->getMessage(),
                requestId: $ctx->requestId,
            );
        } catch (Throwable $e) {
            return $this->mapDomainError($e, $ctx->requestId);
        }
    }

    /**
     * @return array{status: int, headers: array<string, string>, body: string}
     */
    public function show(AuthContextDto $ctx, string $id): array
    {
        if (preg_match('/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i', $id) !== 1) {
            return $this->problem(
                status: 400,
                type: self::PROBLEM_BASE_URI . '/validation-error',
                title: 'Validation Failed',
                detail: 'Resource identifier must be a valid UUID.',
                requestId: $ctx->requestId,
            );
        }

        try {
            $resource = $this->service->getById($ctx, $id);
            return $this->json(200, [
                'data' => $resource->toArray(),
                'meta' => ['requestId' => $ctx->requestId],
            ]);
        } catch (Throwable $e) {
            return $this->mapDomainError($e, $ctx->requestId);
        }
    }

    /**
     * @return array{status: int, headers: array<string, string>, body: string}
     */
    private function mapDomainError(Throwable $e, string $requestId): array
    {
        if ($e instanceof RuntimeException) {
            return match ($e->getCode()) {
                403 => $this->problem(403, self::PROBLEM_BASE_URI . '/forbidden', 'Forbidden', 'Access denied.', $requestId),
                404 => $this->problem(404, self::PROBLEM_BASE_URI . '/not-found', 'Not Found', 'Resource not found.', $requestId),
                409 => $this->problem(409, self::PROBLEM_BASE_URI . '/conflict', 'Conflict', $e->getMessage(), $requestId),
                default => $this->internalProblem($requestId),
            };
        }

        return $this->internalProblem($requestId);
    }

    /**
     * @param array<string, mixed> $payload
     * @param array<string, string> $extraHeaders
     * @return array{status: int, headers: array<string, string>, body: string}
     */
    private function json(int $status, array $payload, array $extraHeaders = []): array
    {
        return [
            'status' => $status,
            'headers' => array_merge(
                [
                    'Content-Type' => 'application/json; charset=utf-8',
                    'X-Content-Type-Options' => 'nosniff',
                ],
                $extraHeaders,
            ),
            'body' => json_encode($payload, JSON_THROW_ON_ERROR | JSON_UNESCAPED_SLASHES),
        ];
    }

    /**
     * @return array{status: int, headers: array<string, string>, body: string}
     */
    private function problem(
        int $status,
        string $type,
        string $title,
        string $detail,
        string $requestId,
    ): array {
        return [
            'status' => $status,
            'headers' => [
                'Content-Type' => 'application/problem+json; charset=utf-8',
                'X-Content-Type-Options' => 'nosniff',
            ],
            'body' => json_encode(
                [
                    'type' => $type,
                    'title' => $title,
                    'status' => $status,
                    'detail' => $detail,
                    'requestId' => $requestId,
                ],
                JSON_THROW_ON_ERROR | JSON_UNESCAPED_SLASHES,
            ),
        ];
    }

    /**
     * @return array{status: int, headers: array<string, string>, body: string}
     */
    private function internalProblem(string $requestId): array
    {
        return $this->problem(
            status: 500,
            type: self::PROBLEM_BASE_URI . '/internal-error',
            title: 'Internal Server Error',
            detail: 'An unexpected error occurred.',
            requestId: $requestId,
        );
    }
}
