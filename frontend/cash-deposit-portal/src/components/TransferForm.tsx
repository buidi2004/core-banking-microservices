import React, { useState, useMemo, useEffect } from 'react';
import { Phone, IdCard, Wallet, Search, ShieldCheck, AlertCircle, Banknote, Zap, ShieldAlert, ArrowRight, Lock, Loader2 } from 'lucide-react';
import { formatCurrency, numberToVietnameseWords } from '../utils';
import { CustomerAccount, SearchMethod, LoggedInStaff } from '../types';
import { AUTO_APPROVE_LIMIT } from '../data';
import { ApiService } from '../api';

interface TransferFormProps {
  onTransfer: (data: {
    senderPhone: string;
    receiverPhone: string;
    amount: number;
    note: string;
  }) => void | Promise<void>;
  accounts: CustomerAccount[];
  currentStaff?: LoggedInStaff | null;
}

const MIN_TRANSFER_AMOUNT = 100_000;

export function TransferForm({ onTransfer, accounts, currentStaff }: TransferFormProps) {
  const [senderPhone, setSenderPhone] = useState(accounts[0]?.phoneNumber || '0909876543');
  const [searchMethod, setSearchMethod] = useState<SearchMethod>('PHONE');
  const [query, setQuery] = useState('0901234567');
  const [amount, setAmount] = useState<number>(10_000_000);
  const [note, setNote] = useState('Chuyển tiền ví điện tử');
  const [backendCustomer, setBackendCustomer] = useState<CustomerAccount | null>(null);
  const [isSearchingBackend, setIsSearchingBackend] = useState(false);
  const [validationError, setValidationError] = useState('');
  const [isSubmitting, setIsSubmitting] = useState(false);

  // Tra cứu khách hàng nhận qua Backend theo SĐT / Số CCCD / Mã ví
  useEffect(() => {
    let active = true;
    const cleanQ = query.trim();
    const minLen = searchMethod === 'ACCOUNT_NUMBER' ? 4 : 9;
    if (!cleanQ || cleanQ.length < minLen) {
      setBackendCustomer(null);
      setIsSearchingBackend(false);
      return;
    }

    const localMatch = accounts.find(a => {
      if (searchMethod === 'PHONE') return a.phoneNumber.toLowerCase() === cleanQ.toLowerCase();
      if (searchMethod === 'CITIZEN_ID') return (a.citizenId || '').toLowerCase() === cleanQ.toLowerCase();
      return a.accountNumber.toLowerCase() === cleanQ.toLowerCase();
    });
    if (localMatch && localMatch.citizenId) {
      setBackendCustomer(null);
      setIsSearchingBackend(false);
      return;
    }

    setIsSearchingBackend(true);
    const timer = setTimeout(async () => {
      const res = await ApiService.lookupRecipientInfo(currentStaff, cleanQ, searchMethod);
      if (active && res && res.fullName) {
        setBackendCustomer({
          userId: res.ownerId,
          customerName: res.fullName,
          phoneNumber: res.phoneNumber || '',
          citizenId: res.citizenId || (searchMethod === 'CITIZEN_ID' ? cleanQ : 'Chưa cập nhật CCCD'),
          accountNumber: res.accountNumber || res.walletId || cleanQ,
          balance: res.balance ?? 0,
          status: res.status === 'ACTIVE' ? 'ACTIVE' : 'BLOCKED',
          kycTier: (res.kycTier as any) || 'VERIFIED_BIOMETRIC',
          branchName: 'Chi nhánh Trực tuyến (Core Banking)',
        });
      } else if (active) {
        setBackendCustomer(null);
      }
      if (active) setIsSearchingBackend(false);
    }, 250);

    return () => {
      active = false;
      clearTimeout(timer);
    };
  }, [query, searchMethod, accounts, currentStaff]);

  // Tìm khách hàng nhận theo phương thức tra cứu
  const matchedCustomer = useMemo<CustomerAccount | undefined>(() => {
    const q = query.trim().toLowerCase();
    if (!q) return undefined;
    const local = accounts.find(a => {
      if (searchMethod === 'PHONE') return a.phoneNumber.toLowerCase().includes(q);
      if (searchMethod === 'CITIZEN_ID') return (a.citizenId || '').toLowerCase().includes(q);
      return a.accountNumber.toLowerCase().includes(q);
    });
    return backendCustomer || local || undefined;
  }, [query, searchMethod, accounts, backendCustomer]);

  const isAutoApprove = amount <= AUTO_APPROVE_LIMIT;
  const isBlocked = matchedCustomer?.status === 'BLOCKED';
  const isValidAmount = amount > 0;

  const quickAmounts = [
    1_000_000, 2_000_000, 5_000_000, 10_000_000,
    20_000_000, 50_000_000, 100_000_000, 200_000_000
  ];

  // Ví nguồn đang chọn (để kiểm tra số dư trước khi gửi lệnh)
  const senderAccount = accounts.find(a => a.phoneNumber === senderPhone);

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setValidationError('');
    if (!matchedCustomer) {
      setValidationError('Không tìm thấy thông tin khách hàng nhận trên hệ thống. Vui lòng tra cứu lại.');
      return;
    }
    if (isBlocked) {
      setValidationError('LỖI NGHIỆP VỤ: Ví của khách hàng nhận đang ở trạng thái BỊ KHÓA (BLOCKED). Không thể thực hiện giao dịch.');
      return;
    }
    if (!Number.isFinite(amount) || amount <= 0) {
      setValidationError('Số tiền chuyển phải lớn hơn 0 VND.');
      return;
    }
    if (amount < MIN_TRANSFER_AMOUNT) {
      setValidationError(`Số tiền chuyển tối thiểu là ${formatCurrency(MIN_TRANSFER_AMOUNT)} VND.`);
      return;
    }
    if (senderAccount && amount > senderAccount.balance) {
      setValidationError(
        `Số dư ví nguồn không đủ: hiện có ${formatCurrency(senderAccount.balance)}, không thể chuyển ${formatCurrency(amount)}.`
      );
      return;
    }
    if (senderPhone.trim() === matchedCustomer.phoneNumber) {
      setValidationError('LỖI NGHIỆP VỤ: Số điện thoại người gửi và người nhận không được trùng nhau.');
      return;
    }

    setIsSubmitting(true);
    try {
      await onTransfer({
        senderPhone: senderPhone.trim(),
        receiverPhone: matchedCustomer.phoneNumber,
        amount,
        note,
      });
    } finally {
      setIsSubmitting(false);
    }
  };

  return (
    <div className="card">
      <div className="card-header">
        <div className="card-title-text" style={{ fontSize: '15px', fontWeight: 800, color: 'var(--text-main)' }}>
          <ArrowRight size={19} color="var(--primary-blue)" />
          <span>CHUYỂN TIỀN VÍ ĐIỆN TỬ (P2P)</span>
        </div>
        <span className="status-badge badge-verified">
          <ShieldCheck size={13} />
          <span>Quầy Giao Dịch: BR_Q1</span>
        </span>
      </div>

      <form onSubmit={handleSubmit} noValidate style={{ maxWidth: '600px' }}>
        {/* Lỗi xác thực đầu vào (tiếng Việt, thay cho tooltip mặc định của trình duyệt) */}
        {validationError && (
          <div className="form-error" role="alert">
            <AlertCircle size={16} />
            <span>{validationError}</span>
          </div>
        )}

        {/* Nguồn tiền chuyển (Người gửi) */}
        <div className="form-group" style={{ marginBottom: '16px' }}>
          <label className="form-label">Chọn Ví nguồn (Người gửi / Trích nợ):</label>
          <select
            className="form-input"
            value={senderPhone}
            onChange={e => setSenderPhone(e.target.value)}
            style={{ fontWeight: 600 }}
          >
            {accounts.map(acc => (
              <option key={acc.accountNumber} value={acc.phoneNumber}>
                {acc.customerName} ({acc.phoneNumber}) - Số dư: {formatCurrency(acc.balance)}
              </option>
            ))}
          </select>
        </div>

        {/* Tab Phương thức tra cứu */}
        <label className="form-label">Chọn phương thức tra cứu khách hàng nhận:</label>
        <div className="search-tabs">
          <button
            type="button"
            className={`search-tab-btn ${searchMethod === 'PHONE' ? 'active' : ''}`}
            onClick={() => { setSearchMethod('PHONE'); setQuery('0901234567'); }}
          >
            <Phone size={14} />
            <span>Số Điện Thoại</span>
          </button>
          <button
            type="button"
            className={`search-tab-btn ${searchMethod === 'CITIZEN_ID' ? 'active' : ''}`}
            onClick={() => { setSearchMethod('CITIZEN_ID'); setQuery(''); setBackendCustomer(null); }}
          >
            <IdCard size={14} />
            <span>Số Căn Cước (CCCD)</span>
          </button>
          <button
            type="button"
            className={`search-tab-btn ${searchMethod === 'ACCOUNT_NUMBER' ? 'active' : ''}`}
            onClick={() => { setSearchMethod('ACCOUNT_NUMBER'); setQuery(''); setBackendCustomer(null); }}
          >
            <Wallet size={14} />
            <span>Số Tài Khoản Ví</span>
          </button>
        </div>

        {/* Ô tìm kiếm thông minh */}
        <div className="form-group">
          <label className="form-label">
            {searchMethod === 'PHONE' && 'Nhập Số điện thoại liên kết ví (10 chữ số):'}
            {searchMethod === 'CITIZEN_ID' && 'Nhập Số Căn cước công dân gắn chip (12 chữ số):'}
            {searchMethod === 'ACCOUNT_NUMBER' && 'Nhập Số tài khoản ví khách hàng:'}
          </label>
          <div className="input-with-icon">
            <span className="input-icon">
              <Search size={16} />
            </span>
            <input
              type="text"
              className="form-input mono"
              value={query}
              onChange={e => setQuery(e.target.value)}
              placeholder={
                searchMethod === 'PHONE' ? 'Ví dụ: 0901234567...' :
                searchMethod === 'CITIZEN_ID' ? 'Ví dụ: 079090123456...' : 'Ví dụ: W-ALICE-1001...'
              }
            />
          </div>
        </div>

        {/* Thẻ Khách Hàng (Customer KYC Card) */}
        {matchedCustomer ? (
          <div className="customer-kyc-card">
            <div className="customer-kyc-header">
              <div className="customer-avatar-info">
                <div className="customer-avatar">
                  {matchedCustomer.customerName.charAt(0)}
                </div>
                <div>
                  <div style={{ fontWeight: 800, fontSize: '15px', color: 'var(--text-main)' }}>
                    {matchedCustomer.customerName.toUpperCase()}
                  </div>
                  <div style={{ fontSize: '12px', color: 'var(--text-muted)' }}>
                    {matchedCustomer.branchName}
                  </div>
                </div>
              </div>
              <div>
                {matchedCustomer.status === 'ACTIVE' ? (
                  <span className="status-badge badge-completed">
                    <ShieldCheck size={12} />
                    <span>ĐANG HOẠT ĐỘNG</span>
                  </span>
                ) : (
                  <span className="status-badge badge-blocked">
                    <Lock size={12} />
                    <span>TÀI KHOẢN BỊ KHÓA</span>
                  </span>
                )}
              </div>
            </div>

            <div className="customer-grid">
              <div className="customer-grid-item">
                <span>Số điện thoại: </span>
                <span className="mono">{matchedCustomer.phoneNumber}</span>
              </div>
              <div className="customer-grid-item">
                <span>Số CCCD (12 số): </span>
                <span className="mono">{matchedCustomer.citizenId}</span>
              </div>
              <div className="customer-grid-item">
                <span>Số tài khoản ví: </span>
                <span className="mono">{matchedCustomer.accountNumber}</span>
              </div>
              <div className="customer-grid-item">
                <span>Số dư khả dụng: </span>
                <span className="mono" style={{ color: 'var(--text-secondary)', fontWeight: 800 }}>
                  {formatCurrency(matchedCustomer.balance)}
                </span>
              </div>
            </div>

            <div style={{ fontSize: '11.5px', display: 'flex', alignItems: 'center', gap: '6px', color: 'var(--tone-positive)', fontWeight: 600 }}>
              <ShieldCheck size={14} />
              <span>Định danh điện tử: ĐÃ ĐỐI SOÁT SINH TRẮC HỌC QUA C06 BỘ CÔNG AN</span>
            </div>
          </div>
        ) : isSearchingBackend ? (
          <div style={{
            background: '#f1f5f9',
            border: '1px solid #cbd5e1',
            color: 'var(--text-main)',
            padding: '12px 14px',
            fontSize: '13px',
            marginBottom: '16px',
            display: 'flex',
            alignItems: 'center',
            gap: '8px'
          }}>
            <Loader2 size={16} className="spin" />
            <span>Đang tra cứu thông tin người nhận trên Core Banking...</span>
          </div>
        ) : !query.trim() ? (
          <div style={{
            background: '#f8fafc',
            border: '1px solid #e2e8f0',
            color: '#475569',
            padding: '12px 14px',
            fontSize: '13px',
            marginBottom: '16px',
            display: 'flex',
            alignItems: 'center',
            gap: '8px'
          }}>
            <Search size={16} />
            <span>Nhập {searchMethod === 'PHONE' ? 'số điện thoại' : searchMethod === 'CITIZEN_ID' ? 'số CCCD/CMND (9–12 số)' : 'mã tài khoản ví'} người nhận để tra cứu.</span>
          </div>
        ) : (
          <div style={{
            background: '#f1f5f9',
            border: '1px solid #cbd5e1',
            color: 'var(--tone-negative)',
            padding: '12px 14px',
            fontSize: '13px',
            marginBottom: '16px',
            display: 'flex',
            alignItems: 'center',
            gap: '8px'
          }}>
            <AlertCircle size={16} />
            <span>Không tìm thấy khách hàng khớp với thông tin tra cứu trên hệ thống Core Banking.</span>
          </div>
        )}

        {/* Số tiền chuyển */}
        <div className="form-group">
          <label className="form-label">Số tiền chuyển (VND):</label>
          <div className="input-with-icon">
            <span className="input-icon">
              <Banknote size={18} />
            </span>
            <input
              type="number"
              className="form-input mono"
              style={{ fontSize: '17px', fontWeight: 800, color: 'var(--text-main)' }}
              value={amount}
              onChange={e => setAmount(Number(e.target.value))}
              step={100_000}
              aria-label="Số tiền chuyển (VND)"
            />
          </div>

          {/* Đọc tiền thành chữ */}
          <div className="amount-words-box">
            <b>Bằng chữ:</b> {numberToVietnameseWords(amount)}
          </div>

          {/* Mệnh giá nhanh - Bo Viên Thuốc */}
          <div style={{ marginTop: '10px' }}>
            <span style={{ fontSize: '11px', fontWeight: 700, color: 'var(--text-muted)' }}>MỆNH GIÁ NHANH:</span>
            <div className="quick-amounts">
              {quickAmounts.map(val => (
                <button
                  key={val}
                  type="button"
                  className={`amount-btn ${amount === val ? 'active' : ''}`}
                  onClick={() => setAmount(val)}
                >
                  {val >= 1_000_000 ? `${val / 1_000_000}M` : `${val / 1_000}K`}
                </button>
              ))}
            </div>
          </div>
        </div>

        {/* Nội dung giao dịch */}
        <div className="form-group">
          <label className="form-label">Nội dung / Diễn giải chuyển:</label>
          <input
            type="text"
            className="form-input"
            style={{ paddingLeft: '14px' }}
            value={note}
            onChange={e => setNote(e.target.value)}
          />
        </div>

        {/* Cảnh báo phân luồng duyệt */}
        <div className={`rule-callout ${isAutoApprove ? 'auto' : 'maker-checker'}`}>
          {isAutoApprove ? <Zap size={20} color="var(--success-green)" /> : <ShieldAlert size={20} color="var(--warning-amber)" />}
          <div>
            {isAutoApprove ? (
              <div>
                <b>HẠN MỨC ≤ 50,000,000 VND: TỰ ĐỘNG DUYỆT TỨC THÌ</b>
                <div style={{ fontSize: '11.5px', opacity: 0.9 }}>
                  Hệ thống kiểm toán tự động cộng tiền ví khách hàng và xuất biên lai ngay lập tức.
                </div>
              </div>
            ) : (
              <div>
                <b>LƯƠN HẠN VƯỢT 50.000.000 VND: YÊU CẦU KIỂM SOÁT VIÊN DUYỆT</b>
                <div style={{ fontSize: '11.5px', opacity: 0.9 }}>
                  Giao dịch sẽ được chuyển sang hàng đợi của Kiểm soát viên (Manager) theo quy chuẩn Maker-Checker.
                </div>
              </div>
            )}
          </div>
        </div>

        {/* Submit Button - Bo Viên Thuốc */}
        <div style={{ marginTop: '20px' }}>
          <button
            type="submit"
            className="btn btn-primary"
            style={{ width: '100%', padding: '13px', fontSize: '14.5px', gap: '8px' }}
            disabled={!matchedCustomer || isBlocked || isSubmitting}
          >
            {isSubmitting ? (
              <>
                <Loader2 size={16} className="spin" />
                <span>ĐANG XỬ LÝ GIAO DỊCH...</span>
              </>
            ) : isBlocked ? (
              <>
                <Lock size={16} />
                <span>TÀI KHOẢN ĐANG BỊ KHÓA — KHÔNG THỂ CHUYỂN TIỀN</span>
              </>
            ) : isAutoApprove ? (
              <>
                <Zap size={16} />
                <span>XÁC NHẬN CHUYỂN TIỀN &amp; IN BIÊN LAI NGAY</span>
                <ArrowRight size={16} />
              </>
            ) : (
              <>
                <ShieldAlert size={16} />
                <span>GỬI LỆNH SANG KIỂM SOÁT VIÊN PHÊ DUYỆT</span>
                <ArrowRight size={16} />
              </>
            )}
          </button>
        </div>
      </form>
    </div>
  );
}