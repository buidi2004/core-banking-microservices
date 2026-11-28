import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:sen_hong_bank/core/theme/app_colors.dart';
import 'package:sen_hong_bank/core/utils/currency_formatter.dart';
import 'package:sen_hong_bank/data/datasources/remote/api_response.dart';
import 'package:sen_hong_bank/data/datasources/remote/bill_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/wallet_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/wallet_transaction_remote_datasource.dart';
import 'package:sen_hong_bank/presentation/widgets/custom_pin_numpad.dart';
import 'package:sen_hong_bank/presentation/widgets/qd2345_biometric_helper.dart';

/// Màn hình Đặt vé máy bay — Vietnam Airlines, Vietjet, Bamboo.
///
/// Luồng chuẩn ngân hàng:
///  1. Chọn loại hành trình (một chiều / khứ hồi) + hạng ghế.
///  2. Chọn hạng vé (Tiết kiệm / Linh hoạt / Thương gia) với điều kiện hoàn hủy.
///  3. Xem bảng giá minh bạch: giá vé, thuế & phí sân bay, bảo hiểm, tổng.
///  4. Xác thực PIN 6 số (+ FaceMatch QĐ 2345 nếu ngưỡng) rồi mới trừ ví.
class FlightBookingScreen extends StatefulWidget {
  const FlightBookingScreen({super.key});

  @override
  State<FlightBookingScreen> createState() => _FlightBookingScreenState();
}

class _FlightBookingScreenState extends State<FlightBookingScreen> {
  String _fromAirportCode = 'SGN';
  String _fromCity = 'TP. Hồ Chí Minh';
  String _toAirportCode = 'HAN';
  String _toCity = 'Hà Nội';

  DateTime _departureDate = DateTime.now().add(const Duration(days: 3));
  DateTime _returnDate = DateTime.now().add(const Duration(days: 7));

  bool _roundTrip = false;
  int _adults = 1;
  int _children = 0;
  int _infants = 0;

  int _airlineFilter = 0; // 0: Tất cả, 1: VNA, 2: Vietjet, 3: Bamboo
  int _cabinFilter = 0; // 0: Tất cả, 1: Phổ thông, 2: Thương gia

  double _walletBalance = 0;
  bool _walletLoaded = false;

  final List<Map<String, dynamic>> _flights = const [
    {
      'airline': 'Vietnam Airlines',
      'logo': '🇻🇳',
      'flightNo': 'VN-242',
      'departTime': '06:00',
      'arriveTime': '08:15',
      'duration': '2h 15m',
      'aircraft': 'Airbus A321neo',
      'basePrice': 1450000,
      'cabin': 'economy',
      'baggage': '23kg ký gửi + 12kg xách tay',
    },
    {
      'airline': 'Vietnam Airlines',
      'logo': '🇻🇳',
      'flightNo': 'VN-7216',
      'departTime': '09:30',
      'arriveTime': '11:45',
      'duration': '2h 15m',
      'aircraft': 'Boeing 787-9',
      'basePrice': 1890000,
      'cabin': 'economy',
      'baggage': '23kg ký gửi + 12kg xách tay',
    },
    {
      'airline': 'Bamboo Airways',
      'logo': '🎋',
      'flightNo': 'QH-204',
      'departTime': '11:15',
      'arriveTime': '13:25',
      'duration': '2h 10m',
      'aircraft': 'Airbus A320neo',
      'basePrice': 1320000,
      'cabin': 'economy',
      'baggage': '20kg ký gửi + 7kg xách tay',
    },
    {
      'airline': 'Vietjet Air',
      'logo': '✈️',
      'flightNo': 'VJ-182',
      'departTime': '14:20',
      'arriveTime': '16:30',
      'duration': '2h 10m',
      'aircraft': 'Airbus A321',
      'basePrice': 980000,
      'cabin': 'economy',
      'baggage': '7kg xách tay',
    },
    {
      'airline': 'Vietnam Airlines',
      'logo': '🇻🇳',
      'flightNo': 'VN-280',
      'departTime': '18:00',
      'arriveTime': '20:15',
      'duration': '2h 15m',
      'aircraft': 'Boeing 787-9',
      'basePrice': 2250000,
      'cabin': 'business',
      'baggage': '32kg ký gửi + Phòng chờ VIP',
    },
    {
      'airline': 'Vietjet Air',
      'logo': '✈️',
      'flightNo': 'VJ-506',
      'departTime': '20:45',
      'arriveTime': '22:55',
      'duration': '2h 10m',
      'aircraft': 'Airbus A330',
      'basePrice': 2150000,
      'cabin': 'business',
      'baggage': '32kg ký gửi + Phòng chờ SkyBoss',
    },
  ];

  int get _totalPassengers => _adults + _children + _infants;
  int get _legs => _roundTrip ? 2 : 1;

  @override
  void initState() {
    super.initState();
    _loadWallet();
  }

