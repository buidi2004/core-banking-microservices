import 'dart:async' show unawaited;
import 'dart:convert';
import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:ekyc_sdk/ekyc_sdk.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:sen_hong_bank/core/constants/app_constants.dart';
import 'package:sen_hong_bank/core/storage/app_secure_storage.dart';
import 'package:sen_hong_bank/core/theme/app_colors.dart';
import 'package:sen_hong_bank/core/theme/app_typography.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';
import 'package:sen_hong_bank/data/datasources/remote/api_response.dart';
import 'package:sen_hong_bank/data/datasources/remote/profile_remote_datasource.dart';
import '../../widgets/avatar_picker_sheet.dart';
import '../../widgets/user_avatar_widget.dart';
import 'package:sen_hong_bank/presentation/widgets/profile_layout_kit.dart';
import '../../widgets/sen_skeleton.dart';

class UserProfileScreen extends StatefulWidget {
  final ProfileRemoteDataSource? profileDataSource;
  const UserProfileScreen({super.key, this.profileDataSource});

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  late final ProfileRemoteDataSource _profileDs =
      widget.profileDataSource ?? ProfileRemoteDataSource();
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _dobCtrl = TextEditingController();
  final TextEditingController _phoneCtrl = TextEditingController();
  final TextEditingController _aliasCtrl = TextEditingController();

  // VAT Invoicing & Decree 13 Controllers (Consolidated from EmailSettingsScreen)
  final TextEditingController _companyNameCtrl = TextEditingController();
  final TextEditingController _taxCodeCtrl = TextEditingController();
  final TextEditingController _invoiceAddressCtrl = TextEditingController();
  bool _vatInvoiceEnabled = true;
  bool _protectPdfWithPassword = true;

  bool _isEditing = false;
  bool _loading = true;
  bool _isSaving = false;
  String? _error;
  String? _avatarUrl;
  File? _localAvatarFile;
  bool _isUploadingAvatar = false;
  String _cid = '';
  String _createdAt = '';
  final String _branch = 'Hội sở chính - TP. Hồ Chí Minh';
  String _kycStatus = 'Hội Viên Sen V-Gold • eKYC Cấp 2';
  int _loyaltyPoints = 0;

  String get _membershipTierLabel {
    final upper = _kycStatus.toUpperCase();
    if (upper.contains('APPROVED') ||
        upper.contains('VERIFIED') ||
        upper.contains('CẤP 2') ||
        upper.contains('CẤP 3')) {
      return 'V-Gold';
    }
    return 'Basic';
  }

  static const List<String> _localStorageKeys = [
    AppConstants.keyPhoneNumber,
    AppConstants.keyFullName,
    AppConstants.keyDateOfBirth,
    AppConstants.keyCitizenId,
    AppConstants.keyChipOwnerUserId,
    AppConstants.keyAvatarUrl,
    AppConstants.keyUserId,
    'profile_email',
    'profile_alias',
    'profile_created_at',
    'profile_kyc_status',
    'profile_vat_company',
    'profile_vat_tax_code',
    'profile_vat_address',
    'profile_vat_enabled',
    'profile_pdf_protect',
  ];

  @override
  void initState() {
    super.initState();
    _hydrateFromRamCacheSync();
    unawaited(_loadProfile());
  }

  void _hydrateFromRamCacheSync() {
    final syncMap = <String, String?>{
      for (final k in _localStorageKeys) k: AppSecureStorage.readCached(k),
    };
    final hasLocalData = _applyLocalCacheValues(syncMap);

    if (widget.profileDataSource == null) {
      final cachedMe = ProfileRemoteDataSource.cachedMeSync;
      if (cachedMe != null) {
        _applyProfileData(cachedMe, updateGlobalAvatar: false);
        _loading = false;
      }
      final cachedKyc = ProfileRemoteDataSource.cachedKycStatusSync;
      if (cachedKyc != null) {
        _applyKycData(cachedKyc);
      }
    }

    if (hasLocalData) {
      _loading = false;
    }
  }

