'use client';

import type { ReactNode } from 'react';

export type SortDirection = 'asc' | 'desc';

export interface DataTableColumn<TItem> {
  readonly id: string;
  readonly header: string;
  readonly sortable?: boolean | undefined;
  readonly align?: 'left' | 'right' | 'center' | undefined;
  readonly render: (row: TItem) => ReactNode;
}

export interface DataTableProps<TItem> {
  readonly caption: string;
  readonly columns: readonly DataTableColumn<TItem>[];
  readonly rows: readonly TItem[];
  readonly getRowId: (row: TItem) => string;
  readonly isLoading?: boolean | undefined;
  readonly errorMessage?: string | null | undefined;
  readonly onRetry?: (() => void) | undefined;
  readonly emptyTitle?: string | undefined;
  readonly emptyDescription?: string | undefined;
  readonly emptyAction?: ReactNode | undefined;
  readonly sortBy?: string | undefined;
  readonly sortDirection?: SortDirection | undefined;
  readonly onSortChange?: ((columnId: string, nextDirection: SortDirection) => void) | undefined;
  readonly hasNextPage?: boolean | undefined;
  readonly isFetchingNextPage?: boolean | undefined;
  readonly onLoadMore?: (() => void) | undefined;
}

const ALIGN_CLASSES: Record<'left' | 'right' | 'center', string> = {
  left: 'text-left',
  right: 'text-right tabular-nums',
  center: 'text-center',
};

/**
 * Accessible, generic typed Data Table handling all 4 UI states explicitly:
 * loading skeleton, error + retry, empty + CTA, and sortable keyset-paginated data.
 */
export function DataTable<TItem>({
  caption,
  columns,
  rows,
  getRowId,
  isLoading = false,
  errorMessage = null,
  onRetry,
  emptyTitle = 'No records found',
  emptyDescription = 'Try adjusting your filters or create a new record.',
  emptyAction,
  sortBy,
  sortDirection = 'asc',
  onSortChange,
  hasNextPage = false,
  isFetchingNextPage = false,
  onLoadMore,
}: DataTableProps<TItem>): ReactNode {
  if (errorMessage !== null) {
    return (
      <div
        role="alert"
        className="flex flex-col items-center justify-center gap-3 rounded-lg border border-destructive/40 bg-destructive/5 px-6 py-10 text-center"
      >
        <p className="text-sm font-medium text-destructive">{errorMessage}</p>
        {onRetry !== undefined ? (
          <button
            type="button"
            onClick={onRetry}
            className="rounded-md border px-4 py-2 text-sm font-medium hover:bg-muted focus:outline-none focus:ring-2 focus:ring-ring"
          >
            Retry
          </button>
        ) : null}
      </div>
    );
  }

  if (isLoading) {
    return (
      <div
        aria-busy="true"
        aria-label={`Loading ${caption}`}
        className="overflow-hidden rounded-lg border"
      >
        <div className="divide-y">
          {Array.from({ length: 5 }, (_, rowIndex) => (
            <div key={rowIndex} className="flex gap-4 px-4 py-3.5">
              {columns.map((col) => (
                <div
                  key={col.id}
                  className="h-4 flex-1 animate-pulse rounded bg-muted motion-reduce:animate-none"
                />
              ))}
            </div>
          ))}
        </div>
      </div>
    );
  }

  if (rows.length === 0) {
    return (
      <div className="flex flex-col items-center justify-center gap-2 rounded-lg border border-dashed px-6 py-12 text-center">
        <p className="text-base font-medium">{emptyTitle}</p>
        <p className="max-w-md text-sm text-muted-foreground">{emptyDescription}</p>
        {emptyAction !== undefined ? <div className="mt-3">{emptyAction}</div> : null}
      </div>
    );
  }

  const handleSortClick = (columnId: string): void => {
    if (onSortChange === undefined) {
      return;
    }
    const nextDirection: SortDirection =
      sortBy === columnId && sortDirection === 'asc' ? 'desc' : 'asc';
    onSortChange(columnId, nextDirection);
  };

  return (
    <div className="space-y-3">
      <div className="overflow-x-auto rounded-lg border">
        <table className="w-full border-collapse text-sm">
          <caption className="sr-only">{caption}</caption>
          <thead className="border-b bg-muted/50">
            <tr>
              {columns.map((col) => {
                const isActive = sortBy === col.id;
                const ariaSort = col.sortable
                  ? isActive
                    ? sortDirection === 'asc'
                      ? 'ascending'
                      : 'descending'
                    : 'none'
                  : undefined;

                return (
                  <th
                    key={col.id}
                    scope="col"
                    aria-sort={ariaSort}
                    className={`px-4 py-3 font-medium text-muted-foreground ${ALIGN_CLASSES[col.align ?? 'left']}`}
                  >
                    {col.sortable && onSortChange !== undefined ? (
                      <button
                        type="button"
                        onClick={() => handleSortClick(col.id)}
                        className="inline-flex items-center gap-1 hover:text-foreground focus:outline-none focus:ring-2 focus:ring-ring"
                      >
                        <span>{col.header}</span>
                        <span aria-hidden="true" className="text-xs">
                          {isActive ? (sortDirection === 'asc' ? '↑' : '↓') : '↕'}
                        </span>
                      </button>
                    ) : (
                      col.header
                    )}
                  </th>
                );
              })}
            </tr>
          </thead>
          <tbody className="divide-y">
            {rows.map((row) => (
              <tr key={getRowId(row)} className="transition-colors hover:bg-muted/30">
                {columns.map((col) => (
                  <td key={col.id} className={`px-4 py-3 ${ALIGN_CLASSES[col.align ?? 'left']}`}>
                    {col.render(row)}
                  </td>
                ))}
              </tr>
            ))}
          </tbody>
        </table>
      </div>

      {hasNextPage && onLoadMore !== undefined ? (
        <div className="flex justify-center pt-1">
          <button
            type="button"
            onClick={onLoadMore}
            disabled={isFetchingNextPage}
            className="rounded-md border px-4 py-2 text-sm font-medium hover:bg-muted disabled:opacity-50 focus:outline-none focus:ring-2 focus:ring-ring"
          >
            {isFetchingNextPage ? 'Loading more…' : 'Load more'}
          </button>
        </div>
      ) : null}
    </div>
  );
}
