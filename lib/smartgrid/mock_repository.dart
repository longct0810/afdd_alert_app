import 'domain.dart';

enum Profile {
  manager('Quản lý'),
  technician('Kỹ thuật trạm'),
  ami('Chuyên viên AMI'),
  home('Dream Home');

  final String title;
  const Profile(this.title);
}

class MockGridRepository implements GridRepository {
  final Profile profile;
  MockGridRepository(this.profile);
  late final _sites = [_site('01'), if (profile != Profile.home) _site('02')];
  @override
  Future<List<Site>> load() async => _sites;
  @override
  Future<Incident> advance(String site, Incident current, String note,
      {String? assignee}) async {
    final s = _sites.firstWhere((e) => e.id == site);
    final i = s.events.indexOf(current);
    if (i < 0 ||
        current.stage == Stage.closed ||
        !s.allows(s.asset(current.device), current.needed)) {
      throw StateError('Invalid transition');
    }
    return s.events[i] = current.advance(note, assignee: assignee);
  }

  @override
  Future<String> command(String site, Asset asset, String reason) async {
    final s = _sites.firstWhere((e) => e.id == site);
    if (!s.assets.contains(asset) ||
        !s.allows(asset, Grant.request) ||
        asset.command == null) {
      throw StateError('Forbidden');
    }
    return 'Chờ phê duyệt · Không gửi lệnh đến thiết bị';
  }