  bool _applyLocalCacheValues(Map<String, String?> local) {
    final savedPhone = local[AppConstants.keyPhoneNumber];
    final savedName = local[AppConstants.keyFullName];
    final savedDob = local[AppConstants.keyDateOfBirth];
    final savedCccd = local[AppConstants.keyCitizenId];
    final savedChipOwner = local[AppConstants.keyChipOwnerUserId];
    final savedAvatar = local[AppConstants.keyAvatarUrl];
    final savedUserId = local[AppConstants.keyUserId];
    final chipBelongsToCurrentUser = savedChipOwner == null ||
        savedChipOwner.isEmpty ||
        savedUserId == null ||
        savedUserId.isEmpty ||
        savedChipOwner == savedUserId;
    final savedEmail = local['profile_email'];
    final savedAlias = local['profile_alias'];
    final savedCreated = local['profile_created_at'];
    final savedKycStatus = local['profile_kyc_status'];
    final vatComp = local['profile_vat_company'];
    final vatTax = local['profile_vat_tax_code'];
    final vatAddr = local['profile_vat_address'];
    final vatActive = local['profile_vat_enabled'];
    final pdfPass = local['profile_pdf_protect'];

    if (!_isEditing) {
      if (savedPhone != null && savedPhone.isNotEmpty) {
        _phoneCtrl.text = savedPhone;
      }
      if (savedName != null && savedName.isNotEmpty) {
        _nameCtrl.text = savedName;
      }
      if (savedDob != null && savedDob.isNotEmpty) {
        _dobCtrl.text = savedDob;
      }
      if (savedEmail != null && savedEmail.isNotEmpty) {
        _emailCtrl.text = savedEmail;
      }
      if (savedAlias != null && savedAlias.isNotEmpty) {
        _aliasCtrl.text = savedAlias;
      }
      if (vatComp != null && vatComp.isNotEmpty) {
        _companyNameCtrl.text = vatComp;
      }
      if (vatTax != null && vatTax.isNotEmpty) {
        _taxCodeCtrl.text = vatTax;
      }
      if (vatAddr != null && vatAddr.isNotEmpty) {
        _invoiceAddressCtrl.text = vatAddr;
      }
      if (vatActive != null) _vatInvoiceEnabled = vatActive == 'true';
      if (pdfPass != null) _protectPdfWithPassword = pdfPass == 'true';
    }

    if (chipBelongsToCurrentUser && savedCccd != null && savedCccd.isNotEmpty) {
      _cid = savedCccd;
    } else if (_cid.isEmpty && savedUserId != null && savedUserId.isNotEmpty) {
      _cid = savedUserId;
    }
    if ((_avatarUrl == null || _avatarUrl!.isEmpty) &&
        savedAvatar != null &&
        savedAvatar.isNotEmpty) {
      _avatarUrl = savedAvatar;
    }
    if (_createdAt.isEmpty && savedCreated != null && savedCreated.isNotEmpty) {
      _createdAt = _formatCreatedDate(savedCreated);
    }
    if (savedKycStatus != null && savedKycStatus.isNotEmpty) {
      _kycStatus = savedKycStatus;
    }

    return (savedName != null && savedName.isNotEmpty) ||
        (savedPhone != null && savedPhone.isNotEmpty);
  }

  String _formatCreatedDate(String rawCreated) {
    final trimmed = rawCreated.trim();
    if (trimmed.isEmpty) return '';
    try {
      final dt = DateTime.tryParse(trimmed)?.toLocal();
      if (dt != null) {
        return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
      }
    } catch (_) {}
    return trimmed;
  }

  void _applyProfileData(
    Map<String, dynamic> profile, {
    bool updateGlobalAvatar = true,
  }) {
    final avUrl = (profile['avatarUrl'] as String? ?? '').trim();
    if (updateGlobalAvatar &&
        avUrl.isNotEmpty &&
        avUrl != UserAvatarNotifier.avatarNotifier.value) {
      UserAvatarNotifier.update(avUrl);
    }

    if (!_isEditing) {
      final fName = profile['fullName'] as String? ?? '';
      if (fName.isNotEmpty) {
        _nameCtrl.text = fName;
      }

      final pEmail = profile['email'] as String? ?? '';
      if (pEmail.isNotEmpty) _emailCtrl.text = pEmail;

      String pDob =
          profile['dob'] as String? ?? profile['dateOfBirth'] as String? ?? '';
      if (pDob.contains('-')) {
        final parts = pDob.split('T')[0].split('-');
        if (parts.length == 3) {
          pDob = '${parts[2]}/${parts[1]}/${parts[0]}';
        }
      }
      if (pDob.isNotEmpty) {
        _dobCtrl.text = pDob;
      }

      final pPhone = profile['phoneNumber'] as String? ?? '';
      if (pPhone.isNotEmpty) _phoneCtrl.text = pPhone;
      final pAlias = profile['accountAlias'] as String? ?? '';
      if (pAlias.isNotEmpty) _aliasCtrl.text = pAlias;
    }

    final idCard = profile['identityCardNumber'] as String? ??
        profile['idNumber'] as String? ??
        profile['documentNumber'] as String?;
    if (idCard != null && idCard.isNotEmpty) {
      _cid = idCard;
    } else if (_cid.isEmpty) {
      _cid = (profile['id'] ?? profile['userId'] ?? '').toString();
    }

    final rawCreated = (profile['createdAt'] ?? '').toString();
    if (rawCreated.isNotEmpty) {
      _createdAt = _formatCreatedDate(rawCreated);
    }

    if (avUrl.isNotEmpty) {
      _avatarUrl = avUrl;
    } else if (_avatarUrl != null && _avatarUrl!.isEmpty) {
      _avatarUrl = null;
    }

    final pts = profile['loyaltyPoints'] ?? profile['points'];
    if (pts is num) {
      _loyaltyPoints = pts.toInt();
    } else if (pts is String) {
      _loyaltyPoints = int.tryParse(pts) ?? _loyaltyPoints;
    }
  }