  Future<void> _loadWallet() async {
    try {
      final wallet = await WalletRemoteDataSource().getMyWallet();
      if (!mounted) return;
      setState(() {
        _walletBalance = wallet.balance;
        _walletLoaded = true;
      });
    } catch (_) {
      if (mounted) setState(() => _walletLoaded = true);
    }
  }

  void _swapAirports() {
    HapticFeedback.selectionClick();
    setState(() {
      final tmpCode = _fromAirportCode;
      final tmpCity = _fromCity;
      _fromAirportCode = _toAirportCode;
      _fromCity = _toCity;
      _toAirportCode = tmpCode;
      _toCity = tmpCity;
    });
  }

  Future<void> _pickDate({required bool isReturn}) async {
    final now = DateTime.now();
    final first = isReturn ? _departureDate : now;
    final initial = isReturn ? _returnDate : _departureDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(first) ? first : initial,
      firstDate: first,
      lastDate: now.add(const Duration(days: 365)),
      helpText: isReturn ? 'Chọn ngày về' : 'Chọn ngày đi',
      cancelText: 'Hủy',
      confirmText: 'Chọn',
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isReturn) {
        _returnDate = picked;
        if (_returnDate.isBefore(_departureDate)) {
          _returnDate = _departureDate.add(const Duration(days: 1));
        }
      } else {
        _departureDate = picked;
        if (_returnDate.isBefore(_departureDate)) {
          _returnDate = _departureDate.add(const Duration(days: 3));
        }
      }
    });
  }

  Future<void> _pickPassengers() async {
    final result = await showModalBottomSheet<_PaxSelection>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _PassengerSheet(
        adults: _adults,
        children: _children,
        infants: _infants,
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      _adults = result.adults;
      _children = result.children;
      _infants = result.infants;
    });
  }

  List<Map<String, dynamic>> get _filteredFlights {
    var list = _flights;
    if (_airlineFilter == 1) {
      list = list
          .where((f) => (f['airline'] as String).contains('Vietnam Airlines'))
          .toList();
    } else if (_airlineFilter == 2) {
      list = list
          .where((f) => (f['airline'] as String).contains('Vietjet'))
          .toList();
    } else if (_airlineFilter == 3) {
      list = list
          .where((f) => (f['airline'] as String).contains('Bamboo'))
          .toList();
    }
    if (_cabinFilter == 1) {
      list = list.where((f) => f['cabin'] == 'economy').toList();
    } else if (_cabinFilter == 2) {
      list = list.where((f) => f['cabin'] == 'business').toList();
    }
    return list;
  }

  // ── Hạng vé (fare family) ────────────────────────────────────────────────

  List<_FareOption> _faresFor(Map<String, dynamic> flight) {
    final base = (flight['basePrice'] as num).toDouble();
    final business = flight['cabin'] == 'business';
    return [
      _FareOption(
        name: business ? 'Thương gia Tiết kiệm' : 'Tiết kiệm',
        tagline: 'Giá tốt nhất',
        pricePerLeg: base,
        baggage: (flight['baggage'] as String?) ?? '7kg xách tay',
        changePolicy: 'Đổi vé: phí 500.000đ + chênh lệch',
        refundPolicy: 'Không hoàn vé',
        mileage: 'Tích 30% dặm',
        accent: const Color(0xFF0F766E),
      ),
      _FareOption(
        name: business ? 'Thương gia Linh hoạt' : 'Linh hoạt',
        tagline: 'Được đổi ngày miễn phí 1 lần',
        pricePerLeg: (base * 1.28).roundToDouble(),
        baggage: business
            ? '32kg ký gửi + 2 kiện xách tay'
            : '23kg ký gửi + 12kg xách tay',
        changePolicy: 'Đổi vé: miễn phí 1 lần, sau đó 300.000đ',
        refundPolicy: 'Hoàn 70% trước 24h khởi hành',
        mileage: 'Tích 80% dặm',
        accent: const Color(0xFF1D4ED8),
        recommended: true,
      ),
      _FareOption(
        name: business ? 'Hạng Nhất' : 'Thương gia',
        tagline: 'Trải nghiệm thượng lưu',
        pricePerLeg: (base * 2.45).roundToDouble(),
        baggage: '32kg ký gửi + Phòng chờ hạng Nhất',
        changePolicy: 'Đổi vé: miễn phí không giới hạn',
        refundPolicy: 'Hoàn 100% trước 24h khởi hành',
        mileage: 'Tích 150% dặm',
        accent: const Color(0xFF7C3AED),
      ),
    ];
  }

  _Booking _buildBooking(Map<String, dynamic> flight, _FareOption fare) {
    return _Booking(
      flight: flight,
      fare: fare,
      fromCode: _fromAirportCode,
      fromCity: _fromCity,
      toCode: _toAirportCode,
      toCity: _toCity,
      departureDate: _departureDate,
      returnDate: _roundTrip ? _returnDate : null,
      adults: _adults,
      children: _children,
      infants: _infants,
      reference:
          'FL${flight['flightNo']}-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
    );
  }

  Future<void> _openFareOptions(Map<String, dynamic> flight) async {
    HapticFeedback.selectionClick();
    final fare = await showModalBottomSheet<_FareOption>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _FareOptionsSheet(
        flight: flight,
        fares: _faresFor(flight),
        passengers: _totalPassengers,
        legs: _legs,
      ),
    );
    if (fare == null || !mounted) return;
    await _openReview(_buildBooking(flight, fare));
  }

  Future<void> _openReview(_Booking booking) async {
    final insurance = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _BookingReviewSheet(
        booking: booking,
        walletBalance: _walletBalance,
        walletLoaded: _walletLoaded,
      ),
    );
    if (insurance == null || !mounted) return;
    await _startPayment(booking, insurance);
  }

  Future<void> _startPayment(_Booking booking, bool insurance) async {
    final amount = booking.breakdown(insurance: insurance).total;
    final txId = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _PinPaymentSheet(
        amount: amount,
        reference: booking.reference,
        onAuthorized: (pin) => _authorize(pin, booking, amount),
      ),
    );
    if (txId == null || !mounted) return;

    final uri = Uri(
      path: '/transfer/result',
      queryParameters: {
        'recipient':
            '${booking.flight['airline']} (${booking.flight['flightNo']})',
        'amount': amount.toStringAsFixed(0),
        'note': 'Thanh toan ve may bay ${booking.flight['flightNo']}',
        'transactionId': txId,
        'status': 'SUCCESS',
      },
    );
    context.go(uri.toString());
  }

  Future<String> _authorize(String pin, _Booking booking, double amount) async {
    final wallet = await WalletRemoteDataSource().getMyWallet();
    await WalletTransactionRemoteDataSource().verifyPin(pin);
    if (!mounted) {
      throw Exception('Phiên giao dịch đã kết thúc. Vui lòng thử lại.');
    }
    final biometricToken = await Qd2345BiometricHelper.verifyIfNeeded(
      context,
      amount: amount,
      dailySpent: wallet.dailySpent,
    );
    final result = await BillRemoteDataSource().pay(
      walletId: wallet.walletId,
      billId: 'FLIGHT-${booking.reference}',
      amount: amount,
      biometricToken: biometricToken,
    );
    return (result['transactionId'] ?? '').toString();
  }

  // ── UI ───────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: AppBar(
        title: const Text(
          'Vé máy bay',
          style: TextStyle(
            color: Color(0xFF0F172A),
            fontSize: 17.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          tooltip: 'Quay lại',
          icon:
              const Icon(CupertinoIcons.chevron_back, color: Color(0xFF0F172A)),
          onPressed: () => context.pop(),
        ),
      ),
      body: Column(
        children: [
          _buildSearchCard(),
          _buildAirlineFilters(),
          const SizedBox(height: 10),
          Expanded(child: _buildFlightList()),
        ],
      ),
    );
  }

  Widget _buildSearchCard() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          // Loại hành trình
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                _tripTypeButton('Một chiều', false),
                _tripTypeButton('Khứ hồi', true),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Điểm đi / điểm đến
          Row(
            children: [
              Expanded(
                child: _airportColumn(
                  label: 'Điểm khởi hành',
                  code: _fromAirportCode,
                  city: _fromCity,
                  alignEnd: false,
                ),
              ),
              Semantics(
                button: true,
                label: 'Đảo điểm đi và điểm đến',
                child: IconButton(
                  tooltip: 'Đảo chiều',
                  icon: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(CupertinoIcons.arrow_right_arrow_left,
                        size: 18, color: Color(0xFF1D4ED8)),
                  ),
                  onPressed: _swapAirports,
                ),
              ),
              Expanded(
                child: _airportColumn(
                  label: 'Điểm đến',
                  code: _toAirportCode,
                  city: _toCity,
                  alignEnd: true,
                ),
              ),
            ],
          ),
          const Divider(height: 22),

          // Ngày bay
          Row(
            children: [
              Expanded(
                child: _infoTile(
                  icon: CupertinoIcons.calendar,
                  label: 'Ngày đi',
                  value: _formatDate(_departureDate),
                  onTap: () => _pickDate(isReturn: false),
                ),
              ),
              if (_roundTrip) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: _infoTile(
                    icon: CupertinoIcons.calendar_badge_plus,
                    label: 'Ngày về',
                    value: _formatDate(_returnDate),
                    onTap: () => _pickDate(isReturn: true),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _infoTile(
                  icon: CupertinoIcons.person_2,
                  label: 'Hành khách',
                  value: _passengerLabel,
                  onTap: _pickPassengers,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _infoTile(
                  icon: CupertinoIcons.airplane,
                  label: 'Hạng ghế',
                  value: _cabinFilter == 2
                      ? 'Thương gia'
                      : (_cabinFilter == 1 ? 'Phổ thông' : 'Tất cả hạng'),
                  onTap: _showCabinPicker,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String get _passengerLabel {
    final parts = <String>[];
    if (_adults > 0) parts.add('$_adults người lớn');
    if (_children > 0) parts.add('$_children trẻ em');
    if (_infants > 0) parts.add('$_infants em bé');
    return parts.join(' · ');
  }

  Widget _tripTypeButton(String label, bool roundTrip) {
    final selected = _roundTrip == roundTrip;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() => _roundTrip = roundTrip);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.06),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color:
                  selected ? const Color(0xFF0F172A) : const Color(0xFF64748B),
            ),
          ),
        ),
      ),
    );
  }

  Widget _airportColumn({
    required String label,
    required String code,
    required String city,
    required bool alignEnd,
  }) {
    return Column(
      crossAxisAlignment:
          alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(color: Color(0xFF64748B), fontSize: 11.5)),
        const SizedBox(height: 2),
        Text(
          code,
          style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A)),
        ),
        Text(
          city,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: alignEnd ? TextAlign.end : TextAlign.start,
          style: const TextStyle(fontSize: 12, color: Color(0xFF475569)),
        ),
      ],
    );
  }

  Widget _infoTile({
    required IconData icon,
    required String label,
    required String value,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 17, color: const Color(0xFF475569)),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: const TextStyle(
                          fontSize: 10.5, color: Color(0xFF64748B))),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F172A)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showCabinPicker() async {
    final picked = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _PickerSheet<int>(
        title: 'Chọn hạng ghế',
        options: const [
          _PickerOption<int>(value: 0, label: 'Tất cả hạng', icon: '✈️'),
          _PickerOption<int>(value: 1, label: 'Phổ thông', icon: '💺'),
          _PickerOption<int>(value: 2, label: 'Thương gia', icon: '🥂'),
        ],
        selected: _cabinFilter,
      ),
    );
    if (picked == null || !mounted) return;
    setState(() => _cabinFilter = picked);
  }

  Widget _buildAirlineFilters() {
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          _airlineChip(0, 'Tất cả các hãng'),
          const SizedBox(width: 8),
          _airlineChip(1, '🇻🇳 Vietnam Airlines'),
          const SizedBox(width: 8),
          _airlineChip(2, '✈️ Vietjet Air'),
          const SizedBox(width: 8),
          _airlineChip(3, '🎋 Bamboo Airways'),
        ],
      ),
    );
  }

  Widget _airlineChip(int index, String label) {
    final selected = _airlineFilter == index;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) {
        HapticFeedback.selectionClick();
        setState(() => _airlineFilter = index);
      },
      selectedColor: const Color(0xFF1E3A8A),
      backgroundColor: Colors.white,
      side: BorderSide(
        color: selected ? const Color(0xFF1E3A8A) : const Color(0xFFE2E8F0),
      ),
      labelStyle: TextStyle(
        color: selected ? Colors.white : const Color(0xFF475569),
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        fontSize: 12.5,
      ),
    );
  }

  Widget _buildFlightList() {
    final flights = _filteredFlights;
    if (flights.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(CupertinoIcons.airplane,
                  size: 48, color: Color(0xFF94A3B8)),
              const SizedBox(height: 12),
              const Text(
                'Không có chuyến bay phù hợp',
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F172A)),
              ),
              const SizedBox(height: 6),
              const Text(
                'Thử đổi hãng bay hoặc hạng ghế để xem thêm lựa chọn.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 14),
              OutlinedButton(
                onPressed: () => setState(() {
                  _airlineFilter = 0;
                  _cabinFilter = 0;
                }),
                child: const Text('Xóa bộ lọc'),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
      physics: const BouncingScrollPhysics(),
      itemCount: flights.length,
      itemBuilder: (ctx, idx) => _buildFlightCard(flights[idx]),
    );
  }

  Widget _buildFlightCard(Map<String, dynamic> f) {
    final basePrice = (f['basePrice'] as num).toDouble();
    final business = f['cabin'] == 'business';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Text(f['logo'] as String, style: const TextStyle(fontSize: 16)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${f['airline']} (${f['flightNo']})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: business
                      ? const Color(0xFFF3E8FF)
                      : const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  business ? 'Thương gia' : 'Phổ thông',
                  style: TextStyle(
                    fontSize: 10.5,
                    color: business
                        ? const Color(0xFF6B21A8)
                        : const Color(0xFF1D4ED8),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(f['departTime'] as String,
                      style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A))),
                  Text(_fromAirportCode,
                      style: const TextStyle(
                          fontSize: 12, color: Color(0xFF64748B))),
                ],
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(f['duration'] as String,
                        style: const TextStyle(
                            fontSize: 11.5, color: Color(0xFF64748B))),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        const Expanded(
                            child: Divider(
                                color: Color(0xFFCBD5E1), thickness: 1.2)),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Icon(
                            _roundTrip
                                ? CupertinoIcons.arrow_left_right
                                : CupertinoIcons.airplane,
                            size: 13,
                            color: const Color(0xFF0F766E),
                          ),
                        ),
                        const Expanded(
                            child: Divider(
                                color: Color(0xFFCBD5E1), thickness: 1.2)),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${f['aircraft']} · Bay thẳng',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 10,
                          color: Color(0xFF0F766E),
                          fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(f['arriveTime'] as String,
                      style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A))),
                  Text(_toAirportCode,
                      style: const TextStyle(
                          fontSize: 12, color: Color(0xFF64748B))),
                ],
              ),
            ],
          ),
          const Divider(height: 20),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Từ ${CurrencyFormatter.formatVND(basePrice * _legs)}',
                      style: const TextStyle(
                        color: Color(0xFF0F766E),
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      _roundTrip
                          ? 'mỗi khách · đã gồm 2 chặng, chưa thuế phí'
                          : 'mỗi khách · chưa gồm thuế phí',
                      style: const TextStyle(
                          fontSize: 10.5, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0F172A),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  elevation: 0,
                  minimumSize: const Size(0, 44),
                ),
                onPressed: () => _openFareOptions(f),
                child: const Text('Chọn vé',
                    style:
                        TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
}

