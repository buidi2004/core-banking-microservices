# BÁO CÁO PHÂN TÍCH NGUYÊN NHÂN MOBILE LAG

> **Ứng dụng:** Sen Hồng Bank (`mobile/`, Flutter)
> **Ngày lập:** 07/12/2026
> **Phạm vi:** Toàn bộ `mobile/lib` + cấu hình build Android + script chạy
> **Phương pháp:** Rà soát tĩnh mã nguồn, đối chiếu tài liệu package `liquid_glass_widgets 1.22.0`, đối chiếu `mobile/docs/`
> **Tính chất:** Báo cáo chẩn đoán. **Không sửa mã nguồn.** Thứ tự ưu tiên là giả thuyết dựa trên bằng chứng tĩnh, cần xác nhận bằng profiler (mục 5).

---

## 0. Kết luận nhanh (TL;DR)

1. **Nghi phạm số 1 là chi phí render của lớp kính (Liquid Glass), không phải logic nghiệp vụ.** App dùng `GlassQuality.premium` cho thanh tab và 64 nút back, cộng thêm 30 chỗ `BackdropFilter` viết tay. Đây là các hiệu ứng GPU đắt, đặc biệt khi nội dung phía sau cuộn.
2. **`adaptiveQuality` đã được bật** (`mobile/lib/main.dart:59`) — đây là điểm tốt, nhưng cơ chế này **chỉ áp cho widget của package**, không áp cho các `BackdropFilter` viết tay. Ngoài ra package ghi rõ đây là cờ **experimental**.
3. **Thanh tab premium nằm trên vùng nội dung cuộn** — đúng vào trường hợp package khuyến cáo *không* dùng premium. Đây là nguồn jank phổ biến nhất của các app Flutter theo phong cách iOS 26.
4. **Nền shader động toàn màn hình mặc định đang TẮT** (`useMeshBackground = false`), nên không phải nguyên nhân mặc định. Nhưng nếu người dùng bật "nền mesh" trong Cài đặt, nó sẽ là nguyên nhân rất nặng vì chạy 30 fps phía sau mọi lớp kính.
5. **Một phần lớn cảm giác "lag" có thể đến từ môi trường đo:** `mobile/run.sh` mặc định chạy `flutter run` = **debug mode**; emulator hoặc Chrome web càng tệ hơn. Phải đo bằng **profile/release trên máy thật** trước khi kết luận.

---

## 1. Bối cảnh kỹ thuật

| Hạng mục | Giá trị |
|---|---|
| Số file Dart | 178 file, ~4.4 MB source |
| UI toolkit | Flutter + `liquid_glass_widgets 1.22.0` |
| Theme kính | `GlassThemeData.ios26()` (`mobile/lib/core/theme/app_theme.dart:454`) |
| Adaptive quality | **Bật** (`mobile/lib/main.dart:59`) |
| Nền mặc định | Ảnh tĩnh `glass_background_pattern.png` (mesh động là opt-in) |
| Tabs | `StatefulShellRoute` + `GlassScaffold` + `GlassTabBar.bottom(quality: premium)` |
| Asset | ~29 MB, riêng `mobile/assets/images` ~25 MB |
| Build release | `isMinifyEnabled = true`, `isShrinkResources = true` |

---

## 2. Bảng xếp hạng nguyên nhân

