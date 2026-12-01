import { useEffect, useState } from 'react';
import { Button } from '@/components/ui/button';
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from '@/components/ui/dialog';
import { Field, Spinner } from '@/components/shared/form';

export type ConfirmPrompt = {
  label: string;
  placeholder?: string;
  /** Giá trị điền sẵn */
  defaultValue?: string;
};

type ConfirmDialogProps = {
  open: boolean;
  onOpenChange: (open: boolean) => void;
  onConfirm: (reason?: string) => void | Promise<void>;
  title: string;
  description?: string;
  confirmLabel?: string;
  cancelLabel?: string;
  /** true → nút xác nhận màu destructive */
  destructive?: boolean;
  /** Truyền để bắt buộc nhập lý do trước khi xác nhận */
  prompt?: ConfirmPrompt;
  children?: React.ReactNode;
};

/**
 * Hộp thoại xác nhận — thay cho window.confirm() / prompt() native.
 * Với `prompt`, nút xác nhận khóa cho tới khi nhập đủ lý do.
 */
export function ConfirmDialog({
  open,
  onOpenChange,
  onConfirm,
  title,
  description,
  confirmLabel = 'Xác nhận',
  cancelLabel = 'Hủy',
  destructive = false,
  prompt,
  children,
}: ConfirmDialogProps) {
  const [reason, setReason] = useState(prompt?.defaultValue ?? '');
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    if (open) setReason(prompt?.defaultValue ?? '');
  }, [open, prompt?.defaultValue]);

  const canConfirm = !prompt || reason.trim().length > 0;

  const handleConfirm = async () => {
    if (!canConfirm) return;
    setBusy(true);
    try {
      await onConfirm(prompt ? reason.trim() : undefined);
      onOpenChange(false);
    } finally {
      setBusy(false);
    }
  };

  return (
    <Dialog open={open} onOpenChange={onOpenChange}>
      <DialogContent className="sm:max-w-md">
        <DialogHeader>
          <DialogTitle>{title}</DialogTitle>
          {description ? <DialogDescription>{description}</DialogDescription> : null}
        </DialogHeader>
        {children}
        {prompt ? (
          <Field label={prompt.label}>
            <textarea
              className="flex min-h-20 w-full rounded-lg border border-input bg-transparent px-2.5 py-2 text-sm shadow-xs outline-none placeholder:text-muted-foreground focus-visible:border-ring focus-visible:ring-[3px] focus-visible:ring-ring/50"
              value={reason}
              placeholder={prompt.placeholder}
              onChange={(e) => setReason(e.target.value)}
            />
          </Field>
        ) : null}
        <DialogFooter>
          <Button variant="outline" onClick={() => onOpenChange(false)} disabled={busy}>
            {cancelLabel}
          </Button>
          <Button
            variant={destructive ? 'destructive' : 'default'}
            onClick={handleConfirm}
            disabled={!canConfirm || busy}
          >
            {busy ? <Spinner /> : null}
            {confirmLabel}
          </Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}