// ── Model ──────────────────────────────────────────────────────────────────

class _FareOption {
  final String name;
  final String tagline;
  final double pricePerLeg;
  final String baggage;
  final String changePolicy;
  final String refundPolicy;
  final String mileage;
  final Color accent;
  final bool recommended;

  const _FareOption({
    required this.name,
    required this.tagline,
    required this.pricePerLeg,
    required this.baggage,
    required this.changePolicy,
    required this.refundPolicy,
    required this.mileage,
    required this.accent,
    this.recommended = false,
  });
}

class _Breakdown {
  final double adultFare;
  final double childFare;
  final double infantFare;
  final double taxes;
  final double insurance;

  const _Breakdown({
    required this.adultFare,
    required this.childFare,
    required this.infantFare,
    required this.taxes,
    required this.insurance,
  });

  double get fareTotal => adultFare + childFare + infantFare;
  double get total => fareTotal + taxes + insurance;
}

class _Booking {
  final Map<String, dynamic> flight;
  final _FareOption fare;
  final String fromCode;
  final String fromCity;
  final String toCode;
  final String toCity;
  final DateTime departureDate;
  final DateTime? returnDate;
  final int adults;
  final int children;
  final int infants;
  final String reference;

  const _Booking({
    required this.flight,
    required this.fare,
    required this.fromCode,
    required this.fromCity,
    required this.toCode,
    required this.toCity,
    required this.departureDate,
    required this.returnDate,
    required this.adults,
    required this.children,
    required this.infants,
    required this.reference,
  });