| # | Nguyên nhân | Mức độ | Khả năng gây lag | Bằng chứng chính |
|---|---|---|---|---|
| 1 | `GlassQuality.premium` cho tab bar/back button + backdrop cuộn phía sau | **P0** | Rất cao | `main_tabs_screen.dart:109`, `glass_back_button.dart:87` |
| 2 | `BackdropFilter` viết tay, sigma lớn (16–36), ngoài vùng adaptive | **P0** | Cao | 13 file, 30 chỗ; `green_sm_settings_screen.dart:355`, `vietlott_screen.dart:101`, `terms_of_service_screen.dart:649` |
| 3 | Đo trên debug build / emulator / web | **P0** | Rất cao (kết quả sai lệch) | `mobile/run.sh:86` chạy `flutter run` |
| 4 | Nền mesh shader động (nếu bật) | P1 | Rất cao khi bật | `theme_mesh_background.dart:125-129` (ticker 30 fps) |
| 5 | Ảnh/asset lớn, decode & precache | P1 | Trung bình–cao | 6.2 MB PNG, banner ~1 MB, precache 1080/1280 (`main.dart:138-172`) |
| 6 | Timer/Animation chạy liên tục ở từng màn | P1 | Trung bình (theo màn) | `vua_xo_so_screen.dart:208` (70 ms), `scan_qr_screen.dart:65`, `live_chat_screen.dart:124` |
| 7 | Danh sách/build layout lớn, chưa virtualize hết | P1 | Trung bình | 630 `setState`, 10 `shrinkWrap`, 0 `itemExtent`, nhiều `SingleChildScrollView` |
| 8 | Cold start: 10 future await trước `runApp` + splash 2.8 s + shader compile | P1 | Cao với "lag lúc mở app" | `main.dart:30-51`, `splash_screen.dart:42` |
| 9 | Polling mạng / probe gateway / timeout | P2 | Trung bình (lag cảm giác) | `live_chat_screen.dart:124`, `dio_client.dart:207-227` |
| 10 | `StatefulShellRoute` giữ tab cũ sống, timer vẫn chạy | P2 | Thấp–trung bình | `app_router.dart:157`, timer carousel |
| 11 | Theme animation 420 ms toàn app | P2 | Thấp | `main.dart` `themeAnimationDuration` |

---

## 3. Chi tiết từng nguyên nhân

### 3.1. Liquid Glass premium + nội dung cuộn phía sau (P0)

**Bằng chứng:**

- `mobile/lib/presentation/screens/shell/main_tabs_screen.dart:109`
  ```dart
  quality: GlassQuality.premium,
  maskingQuality: MaskingQuality.off,
  ```
- `mobile/lib/presentation/widgets/glass_back_button.dart:87`
  ```dart
  quality: GlassQuality.premium,
  ```
  64 lần gọi `GlassBackButton` trong app, tức gần như màn nào cũng có một lớp kính premium.
- `mobile/lib/core/theme/app_theme.dart:454-461`: theme `GlassThemeData.ios26()` — preset này mặc định đẩy `GlassTabBar`/`GlassAppBar` lên premium.

**Cơ chế gây lag:**

Theo chính tài liệu package (`GlassQuality` enum):

- `premium` dùng **full LiquidGlass shader + texture capture + paraxial lens + chromatic aberration**.
- `standard` là shader nhẹ, nhanh hơn nhiều.
- `premium` được khuyến cáo **chỉ dùng cho bề mặt tĩnh**, trên thiết bị **iPhone 13/A15 hoặc Pixel 6/Tensor G1 trở lên**.
- Package ghi rõ: *"May not render correctly in scrollable contexts"* và *"On pre-A15 devices, sustained animations at this quality may exceed GPU budget"*.

Thanh tab là widget tĩnh, nhưng **backdrop của nó là nội dung đang cuộn**. Mỗi frame cuộn, thanh tab phải lấy mẫu lại backdrop và chạy shader khúc xạ. Đây là chi phí đắt nhất và lặp lại liên tục — đúng lúc người dùng cảm nhận lag rõ nhất (vuốt trang chủ, danh sách giao dịch).

**Vì sao `adaptiveQuality: true` chưa đủ:**

- Cơ chế adaptive của package khởi tạo ở `standard`, benchmark ~180 frame (~3 giây), rồi có thể **nâng lên premium** nếu máy vượt ngưỡng.
- Khi đã premium, nó chỉ hạ cấp khi P95 vượt **1.5× frame budget trong 3 cửa sổ liên tiếp** — tức có độ trễ nhất định.
- Nhiều máy Android tầm trung (Snapdragon 6/7, Dimensity cũ) có thể "qua bài test tĩnh" nhưng **không giữ nổi premium khi cuộn**, dẫn tới chu kỳ: premium → tụt frame → vài cửa sổ sau mới hạ standard.
- `adaptiveQuality` là cờ **experimental** do chính package ghi chú.

