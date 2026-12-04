import React, { useState } from 'react';
import { ShieldCheck } from 'lucide-react';
import { LoggedInStaff } from '../../types';
import { ApiService } from '../../api';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';

interface PkiVerifyPanelProps {
  currentStaff: LoggedInStaff | null;
  className?: string;
}

export function PkiVerifyPanel({ currentStaff, className = 'mt-4' }: PkiVerifyPanelProps) {
  const [pkiPayload, setPkiPayload] = useState('');
  const [pkiSignature, setPkiSignature] = useState('');
  const [pkiPublicKey, setPkiPublicKey] = useState('');
  const [pkiVerifying, setPkiVerifying] = useState(false);
  const [pkiResult, setPkiResult] = useState<{ valid: boolean; message: string } | null>(null);

  const handleVerifyPki = async () => {
    if (!pkiPayload.trim() || !pkiSignature.trim() || !pkiPublicKey.trim()) return;
    setPkiVerifying(true);
    setPkiResult(null);
    try {
      const res = await ApiService.verifyCryptoSignature(currentStaff, {
        payloadText: pkiPayload.trim(),
        signatureBase64: pkiSignature.trim(),
        publicKeyBase64: pkiPublicKey.trim(),
      });
      setPkiResult({
        valid: Boolean(res.valid),
        message: res.message || (res.valid ? 'Chữ ký số Ed25519 hợp lệ' : 'Chữ ký không hợp lệ'),
      });
    } finally {
      setPkiVerifying(false);
    }
  };

  return (
    <div className={`${className} rounded-lg border bg-muted/20 p-4`}>
      <div className="mb-3 flex items-center gap-2 font-semibold text-xs uppercase text-muted-foreground">
        <ShieldCheck className="size-4 text-primary" />
        Đối soát &amp; Xác thực Chữ ký số PKI / Biên lai điện tử (Ed25519 HSM)
      </div>
      <div className="grid grid-cols-1 gap-3 md:grid-cols-3">
        <Input
          value={pkiPayload}
          onChange={(e) => setPkiPayload(e.target.value)}
          placeholder="Chuỗi dữ liệu gốc (canonical payload)"
          className="font-mono text-xs"
        />
        <Input
          value={pkiSignature}
          onChange={(e) => setPkiSignature(e.target.value)}
          placeholder="Chữ ký Ed25519 (Base64)"
          className="font-mono text-xs"
        />
        <div className="flex gap-2">
          <Input
            value={pkiPublicKey}
            onChange={(e) => setPkiPublicKey(e.target.value)}
            placeholder="Public Key (Base64)"
            className="flex-1 font-mono text-xs"
          />
          <Button
            type="button"
            size="sm"
            onClick={handleVerifyPki}
            disabled={pkiVerifying || !pkiPayload.trim() || !pkiSignature.trim() || !pkiPublicKey.trim()}
          >
            {pkiVerifying ? 'Đang kiểm...' : 'Xác thực PKI'}
          </Button>
        </div>
      </div>
      {pkiResult ? (
        <div
          className={
            pkiResult.valid
              ? 'mt-2 rounded border border-emerald-200 bg-emerald-50 px-3 py-2 text-xs font-medium text-emerald-700'
              : 'mt-2 rounded border border-red-200 bg-red-50 px-3 py-2 text-xs font-medium text-red-700'
          }
        >
          {pkiResult.valid ? 'HỢP LỆ' : 'KHÔNG HỢP LỆ'}: {pkiResult.message}
        </div>
      ) : null}
    </div>
  );
}