  int get legs => returnDate == null ? 2 - 1 : 2;
  int get totalPassengers => adults + children + infants;

  _Breakdown breakdown({required bool insurance}) {
    final l = legs.toDouble();
    final adultFare = fare.pricePerLeg * l * adults;
    final childFare = fare.pricePerLeg * 0.75 * l * children;
    final infantFare = fare.pricePerLeg * 0.10 * l * infants;
    // Thuế & phí sân bay: 100.000đ/người lớn & trẻ em + 30.000đ/em bé mỗi chặng.
    final taxes = (100000 * (adults + children) + 30000 * infants) * l;
    // Bảo hiểm chuyến bay: 55.000đ/khách có ghế mỗi chặng.
    final insuranceFee = insurance ? 55000 * (adults + children) * l : 0.0;
    return _Breakdown(
      adultFare: adultFare,
      childFare: childFare,
      infantFare: infantFare,
      taxes: taxes,
      insurance: insuranceFee,
    );
  }

  String get dateLabel {
    String fmt(DateTime d) =>
        '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
    final depart = fmt(departureDate);
    if (returnDate == null) return depart;
    return '$depart – ${fmt(returnDate!)}';
  }

  String get paxLabel {
    final parts = <String>[];
    if (adults > 0) parts.add('$adults người lớn');
    if (children > 0) parts.add('$children trẻ em');
    if (infants > 0) parts.add('$infants em bé');
    return parts.join(' · ');
  }
}