**Kết luận:** đây là nguyên nhân khả dĩ nhất cho lag khi cuộn/chuyển tab trên máy thật tầm trung. Cần đo để xác nhận (mục 5).

---

### 3.2. `BackdropFilter` viết tay, blur sigma lớn, nằm ngoài cơ chế adaptive (P0)

**Bằng chứng:** 13 file dùng `BackdropFilter`/`ImageFilter.blur`, tổng 30 chỗ. Các vị trí đáng chú ý:

| File | Dòng | Sigma | Ghi chú |
|---|---:|---:|---|
| `main.dart` | 278 | 30 | Privacy blur khi app vào background — không ảnh hưởng lúc dùng bình thường |
| `ios_liquid_glass_tab_bar.dart` | 430, 495 | 36 | Widget custom; nếu còn dùng là rất nặng |
| `green_sm_settings_screen.dart` | 355 | 24 | Màn cài đặt |
| `vietlott_screen.dart` | 101 | 18 | Màn trò chơi |
| `terms_of_service_screen.dart` | 649 | 16 | Màn điều khoản |
| `glass_over_image.dart` | 219-220 | tham số | Bề mặt kính trên ảnh, 3 usage |
| `motion_effects.dart` | 410-411 | 14 mặc định | `SoftFrostedGlassPanel`, 3 usage |

**Cơ chế:** `BackdropFilter` buộc engine tạo **offscreen render pass**, đọc lại backdrop, làm mờ rồi composite. Khi đặt trên nội dung cuộn hoặc trên nền có animation, chi phí lặp lại mỗi frame. Nhiều lớp blur lồng nhau = nhiều pass = tăng overdraw và nhiệt máy.

**Điểm quan trọng:** `GlassAdaptiveScope` của package **không quản lý** các `BackdropFilter` viết tay này. Vì vậy dù adaptive hạ quality, các màn như `green_sm_settings`, `vietlott`, `terms` vẫn chạy blur ở sigma cố định.

**Đối chiếu tích cực:** danh sách giao dịch đã dùng `GlassCard(quality: GlassQuality.standard)` kèm `RepaintBoundary` (`transaction_history_screen.dart:660-665`) — đây là cách làm đúng.

---

### 3.3. Nền shader động toàn màn hình (P1, chỉ khi bật)

**Bằng chứng:** `mobile/lib/presentation/widgets/theme_mesh_background.dart:125-129`

```dart
_ticker = createTicker((elapsed) {
  ...
  if (_lastTickUs != 0 && nowUs - _lastTickUs < 32000) return;
  ...
});
```

- Ticker giới hạn ~30 fps, chạy `FragmentShader` full-screen.
- Mặc định `useMeshBackground = false` (`app_theme_notifier.dart:22`), nên app dùng **ảnh tĩnh** và không chạy ticker.
- Nếu người dùng bật "nền mesh" trong Cài đặt, mỗi frame nền đổi → **mọi lớp kính phía trên phải lấy mẫu lại backdrop** → tăng mạnh chi phí GPU, kể cả khi màn hình đứng yên.
- Việc `main.dart:50` prewarm `theme_mesh.frag` là tốt cho lần đầu bật, nhưng không loại bỏ chi phí chạy liên tục.

**Khuyến nghị điều tra:** kiểm tra cài đặt theme của người dùng/test device. Nếu đang bật mesh, đây có thể là nguyên nhân số 1.

---

### 3.4. Ảnh và asset (P1)

**Số liệu:**

- `mobile/assets` ~29 MB; `assets/images` ~25 MB.
- Một file PNG **6.2 MB**: `assets/images/Gemini_Generated_Image_pk849upk849upk84.png`.
- Nhiều banner 0.4–1.0 MB: `du_lich_viet_nam_popup.png` (1.02 MB), `senbank_logo.png` (0.99 MB), `senbank_hero_banner.jpg` (0.96 MB), v.v.
- 46 chỗ `Image.asset`, 91 chỗ có `cacheWidth`/`cacheHeight` → **phần lớn đã decode đúng kích thước**, đây là điểm tốt.
- Tuy nhiên `main.dart:138-172` precache 4 ảnh với chiều rộng **720 / 384 / 1080 / 1280** ngay sau frame đầu. Trên máy yếu, decode ảnh 1080–1280 px có thể gây khựng đúng lúc splash vừa biến mất.
- Một số asset lớn không thấy tham chiếu trực tiếp trong `lib` (ví dụ `banking_card.png`, `banner_car_loan_driver.png`, `vietnam_danang_golden_bridge.jpg`). Chúng không làm chậm FPS nhưng làm APK nặng, tăng thời gian cài/đọc.

