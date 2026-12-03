import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../core/constants/app_constants.dart';
import '../../core/storage/app_secure_storage.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/sen_theme_tokens.dart';

/// Global notifier to keep user avatar in sync across all screens
class UserAvatarNotifier {
  static final ValueNotifier<String?> avatarNotifier =
      ValueNotifier<String?>(null);
  static const _storage = AppSecureStorage.instance;

  static void update(String? url) {
    UserAvatarWidget.clearFileExistsCache();
    avatarNotifier.value = url;
    if (url != null && url.isNotEmpty) {
      AppSecureStorage.safeWrite(_storage,
          key: AppConstants.keyAvatarUrl, value: url);
    }
  }

  static Future<void> init() async {
    UserAvatarWidget.clearFileExistsCache();
    try {
      // 1. Ưu tiên số 1: Ảnh chân dung sinh trắc học chuẩn từ Chip CCCD NFC đã quét
      final chipPhoto = await AppSecureStorage.safeRead(_storage,
          key: AppConstants.keyChipPhotoBase64);
      if (chipPhoto != null && chipPhoto.isNotEmpty) {
        final cleanB64 = chipPhoto.replaceAll(RegExp(r'\s+'), '');
        avatarNotifier.value = 'data:image/jpeg;base64,$cleanB64';
        return;
      }

      // 2. Ảnh từ máy chủ hoặc cache người dùng chọn
      final cached = await AppSecureStorage.safeRead(_storage,
          key: AppConstants.keyAvatarUrl);
      if (cached != null && cached.isNotEmpty) {
        avatarNotifier.value = cached;
      }
    } catch (_) {}
  }
}

/// Unified, high-fidelity avatar widget for SenBank
class UserAvatarWidget extends StatelessWidget {
  final double radius;
  final String? avatarUrl;
  final File? localFile;
  final bool showBorder;
  final Color? borderColor;
  final double borderWidth;
  final bool showCameraBadge;
  final bool isLoading;
  final VoidCallback? onTap;
  final VoidCallback? onCameraTap;
  final Color? backgroundColor;

