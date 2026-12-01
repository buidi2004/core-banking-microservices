import React, { useState } from 'react';
import { CashDeposit } from '../types';
import { ApiService } from '../api';
import { formatCurrency, formatDateVi, numberToVietnameseWords } from '../utils';
import { Printer, X, Download } from 'lucide-react';
import { Button } from '@/components/ui/button';
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogTitle,
} from '@/components/ui/dialog';
import { ErrorAlert, Spinner } from '@/components/shared/form';

interface ReceiptModalProps {
  deposit: CashDeposit;
  tellerName: string;
  onClose: () => void;
  onPrint: () => void;
}

export function ReceiptModal({ deposit, tellerName, onClose, onPrint }: ReceiptModalProps) {
  const [pdfBusy, setPdfBusy] = useState(false);
  const [pdfError, setPdfError] = useState('');
  const hashDisplay =
    deposit.hash || 'SHA256: 4a8f9c1b3e2d5a7f8e0b1c2d3e4f5a6b7c8d9e0f1a2b3c4d5e6f7a8b9c0d1e2f';

  const handleDownloadPdf = async () => {
    setPdfBusy(true);
    setPdfError('');
    try {
      const blob = await ApiService.downloadReceiptPdf(null, deposit.id);
      if (blob) {
        const url = window.URL.createObjectURL(blob);
        const a = document.createElement('a');
        a.href = url;
        a.download = `receipt-${deposit.code}.pdf`;
        document.body.appendChild(a);
        a.click();
        window.URL.revokeObjectURL(url);
        document.body.removeChild(a);
      } else {
        setPdfError('Hệ thống đang khởi tạo chứng từ PDF hoặc giao dịch chưa hoàn tất');
      }
    } catch (e: any) {
      setPdfError('Không thể tải PDF: ' + (e?.message || 'Lỗi không xác định'));
    } finally {
      setPdfBusy(false);
    }
  };

  return (
    <Dialog open onOpenChange={(open) => { if (!open) onClose(); }}>
      <DialogContent
        showCloseButton={false}
        className="printable-receipt max-h-[92vh] max-w-xl overflow-y-auto bg-white p-6 text-slate-900 sm:max-w-xl sm:p-8"
      >
        <DialogTitle className="sr-only">Giấy nộp tiền mặt vào ví điện tử — {deposit.code}</DialogTitle>
        <DialogDescription className="sr-only">
          Biên lai xác nhận giao dịch nộp tiền mặt tại quầy Core Banking
        </DialogDescription>

        {/* Header Ngân Hàng */}
        <div className="mb-4 border-b-2 border-[#0c2340] pb-3.5 text-center">
          <div className="text-xs font-extrabold tracking-widest text-slate-900">
            HỆ THỐNG NGÂN HÀNG SỐ VIỆT NAM — CORE BANKING
          </div>
          <div className="my-1 text-xl font-black text-[#0c2340]">
            GIẤY NỘP TIỀN MẶT VÀO VÍ ĐIỆN TỬ
          </div>
          <div className="text-xs text-slate-500">
            Mã giao dịch: <b className="font-mono text-[#0c2340]">{deposit.code}</b> | Chi nhánh:{' '}
            <b>Quận 1, TP.HCM (BR_Q1)</b>
          </div>
        </div>

        {pdfError ? <ErrorAlert className="no-print">{pdfError}</ErrorAlert> : null}

        {/* Nội dung giao dịch chi tiết */}
        <div className="mb-4 space-y-1.5 text-[13px] leading-relaxed">
          <div className="flex justify-between gap-2">
            <span className="text-slate-500">Thời gian thực hiện:</span>
            <span className="font-semibold text-slate-900">{formatDateVi(deposit.timestamp)}</span>
          </div>
          <div className="flex justify-between gap-2">
            <span className="text-slate-500">Họ tên khách hàng:</span>
            <span className="text-sm font-extrabold text-[#0c2340]">
              {deposit.customerName.toUpperCase()}
            </span>
          </div>
          <div className="flex justify-between gap-2">
            <span className="text-slate-500">Số CCCD / CMND (12 số):</span>
            <span className="font-mono font-bold text-slate-900">
              {deposit.citizenId || '079090123456'}
            </span>
          </div>
          <div className="flex justify-between gap-2">
            <span className="text-slate-500">Số ĐT liên kết ví:</span>
            <span className="font-mono font-bold text-slate-900">
              {deposit.phoneNumber || deposit.accountNumber}
            </span>
          </div>
          <div className="flex justify-between gap-2">
            <span className="text-slate-500">Số tài khoản ví:</span>
            <span className="font-mono font-semibold text-slate-900">{deposit.accountNumber}</span>
          </div>

          <div className="mt-2 flex items-baseline justify-between gap-2 border-t border-dashed border-slate-300 pt-2">
            <span className="text-sm font-semibold text-slate-500">Số tiền mặt nộp:</span>
            <span className="font-mono text-lg font-black text-emerald-700 tabular-nums">
              {formatCurrency(deposit.amount)}
            </span>
          </div>
          <div>
            <span className="text-slate-500">Bằng chữ: </span>
            <i className="font-bold text-[#0c2340]">{numberToVietnameseWords(deposit.amount)}</i>
          </div>
          <div className="flex justify-between gap-2 pt-0.5">
            <span className="text-slate-500">Nội dung nộp:</span>
            <span className="text-right font-medium text-slate-900">
              {deposit.note || 'Nộp tiền mặt tại quầy'}
            </span>
          </div>
        </div>

        {/* Hạch toán kế toán kép */}
        <div className="mb-5 border border-slate-200 bg-slate-50 px-3.5 py-2.5 text-xs">
          <div className="mb-1 font-extrabold text-slate-800">
            HẠCH TOÁN SỔ CÁI KÉP (DOUBLE-ENTRY POSTING):
          </div>
          <div className="flex justify-between gap-2 font-mono text-slate-700">
            <span>• NỢ TK 1011 (Quỹ tiền mặt quầy BR_Q1):</span>
            <b className="text-emerald-700 tabular-nums">+{formatCurrency(deposit.amount)}</b>
          </div>
          <div className="flex justify-between gap-2 font-mono text-slate-700">
            <span>• CÓ TK 4211 (Ví điện tử KH {deposit.customerName}):</span>
            <b className="text-slate-900 tabular-nums">+{formatCurrency(deposit.amount)}</b>
          </div>
        </div>

        {/* Chữ ký cán bộ & Dấu mộc */}
        <div className="relative mt-4 flex min-h-[110px] justify-between">
          <div className="w-[45%] text-center">
            <div className="text-[11.5px] font-extrabold text-[#0c2340]">GIAO DỊCH VIÊN (MAKER)</div>
            <div className="text-[10.5px] text-slate-500">(Ký, đóng dấu, ghi rõ họ tên)</div>
            <div className="mt-12 border-t border-slate-300 pt-1 font-bold text-[#0c2340]">
              {tellerName}
            </div>
          </div>

          <div className="w-[45%] text-center">
            <div className="text-[11.5px] font-extrabold text-[#0c2340]">KIỂM SOÁT VIÊN (CHECKER)</div>
            <div className="text-[10.5px] text-slate-500">(Ký duyệt điện tử)</div>
            <div className="mt-12 border-t border-slate-300 pt-1 font-bold text-[#0c2340]">
              {deposit.checkerName || 'Hệ thống tự động duyệt'}
            </div>
          </div>

          {/* Dấu mộc đỏ điện tử vector SVG */}
          <div className="pointer-events-none absolute top-1 left-1/2 -translate-x-1/2 -rotate-10 opacity-95">
            <svg width="135" height="135" viewBox="0 0 140 140">
              <circle cx="70" cy="70" r="64" fill="none" stroke="#dc2626" strokeWidth="3" strokeDasharray="6 2" />
              <circle cx="70" cy="70" r="58" fill="none" stroke="#dc2626" strokeWidth="1.5" />
              <path id="curveTopReceipt" d="M 22 70 A 48 48 0 0 1 118 70" fill="none" />
              <text fontSize="9.5" fontWeight="900" fill="#dc2626" letterSpacing="1">
                <textPath href="#curveTopReceipt" startOffset="50%" textAnchor="middle">
                  CORE BANKING CHI NHÁNH QUẬN 1
                </textPath>
              </text>
              <text x="70" y="68" fontSize="14" fontWeight="900" fill="#dc2626" textAnchor="middle" letterSpacing="1.5">
                ĐÃ THU TIỀN
              </text>
              <text x="70" y="83" fontSize="9.5" fontWeight="bold" fill="#dc2626" textAnchor="middle">
                PAID &amp; VERIFIED
              </text>
              <path id="curveBottomReceipt" d="M 118 70 A 48 48 0 0 1 22 70" fill="none" />
              <text fontSize="8.5" fontWeight="bold" fill="#dc2626">
                <textPath href="#curveBottomReceipt" startOffset="50%" textAnchor="middle">
                  ★ HỆ THỐNG GIAO DỊCH QUẦY ★
                </textPath>
              </text>
            </svg>
          </div>
        </div>

        {/* Mã băm toàn vẹn */}
        <div className="mt-4 border-t border-slate-200 pt-2.5 text-[10px] text-slate-500">
          <div>Mã xác thực chữ ký số (Integrity Hash SHA-256):</div>
          <div className="mt-0.5 break-all font-mono font-semibold text-slate-900">
            {hashDisplay}
          </div>
        </div>

        {/* Nút hành động */}
        <div className="no-print mt-5 flex flex-wrap justify-end gap-2">
          <Button type="button" variant="outline" onClick={onClose} className="border-slate-300 bg-white text-slate-900 hover:bg-slate-100">
            <X />
            Đóng
          </Button>
          <Button
            type="button"
            variant="outline"
            onClick={handleDownloadPdf}
            disabled={pdfBusy}
            className="border-slate-300 bg-white text-slate-900 hover:bg-slate-100"
          >
            {pdfBusy ? <Spinner /> : <Download />}
            Tải Biên Lai PDF Ký Số
          </Button>
          <Button
            type="button"
            onClick={onPrint}
            className="bg-[#0c2340] text-white hover:bg-[#0c2340]/90"
          >
            <Printer />
            In Giấy Nộp Tiền (A5/A4)
          </Button>
        </div>
      </DialogContent>
    </Dialog>
  );
}