// ── Sheet: chọn hạng vé ────────────────────────────────────────────────────

class _FareOptionsSheet extends StatelessWidget {
  final Map<String, dynamic> flight;
  final List<_FareOption> fares;
  final int passengers;
  final int legs;

  const _FareOptionsSheet({
    required this.flight,
    required this.fares,
    required this.passengers,
    required this.legs,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              '${flight['airline']} · ${flight['flightNo']}',
              style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A)),
            ),
            const SizedBox(height: 2),
            const Text(
              'Chọn hạng vé phù hợp — giá đã tính cho số hành khách đã chọn.',
              style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 14),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: fares.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (ctx, idx) {
                  final fare = fares[idx];
                  final total = fare.pricePerLeg * legs * passengers;
                  return InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => Navigator.pop(ctx, fare),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: fare.recommended
                              ? fare.accent.withOpacity(0.55)
                              : const Color(0xFFE2E8F0),
                          width: fare.recommended ? 1.4 : 1,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  fare.name,
                                  style: const TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFF0F172A)),
                                ),
                              ),
                              if (fare.recommended)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: fare.accent,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: const Text(
                                    'ĐỀ XUẤT',
                                    style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 9,
                                        fontWeight: FontWeight.w800),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(fare.tagline,
                              style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: fare.accent)),
                          const SizedBox(height: 8),
                          _fareDetail(CupertinoIcons.bag, fare.baggage),
                          _fareDetail(CupertinoIcons.arrow_2_circlepath,
                              fare.changePolicy),
                          _fareDetail(CupertinoIcons.arrow_uturn_left,
                              fare.refundPolicy),
                          _fareDetail(CupertinoIcons.star, fare.mileage),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  CurrencyFormatter.formatVND(fare.pricePerLeg),
                                  style: const TextStyle(
                                      fontSize: 12, color: Color(0xFF64748B)),
                                ),
                              ),
                              Text(
                                CurrencyFormatter.formatVND(total),
                                style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF0F766E),
                                    fontFeatures: [
                                      FontFeature.tabularFigures()
                                    ]),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _fareDetail(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Row(
        children: [
          Icon(icon, size: 12, color: const Color(0xFF64748B)),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11.5, color: Color(0xFF334155)),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Sheet: xác nhận & chọn nguồn tiền ──────────────────────────────────────

class _BookingReviewSheet extends StatefulWidget {
  final _Booking booking;
  final double walletBalance;
  final bool walletLoaded;

  const _BookingReviewSheet({
    required this.booking,
    required this.walletBalance,
    required this.walletLoaded,
  });

  @override
  State<_BookingReviewSheet> createState() => _BookingReviewSheetState();
}

class _BookingReviewSheetState extends State<_BookingReviewSheet> {
  bool _insurance = true;
  bool _agreed = false;

  @override
  Widget build(BuildContext context) {
    final booking = widget.booking;
    final breakdown = booking.breakdown(insurance: _insurance);
    final total = breakdown.total;
    final insufficient = widget.walletLoaded && widget.walletBalance < total;
    final canPay = _agreed && !insufficient;

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Xác nhận đặt vé',
              style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A)),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _routeCard(booking),
                    const SizedBox(height: 14),
                    _sectionTitle('Chi tiết giá'),
                    const SizedBox(height: 8),
                    _priceRow(
                      'Vé người lớn × ${booking.adults}',
                      breakdown.adultFare,
                    ),
                    if (booking.children > 0)
                      _priceRow(
                        'Vé trẻ em (75%) × ${booking.children}',
                        breakdown.childFare,
                      ),
                    if (booking.infants > 0)
                      _priceRow(
                        'Vé em bé (10%) × ${booking.infants}',
                        breakdown.infantFare,
                      ),
                    _priceRow(
                      'Thuế & phí sân bay',
                      breakdown.taxes,
                    ),
                    if (_insurance)
                      _priceRow(
                        'Bảo hiểm chuyến bay',
                        breakdown.insurance,
                      ),
                    const Divider(height: 18),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Tổng thanh toán',
                            style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF0F172A)),
                          ),
                        ),
                        Text(
                          CurrencyFormatter.formatVND(total),
                          style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF0F766E),
                              fontFeatures: [FontFeature.tabularFigures()]),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Đã bao gồm thuế, phí sân bay và phí dịch vụ. Không phát sinh thêm.',
                      style:
                          TextStyle(fontSize: 10.5, color: Color(0xFF64748B)),
                    ),
                    const SizedBox(height: 14),

                    // Nguồn tiền
                    _sectionTitle('Nguồn tiền thanh toán'),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFBFDBFE)),
                      ),
                      child: Row(
                        children: [
                          const Icon(CupertinoIcons.creditcard_fill,
                              color: Color(0xFF1D4ED8), size: 22),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Ví Sen Hồng',
                                  style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF0F172A)),
                                ),
                                Text(
                                  widget.walletLoaded
                                      ? 'Khả dụng: ${CurrencyFormatter.formatVND(widget.walletBalance)}'
                                      : 'Đang tải số dư khả dụng…',
                                  style: TextStyle(
                                      fontSize: 11.5,
                                      color: insufficient
                                          ? const Color(0xFFB91C1C)
                                          : const Color(0xFF475569)),
                                ),
                              ],
                            ),
                          ),
                          const Icon(CupertinoIcons.checkmark_seal_fill,
                              color: Color(0xFF0F766E), size: 20),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(CupertinoIcons.info_circle,
                            size: 13, color: Color(0xFF64748B)),
                        const SizedBox(width: 6),
                        const Expanded(
                          child: Text(
                            'Thẻ liên kết & QR Napas sẽ sớm được hỗ trợ. Giao dịch được xác thực 2 lớp và bảo vệ theo QĐ 2345/QĐ-NHNN.',
                            style: TextStyle(
                                fontSize: 10.5,
                                height: 1.35,
                                color: Color(0xFF64748B)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Bảo hiểm
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      value: _insurance,
                      activeColor: const Color(0xFF0F766E),
                      title: const Text(
                        'Bảo hiểm chuyến bay (55.000đ/khách/chặng)',
                        style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF0F172A)),
                      ),
                      subtitle: const Text(
                        'Bồi thường tối đa 500 triệu đồng cho chuyến bay.',
                        style:
                            TextStyle(fontSize: 10.5, color: Color(0xFF64748B)),
                      ),
                      onChanged: (v) => setState(() => _insurance = v),
                    ),

                    if (insufficient)
                      Container(
                        margin: const EdgeInsets.only(top: 6),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFFECACA)),
                        ),
                        child: const Row(
                          children: [
                            Icon(CupertinoIcons.exclamationmark_circle,
                                size: 16, color: Color(0xFFB91C1C)),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Số dư ví không đủ. Vui lòng nạp thêm tiền để hoàn tất đặt vé.',
                                style: TextStyle(
                                    fontSize: 11.5, color: Color(0xFF7F1D1D)),
                              ),
                            ),
                          ],
                        ),
                      ),

                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: _agreed,
                      activeColor: const Color(0xFF0F766E),
                      onChanged: (v) => setState(() => _agreed = v ?? false),
                      title: const Text(
                        'Tôi đồng ý điều kiện vé, chính sách hoàn/hủy và quy định hoàn tiền của hãng.',
                        style: TextStyle(
                            fontSize: 11.5,
                            height: 1.35,
                            color: Color(0xFF334155)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0F766E),
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: const Color(0xFFCBD5E1),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                onPressed:
                    canPay ? () => Navigator.pop(context, _insurance) : null,
                child: const Text(
                  'Xác nhận & thanh toán',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
              ),
            ),
            const SizedBox(height: 6),
            const Center(
              child: Text(
                'Giao dịch được mã hóa TLS 1.3 · Chứng từ điện tử có giá trị pháp lý',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 9.5, color: Color(0xFF64748B)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _routeCard(_Booking booking) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${booking.fromCity} (${booking.fromCode})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0F172A)),
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6),
                child: Icon(CupertinoIcons.arrow_right,
                    size: 14, color: Color(0xFF0F766E)),
              ),
              Expanded(
                child: Text(
                  '${booking.toCity} (${booking.toCode})',
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0F172A)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _kv('Chuyến bay',
              '${booking.flight['airline']} · ${booking.flight['flightNo']}'),
          _kv('Ngày bay', booking.dateLabel),
          _kv('Giờ bay',
              '${booking.flight['departTime']} – ${booking.flight['arriveTime']}'),
          _kv('Hạng vé', booking.fare.name),
          _kv('Hành khách', booking.paxLabel),
          _kv('Hành lý', booking.fare.baggage),
          _kv('Mã giữ chỗ', booking.reference),
        ],
      ),
    );
  }

  Widget _kv(String k, String v) {
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 84,
            child: Text(k,
                style:
                    const TextStyle(fontSize: 11.5, color: Color(0xFF64748B))),
          ),
          Expanded(
            child: Text(
              v,
              textAlign: TextAlign.end,
              style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF0F172A)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String text) {
    return Text(
      text.toUpperCase(),
      style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
          color: Color(0xFF475569)),
    );
  }

  Widget _priceRow(String label, double amount) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(label,
                style:
                    const TextStyle(fontSize: 12.5, color: Color(0xFF334155))),
          ),
          Text(
            CurrencyFormatter.formatVND(amount),
            style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF0F172A),
                fontFeatures: [FontFeature.tabularFigures()]),
          ),
        ],
      ),
    );
  }
}