**Cơ chế:** decode ảnh chạy trên UI/raster pipeline; ảnh càng lớn, thời gian decode càng lâu. Nếu ảnh được dùng ở nhiều nơi với `cacheWidth` khác nhau, cache bị phân mảnh và decode lại.

---

### 3.5. Timer và animation chạy liên tục (P1, theo màn)

| File | Dòng | Chu kỳ | Tác động |
|---|---:|---|---|
| `vua_xo_so_screen.dart` | 208 | **70 ms** (~14 setState/giây) | Quay số mô phỏng; jank rõ nếu màn đang mở |
| `scan_qr_screen.dart` | 65 | `repeat(reverse: true)` | Laser 60 fps + camera preview |
| `nfc_reader_screen.dart` | 213 | `repeat(reverse: true)` | Pulse NFC |
| `live_chat_screen.dart` | 124 | 4 s | Poll mạng + setState + scroll |
| `promotions_screen.dart` | 350 | 4 s | Banner tự chuyển |
| `promotion_category_screen.dart` | 495 | 6 s | Banner tự chuyển |
| `vietnam_destination_carousel.dart` | 81 | 5 s | Carousel |
| `reset_password_screen.dart` | 48 | 1 s | Đếm ngược OTP |
| `animated_hint_ticker.dart` | 51 | 3.5 s | Placeholder tìm kiếm |

Bản thân từng timer không gây lag toàn app, nhưng khi trùng với màn nhiều kính (promotions, vietlott, live chat) thì tạo jank cục bộ. Đáng chú ý `vua_xo_so` dùng `setState` toàn màn 14 lần/giây.

---

### 3.6. Build/layout và danh sách (P1)

**Số liệu:**

- **630** lời gọi `setState`.
- **32** `AnimationController`, **24** `AnimatedBuilder`.
- **27** `ListView`, nhưng chỉ **12** là `ListView.builder`; 15 chỗ còn lại dựng toàn bộ children.
- **10** `shrinkWrap: true`, **0** `itemExtent`/`prototypeItem`.
- **68** `SingleChildScrollView`.
- Nhiều file rất lớn: `nfc_reader_screen.dart` 137 KB, `promotions_screen.dart` 132 KB, `van_so_games.dart` 105 KB, `cards_screen.dart` 96 KB, `home_screen.dart` 1.171 dòng.

**Cơ chế:** `SingleChildScrollView` + `Column`/`ListView(children: ...)` dựng và layout toàn bộ nội dung, kể cả phần ngoài màn hình. Với màn dài (thông báo, khuyến mãi, chi tiết), chi phí build/layout tăng theo độ dài. `shrinkWrap: true` trong `CustomScrollView` càng làm layout đo lại nhiều lần.

**Điểm tích cực:** Home dùng `CustomScrollView` + `SliverToBoxAdapter`, `GridView.builder` với số item nhỏ (4–8), `RepaintBoundary` ở các khối lớn, nên không phải nguyên nhân chính.

---

### 3.7. Cold start / "lag lúc mở app" (P1)

**Bằng chứng:**

`mobile/lib/main.dart:30-51` — trước khi `runApp` phải chờ **10 future**:

1. `DioClient.initSavedGateway()` (SharedPreferences)
2. `UserAvatarNotifier.init()` (secure storage, có thể 2 lần đọc)
3. `HeroBannerNotifier.init()`
4. `LoginBackgroundNotifier.init()`
5. `AppThemeNotifier.init()`
6. `AppSecureStorage.safeReadMany` — **7 key** qua KeyStore/IPC
7. `LiquidGlassWidgets.initialize(...)`
8. `SplashScreen.prewarmShader()` — compile `splash_aura.frag`
9. `ThemeMeshBackground.prewarmShader()` — compile `theme_mesh.frag`
10. (song song trong `Future.wait`)

