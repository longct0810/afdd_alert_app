# SmartGrid Mobile V1.12

## Chạy thử

Chạy `flutter run` rồi chọn một trong bốn hồ sơ ở mục **Trải nghiệm dữ liệu mẫu**. Các hồ sơ này không gọi API đăng nhập. Hai nút đăng nhập phía trên vẫn gọi dịch vụ xác thực hiện có. Mặc định dữ liệu nghiệp vụ sau đăng nhập là mô phỏng. Giao diện AFDD cũ nằm trong Cá nhân sau đăng nhập.

| Hồ sơ | Kịch bản |
| --- | --- |
| Quản lý | Xem 6 phân hệ. Vào Toàn khu vực, tìm MBA-02, mở kết quả để chuyển sang TBA 02. Tại TBA 01, tiếp nhận SG-081, nhập đội, xác minh kết quả rồi đóng phiếu. |
| Kỹ thuật trạm | Mở An toàn điện → Smart MCCB 3P tại TBA 01. Nhập lý do tạo đề nghị mô phỏng. TBA 02 không cấp quyền này. |
| Chuyên viên AMI | Xem trực tiếp đo đếm. So sánh hai trạm trong Phân tích để kiểm tra trường hợp thiếu công tơ. |
| Dream Home | Xem cảnh báo bếp, thông số đầu cực, điện năng và nhật ký. |

Dữ liệu thay đổi, ghim, đề nghị và chế độ sáng tối chỉ tồn tại trong phiên. Sơ đồ tuyến chỉ minh họa vị trí. Dữ liệu phân tích là báo cáo mẫu. Không có kết nối GIS, SCADA, HES, luồng thời gian thực, thông báo đẩy hoặc lệnh vật lý.

## Mã nguồn

- `lib/smartgrid/domain.dart` định nghĩa Site, Asset, Module, Incident, Grant và giao diện GridRepository.
- `mock_repository.dart` tạo fixture và kiểm tra quyền theo trạm. `api_repository.dart` chuyển đổi JSON và dùng phiên AuthUser hiện có.
- `grid_shell.dart` quản lý phạm vi, tab, tìm kiếm, ghim, điều hướng, màn hình chi tiết và tài khoản.
- `dashboard.dart`, `area_view.dart`, `modules.dart` và `workflow.dart` hiển thị tổng quan, khu vực, giám sát chuyên biệt và phiếu. `components.dart` chứa thẻ, biểu đồ và danh sách.
- Khi bổ sung phân hệ, thêm giá trị Module, biểu tượng, giao diện ModuleOverview, dữ liệu mẫu, quyền và kiểm thử. Tránh dùng số thứ tự enum làm mã trên API.

## Hợp đồng API đề xuất

Chưa triển khai endpoint trên máy chủ. Sau khi thống nhất hợp đồng, chạy `flutter run --dart-define=SMARTGRID_MOBILE_API=true --dart-define=SMARTGRID_BASE_URL=https://ten-may-chu`. Chỉ luồng đăng nhập dùng cờ này. API sử dụng HTTPS, Bearer hoặc cookie sid từ phiên đăng nhập. Kiểm tra riêng chính sách cookie và CORS nếu chạy Web. Lỗi API không tự chuyển sang dữ liệu giả.

### GET /api/mobile/v1/snapshot

Phản hồi 200 UTF-8 mẫu tối thiểu

```json
{
  "sites": [{
    "id":"01", "title":"Đống Đa • TBA 01", "updated":"20/12/2026 • 09:45",
    "access":{"meter":["acknowledge","assign","resolve"]},
    "assets":[{
      "module":"meter", "id":"CT-01", "name":"Công tơ tổng",
      "source":"HES", "status":"1.250 kWh",
      "readings":{"Điện áp":"223 V"}, "series":[18,24,21,35,28,25]
    }],
    "events":[{
      "id":"E1", "device":"CT-01", "title":"Thiếu dữ liệu", "time":"09:20",
      "detail":"Kiểm tra kỳ thu thập", "urgent":false, "stage":"open", "history":[]
    }],
    "reports":{"Đối soát":"Chưa đủ dữ liệu"}
  }]
}
```

Máy chủ chỉ trả đúng trạm, thiết bị, sự kiện và báo cáo được cấp quyền. Mã phân hệ gồm aerial, underground, station, balance, meter, safety. Có khóa trong access nghĩa là được xem. ID thiết bị và ID sự kiện phải duy nhất trong trạm. Hồ sơ hộ gia đình chỉ nhận dữ liệu hộ được phép xem.

Bản mẫu dùng thiết bị đầu tiên của mỗi nhóm làm thiết bị chính. Đặt RMU, MBA, LPB, công tơ tổng, AFDD ở đầu nhóm tương ứng. Với LPB, readings là dòng trước chuyển theo thứ tự A/B/C/N và series là dòng sau theo cùng thứ tự. Với MBA và AMI, series lần lượt là % tải và kW nguyên từ 04h đến 09h. Các nhóm khác dùng mảng rỗng. Khi vận hành thật cần chuẩn hóa loại thiết bị, điểm đo, đơn vị, thời gian, chất lượng dữ liệu, sơ đồ kết nối và phân trang thay cho các quy ước hiển thị mẫu.

### POST /api/mobile/v1/events/advance

```json
{"site":"01","id":"E1","expectedStage":"open","note":"Tiếp nhận"}
```

Trả 200 với khóa event chứa bản ghi đã cập nhật đầy đủ. Chuỗi trạng thái open → accepted → assigned → verified → closed. Máy chủ kiểm tra quyền theo trạm, phiên, sự kiện, trạng thái kỳ vọng và ghi nhật ký người thao tác. Từ chối cập nhật đồng thời đã lỗi thời. API lệnh thiết bị bị vô hiệu hóa. Mọi đề nghị trong hồ sơ kỹ thuật chỉ nằm trong bộ nhớ.

## Biểu đồ giám sát

Mỗi thiết bị có thể bổ sung trường `trends` trong snapshot. Ví dụ một chuỗi nhiệt độ đầu cực

```json
{"trends":[{"title":"Nhiệt đầu ra L","unit":"°C","labels":["07h","08h","09h"],"values":[39,37,42]}]}
```

Gửi các mẫu theo thứ tự thời gian với ít nhất hai giá trị hữu hạn và số nhãn tương ứng. Trung bình là trung bình cộng các mẫu trong chuỗi. Dữ liệu `series` cũ của MBA và công tơ vẫn sử dụng quy ước giờ cố định từ 04h. Để dùng mốc thời gian tùy chỉnh cho cùng chỉ số, gửi `series` rỗng và khai báo chuỗi trong `trends`. Biểu đồ vòng tính trên các sự kiện có trong snapshot của trạm, phân nhóm theo trạng thái hiện tại.

## Kiểm tra

```sh
flutter analyze --no-pub
flutter test --no-pub
flutter build apk --debug --no-pub
```