// ── Sheet: PIN thanh toán ──────────────────────────────────────────────────

class _PinPaymentSheet extends StatefulWidget {
  final double amount;
  final String reference;
  final Future<String> Function(String pin) onAuthorized;

  const _PinPaymentSheet({
    required this.amount,
    required this.reference,
    required this.onAuthorized,
  });

  @override
  State<_PinPaymentSheet> createState() => _PinPaymentSheetState();
}

class _PinPaymentSheetState extends State<_PinPaymentSheet> {
  String _pin = '';
  bool _busy = false;
  String? _error;

  Future<void> _submit() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final txId = await widget.onAuthorized(_pin);
      if (!mounted) return;
      Navigator.pop(context, txId);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _pin = '';
        _error = extractErrorMessage(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFCBD5E1),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Xác thực thanh toán',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A)),
            ),
            const SizedBox(height: 4),
            Text(
              '${CurrencyFormatter.formatVND(widget.amount)} · ${widget.reference}',
              style: const TextStyle(fontSize: 12.5, color: Color(0xFF475569)),
            ),
            const SizedBox(height: 12),
            if (_busy)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 36),
                child: Column(
                  children: [
                    CircularProgressIndicator(color: Color(0xFF0F766E)),
                    SizedBox(height: 12),
                    Text(
                      'Đang xác thực và trừ tiền an toàn…',
                      style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              )
            else ...[
              const Text(
                'Nhập mã PIN 6 số để xác nhận',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF0F172A)),
              ),
              const SizedBox(height: 4),
              const Text(
                'Bảo mật 2 lớp · PCI-DSS · QĐ 2345/QĐ-NHNN',
                style: TextStyle(fontSize: 10.5, color: Color(0xFF64748B)),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFFECACA)),
                  ),
                  child: Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 11.5, color: Color(0xFF7F1D1D)),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              CustomPinNumpad(
                pin: _pin,
                maxDigits: 6,
                showBiometric: true,
                onPinChanged: (value) {
                  setState(() => _pin = value);
                  if (value.length == 6) _submit();
                },
              ),
            ],
            const SizedBox(height: 10),
            const Text(
              'Sen Hồng Bank không lưu mã PIN. Mọi giao dịch đều được đối soát trên hệ thống lõi.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 9.5, color: Color(0xFF64748B)),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Sheet: chọn hành khách ─────────────────────────────────────────────────

class _PaxSelection {
  final int adults;
  final int children;
  final int infants;

  const _PaxSelection(this.adults, this.children, this.infants);
}

class _PassengerSheet extends StatefulWidget {
  final int adults;
  final int children;
  final int infants;

  const _PassengerSheet({
    required this.adults,
    required this.children,
    required this.infants,
  });

  @override
  State<_PassengerSheet> createState() => _PassengerSheetState();
}

class _PassengerSheetState extends State<_PassengerSheet> {
  late int _adults = widget.adults;
  late int _children = widget.children;
  late int _infants = widget.infants;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFCBD5E1),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Số lượng hành khách',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A)),
            ),
            const SizedBox(height: 16),
            _counter(
              title: 'Người lớn',
              subtitle: 'Từ 12 tuổi trở lên',
              value: _adults,
              min: 1,
              max: 9,
              onChanged: (v) => setState(() => _adults = v),
            ),
            _counter(
              title: 'Trẻ em',
              subtitle: '2 – 11 tuổi · 75% giá vé',
              value: _children,
              min: 0,
              max: 8,
              onChanged: (v) => setState(() => _children = v),
            ),
            _counter(
              title: 'Em bé',
              subtitle: 'Dưới 2 tuổi · 10% giá vé, ngồi cùng người lớn',
              value: _infants,
              min: 0,
              max: _adults,
              onChanged: (v) => setState(() => _infants = v),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0F172A),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () => Navigator.pop(
                  context,
                  _PaxSelection(_adults, _children, _infants),
                ),
                child: const Text('Áp dụng',
                    style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _counter({
    required String title,
    required String subtitle,
    required int value,
    required int min,
    required int max,
    required ValueChanged<int> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F172A))),
                Text(subtitle,
                    style: const TextStyle(
                        fontSize: 11, color: Color(0xFF64748B))),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Giảm $title',
            onPressed: value > min ? () => onChanged(value - 1) : null,
            icon: const Icon(CupertinoIcons.minus_circle),
            color: const Color(0xFF1D4ED8),
            disabledColor: const Color(0xFFCBD5E1),
          ),
          SizedBox(
            width: 24,
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A)),
            ),
          ),
          IconButton(
            tooltip: 'Tăng $title',
            onPressed: value < max ? () => onChanged(value + 1) : null,
            icon: const Icon(CupertinoIcons.plus_circle),
            color: const Color(0xFF1D4ED8),
            disabledColor: const Color(0xFFCBD5E1),
          ),
        ],
      ),
    );
  }
}

// ── Sheet: picker dùng chung ───────────────────────────────────────────────

class _PickerOption<T> {
  final T value;
  final String label;
  final String icon;

  const _PickerOption({
    required this.value,
    required this.label,
    required this.icon,
  });
}

class _PickerSheet<T> extends StatelessWidget {
  final String title;
  final List<_PickerOption<T>> options;
  final T selected;

  const _PickerSheet({
    required this.title,
    required this.options,
    required this.selected,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(title,
                style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A))),
            const SizedBox(height: 8),
            ...options.map(
              (o) => ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Text(o.icon, style: const TextStyle(fontSize: 20)),
                title: Text(o.label,
                    style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF0F172A))),
                trailing: o.value == selected
                    ? const Icon(CupertinoIcons.checkmark_circle_fill,
                        color: Color(0xFF0F766E))
                    : null,
                onTap: () => Navigator.pop(context, o.value),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
