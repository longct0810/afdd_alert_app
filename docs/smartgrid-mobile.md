# SmartGrid Mobile V1.12

## Chạy thử

Chạy `flutter run` rồi chọn một trong bốn hồ sơ ở mục **Trải nghiệm dữ liệu mẫu**. Các hồ sơ này không gọi API đăng nhập. Hai nút đăng nhập phía trên vẫn gọi dịch vụ xác thực hiện có. Mặc định dữ liệu nghiệp vụ sau đăng nhập là mô phỏng. Giao diện AFDD cũ nằm trong Cá nhân sau đăng nhập. Trên màn hình đăng nhập, **Ghi nhớ tài khoản** và **Duy trì đăng nhập** nằm ngay dưới ô mật khẩu.

Các màn hình Cá nhân dùng chung phần nhận diện và kiểu nhóm cài đặt cho mọi loại tài khoản; các quyền, thao tác thiết bị và thông tin kết nối vẫn tùy theo tài khoản.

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
- `lib/widgets/personal_account_view.dart` cung cấp bố cục nhận diện và nhóm nội dung dùng chung cho các màn hình Cá nhân.
- `dashboard.dart`, `area_view.dart`, `modules.dart` và `workflow.dart` hiển thị tổng quan, khu vực, giám sát chuyên biệt và phiếu. `components.dart` chứa thẻ, biểu đồ và danh sách.
- Khi bổ sung phân hệ, thêm giá trị Module, biểu tượng, giao diện ModuleOverview, dữ liệu mẫu, quyền và kiểm thử. Tránh dùng số thứ tự enum làm mã trên API.

## Hợp đồng API đề xuất

### Đăng nhập và phạm vi tài khoản

Ứng dụng gọi `POST /api/login` tại `http://dev1app.ifc.com.vn:6573` với JSON gồm `username` và `password`. Có thể cấu hình host bằng `--dart-define=SMARTGRID_AUTH_BASE_URL=...`. Phạm vi không lấy từ lựa chọn trên màn hình; app đọc `loaitaikhoan_mb` trong hồ sơ tài khoản do API trả về:

| `loaitaikhoan_mb` | Phạm vi | Hồ sơ app |
| --- | --- | --- |
| `-1` | Quản lý toàn bộ 6 nhánh | Quản lý |
| `0` | Kỹ thuật trạm | Kỹ thuật trạm |
| `1` | AMI | Chuyên viên AMI |
| `2` | DreaHome | Dream Home |

Mã thiếu hoặc không hỗ trợ sẽ từ chối đăng nhập thay vì gán phạm vi mặc định. HTTP hiện chỉ được cho phép với host dev này trên Android/iOS; thông tin đăng nhập không được mã hóa trên đường truyền. Chỉ dùng để phát triển, không dùng production; cần chuyển máy chủ sang HTTPS trước khi phát hành.

### Biểu đồ lịch sử cho tài khoản loại 0

Trong menu **Biểu đồ**, tài khoản kỹ thuật trạm chọn thiết bị rồi mở từng khối công suất/điện năng. Biểu đồ hiển thị toàn màn hình; các lựa chọn **2 ngày** và **7 ngày** tự tải lại dữ liệu tính đến hôm nay, không cần nút xác nhận. Có thể chạm chú thích pha để ẩn/hiện chuỗi, chạm điểm dữ liệu để xem giá trị và chia sẻ biểu đồ dưới dạng PNG. Ứng dụng gọi `POST /api/dashboard_thongkesolieu` bằng Bearer token của phiên đăng nhập, với mã thiết bị, khoảng ngày `DD/MM/YYYY` và danh sách IOA theo dashboard web: công suất `5073–5078`, điện năng tác dụng `5800, 5801, 5803`, phản kháng `5804, 5805` và biểu kiến `5808, 5809`. Công suất được nhóm trung bình theo phút (nội suy chỉ giữa hai mẫu cách nhau không quá 2 phút); điện năng dùng mẫu cuối phút và không nội suy. Không áp dụng lại hệ số scale cho giá trị API.

Sau đăng nhập, dữ liệu nghiệp vụ mặc định là mô phỏng theo hồ sơ tài khoản. Có thể bật API snapshot chưa triển khai bằng `flutter run --dart-define=SMARTGRID_MOBILE_API=true --dart-define=SMARTGRID_BASE_URL=https://ten-may-chu`. `SMARTGRID_BASE_URL` chỉ cấu hình API dữ liệu; API này sử dụng HTTPS, Bearer hoặc cookie sid từ phiên đăng nhập. Máy chủ phải giới hạn dữ liệu theo tài khoản/nhánh; kiểm tra riêng chính sách cookie và CORS nếu chạy Web. Lỗi API không tự chuyển sang dữ liệu giả.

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