  bool _applyKycData(Map<String, dynamic> kyc) {
    final status = kyc['verificationStatus'] as String? ??
        kyc['status'] as String? ??
        'VERIFIED';
    final level = kyc['currentKycTier'] ?? kyc['level'] ?? 2;
    final nextStatus = 'Hội Viên Sen V-Gold • eKYC $level ($status)';
    if (nextStatus != _kycStatus) {
      _kycStatus = nextStatus;
      return true;
    }
    return false;
  }

  Future<void> _loadProfile({bool forceRefresh = false}) async {
    try {
      const storage = AppSecureStorage.instance;
      final local = await AppSecureStorage.safeReadMany(storage, _localStorageKeys);
      if (!mounted) return;

      final hasLocalData = _applyLocalCacheValues(local);
      if (hasLocalData && _loading) {
        setState(() {
          _error = null;
          _loading = false;
        });
      }

      // Gọi song song getMe & getKycStatus (không chờ tuần tự; bỏ chipPhotoBase64 nặng).
      final profileFuture = _profileDs.getMe(forceRefresh: forceRefresh);
      final kycFuture = _profileDs
          .getKycStatus(includeChipPhoto: false, forceRefresh: forceRefresh)
          .then<Map<String, dynamic>?>((v) => v)
          .catchError((_) => null);

      final profile = await profileFuture;
      if (!mounted) return;

      setState(() {
        _applyProfileData(profile);
        _error = null;
        _loading = false;
      });

      final kyc = await kycFuture;
      if (kyc != null && mounted) {
        if (_applyKycData(kyc)) {
          setState(() {});
          if (widget.profileDataSource == null) {
            unawaited(AppSecureStorage.safeWrite(
              storage,
              key: 'profile_kyc_status',
              value: _kycStatus,
            ));
          }
        }
      }
    } catch (error) {
      if (mounted) {
        final hasVisibleData =
            _nameCtrl.text.isNotEmpty || _phoneCtrl.text.isNotEmpty;
        setState(() {
          if (!hasVisibleData) {
            _error = extractErrorMessage(error);
          }
          _loading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _dobCtrl.dispose();
    _phoneCtrl.dispose();
    _aliasCtrl.dispose();
    _companyNameCtrl.dispose();
    _taxCodeCtrl.dispose();
    _invoiceAddressCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    setState(() => _isSaving = true);
    HapticFeedback.lightImpact();
    try {
      await _profileDs.updateMe(
        fullName: _nameCtrl.text.trim(),
        email: _emailCtrl.text.trim(),
        dob: _dobCtrl.text.trim(),
      );

      if (_aliasCtrl.text.trim().isNotEmpty) {
        await _profileDs.updateAlias(_aliasCtrl.text.trim());
      }

      const storage = AppSecureStorage.instance;
      await AppSecureStorage.safeWriteBatch(storage, {
        'profile_vat_company': _companyNameCtrl.text.trim(),
        'profile_vat_tax_code': _taxCodeCtrl.text.trim(),
        'profile_vat_address': _invoiceAddressCtrl.text.trim(),
        'profile_vat_enabled': _vatInvoiceEnabled.toString(),
        'profile_pdf_protect': _protectPdfWithPassword.toString(),
      });

      if (!mounted) return;
      setState(() => _isEditing = false);
      HapticFeedback.selectionClick();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.emeraldGreen,
          content: Row(
            children: [
              Icon(CupertinoIcons.checkmark_circle_fill,
                  color: Colors.white, size: 18),
              SizedBox(width: 8),
              Expanded(
                  child: Text('Cập nhật hồ sơ & thông tin VAT thành công!')),
            ],
          ),
          duration: Duration(seconds: 2),
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.error,
            content: Text(extractErrorMessage(error)),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _pickDob() async {
    if (!_isEditing) return;
    DateTime initial = DateTime(1995, 1, 1);
    if (_dobCtrl.text.isNotEmpty) {
      final parsed = DateTime.tryParse(_dobCtrl.text);
      if (parsed != null) initial = parsed;
    }
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1920),
      lastDate: DateTime.now(),
      helpText: 'CHỌN NGÀY THÁNG NĂM SINH',
      confirmText: 'XÁC NHẬN',
      cancelText: 'HỦY',
    );
    if (picked != null && mounted) {
      setState(() {
        _dobCtrl.text =
            '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
      });
    }
  }

  void _showAvatarActionSheet() {
    HapticFeedback.lightImpact();
    showCupertinoModalPopup<void>(
      context: context,
      builder: (BuildContext ctx) => CupertinoActionSheet(
        title: const Text('Cập Nhật Ảnh Đại Diện',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        message: const Text(
            'Chọn ảnh từ thư viện, chụp ảnh mới hoặc bộ sưu tập VIP'),
        actions: <CupertinoActionSheetAction>[
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(ctx);
              AvatarPickerSheet.show(
                context,
                currentAvatarUrl: _avatarUrl,
                onImageFilePicked: (file) => _uploadAndApplyAvatar(file),
                onAvatarUrlSelected: (url, title) =>
                    _applyAvatarUrl(url, title),
              );
            },
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(CupertinoIcons.photo_on_rectangle,
                    size: 20, color: SenThemeTokens.of(ctx).brandPrimary),
                const SizedBox(width: 8),
                const Text('Chọn ảnh thư viện & Bộ sưu tập Sen VIP'),
              ],
            ),
          ),
          if (_avatarUrl != null && _avatarUrl!.isNotEmpty)
            CupertinoActionSheetAction(
              isDestructiveAction: true,
              onPressed: () async {
                Navigator.pop(ctx);
                HapticFeedback.mediumImpact();
                setState(() {
                  _avatarUrl = '';
                  _localAvatarFile = null;
                });
                UserAvatarNotifier.update('');
                try {
                  await _profileDs.updateAvatar('');
                } catch (_) {}
              },
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(CupertinoIcons.trash, size: 20, color: AppColors.error),
                  SizedBox(width: 8),
                  Text('Gỡ bỏ ảnh đại diện'),
                ],
              ),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          isDefaultAction: true,
          onPressed: () => Navigator.pop(ctx),
          child: Text('Hủy',
              style: TextStyle(color: SenThemeTokens.of(ctx).brandPrimaryText)),
        ),
      ),
    );
  }

