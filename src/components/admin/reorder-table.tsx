"use client";

import {
  closestCenter, DndContext, KeyboardSensor, pointerWithin, PointerSensor,
  useDroppable, useSensor, useSensors, type DragEndEvent,
} from "@dnd-kit/core";
import { arrayMove, SortableContext, sortableKeyboardCoordinates, useSortable, verticalListSortingStrategy } from "@dnd-kit/sortable";
import { CSS } from "@dnd-kit/utilities";
import { useContext, useId, useOptimistic, useState, useTransition, type ReactNode } from "react";
import { toast } from "sonner";
import { reorderRow } from "@/lib/admin/actions";
import type { reorderCollections } from "@/lib/admin/schemas";
import styles from "@/app/admin/admin.module.css";
import { DialogContext } from "./dialog";

const pageSize = 8;
const previousPage = "previous-page";
const nextPage = "next-page";

type Collection = typeof reorderCollections[number];
type Column<Row> = { label: string; className?: string; content: (row: Row) => ReactNode };

function SortableRow({ id, name, disabled, children }: {
  id: string; name: string; disabled: boolean; children: ReactNode;
}) {
  const { attributes, listeners, isDragging, setActivatorNodeRef, setNodeRef, transform, transition } = useSortable({ id, disabled });
  return <tr role="row" ref={setNodeRef} data-dragging={isDragging}
    style={{ transform: CSS.Translate.toString(transform && { ...transform, x: 0 }), transition }}>
    <td role="cell" className={styles.handleCell}>
      <button type="button" ref={setActivatorNodeRef} {...attributes} {...listeners} className={styles.dragHandle}
        disabled={disabled} aria-label={`Reorder ${name}`} title={`Reorder ${name}`}>
        <svg viewBox="0 0 16 16" width="16" height="16" aria-hidden="true" fill="currentColor">
          <circle cx="5" cy="3" r="1.4" /><circle cx="11" cy="3" r="1.4" />
          <circle cx="5" cy="8" r="1.4" /><circle cx="11" cy="8" r="1.4" />
          <circle cx="5" cy="13" r="1.4" /><circle cx="11" cy="13" r="1.4" />
        </svg>
      </button>
    </td>
    {children}
  </tr>;
}

function PageButton({ id, label, disabled, onClick }: { id: string; label: string; disabled: boolean; onClick: () => void }) {
  const { isOver, setNodeRef } = useDroppable({ id, disabled });
  return <button type="button" className={styles.button} ref={setNodeRef} data-drop-target={isOver}
    disabled={disabled} onClick={onClick}>{label}</button>;
}

export function ReorderTable<Row extends { id: string }>({ collection, label, rows, name, columns, actions, empty }: {
  collection: Collection;
  label: string;
  rows: Row[];
  name: (row: Row) => string;
  columns: Column<Row>[];
  actions: (row: Row) => ReactNode;
  empty: string;
}) {
  const dialog = useContext(DialogContext);
  const id = useId();
  const [page, setPage] = useState(0);
  const [pending, startTransition] = useTransition();
  const [ordered, previewOrder] = useOptimistic(rows);
  const lastPage = Math.max(0, Math.ceil(ordered.length / pageSize) - 1);
  const currentPage = Math.min(page, lastPage);
  const start = currentPage * pageSize;
  const visible = ordered.slice(start, start + pageSize);
  function itemName(itemId: string | number) {
    const row = ordered.find(item => item.id === itemId);
    return row ? name(row) : "Row";
  }
  const sensors = useSensors(
    useSensor(PointerSensor, { activationConstraint: { distance: 6 } }),
    useSensor(KeyboardSensor, { coordinateGetter: sortableKeyboardCoordinates }),
  );

  function drop({ active, over }: DragEndEvent) {
    if (pending || !over || active.id === over.id) return;
    const from = ordered.findIndex(row => row.id === active.id);
    const to = over.id === previousPage ? start - 1
      : over.id === nextPage ? start + pageSize
      : ordered.findIndex(row => row.id === over.id);
    const anchor = ordered[to];
    if (from < 0 || !anchor || from === to) return;

    startTransition(async () => {
      previewOrder(arrayMove(ordered, from, to));
      const notification = { toasterId: dialog?.notificationId };
      try {
        const result = await reorderRow({ collection, id: ordered[from].id, anchor: anchor.id, after: to > from });
        if (result.ok) {
          setPage(Math.floor(to / pageSize));
          toast.success(result.message, notification);
        } else toast.error(result.message, notification);
      } catch {
        toast.error("Could not change the order. Try again.", notification);
      }
    });
  }

  if (!rows.length) return <p className={styles.empty}>{empty}</p>;

  return <div data-pending={pending}>
    <DndContext id={id} sensors={sensors} onDragEnd={drop}
      collisionDetection={args => args.pointerCoordinates ? pointerWithin(args) : closestCenter(args)}
      accessibility={{ screenReaderInstructions: {
        draggable: "Press space to pick up a row, use the arrow keys to move it, then press space to drop or Escape to cancel.",
      }, announcements: {
        onDragStart: ({ active }) => `${itemName(active.id)} picked up.`,
        onDragOver: ({ over }) => over ? `Drop target: ${over.id === nextPage ? "next page" : over.id === previousPage ? "previous page" : itemName(over.id)}.` : undefined,
        onDragEnd: ({ over }) => over ? "Row dropped." : "No drop target. Order unchanged.",
        onDragCancel: () => "Reorder canceled.",
      } }}>
      <div className={styles.tableWrap} role="region" aria-label={label} tabIndex={0}>
        {rows.length > 1 && <p className={styles.cardReorderHint}>Drag a handle to reorder.</p>}
        <table className={styles.table} role="table" data-collection={collection}>
          <thead role="rowgroup"><tr role="row">
            <th role="columnheader" scope="col" className={styles.handleCell} aria-label="Order" />
            {columns.map(column => <th key={column.label} role="columnheader" scope="col" className={column.className}>{column.label}</th>)}
            <th role="columnheader" scope="col" className={styles.tableActions}>Actions</th>
          </tr></thead>
          <tbody role="rowgroup">
            <SortableContext items={visible.map(row => row.id)} strategy={verticalListSortingStrategy}>
              {visible.map(row => <SortableRow key={row.id} id={row.id} name={name(row)} disabled={pending || rows.length < 2}>
                {columns.map((column, index) => index === 0
                  ? <th role="rowheader" scope="row" className={column.className} key={column.label}>{column.content(row)}</th>
                  : <td role="cell" className={`${styles.cardField} ${column.className ?? ""}`} key={column.label}>
                    <span className={styles.cardLabel} aria-hidden="true">{column.label}</span>
                    {column.content(row)}
                  </td>)}
                <td role="cell" className={styles.cardActions}><div className={styles.actions}>{actions(row)}</div></td>
              </SortableRow>)}
            </SortableContext>
          </tbody>
        </table>
      </div>
      <div className={styles.pagination} aria-label={`${label} pagination`}>
        <span aria-live="polite">{start + 1}–{start + visible.length} of {ordered.length}</span>
        {lastPage > 0 && <div className={styles.actions}>
          <PageButton id={previousPage} label="Previous" disabled={pending || currentPage === 0} onClick={() => setPage(currentPage - 1)} />
          <PageButton id={nextPage} label="Next" disabled={pending || currentPage === lastPage} onClick={() => setPage(currentPage + 1)} />
        </div>}
      </div>
    </DndContext>
  </div>;
}