### Tổng quan dùng API SmartGrid hiện có

Sau đăng nhập, app gửi `Authorization: Bearer <accessToken>` cho
`GET /api/account/me`, `GET /api/stations` và `GET /api/stations/overview`.
Mật khẩu không được lưu. **Ghi nhớ tài khoản** chỉ lưu tên đăng nhập trên thiết
bị; **Duy trì đăng nhập** lưu token/cookie và thông tin phiên trong kho mã hóa
của hệ điều hành để tự khôi phục sau khi mở lại app. Có thể tắt riêng từng lựa
chọn; đăng xuất sẽ xóa phiên đã lưu. Luồng đăng nhập thật dùng
`StationsRepository`; màn hình chọn hồ sơ mẫu vẫn dùng mock như trước.

Hồ sơ tải độc lập, hỗ trợ avatar data URI PNG/JPEG/WebP và URL ảnh; avatar mặc
định SVG của server được thay bằng biểu tượng tài khoản. Loại tài khoản mobile
vẫn lấy từ `loaitaikhoan_mb` lúc login (không thay bằng `accountType` của web).
Danh sách trạm lấy từ directory và ghép số đo theo `code`; không gán số đo tổng
của trạm cho từng thiết bị. API tổng quan chỉ đọc, không tạo quyền điều khiển hay
phiếu sự cố giả từ cảnh báo đo lường. Server hiện giới hạn API trạm cho tài khoản
web `loaitaikhoan = 0`, và overview còn cần quyền 35; lỗi 403 hiển thị trên màn
hình, vẫn truy cập hồ sơ/đăng xuất được.

Làm mới mỗi 30 giây khi app đang hoạt động, hoặc bằng nút làm mới. Khi tải lỗi,
không tiếp tục hiển thị số đo cũ. Token hết hạn (401) yêu cầu đăng nhập lại.

Với `loaitaikhoan_mb = 0`, màn hình Tổng quan dùng bố cục số liệu nhanh, cảnh
báo, phân hệ và thiết bị tương tự hồ sơ mô phỏng Quản lý. Các chỉ số lấy từ API;
số cảnh báo hiển thị chưa xác định khi dữ liệu quá hạn hoặc API không cung cấp.
Cảnh báo chỉ đọc, không tạo phiếu hay cung cấp thao tác điều khiển thiết bị.

### Flutter Web và CORS

Login và API trạm mặc định cùng dùng `http://dev1app.ifc.com.vn:6573`
(cổng dev này chưa hỗ trợ TLS). `SMARTGRID_AUTH_BASE_URL` mặc định theo
`SMARTGRID_BASE_URL`, có thể ghi đè riêng khi cần.

Server SMARTGRID_ dùng danh sách `CORS_ORIGINS`. Để cho phép cổng localhost
thay đổi của Flutter Web ở môi trường phát triển, đặt
`CORS_ALLOW_LOCALHOST=true` trên máy chủ API rồi khởi động lại dịch vụ.
Production giữ `false` và khai báo đúng origin của ứng dụng trong `CORS_ORIGINS`.
Ví dụ với cổng web cố định:

```sh
# Cấu hình trên máy chủ API, thêm vào danh sách origin hiện có:
# CORS_ORIGINS=...,http://localhost:46757
# Sau khi nạp lại cấu hình server, chạy app:
flutter run -d chrome --web-port=46757
```

Thay đổi CORS trong source local chưa có tác dụng với server dev1app cho đến khi
được triển khai. Hot reload không cập nhật dart-define; cần dừng và chạy lại app.


### Cổng web cố định

Chạy `./scripts/run_web.sh` hoặc chọn cấu hình VS Code
`Flutter Web (localhost:46757)` rồi nhấn F5. Ứng dụng luôn mở tại
`http://localhost:46757`.

Lệnh tương đương: `flutter run -d chrome --web-hostname=localhost --web-port=46757`.
Trên server API, thêm `http://localhost:46757` vào danh sách `CORS_ORIGINS`
hiện có và khởi động lại dịch vụ để cho phép đúng origin này.

### Dữ liệu khi mở thiết bị