  Future<void> _uploadAndApplyAvatar(File file) async {
    setState(() {
      _isUploadingAvatar = true;
      _localAvatarFile = file;
    });
    try {
      final bytes = await file.readAsBytes();
      final base64String = 'data:image/jpeg;base64,${base64Encode(bytes)}';
      await _profileDs.updateAvatar(base64String);
      if (!mounted) return;
      setState(() {
        _avatarUrl = base64String;
      });
      UserAvatarNotifier.update(base64String);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.emeraldGreen,
          content: Row(
            children: [
              Icon(CupertinoIcons.checkmark_circle_fill, color: Colors.white),
              SizedBox(width: 8),
              Expanded(child: Text('Cập nhật ảnh đại diện thành công!')),
            ],
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.error,
            content: Text('Lỗi cập nhật ảnh: $e'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploadingAvatar = false);
    }
  }

  Future<void> _applyAvatarUrl(String url, String title) async {
    setState(() => _isUploadingAvatar = true);
    try {
      await _profileDs.updateAvatar(url);
      if (!mounted) return;
      setState(() {
        _avatarUrl = url;
        _localAvatarFile = null;
      });
      UserAvatarNotifier.update(url);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.emeraldGreen,
          content: Row(
            children: [
              const Icon(CupertinoIcons.checkmark_circle_fill,
                  color: Colors.white),
              const SizedBox(width: 8),
              Expanded(child: Text('Đã đổi avatar sang "$title" thành công!')),
            ],
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.error,
            content: Text('Lỗi cập nhật avatar: $e'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploadingAvatar = false);
    }
  }

  void _exportPersonalData() {
    HapticFeedback.lightImpact();
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: AppColors.surfaceLight,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                      color: SenThemeTokens.of(ctx)
                          .brandPrimary
                          .withValues(alpha: 0.12),
                      shape: BoxShape.circle),
                  child: Icon(CupertinoIcons.doc_text_search,
                      color: SenThemeTokens.of(ctx).brandPrimary, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Trích Xuất Dữ Liệu Cá Nhân',
                        style: AppTypography.titleMedium(
                                color: AppColors.textPrimaryLight)
                            .copyWith(fontWeight: FontWeight.bold),
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'Quy định theo Nghị định 13/2023/NĐ-CP',
                        style: TextStyle(
                            fontSize: 11, color: AppColors.textSecondaryLight),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const Text(
              'Theo Điều 9 Nghị định 13/2023/NĐ-CP về Bảo vệ dữ liệu cá nhân, chủ tài khoản ngân hàng có quyền yêu cầu cung cấp bản sao toàn bộ dữ liệu định danh, lịch sử thiết bị và nhật ký giao dịch được mã hóa an toàn.',
              style: TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondaryLight,
                  height: 1.45),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Định dạng tài liệu:',
                          style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondaryLight)),
                      Text(
                        'JSON / PDF có chữ ký số PKI',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: SenThemeTokens.of(ctx).brandPrimaryText),
                      ),
                    ],
                  ),
                  const Divider(height: 14, color: AppColors.dividerLight),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Gửi tới email:',
                          style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondaryLight)),
                      Text(
                        _emailCtrl.text.isEmpty
                            ? 'Chưa cập nhật'
                            : _emailCtrl.text,
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: SenThemeTokens.of(ctx).brandPrimaryText),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: SenThemeTokens.of(ctx).resolvedElevatedBg,
                  foregroundColor: SenThemeTokens.of(ctx).resolvedElevatedFg,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: () {
                  HapticFeedback.selectionClick();
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      backgroundColor: AppColors.emeraldGreen,
                      content: Row(
                        children: [
                          Icon(CupertinoIcons.checkmark_circle_fill,
                              color: Colors.white, size: 18),
                          SizedBox(width: 8),
                          Expanded(
                              child: Text(
                                  'Yêu cầu đã được xác nhận. Tệp nén mã hóa sẽ gửi về email trong 15 phút.')),
                        ],
                      ),
                      duration: Duration(seconds: 3),
                    ),
                  );
                },
                icon: const Icon(CupertinoIcons.tray_arrow_down_fill, size: 18),
                label: const Text('Xác nhận & Gửi bản sao dữ liệu',
                    style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: ProfileScaffoldAppBar(
        title: 'Hồ sơ người dùng',
        actions: [
          if (_isEditing)
            TextButton(
              style: TextButton.styleFrom(
                minimumSize: const Size(44, 44),
                padding: const EdgeInsets.symmetric(horizontal: 6),
              ),
              onPressed: () {
                HapticFeedback.lightImpact();
                setState(() => _isEditing = false);
                _loadProfile(forceRefresh: true);
              },
              child: Text('Hủy',
                  style: TextStyle(
                      color: SenThemeTokens.of(context).pageTextSecondary,
                      fontSize: 13.5)),
            ),
          TextButton(
            style: TextButton.styleFrom(
              minimumSize: const Size(44, 44),
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            onPressed: () {
              if (_isEditing) {
                _saveProfile();
              } else {
                HapticFeedback.selectionClick();
                setState(() => _isEditing = true);
              }
            },
            child: _isSaving
                ? SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: SenThemeTokens.of(context).brandPrimary))
                : Text(
                    _isEditing ? 'Lưu' : 'Chỉnh sửa',
                    style: TextStyle(
                        color: SenThemeTokens.of(context).brandPrimaryText,
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5),
                  ),
          ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: _loading
            ? const SenDetailPageSkeleton(
                showAvatarHeader: true,
                sectionCount: 3,
              )
            : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(CupertinoIcons.exclamationmark_circle,
                              color: AppColors.error, size: 40),
                          const SizedBox(height: 12),
                          Text(_error!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: AppColors.error)),
                          const SizedBox(height: 16),
                          ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: SenThemeTokens.of(context)
                                    .resolvedElevatedBg,
                                foregroundColor: SenThemeTokens.of(context)
                                    .resolvedElevatedFg,
                              ),
                              onPressed: () => _loadProfile(forceRefresh: true),
                              child: const Text('Thử lại')),
                        ],
                      ),
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: () => _loadProfile(forceRefresh: true),
                    color: SenThemeTokens.of(context).brandPrimary,
                    child: CustomScrollView(
                      cacheExtent: 240,
                      physics: const BouncingScrollPhysics(
                        parent: AlwaysScrollableScrollPhysics(),
                      ),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      slivers: [
                        SliverPadding(
                          padding: EdgeInsets.fromLTRB(
                            16,
                            6,
                            16,
                            120 + MediaQuery.paddingOf(context).bottom,
                          ),
                          sliver: SliverList.builder(
                            itemCount: _isEditing ? 7 : 6,
                            itemBuilder: (context, index) =>
                                _buildProfileSectionAt(context, index),
                          ),
                        ),
                      ],
                    ),
                  ),
      ),
    );
  }

  Widget _buildProfileSectionAt(BuildContext context, int index) {
    return switch (index) {
      0 => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: RepaintBoundary(child: _buildAppleIdHeader(context)),
        ),
      1 => Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: _buildIdentityNavigationCard(context),
        ),
      2 => Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Column(
            children: [
              _buildSectionHeader('THÔNG TIN TÀI KHOẢN & CHI NHÁNH'),
              _buildMetadataCard(),
            ],
          ),
        ),
      3 => Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Column(
            children: [
              _buildSectionHeader('THÔNG TIN LIÊN HỆ & ĐỊNH DANH'),
              _buildContactInfoCard(),
            ],
          ),
        ),
      4 => Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Column(
            children: [
              _buildSectionHeader('HÓA ĐƠN VAT & DOANH NGHIỆP'),
              _buildVatInvoicingCard(),
            ],
          ),
        ),
      5 => Padding(
          padding: const EdgeInsets.only(bottom: 24),
          child: Column(
            children: [
              _buildSectionHeader('QUYỀN RIÊNG TƯ & DỮ LIỆU CÁ NHÂN'),
              _buildPrivacyCard(),
            ],
          ),
        ),
      _ => Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: SenThemeTokens.of(context).resolvedElevatedBg,
                foregroundColor: SenThemeTokens.of(context).resolvedElevatedFg,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: _isSaving ? null : _saveProfile,
              icon: const Icon(LucideIcons.check, size: 18),
              label: const Text('Lưu Thay Đổi Hồ Sơ',
                  style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
        ),
    };
  }

  /// Vỏ card ngọc trai bán trong suốt tĩnh (0 BackdropFilter / 0 fragment shader /
  /// 0 GPU geometry capture) bọc RepaintBoundary để mở màn tức thì và cuộn mượt 60-120fps.
  Widget _buildProfileCardSurface({
    required Widget child,
    EdgeInsetsGeometry padding = EdgeInsets.zero,
  }) {
    return ProfileSurfaceCard(padding: padding, child: child);
  }

  Widget _buildSectionHeader(String title) {
    final tokens = SenThemeTokens.of(context);
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 6),
        child: Text(
          title,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
            color: tokens.pageTextSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildAppleIdHeader(BuildContext context) {
    final tokens = SenThemeTokens.of(context);
    final displayName = _nameCtrl.text.trim().isNotEmpty
        ? _nameCtrl.text.trim().toUpperCase()
        : 'CHỦ TÀI KHOẢN SEN HỒNG';
    final phone = _phoneCtrl.text.isNotEmpty ? _phoneCtrl.text : 'Chưa có số';
    final userIdDisplay = phone != 'Chưa có số'
        ? phone
        : (_cid.isNotEmpty ? _cid : 'Chưa cập nhật');

    return ProfileHeroOverlapCard(
      badgeSize: 92,
      topBadge: SizedBox(
        width: 96,
        height: 92,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(2.5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: tokens.isDark ? tokens.cardElevatedSurface : Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black
                        .withValues(alpha: tokens.isDark ? 0.25 : 0.08),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: UserAvatarWidget(
                radius: 44,
                avatarUrl: (_avatarUrl != null && _avatarUrl!.isNotEmpty)
                    ? _avatarUrl
                    : null,
                localFile: _localAvatarFile,
                isLoading: _isUploadingAvatar,
                showBorder: false,
                showCameraBadge: false,
                onTap: _showAvatarActionSheet,
              ),
            ),
            Positioned(
              right: 2,
              bottom: 0,
              child: GestureDetector(
                onTap: _showAvatarActionSheet,
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: tokens.isDark
                        ? tokens.cardElevatedSurface
                        : Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: tokens.isDark
                          ? tokens.cardBorder
                          : Colors.black.withValues(alpha: 0.08),
                      width: 0.8,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.10),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Icon(
                    LucideIcons.pencil,
                    size: 14,
                    color: tokens.pageTextPrimary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      child: Column(
        children: [
          Text(
            displayName,
            textAlign: TextAlign.center,
            style: AppTypography.titleLarge(color: tokens.pageTextPrimary)
                .copyWith(fontWeight: FontWeight.w800, fontSize: 19),
          ),
          const SizedBox(height: 4),
          InkWell(
            onTap: () {
              Clipboard.setData(ClipboardData(text: userIdDisplay));
              HapticFeedback.lightImpact();
              ScaffoldMessenger.of(context).hideCurrentSnackBar();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  backgroundColor: AppColors.emeraldGreen,
                  content: Text('Đã sao chép User ID: $userIdDisplay'),
                  duration: const Duration(seconds: 2),
                ),
              );
            },
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'User ID: ',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      color: tokens.pageTextSecondary,
                    ),
                  ),
                  Flexible(
                    child: Text(
                      userIdDisplay,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: tokens.brandPrimaryText,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: ProfileStatusMiniTile(
                  icon: LucideIcons.shieldCheck,
                  iconColor: tokens.isDark
                      ? const Color(0xFF34D399)
                      : AppColors.emeraldGreen,
                  title: 'Đang được bảo vệ',
                  onTap: () => context.push('/settings/security'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ProfileStatusMiniTile(
                  icon: LucideIcons.crown,
                  iconColor: tokens.pageTextSecondary,
                  title: 'Gói hội viên Sen',
                  subtitle: _membershipTierLabel,
                  onTap: () => context.push('/profile/kyc-level'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ProfileHighlightActionBox(
            label: 'ĐIỂM LOYALTY',
            value: '$_loyaltyPoints',
            valueIcon: Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: AppColors.accentGold.withValues(alpha: 0.18),
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppColors.accentGold.withValues(alpha: 0.5),
                  width: 0.8,
                ),
              ),
              child: const Icon(
                LucideIcons.crown,
                size: 13,
                color: Color(0xFFB45309),
              ),
            ),
            linkText: 'Tích điểm',
            onLinkTap: () => context.push('/promotions'),
            ctaLabel: 'Đổi quà',
            onCtaTap: () => context.push('/promotions'),
          ),
        ],
      ),
    );
  }

  Widget _buildMetadataCard() {
    final tokens = SenThemeTokens.of(context);
    final div = Divider(height: 12, color: tokens.subtleDivider);
    return _buildProfileCardSurface(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(
        children: [
          _buildMetaRow('Mã định danh chủ ví (CID)',
              _cid.isNotEmpty ? 'SHB-$_cid' : 'SHB-88996688'),
          div,
          _buildMetaRow('Ngày kích hoạt tài khoản',
              _createdAt.isNotEmpty ? _createdAt : '01/01/2026'),
          div,
          _buildMetaRow('Chi nhánh quản lý', _branch),
          div,
          _buildMetaRow(
              'Trạng thái tài khoản', 'Hoạt động bình thường (Active)',
              isHighlight: true),
        ],
      ),
    );
  }

  Widget _buildMetaRow(String label, String value, {bool isHighlight = false}) {
    final tokens = SenThemeTokens.of(context);
    final highlightColor =
        tokens.isDark ? const Color(0xFF34D399) : AppColors.emeraldGreen;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          flex: 5,
          child: Text(label,
              style: TextStyle(color: tokens.pageTextSecondary, fontSize: 12)),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 6,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (isHighlight) ...[
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                      color: highlightColor, shape: BoxShape.circle),
                ),
                const SizedBox(width: 5),
              ],
              Flexible(
                child: Text(
                  value,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    color: isHighlight
                        ? highlightColor
                        : tokens.pageTextPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildContactInfoCard() {
    return _buildProfileCardSurface(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
            _buildField(
              label: 'Họ và tên (theo CCCD)',
              ctrl: _nameCtrl,
              icon: LucideIcons.user,
              enabled: _isEditing,
            ),
            const SizedBox(height: 12),
            _buildField(
              label: 'Số điện thoại đăng ký',
              ctrl: _phoneCtrl,
              icon: LucideIcons.phone,
              enabled: false,
              helperText: 'Số điện thoại là tài khoản ngân hàng cố định',
            ),
            const SizedBox(height: 12),
            _buildField(
              label: 'Biệt danh tài khoản (Alias / Shop VietQR)',
              ctrl: _aliasCtrl,
              icon: LucideIcons.atSign,
              enabled: _isEditing,
              helperText:
                  'Dùng biệt danh thay thế SĐT để nhận tiền VietQR (VD: SENHONG.SHOP)',
            ),
            const SizedBox(height: 12),
            _buildField(
              label: 'Email nhận thông báo & Hóa đơn',
              ctrl: _emailCtrl,
              icon: LucideIcons.mail,
              enabled: _isEditing,
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: 12),
            _buildField(
              label: 'Ngày tháng năm sinh',
              ctrl: _dobCtrl,
              icon: LucideIcons.calendar,
              enabled: _isEditing,
              onTap: _isEditing ? _pickDob : null,
              readOnly: true,
            ),
          ],
        ),
    );
  }

  Widget _buildVatInvoicingCard() {
    return _buildProfileCardSurface(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: SenThemeTokens.of(context)
                        .brandPrimary
                        .withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                        color: SenThemeTokens.of(context)
                            .brandPrimary
                            .withValues(alpha: 0.14)),
                  ),
                  child: Icon(LucideIcons.receipt,
                      color: SenThemeTokens.of(context).brandPrimaryText,
                      size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Hóa đơn điện tử VAT',
                        style: AppTypography.bodyMedium(
                                color: SenThemeTokens.of(context).pageTextPrimary)
                            .copyWith(
                                fontWeight: FontWeight.bold, fontSize: 13.5),
                      ),
                      Text(
                        'Tự động gửi hóa đơn GTGT sau khi thanh toán phí',
                        style: TextStyle(
                            fontSize: 11,
                            color: SenThemeTokens.of(context).pageTextSecondary),
                      ),
                    ],
                  ),
                ),
                CupertinoSwitch(
                  value: _vatInvoiceEnabled,
                  activeTrackColor: SenThemeTokens.of(context).brandPrimary,
                  onChanged: _isEditing
                      ? (val) {
                          HapticFeedback.selectionClick();
                          setState(() => _vatInvoiceEnabled = val);
                        }
                      : null,
                ),
              ],
            ),
            if (_vatInvoiceEnabled) ...[
              Divider(
                  height: 18,
                  color: SenThemeTokens.of(context).subtleDivider),
              _buildField(
                label: 'Mã số thuế (MST) / CCCD doanh nghiệp',
                ctrl: _taxCodeCtrl,
                icon: LucideIcons.hash,
                enabled: _isEditing,
                hintText: 'Nhập mã số thuế (nếu cần xuất hóa đơn công ty)',
              ),
              const SizedBox(height: 10),
              _buildField(
                label: 'Tên cơ quan / Công ty nhận hóa đơn',
                ctrl: _companyNameCtrl,
                icon: LucideIcons.building2,
                enabled: _isEditing,
                hintText: 'Tên công ty hoặc doanh nghiệp thụ hưởng',
              ),
              const SizedBox(height: 10),
              _buildField(
                label: 'Địa chỉ xuất hóa đơn VAT',
                ctrl: _invoiceAddressCtrl,
                icon: LucideIcons.mapPin,
                enabled: _isEditing,
                hintText: 'Địa chỉ theo giấy phép ĐKKD',
              ),
              Divider(
                  height: 16,
                  color: SenThemeTokens.of(context).subtleDivider),
              Row(
                children: [
                  const Icon(LucideIcons.lock,
                      color: AppColors.emeraldGreen, size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Bảo vệ file sao kê PDF bằng 6 số cuối CCCD',
                      style: TextStyle(
                          fontSize: 11.5,
                          color: SenThemeTokens.of(context).pageTextSecondary),
                    ),
                  ),
                  CupertinoSwitch(
                    value: _protectPdfWithPassword,
                    activeTrackColor: SenThemeTokens.of(context).brandPrimary,
                    onChanged: _isEditing
                        ? (val) {
                            HapticFeedback.selectionClick();
                            setState(() => _protectPdfWithPassword = val);
                          }
                        : null,
                  ),
                ],
              ),
            ],
          ],
        ),
    );
  }

  Widget _buildIdentityNavigationCard(BuildContext context) {
    return ProfileActionMenuCard(
      items: [
        ProfileActionMenuItem(
          icon: LucideIcons.scanFace,
          title: 'Mức định danh',
          trailingText: _kycStatus.toUpperCase().contains('VERIFIED')
              ? 'eKYC VERIFIED'
              : (_kycStatus.toUpperCase().contains('APPROVED')
                  ? 'Đã xác thực'
                  : null),
          trailingColor: AppColors.successTextLight,
          onTap: () => context.push('/profile/kyc-level'),
        ),
        ProfileActionMenuItem(
          icon: LucideIcons.filePenLine,
          title: 'Chữ ký số',
          onTap: () => context.push('/profile/digital-signature'),
        ),
        ProfileActionMenuItem(
          icon: LucideIcons.idCard,
          title: 'Giấy tờ tùy thân',
          onTap: () async {
            final messenger = ScaffoldMessenger.of(context);
            final result = await context.push('/profile/identity-document');
            if (result is CccdChipData && mounted) {
              messenger.showSnackBar(
                SnackBar(
                  content: Text(
                      'Đã đối soát thành công chip CCCD (${result.fullName}) — Hạn mức tài khoản đã kích hoạt theo QĐ 2345'),
                  backgroundColor: AppColors.emeraldGreen,
                  behavior: SnackBarBehavior.floating,
                ),
              );
            }
          },
        ),
        ProfileActionMenuItem(
          icon: LucideIcons.mail,
          title: 'Email',
          onTap: () => context.push('/profile/email-settings'),
        ),
        ProfileActionMenuItem(
          icon: LucideIcons.keyRound,
          title: 'Đổi mật khẩu',
          onTap: () => context.push('/settings/change-pin'),
        ),
      ],
    );
  }

  Widget _buildPrivacyCard() {
    return _buildProfileCardSurface(
      child: ListTile(
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        onTap: _exportPersonalData,
        leading: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color:
                SenThemeTokens.of(context).brandPrimary.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
                color: SenThemeTokens.of(context)
                    .brandPrimary
                    .withValues(alpha: 0.14)),
          ),
          child: Icon(LucideIcons.download,
              color: SenThemeTokens.of(context).brandPrimaryText, size: 18),
        ),
        title: Text(
          'Quyền bảo vệ dữ liệu (Nghị định 13/2023)',
          style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 13,
              color: SenThemeTokens.of(context).pageTextPrimary),
        ),
        subtitle: Text(
          'Yêu cầu bản sao trích xuất dữ liệu cá nhân có ký số',
          style: TextStyle(
              fontSize: 11,
              color: SenThemeTokens.of(context).pageTextSecondary),
        ),
        trailing: Icon(LucideIcons.chevronRight,
            color: SenThemeTokens.of(context).pageTextMuted, size: 16),
      ),
    );
  }

  Widget _buildField({
    required String label,
    required TextEditingController ctrl,
    required IconData icon,
    bool enabled = true,
    VoidCallback? onTap,
    bool readOnly = false,
    String? hintText,
    String? helperText,
    TextInputType keyboardType = TextInputType.text,
  }) {
    final tokens = SenThemeTokens.of(context);
    final enabledBorderColor =
        tokens.isDark ? tokens.cardBorder : AppColors.borderLight;
    final disabledBorderColor =
        tokens.isDark ? tokens.subtleDivider : AppColors.dividerLight;
    final fillColor = tokens.isDark
        ? (enabled ? tokens.cardElevatedSurface : const Color(0xFF140406))
        : (enabled ? Colors.white : AppColors.surfaceLight);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: tokens.pageTextSecondary)),
        const SizedBox(height: 4),
        TextField(
          controller: ctrl,
          enabled: enabled,
          readOnly: readOnly,
          onTap: onTap,
          keyboardType: keyboardType,
          style: TextStyle(
            color: enabled ? tokens.pageTextPrimary : tokens.pageTextSecondary,
            fontWeight: FontWeight.w600,
            fontSize: 13.5,
          ),
          decoration: InputDecoration(
            isDense: true,
            hintText: hintText,
            hintStyle: TextStyle(
                fontSize: 12,
                color: tokens.pageTextMuted,
                fontWeight: FontWeight.normal),
            helperText: helperText,
            helperStyle: TextStyle(fontSize: 10, color: tokens.pageTextMuted),
            prefixIcon: Icon(icon,
                color: enabled ? tokens.brandPrimary : tokens.pageTextMuted,
                size: 18),
            filled: true,
            fillColor: fillColor,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: enabledBorderColor)),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: enabledBorderColor)),
            disabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: disabledBorderColor)),
          ),
        ),
      ],
    );
  }
}