Sau đó splash chạy cố định **2.800 ms** (`splash_screen.dart:42`) trước khi điều hướng. Trong splash còn 4 `CustomPaint` + shader + animation.

**Hệ quả:** người dùng thấy màn hình native/trắng lâu hơn, rồi splash 2.8 s, rồi có thể khựng thêm khi precache ảnh 1080/1280. Đây là "lag" cảm giác, khác với jank khi cuộn.

---

### 3.8. Mạng, polling và probe gateway (P2)

- `dio_client.dart:207-227`: sau frame đầu, app probe localhost; nếu không thấy thì gọi GitHub `cloud-endpoint.json` với timeout 3 s, rồi probe tiếp gateway.
- Timeout cấu hình 3.5 s / 3 s / 15 s tùy client (`dio_client.dart:158-159, 235-236, 315-317`).
- `live_chat` poll 4 s/lần.
- `auth_interceptor.dart:111,192` tạo `Dio` mới khi refresh token.

Nếu backend local tắt hoặc dùng Codespaces, các màn hình sẽ chờ lâu, loading skeleton quay lâu → người dùng cảm nhận "lag". Đây là lag do mạng, không phải render.

---

### 3.9. Môi trường đo (P0 — dễ gây kết luận sai)

**Bằng chứng:** `mobile/run.sh:86` chạy `flutter run "$@"` — mặc định là **debug mode**.

Trong debug mode:

- Dart chạy JIT, không AOT.
- Assertions bật.
- Shader/Impeller có thể biên dịch lại.
- `--trace-skia`/DevTools càng làm chậm.

Ngoài ra:

- **Emulator** (đặc biệt x86 không GPU) chạy shader kính rất chậm.
- **Flutter Web** (`flutter run -d chrome`) còn chậm hơn vì không có Impeller tối ưu như native.
- Máy thật tầm trung/120 Hz: khung hình budget 8.3 ms, khó giữ premium.

**Khuyến nghị:** chỉ đánh giá lag bằng **profile mode** hoặc **APK release** trên máy thật. `mobile/run.sh` đã có lệnh build release APK (menu 8 / `cmd_apk`).

---

### 3.10. `StatefulShellRoute` giữ tab sống (P2)

`app_router.dart:157` dùng `StatefulShellRoute` với 4 branch. GoRouter mặc định giữ các branch đã mở trong `IndexedStack`:

- Tab không active vẫn nằm trong cây widget.
- `TickerMode` **không tự tắt** cho branch ẩn.
- Các `Timer.periodic` (carousel khuyến mãi 4 s, danh mục 6 s) vẫn chạy sau khi rời tab.
- `IndexedStack` không paint tab ẩn, nhưng vẫn layout và vẫn chạy ticker/timer.

Tác động thấp hơn các mục trên, nhưng cộng dồn khi người dùng đã đi qua nhiều tab.

---

## 4. Những gì ĐÃ tối ưu tốt (không nên quy oan)

Báo cáo cần ghi nhận các điểm sau để tránh "sửa" những thứ vốn đã đúng:

| Hạng mục | Bằng chứng |
|---|---|
| `RepaintBoundary` | 84 chỗ, bọc hero, banner, list item, tab bar |
| `cacheWidth`/`cacheHeight` cho ảnh | 91 chỗ; home, banner, service icon đều có |
| Prewarm shader | `main.dart:49-50`; splash + theme mesh |
| Precache ảnh đúng kích thước đích | `main.dart:138-172` |
| Font bundle cục bộ | `pubspec.yaml` — không dùng GoogleFonts runtime |
| `const` | 7.931 chỗ |
| JSON decode isolate | `BackgroundDecoder` dùng `compute` cho response mạng |
| Adaptive quality | `adaptiveQuality: true` (`main.dart:59`) |
| Reduced motion / high contrast | `AppMotion` xử lý accessibility |
| Page transition | chỉ dùng transform, không fade toàn màn (tránh resample glass) |
| Mesh ticker | giới hạn 30 fps, tự dừng khi keyboard/mất focus/reduce motion |
| Back button | dùng `GlassBackdropGroup` để tránh layer 44×44 bị cắt |
| Transaction list | `GlassQuality.standard` thay vì premium |

