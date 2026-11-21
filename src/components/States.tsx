import { type ReactNode } from 'react';
import { Loader2, AlertCircle, PackageOpen } from 'lucide-react';

export function Spinner({ label }: { label?: string }) {
  return (
    <div className="state-container">
      <Loader2 size={32} className="spin" />
      {label && <p>{label}</p>}
    </div>
  );
}

export function ErrorState({ message, onRetry }: { message: string; onRetry?: () => void }) {
  return (
    <div className="state-container">
      <AlertCircle size={36} />
      <p>{message}</p>
      {onRetry && <button className="button button-wine" onClick={onRetry}>Reintentar</button>}
    </div>
  );
}

export function EmptyState({ title, message, action }: { title: string; message: string; action?: ReactNode }) {
  return (
    <div className="state-container">
      <PackageOpen size={42} />
      <h3>{title}</h3>
      <p>{message}</p>
      {action}
    </div>
  );
}
