import React, { useState, useEffect, useCallback } from 'react';
import { LoggedInStaff, AdminAccount, CustomerDetail } from '../types';
import { ApiService } from '../api';
import { formatCurrency } from '../utils';
import { Eye, EyeOff, RefreshCw, X, Mail, Phone, MapPin, CreditCard, Wallet, Clock, Banknote, ShieldCheck, AlertCircle, CheckCircle2 } from 'lucide-react';

interface CustomerDetailModalProps {
  customer: AdminAccount;
  staff: LoggedInStaff;
  isOpen: boolean;
  onClose: () => void;
}

export function CustomerDetailModal({ customer, staff, isOpen, onClose }: CustomerDetailModalProps) {
  const [detail, setDetail] = useState<CustomerDetail | null>(null);
  const [loading, setLoading] = useState<boolean>(false);
  const [error, setError] = useState<string | null>(null);
  const [masked, setMasked] = useState<boolean>(true);

  const fetchDetail = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const res = await ApiService.fetchCustomerDetail(staff, customer.userId);
      if (res.success && res.data) {
        setDetail(res.data);
      } else {
        setError(res.message || 'Không lấy được chi tiết khách hàng');
      }
    } catch (e: any) {
      setError(e.message || 'Lỗi kết nối khi lấy chi tiết khách hàng');
    } finally {
      setLoading(false);
    }
  }, [staff, customer.userId]);

  useEffect(() => {
    if (isOpen) {
      fetchDetail();
    }
  }, [isOpen, fetchDetail]);

  if (!isOpen) return null;

  const isManager = staff.role === 'MANAGER';
  const d = detail;

  return (
    <div
      style={{
        position: 'fixed',
        top: 0,
        left: 0,
        right: 0,
        bottom: 0,
        background: 'rgba(0, 0, 0, 0.5)',
        display: 'flex',
        alignItems: 'center',
        justifyContent: 'center',
        zIndex: 9999,
        padding: '20px',
        backdropFilter: 'blur(4px)',
      }}
      onClick={(e) => {
        if (e.target === e.currentTarget) onClose();
      }}
    >
      <div
        style={{
          background: '#fff',
          borderRadius: '16px',
          maxWidth: '700px',
          width: '100%',
          maxHeight: '90vh',
          overflow: 'auto',
          boxShadow: '0 25px 50px -12px rgba(0, 0, 0, 0.25)',
          border: '1px solid var(--border-color)',
          animation: 'modalFadeIn 0.25s ease-out',
        }}
      >
        {/* Modal Header */}
        <div style={{
          display: 'flex',
          justifyContent: 'space-between',
          alignItems: 'center',
          padding: '20px 24px',
          borderBottom: '1px solid var(--border-color)',
        }}>
          <div>
            <h2 style={{ margin: 0, fontSize: '18px', fontWeight: 800, color: 'var(--text-main)' }}>
              <ShieldCheck size={20} style={{ marginRight: '8px', color: 'var(--text-secondary)' }} />
              Chi Tiết Khách Hàng
            </h2>
            <p style={{ margin: '4px 0 0 0', fontSize: '13px', color: 'var(--text-muted)' }}>
              {d?.fullName || customer.customerName} • {isManager ? '• Quyền xem: Toàn bộ thông tin' : '• Quyền xem: Giới hạn theo vai trò Teller'}
            </p>
          </div>
          <button
            type="button"
            onClick={onClose}
            style={{ background: 'none', border: 'none', cursor: 'pointer', fontSize: '24px', color: 'var(--text-muted)', lineHeight: 1 }}
          >
            <X size={22} />
          </button>
        </div>

        {/* Modal Body */}
        <div style={{ padding: '24px' }}>
          {loading ? (
            <div style={{ display: 'flex', flexDirection: 'column', alignItems: 'center', gap: '12px', padding: '40px 0', color: 'var(--text-muted)' }}>
              <RefreshCw size={24} style={{ animation: 'spin 1s linear infinite' }} />
              <span>Đang tải chi tiết khách hàng...</span>
            </div>
          ) : error ? (
            <div style={{
              padding: '20px',
              borderRadius: '10px',
              background: '#f1f5f9',
              border: '1px solid #cbd5e1',
              color: 'var(--tone-negative)',
              fontSize: '13px',
              display: 'flex',
              alignItems: 'center',
              gap: '8px',
            }}>
              <AlertCircle size={18} />
              <span>{error}</span>
            </div>
          ) : d ? (
            <>
              {/* Thông tin cá nhân */}
              <div style={{ marginBottom: '24px' }}>
                <h3 style={{ fontSize: '14px', fontWeight: 700, textTransform: 'uppercase', letterSpacing: '0.05em', color: 'var(--text-main)', marginBottom: '16px', display: 'flex', alignItems: 'center', gap: '8px' }}>
                  <CreditCard size={16} /> Thông Tin Cá Nhân
                </h3>
                <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '16px' }}>
                  <div style={{ display: 'flex', flexDirection: 'column', gap: '6px' }}>
                    <span style={{ fontSize: '11px', fontWeight: 600, color: 'var(--text-muted)' }}>Họ và Tên</span>
                    <span style={{ fontSize: '15px', fontWeight: 700, color: 'var(--text-main)' }}>{d.fullName}</span>
                  </div>
                  <div style={{ display: 'flex', flexDirection: 'column', gap: '6px' }}>
                    <span style={{ fontSize: '11px', fontWeight: 600, color: 'var(--text-muted)' }}>Số Điện Thoại</span>
                    <span style={{ fontSize: '15px', fontWeight: 700, color: 'var(--text-secondary)', display: 'flex', alignItems: 'center', gap: '6px' }}>
                      <Phone size={14} strokeWidth={2} />
                      {d.phoneNumber}
                    </span>
                  </div>
                  <div style={{ display: 'flex', flexDirection: 'column', gap: '6px' }}>
                    <span style={{ fontSize: '11px', fontWeight: 600, color: 'var(--text-muted)' }}>Email</span>
                    <span style={{ fontSize: '14px', color: 'var(--text-main)', display: 'flex', alignItems: 'center', gap: '6px' }}>
                      <Mail size={14} strokeWidth={2} />
                      {d.email ? (isManager ? d.email : '< không được phép xem >') : (isManager ? 'Chưa cập nhật' : '< không được phép xem >')}
                    </span>
                  </div>
                  <div style={{ display: 'flex', flexDirection: 'column', gap: '6px' }}>
                    <span style={{ fontSize: '11px', fontWeight: 600, color: 'var(--text-muted)' }}>Ngày Sinh</span>
                    <span style={{ fontSize: '14px', color: 'var(--text-main)' }}>{d.dateOfBirth || 'Chưa cập nhật'}</span>
                  </div>
                  <div style={{ display: 'flex', flexDirection: 'column', gap: '6px' }}>
                    <span style={{ fontSize: '11px', fontWeight: 600, color: 'var(--text-muted)' }}>Giới Tính</span>
                    <span style={{ fontSize: '14px', color: 'var(--text-main)' }}>{d.gender || 'Chưa cập nhật'}</span>
                  </div>
                  <div style={{ display: 'flex', flexDirection: 'column', gap: '6px' }}>
                    <span style={{ fontSize: '11px', fontWeight: 600, color: 'var(--text-muted)' }}>Quốc Tịch</span>
                    <span style={{ fontSize: '14px', color: 'var(--text-main)' }}>Việt Nam</span>
                  </div>
                  <div style={{ gridColumn: 'span 2', display: 'flex', flexDirection: 'column', gap: '6px' }}>
                    <span style={{ fontSize: '11px', fontWeight: 600, color: 'var(--text-muted)' }}>Địa Chỉ Thường Trú</span>
                    <span style={{ fontSize: '14px', color: 'var(--text-main)' }}>{d.address || 'Chưa cập nhật'}</span>
                  </div>
                </div>
              </div>

              {/* Thông tin xác thực */}
              <div style={{ marginBottom: '24px' }}>
                <h3 style={{ fontSize: '14px', fontWeight: 700, textTransform: 'uppercase', letterSpacing: '0.05em', color: 'var(--text-main)', marginBottom: '16px', display: 'flex', alignItems: 'center', gap: '8px' }}>
                  <ShieldCheck size={16} style={{ marginRight: '8px', color: 'var(--text-secondary)' }} /> Xác Thực &amp; KYC
                </h3>
                <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '16px' }}>
                  <div style={{ display: 'flex', flexDirection: 'column', gap: '6px' }}>
                    <span style={{ fontSize: '11px', fontWeight: 600, color: 'var(--text-muted)' }}>CCCD / CMND</span>
                    <span style={{ fontSize: '15px', fontWeight: 700, color: 'var(--text-main)', fontFamily: 'monospace' }}>
                      {d.identityCardNumber || 'Chưa cập nhật'}
                    </span>
                    {d.identityCardNumber && !masked && (
                      <button
                        type="button"
                        onClick={() => setMasked(!masked)}
                        style={{ marginTop: '6px', background: 'none', border: 'none', cursor: 'pointer', fontSize: '11px', color: 'var(--text-secondary)', display: 'flex', alignItems: 'center', gap: '4px' }}
                      >
                        {masked ? <EyeOff size={12} /> : <Eye size={12} />}
                        <span>{masked ? 'Hiện đầy đủ' : 'Ẩn'}</span>
                      </button>
                    )}
                  </div>
                  <div style={{ display: 'flex', flexDirection: 'column', gap: '6px' }}>
                    <span style={{ fontSize: '11px', fontWeight: 600, color: 'var(--text-muted)' }}>Ngày Cấp</span>
                    <span style={{ fontSize: '14px', color: 'var(--text-main)' }}>{d.identityCardIssuedDate || 'Chưa cập nhật'}</span>
                  </div>
                  <div style={{ display: 'flex', flexDirection: 'column', gap: '6px' }}>
                    <span style={{ fontSize: '11px', fontWeight: 600, color: 'var(--text-muted)' }}>Nơi Cấp</span>
                    <span style={{ fontSize: '14px', color: 'var(--text-main)' }}>{d.identityCardIssuedPlace || 'Chưa cập nhật'}</span>
                  </div>
                  <div style={{ display: 'flex', flexDirection: 'column', gap: '6px' }}>
                    <span style={{ fontSize: '11px', fontWeight: 600, color: 'var(--text-muted)' }}>Cấp Độ KYC</span>
                    <span style={{ fontSize: '13px', fontWeight: 700, color: d.kycTier === 'VERIFIED_BIOMETRIC' ? 'var(--success-green)' : 'var(--text-muted)' }}>
                      {d.kycTier || 'UNVERIFIED'}
                    </span>
                  </div>
                  <div style={{ display: 'flex', flexDirection: 'column', gap: '6px' }}>
                    <span style={{ fontSize: '11px', fontWeight: 600, color: 'var(--text-muted)' }}>Trạng Thái Tài Khoản</span>
                    <span style={{
                      fontSize: '13px',
                      fontWeight: 700,
                      color: d.status === 'ACTIVE' ? 'var(--success-green)' : 'var(--danger-red)',
                      display: 'flex',
                      alignItems: 'center',
                      gap: '6px',
                    }}>
                      {d.status === 'ACTIVE' ? <CheckCircle2 size={12} /> : <AlertCircle size={12} />}
                      {d.status}
                    </span>
                  </div>
                </div>
              </div>

              {/* Thông tin tài khoản ví */}
              <div style={{ marginBottom: '24px' }}>
                <h3 style={{ fontSize: '14px', fontWeight: 700, textTransform: 'uppercase', letterSpacing: '0.05em', color: 'var(--text-main)', marginBottom: '16px', display: 'flex', alignItems: 'center', gap: '8px' }}>
                  <Wallet size={16} style={{ marginRight: '8px', color: 'var(--text-secondary)' }} /> Tài Khoản Ví
                </h3>
                <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '16px' }}>
                  <div style={{ display: 'flex', flexDirection: 'column', gap: '6px' }}>
                    <span style={{ fontSize: '11px', fontWeight: 600, color: 'var(--text-muted)' }}>Mã Ví / Số TK</span>
                    <span style={{ fontSize: '14px', fontFamily: 'monospace', color: 'var(--text-main)' }}>{d.walletId || customer.walletId}</span>
                  </div>
                  <div style={{ display: 'flex', flexDirection: 'column', gap: '6px' }}>
                    <span style={{ fontSize: '11px', fontWeight: 600, color: 'var(--text-muted)' }}>Số Tài Khoản</span>
                    <span style={{ fontSize: '14px', fontFamily: 'monospace', color: 'var(--text-main)' }}>{d.accountNumber || customer.accountNumber}</span>
                  </div>
                  <div style={{ display: 'flex', flexDirection: 'column', gap: '6px' }}>
                    <span style={{ fontSize: '11px', fontWeight: 600, color: 'var(--text-muted)' }}>Số Dư Thực Tế</span>
                    <span style={{ fontSize: '18px', fontWeight: 800, color: 'var(--text-main)', fontFamily: 'monospace' }}>
                      {formatCurrency((d.balance ?? customer.balance) || 0)}
                    </span>
                  </div>
                  <div style={{ display: 'flex', flexDirection: 'column', gap: '6px' }}>
                    <span style={{ fontSize: '11px', fontWeight: 600, color: 'var(--text-muted)' }}>Hạn Mức Thấu Chi</span>
                    <span style={{ fontSize: '14px', fontFamily: 'monospace', color: 'var(--success-green)' }}>
                      {formatCurrency((d.overdraftLimit ?? customer.overdraftLimit) || 0)}
                    </span>
                  </div>
                  <div style={{ display: 'flex', flexDirection: 'column', gap: '6px' }}>
                    <span style={{ fontSize: '11px', fontWeight: 600, color: 'var(--text-muted)' }}>Chi Nhánh</span>
                    <span style={{ fontSize: '13px', color: 'var(--text-main)' }}>{d.branchName || customer.branchName}</span>
                  </div>
                  <div style={{ display: 'flex', flexDirection: 'column', gap: '6px' }}>
                    <span style={{ fontSize: '11px', fontWeight: 600, color: 'var(--text-muted)' }}>Ngày Mở Tài Khoản</span>
                    <span style={{ fontSize: '13px', color: 'var(--text-main)' }}>{d.createdAt ? new Date(d.createdAt).toLocaleDateString('vi-VN') : (customer.createdAt ? new Date(customer.createdAt).toLocaleDateString('vi-VN') : 'N/A')}</span>
                  </div>
                </div>
              </div>

              {/* Thao tác nhanh */}
              <div style={{
                display: 'flex',
                justifyContent: 'flex-end',
                gap: '10px',
                paddingTop: '16px',
                borderTop: '1px solid var(--border-color)',
              }}>
                <button
                  type="button"
                  onClick={onClose}
                  className="btn btn-outline"
                  style={{ padding: '8px 16px', fontSize: '13px' }}
                >
                  Đóng
                </button>
              </div>
            </>
          ) : null}
        </div>
      </div>

      {/* Style for modal animation */}
      <style>{`
        @keyframes modalFadeIn {
          from { opacity: 0; transform: translateY(-20px); }
          to { opacity: 1; transform: translateY(0); }
        }
        @keyframes spin {
          from { transform: rotate(0deg); }
          to { transform: rotate(360deg); }
        }
      `}</style>
    </div>
  );
}