  Site _site(String id) {
    final first = id == '01', home = profile == Profile.home;
    final access = <Module, Set<Grant>>{
      for (final m in (switch (profile) {
        Profile.manager => Module.values,
        Profile.ami => [Module.meter],
        Profile.technician => [Module.station, Module.balance, Module.safety],
        Profile.home => [Module.meter, Module.safety]
      }))
        m: {
          if (!home) ...[Grant.acknowledge, Grant.resolve, Grant.assign],
          if (first &&
              profile == Profile.technician &&
              [Module.balance, Module.safety].contains(m))
            Grant.request
        }
    };
    Map<String, String> phases(List<int> amps, {bool medium = false}) => {
          for (final (i, p) in ['A', 'B', 'C'].indexed) ...{
            '$p Điện áp': medium
                ? ['12,72 kV', '12,68 kV', '12,70 kV'][i]
                : ['231 V', '230 V', '232 V'][i],
            '$p Dòng điện': '${amps[i]} A',
          },
          'Tần số': '50,01 Hz',
          'THD áp': '1,8 %',
          'THD dòng': '4,0 %'
        };
    const hours = ['02h', '03h', '04h', '05h', '06h', '07h', '08h', '09h'];
    const days = [
      '13/12',
      '14/12',
      '15/12',
      '16/12',
      '17/12',
      '18/12',
      '19/12'
    ];
    const flat = <int>[];
    final assets = [
      Asset(
          'LBS-$id',
          'Dao phụ tải',
          Module.aerial,
          'FTU • IFC5500',
          'Đóng',
          {
            ...phases([120, 118, 121], medium: true),
            'Số lần đóng cắt': '182',
            'cos φ': '0,96',
            'Truyền thông': 'Trực tuyến'
          },
          flat,
          trends: [
            const Trend(
                'Dòng pha A', 'A', hours, [86, 90, 87, 105, 96, 111, 98, 120]),
            const Trend('Điện áp pha A', 'kV', hours,
                [12.65, 12.71, 12.7, 12.66, 12.73, 12.75, 12.68, 12.72])
          ]),
      Asset(
          'REC-$id',
          'Recloser',
          Module.aerial,
          'FTU • SCADA',
          'Đóng',
          {
            ...phases([120, 118, 121], medium: true),
            'Số lần đóng lại': '3',
            'Bảo vệ': 'Sẵn sàng',
            'Lần tác động cuối': '16/12 • 14:20'
          },
          flat),
      Asset('FPI-$id', 'Chỉ báo sự cố', Module.aerial, 'FTU', 'Bình thường',
          {'Tuyến': first ? '471' : '473', 'Lần kiểm tra': '09:40'}, flat),
      Asset(
          'RMU-$id',
          'Tủ trung thế',
          Module.underground,
          'RTU IGD600',
          first ? 'Thiếu tín hiệu' : 'Trực tuyến',
          {
            'Cáp vào': 'Đóng',
            'MBA': 'Đóng',
            'Cáp ra': 'Mở',
            if (!first) 'Dự phòng': 'Mở'
          },
          flat),
      Asset(
          'RTU-$id',
          'Nguồn và tín hiệu',
          Module.underground,
          'IGD600',
          'Trực tuyến',
          {
            'Nguồn': '25,6 V',
            'FPI cáp ra': first ? 'Chưa có dữ liệu' : 'Bình thường',
            'Cửa tủ': 'Đóng'
          },
          flat,
          trends: [
            const Trend('Nguồn RTU', 'V', hours,
                [25.2, 25.1, 25.3, 25.5, 25.3, 25.2, 25.4, 25.6])
          ]),
      Asset(
          'MBA-$id',
          'Máy biến áp',
          Module.station,
          'IGD500',
          first ? '72% tải' : '54% tải',
          {
            ...phases(first ? [654, 650, 661] : [490, 485, 497]),
            'N Dòng điện': first ? '12 A' : '11 A',
            'P tác dụng': first ? '440,4 kW' : '329,8 kW',
            'Q phản kháng': first ? '110,4 kvar' : '82,7 kvar',
            'S biểu kiến': first ? '454 kVA' : '340 kVA',
            'Nhiệt MBA': first ? '65 °C' : '52 °C',
            'Thanh cái': '43 °C',
            'cos φ': '0,97'
          },
          first ? [32, 41, 48, 62, 59, 72] : [20, 45, 40, 46, 50, 54],
          trends: [
            Trend(
                'Nhiệt MBA',
                '°C',
                hours,
                first
                    ? [46, 48, 51, 49, 56, 61, 59, 65]
                    : [39, 42, 45, 44, 46, 50, 48, 52])
          ]),
      Asset(
          'ACB-$id',
          'Tủ tổng',
          Module.station,
          'IGD500',
          'Đóng',
          {
            ...phases(first ? [654, 650, 661] : [490, 485, 497]),
            'AHF': 'Đang lọc',
            'Số lần đóng cắt': '46',
            'SVG': 'Tự động',
            'Cửa tủ': 'Đóng',
            'Khói': 'Không ghi nhận',
            'Nguồn dự phòng': 'Đủ'
          },
          flat),
      Asset(
          'LPB-$id',
          'Lộ 2',
          Module.balance,
          'DCU LPB',
          'Tự động',
          {'A': '120 A', 'B': '70 A', 'C': '86 A', 'N': '45 A'},
          [94, 91, 91, 6],
          trends: [
            const Trend(
                'Dòng trung tính', 'A', hours, [31, 34, 29, 39, 41, 45, 8, 6])
          ],
          command: 'Yêu cầu điều chỉnh cân tải'),
      if (home || profile != Profile.ami)
        Asset(
            'CT-$id',
            home ? 'Điện năng hôm nay' : 'Công tơ tổng',
            Module.meter,
            'HES • MDMS',
            home
                ? '12,4 kWh'
                : first
                    ? '1.250 kWh'
                    : '980 kWh',
            {
              if (home) ...{
                'Điện áp': '223 V',
                'Dòng điện': '5,2 A',
                'Tần số': '50,01 Hz',
                'cos φ': '0,95'
              } else ...{
                ...phases([38, 37, 39]),
                'cos φ': '0,95',
                'N Dòng điện': '2,1 A',
                'Q phản kháng': '8,2 kvar'
              },
              'Công suất': home ? '1,1 kW' : '25 kW',
              'Nguồn': 'Có điện'
            },
            home ? [1, 2, 1, 3, 2, 4] : [18, 24, 21, 35, 28, 25],
            trends: [
              Trend(
                  'Điện năng 7 ngày',
                  'kWh',
                  days,
                  home
                      ? [14, 17, 12, 13, 18, 16, 15]
                      : first
                          ? [1080, 1250, 990, 1120, 1300, 1040, 1250]
                          : [880, 920, 850, 940, 910, 965, 980])
            ]),
      if (profile == Profile.ami)
        for (final (i, code) in [
          'CT-01',
          'CT-02',
          'CT-03',
          'CT-04',
          'CT-05',
          'CT-06',
          'CT-07',
          'CT-08'
        ].indexed)
          Asset(
            code,
            'Công tơ ${i + 1}',
            Module.meter,
            'DCU AMI',
            i == 7 ? 'Mất kết nối' : 'Trực tuyến',
            {
              'Kết nối': i == 7 ? 'Mất kết nối' : 'Trực tuyến',
              'Dữ liệu hôm nay': i < 5 ? 'Có dữ liệu' : 'Chưa có dữ liệu',
              'Điện năng hôm nay': i < 5 ? '${32 + i} kWh' : '—',
              'Đơn vị': 'Nhà máy May Alpha',
            },
            flat,
          ),
      if (!home)
        Asset(
            'LO-$id',
            'Lộ 2',
            Module.meter,
            'DCU AMI',
            first ? '98/100 điểm' : '80/80 điểm',
            {
              'Điện năng': first ? '480 kWh' : '400 kWh',
              'Khách hàng': first ? 'Thiếu CT-07, CT-12' : '392 kWh',
              'I/O cửa tủ': 'Đóng'
            },
            flat),
      Asset(
          'AFDD-$id',
          'Bếp • Nhánh 03',
          Module.safety,
          'iHub DIN',
          first ? 'Hồ quang lúc 09:41' : 'Bình thường',
          {'Tiếp điểm': first ? 'Mở' : 'Đóng', 'Kênh dự phòng': 'I/O AMI'},
          flat),
      Asset(
          'MCB-$id',
          'Smart MCB 2P',
          Module.safety,
          'RS485 • PT100',
          'Đóng',
          {
            'Điện áp': '229 V',
            'Tần số': '50 Hz',
            'Công suất': '4,7 kW',
            'cos φ': '0,95',
            'L vào': '35 °C',
            'L ra': '42 °C',
            'N vào': '33 °C',
            'N ra': '39 °C',
            'Dòng tải': '21,5 A'
          },
          flat,
          trends: [
            const Trend('Nhiệt đầu ra L', '°C', hours,
                [29, 32, 31, 36, 39, 37, 40, 42]),
            const Trend(
                'Dòng tải', 'A', hours, [7, 11, 9, 14, 17, 16, 20, 21.5])
          ]),
      if (!home)
        Asset(
            'MCCB-$id',
            'Smart MCCB 3P',
            Module.safety,
            '4G • HES',
            'Đóng',
            {
              ...phases([110, 106, 108]),
              'cos φ': '0,96',
              'Công suất': '71,9 kW',
              'A vào / ra': '35 / 39 °C',
              'B vào / ra': '36 / 41 °C',
              'C vào / ra': '35 / 42 °C',
              'Điện năng': '325 kWh'
            },
            flat,
            command: 'Yêu cầu cắt MCCB')
    ]..removeWhere((a) => !access.containsKey(a.module));
    final events = [
      if (first)
        Incident('SG-081', 'AFDD-$id', 'Cảnh báo hồ quang', '09:41:05',
            'Bếp • Nhánh 03. Chưa xác nhận có cháy. Tín hiệu iHub và I/O AMI cùng điểm đo.',
            urgent: true),
      if (first)
        Incident('SG-080', 'RMU-$id', 'Thiếu tín hiệu FPI', '09:36',
            'Ngăn cáp ra • Cần kiểm tra truyền thông.'),
      if (first && !home)
        Incident('SG-079', 'LO-$id', 'Thiếu 2 công tơ', '09:20',
            'CT-07 và CT-12 chưa gửi dữ liệu.'),
      if (!first)
        Incident('SG-071', 'CT-$id', 'Khôi phục nguồn', '08:15',
            'Đã nhận dữ liệu công tơ.',
            stage: Stage.closed)
    ]..removeWhere((e) => !assets.any((a) => a.id == e.device));
    return Site(id, home ? 'Nhà của tôi' : 'Đống Đa • TBA $id',
        '20/12/2026 • 09:45', access, assets, events, {
      if (access.containsKey(Module.meter) && !home)
        'Đối soát lộ 2 • 19/12': first
            ? 'Thiếu CT-07 và CT-12. Chưa tính tổn thất.'
            : '400 − 392 = 8 kWh • 2,0% cùng kỳ và sơ đồ cấp điện.',
      if (profile == Profile.manager)
        'Mất điện': first
            ? 'Thiếu FPI cáp ra. Chưa đủ dữ liệu khoanh vùng.'
            : '08:15 • Khôi phục nguồn, 80/80 điểm có dữ liệu.',
      if (access.containsKey(Module.station))
        'Sức khỏe MBA': first
            ? 'Tăng 3 °C so với cùng mức tải tuần trước.'
            : 'Nhiệt độ ổn định ở cùng mức tải.'
    });
  }
}