  const UserAvatarWidget({
    super.key,
    this.radius = 24,
    this.avatarUrl,
    this.localFile,
    this.showBorder = true,
    this.borderColor,
    this.borderWidth = 2.0,
    this.showCameraBadge = false,
    this.isLoading = false,
    this.onTap,
    this.onCameraTap,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String?>(
      valueListenable: UserAvatarNotifier.avatarNotifier,
      builder: (context, globalAvatar, _) {
        final effectiveUrl = avatarUrl ?? globalAvatar;
        final tokens = SenThemeTokens.of(context);

        final avatarBox = Container(
          width: radius * 2,
          height: radius * 2,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: showBorder
                ? Border.all(
                    color: borderColor ??
                        tokens.brandPrimaryLight.withValues(alpha: 0.8),
                    width: borderWidth,
                  )
                : null,
            boxShadow: [
              BoxShadow(
                color: tokens.accentGlow.withValues(alpha: 0.25),
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: ClipOval(
            child: Container(
              color: backgroundColor ?? Colors.white,
              child: _buildAvatarImage(effectiveUrl, tokens),
            ),
          ),
        );

        Widget content;
        if (showCameraBadge || isLoading) {
          content = Stack(
            clipBehavior: Clip.none,
            children: [
              avatarBox,
              if (isLoading)
                Positioned.fill(
                  child: Container(
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.black45,
                    ),
                    child: const Center(
                      child: CupertinoActivityIndicator(color: Colors.white),
                    ),
                  ),
                ),
              if (showCameraBadge)
                Positioned(
                  bottom: 0,
                  right: 0,
                  child: GestureDetector(
                    onTap: onCameraTap ?? onTap,
                    child: Container(
                      padding: EdgeInsets.all(radius > 36 ? 8 : 5),
                      decoration: BoxDecoration(
                        gradient: SenThemeTokens.of(context).primaryGradient,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                        boxShadow: [
                          BoxShadow(
                            color: SenThemeTokens.of(context)
                                .brandPrimary
                                .withOpacity(0.45),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Icon(
                        CupertinoIcons.camera_fill,
                        size: radius > 36 ? 16 : 14,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
            ],
          );
        } else {
          content = avatarBox;
        }

        if (onTap != null) {
          return GestureDetector(
            onTap: onTap,
            child: content,
          );
        }

        return content;
      },
    );
  }

  static final Map<String, Uint8List> _decodedBase64Cache = {};
  static final Map<String, bool> _fileExistsCache = {};
  static final RegExp _whitespaceRegex = RegExp(r'\s+');

  static bool _cachedFileExists(String path) {
    final cached = _fileExistsCache[path];
    if (cached != null) return cached;
    final exists = File(path).existsSync();
    if (_fileExistsCache.length >= 16) {
      _fileExistsCache.remove(_fileExistsCache.keys.first);
    }
    _fileExistsCache[path] = exists;
    return exists;
  }

  @visibleForTesting
  static void clearFileExistsCache() => _fileExistsCache.clear();

  static Uint8List? _decodeCachedBase64(String url) {
    final cached = _decodedBase64Cache[url];
    if (cached != null) return cached;
    try {
      final base64Data = url.contains(',') ? url.split(',').last : url;
      final cleanB64 = base64Data.replaceAll(_whitespaceRegex, '');
      final bytes = base64Decode(cleanB64);
      if (_decodedBase64Cache.length >= 8) {
        _decodedBase64Cache.remove(_decodedBase64Cache.keys.first);
      }
      _decodedBase64Cache[url] = bytes;
      return bytes;
    } catch (_) {
      return null;
    }
  }

  Widget _buildAvatarImage(String? url, SenThemeTokens tokens) {
    final cachedPx = (radius * 2 * 3).round().clamp(48, 512);
    if (localFile != null) {
      return Image.file(
        localFile!,
        fit: BoxFit.cover,
        width: radius * 2,
        height: radius * 2,
        cacheWidth: cachedPx,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => _buildFallback(tokens),
      );
    }

    if (url != null && url.isNotEmpty) {
      if (url.startsWith('data:image')) {
        final bytes = _decodeCachedBase64(url);
        if (bytes != null) {
          return Image.memory(
            bytes,
            fit: BoxFit.cover,
            width: radius * 2,
            height: radius * 2,
            cacheWidth: cachedPx,
            gaplessPlayback: true,
            errorBuilder: (_, __, ___) => _buildFallback(tokens),
          );
        }
        return _buildFallback(tokens);
      }

      if (url.startsWith('http://') || url.startsWith('https://')) {
        return Image.network(
          url,
          fit: BoxFit.cover,
          width: radius * 2,
          height: radius * 2,
          cacheWidth: cachedPx,
          gaplessPlayback: true,
          loadingBuilder: (ctx, child, progress) {
            if (progress == null) return child;
            return Container(
              color: AppColors.dividerLight,
              child: const Center(
                child: CupertinoActivityIndicator(radius: 10),
              ),
            );
          },
          errorBuilder: (_, __, ___) => _buildFallback(tokens),
        );
      }

      if (_cachedFileExists(url)) {
        final file = File(url);
        return Image.file(
          file,
          fit: BoxFit.cover,
          width: radius * 2,
          height: radius * 2,
          cacheWidth: cachedPx,
          gaplessPlayback: true,
          errorBuilder: (_, __, ___) {
            _fileExistsCache.remove(url);
            return _buildFallback(tokens);
          },
        );
      }
    }

    return _buildFallback(tokens);
  }

  Widget _buildFallback(SenThemeTokens tokens) {
    return Container(
      width: radius * 2,
      height: radius * 2,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: [
            tokens.balanceCardColors[0],
            tokens.balanceCardColors[1],
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(
          color: tokens.accentGlow.withValues(alpha: 0.35),
          width: 0.5,
        ),
      ),
      child: Center(
        child: Icon(
          CupertinoIcons.person_crop_circle_fill,
          size: radius * 1.1,
          color: Color.lerp(tokens.accentGlow, Colors.white, 0.35),
        ),
      ),
    );
  }
}