Bấm thiết bị trên Tổng quan/Hệ thống để gọi `POST /api/sodomotsoi/getData`
với `{code: mã trạm}` và JWT đăng nhập. Trang chi tiết lọc theo `id_thietbi`,
hiển thị tên thông số (`ten_ioa`, dự phòng `IOA <địa chỉ>`), giá trị và thời gian
bản ghi UTC+7. Giá trị đã được server áp dụng scale, app không nhân scale lần nữa.
Có trạng thái đang tải, chưa có dữ liệu, lỗi và nút tải lại. Tải lại giữ bản ghi
trước và cập nhật tại chỗ. Dữ liệu chi tiết được tải khi mở thiết bị, bấm tải lại
hoặc sau khi timer tổng quan cập nhật thành công.
Tự làm mới tổng quan giữ trang thiết bị đang mở nếu thiết bị vẫn thuộc trạm.

### View SCADA theo SmartGrid

Trang chi tiết dùng `scada_view.dart`, đối chiếu mapping từ
`public/javascripts/dashboard/render.js`, `equipment-config.js` và các IOA THD
trong `dashboard.js` của SmartGrid. MBA/AIO hiển thị công suất, điện năng,
khoang hạ thế, môi trường, rò điện/cửa khoang và THD; RMU/AIO hiển thị LBS,
cầu chì, máy cắt và dòng sơ/thứ cấp relay E0320S. Chỉ hiện nhóm có IOA trong
snapshot của chính thiết bị; các ô thiếu/không hợp lệ hiện `—`.

Các bảng dùng màu pha A/B/C và cuộn ngang khi màn hình hẹp. Mục mở rộng giữ
nguyên tất cả IOA để xem cả những điểm chưa có mapping. RTU/DFE dùng profile địa chỉ riêng theo SmartGrid, không áp dụng mapping legacy. THD hiện giá trị snapshot,
chưa có biểu đồ lịch sử hoặc kết nối socket trong view này.

Bảng đo lường đổi palette theo **Giao diện tối**: nền sáng dùng tiêu đề xanh navy
và hàng xen kẽ kiểu công nghiệp; nền tối dùng nền telemetry xanh đen, lưới xanh
xám và thời gian nhấn cyan. Tên thông số dùng font giao diện, giá trị và thời
gian dùng font đơn cách. Nhãn dưới giá trị hiển thị thời gian dạng
`dd/MM HH:mm`; chạm lâu vào ô để xem IOA và thời điểm bản ghi đầy đủ.

### Điều hướng trên mobile

Menu vận hành: Tổng quan / Hệ thống / Cảnh báo / Biểu đồ / Cá nhân.
Trang chi tiết chia tab theo công tơ/ngăn: Công tơ tổng, Khoang hạ thế,
Ngăn LBS 1…N, Cầu chì, Máy cắt (kèm relay), Chất lượng điện năng; chỉ tạo tab có dữ liệu.
Các bảng của ngăn đang chọn hiển thị bên dưới thanh tab cuộn ngang.

Màn hình Biểu đồ riêng có bộ chọn thiết bị, tải getData đúng mã trạm và lọc ID
thiết bị. Hiện tại biểu đồ cột ngang so sánh A/B/C cho U/I/COSφ/nhiệt độ,
công suất và THD từ snapshot. Cột dùng trị tuyệt đối để biểu diễn độ dài,
nhãn giữ nguyên dấu. Không nội suy thành lịch sử. Biểu đồ xu hướng có sẵn
trong dữ liệu mô phỏng cũng được chuyển về màn hình Biểu đồ.

Công tơ tổng gộp P/Q vào một bảng theo pha. Chất lượng điện năng gộp THD U/I
vào một bảng theo pha. Profile RTU/DFE tạo động các ngăn LBS từ IOA giám sát
trong getData, theo `config/taikhoan4/rtu-ioa.json` của SmartGrid: trạng thái
bắt đầu 0, bước 5, kết thúc 16383; đo lường bắt đầu 16385, bước 29,
kết thúc 32767. Giữ số thứ tự thực tế khi các ngăn không liên tiếp.
RMU/AIO có địa chỉ đo thuộc profile này cũng dùng cách tạo động tương ứng.
Các thiết bị legacy vẫn dùng những địa chỉ ngăn đã được khai báo trong render.js.

### Làm mới dữ liệu không nháy màn hình

Timer 30 giây giữ nội dung hiện tại, cập nhật danh sách trạm tại chỗ và dùng key
ổn định theo mã trạm/ID thiết bị. Trang chi tiết và Biểu đồ nhận phiên bản cập nhật
để tải số liệu mới mà không dựng lại view/tab. Thanh báo tải nhỏ nằm ở vị trí cố
định; vòng tải lớn chỉ hiện lần đầu. Lỗi mạng giữ dữ liệu trước cùng thông báo
chưa cập nhật được; lỗi 401/403 xóa dữ liệu đã mất quyền truy cập.