**Kết luận mục 4:** codebase đã được tối ưu khá kỹ. Vấn đề còn lại chủ yếu là **ngân sách GPU của hiệu ứng kính** và **môi trường đo**, không phải lỗi sơ đẳng.

---

## 5. Cách xác nhận trong ~15 phút (không sửa code)

### 5.1. Đo đúng chế độ

```bash
cd mobile
flutter run --profile -d <device-id>     # profile mode
# hoặc cài APK release:
./run.sh            # chọn menu 8 (build APK release)
```

So sánh 3 trường hợp: debug / profile / release. Nếu profile/release mượt hơn hẳn → nguyên nhân là môi trường đo.

### 5.2. DevTools Performance

Mở DevTools → **Performance**, record 10 giây khi:

1. Cuộn Trang chủ từ trên xuống dưới.
2. Chuyển tab Trang chủ ↔ Thẻ ↔ Ưu đãi.
3. Mở danh sách giao dịch và cuộn.
4. Mở Cài đặt, bật/tắt "nền mesh".

Đọc kết quả:

- **Raster thread > 16 ms** (hoặc > 8.3 ms ở 120 Hz) → nghẽn GPU: kính, blur, shader, ảnh lớn.
- **UI thread > 16 ms** → nghẽn build/layout: `setState`, list không virtualize, build method lớn.
- Nếu cả hai thấp nhưng vẫn cảm giác lag → vấn đề input/gesture hoặc mạng.

### 5.3. `gfxinfo` trên Android

```bash
adb shell dumpsys gfxinfo com.senhong.sen_hong_bank reset
# thao tác 10 giây
adb shell dumpsys gfxinfo com.senhong.sen_hong_bank
```

Xem `Janky frames`, `50th/90th/95th/99th percentile`. Nếu 90th percentile > 16 ms → xác nhận jank thật.

### 5.4. A/B bằng accessibility (không sửa code)

- Bật **Remove animations / Reduce motion** trên Android → app sẽ giảm animation (`AppMotion`).
- Bật **High contrast** → `SoftFrostedGlassPanel` chuyển sang bề mặt đục, bỏ blur.
- Nếu mượt hơn rõ → xác nhận nguyên nhân là animation/blur.

### 5.5. A/B bằng cài đặt theme

- Tắt "nền mesh" nếu đang bật.
- Đổi theme preset khác (nếu có preset nhẹ hơn).
- Nếu mượt hơn → xác nhận shader nền.

### 5.6. So sánh thiết bị

- Emulator vs máy thật tầm trung vs máy cao cấp.
- Nếu chỉ emulator lag → không phải bug app.

---

## 6. Backlog khuyến nghị (chỉ mô tả, không code)

### P0 — nên làm trước

1. **Hạ quality thanh tab khi cuộn xuống, chỉ premium khi đứng yên/idle.** Package đã có cơ chế quality theo ngữ cảnh; áp dụng `standard` cho tab bar trong lúc scroll là cách giảm jank mạnh nhất.
2. **Đưa các `BackdropFilter` viết tay vào cơ chế adaptive hoặc thay bằng `GlassQuality.standard`/`minimal`.** Ưu tiên: `green_sm_settings`, `vietlott`, `terms_of_service`, `glass_over_image`, `SoftFrostedGlassPanel`.
3. **Đo lại trên profile/release + máy thật** trước khi tối ưu tiếp. Ghi lại số liệu baseline.
4. **Xác nhận `GlassBackButton` premium có thực sự cần** cho 64 màn; nút back là bề mặt nhỏ, có thể dùng `standard` mà gần như không khác biệt thị giác.

### P1 — nên làm

5. **Giảm/loại bỏ shader nền động ở máy yếu**, hoặc chỉ chạy khi màn hình thực sự cần; cân nhắc tắt mặc định và cảnh báo khi bật.
6. **Nén/chuẩn hóa asset**: chuyển PNG lớn sang WebP, resize banner theo kích thước hiển thị, xóa asset không dùng. Mục tiêu giảm 25 MB xuống dưới 10–12 MB.
7. **Giảm precache 1080/1280** xuống kích thước hiển thị thực tế; tránh decode ảnh lớn ngay sau splash.
8. **Virtualize các danh sách dài**: thay `SingleChildScrollView + Column` bằng `ListView.builder`/`SliverList`, thêm `itemExtent`/`prototypeItem` khi chiều cao cố định.
9. **Tạm dừng timer/ticker ở tab ẩn và khi app background**: carousel, banner, live chat.
10. **Giảm tần suất poll live chat** hoặc dùng STOMP thuần thay vì poll 4 s.

### P2 — cân nhắc

11. Rút gọn các file màn hình quá lớn (137 KB, 132 KB) thành widget con để dễ kiểm soát rebuild.
12. Rà soát `setState` trong các màn lớn, thay bằng `ValueListenableBuilder`/`Bloc` cho phần thay đổi cục bộ.
13. Đo lại cold start; cân nhắc chuyển bớt init không cần thiết ra sau frame đầu.
14. Kiểm tra lại `StatefulShellRoute` có thể dùng `TickerMode` cho branch ẩn.

---

## 7. Phụ lục số liệu

| Chỉ số | Giá trị |
|---|---:|
| File Dart | 178 |
| Dung lượng `mobile/lib` | ~4.4 MB |
| `BackdropFilter`/`ImageFilter.blur` | 30 chỗ / 13 file |
| Sigma blur lớn nhất | 36 |
| `GlassBackButton` | 64 usage, `quality: premium` |
| `quality: GlassQuality.standard` | 108 chỗ |
| `quality: GlassQuality.premium` | 15 chỗ |
| `setState` | 630 |
| `AnimationController` | 32 |
| `AnimatedBuilder` | 24 |
| `Timer.periodic` | 8 |
| `.repeat()` | 4 |
| `ListView` / `ListView.builder` | 27 / 12 |
| `SingleChildScrollView` | 68 |
| `shrinkWrap: true` | 10 |
| `itemExtent`/`prototypeItem` | 0 |
| `RepaintBoundary` | 84 |
| `const` | 7.931 |
| Asset | ~29 MB |
| Ảnh lớn nhất | 6.2 MB PNG |
| Splash | 2.800 ms |
| Precache ảnh | 720 / 384 / 1080 / 1280 px |
| Timeout mạng | 3.5 s / 3 s / 15 s |

---

## 8. Giới hạn của báo cáo

- Đây là **phân tích tĩnh**, chưa có số đo `flutter run --profile`, DevTools timeline hay `gfxinfo` từ thiết bị thật. Thứ tự ưu tiên có thể thay đổi sau khi đo.
- Không kết luận được màn nào lag nặng nhất nếu không có trace.
- Một số widget có thể là code cũ/không còn dùng (`IOSLiquidGlassTabBar`, `FloatingGlassBottomBar`); cần xác nhận bằng call-site trước khi tối ưu.
- Báo cáo không bao gồm backend/network latency thực tế; nếu backend chậm, cảm giác lag sẽ tăng dù render ổn.

---

## 9. Kết luận

Nếu phải chọn **một nguyên nhân duy nhất**, đó là **chi phí GPU của Liquid Glass premium (tab bar + back button) khi backdrop cuộn**, cộng với **các `BackdropFilter` viết tay sigma lớn không được adaptive quản lý**. Đây là kiến trúc đúng về thẩm mỹ nhưng đắt về hiệu năng trên Android tầm trung.

Nếu phải chọn **một hành động duy nhất trước khi sửa code**, đó là **đo lại bằng profile/release trên máy thật** — vì rất có thể một phần lớn "lag" hiện tại đến từ debug mode/emulator, và mọi tối ưu tiếp theo sẽ sai mục tiêu nếu baseline không đúng.
