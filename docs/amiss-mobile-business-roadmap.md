# Lộ trình nâng cấp nghiệp vụ Amiss Mobile

## Mục tiêu

Giúp người dùng nhận biết việc cần xử lý, hiểu trạng thái thiết bị/sự cố và theo
dõi được kết quả xử lý. Lộ trình giữ hai nhóm nghiệp vụ SmartGrid và Dreamhome
AFDD; không thay thế dữ liệu thật bằng dữ liệu mẫu trong luồng production.

Người dùng đã xác nhận deploy API đợt 1 từ `SMARTGRID_` lên server. App đã
được cập nhật lên `5.2.1+50201` để tích hợp API chi tiết phiếu, lịch sử và xử
lý xung đột. Cần nghiệm thu bằng tài khoản thật trên server trước phát hành;
chưa tự xác minh migration hoặc dữ liệu server trong lần cập nhật app này.
Chi tiết: [Bàn giao app 5.2.1](amiss-mobile-phase1-release.md).

## Hiện trạng đã có

- SmartGrid có trung tâm cảnh báo vận hành, lọc/tìm kiếm và chi tiết cảnh báo;
  cho phép mở phiếu xử lý liên kết (`lib/smartgrid/ami_alerts.dart`).
- SmartGrid có phiếu xử lý lưu backend, phân trang, lịch sử thao tác và chuyển
  trạng thái có kiểm tra phiên bản (`lib/smartgrid/grid_shell.dart`,
  `lib/smartgrid/domain.dart`).
- Dreamhome AFDD hiển thị cảnh báo hồ quang đang hoạt động, trạng thái kết nối,
  dữ liệu nhận gần nhất và danh sách thiết bị (`lib/afdd_mqtt/afdd_mqtt_screen.dart`).
- Danh sách thiết bị Dreamhome hiện lưu trên thiết bị; trạng thái cảnh báo lấy
  từ phiên MQTT đang chạy. Đây chưa phải lịch sử dùng chung giữa các tài khoản
  hoặc thiết bị.
- Người dùng đã xác nhận cập nhật API lên server; cần xác nhận migration
  `migrations/20261229_mobile_incidents.sql` và quyền database bằng phép thử
  tạo/đọc/cập nhật phiếu trên môi trường thật.

## Các bước triển khai

### Bước 0 — Chuẩn bị lộ trình và phiên bản

**Trạng thái: Hoàn tất**

- Ghi nhận chức năng hiện có, phạm vi API cần phối hợp và tiêu chí nghiệm thu.
- Đồng bộ phiên bản ứng dụng lên `5.2.0+50200`; phiên bản hiển thị là `v5.2.0`.

### Bước 1 — Trung tâm cảnh báo có thể hành động

**Trạng thái: Đã tích hợp app/API; người dùng đã deploy API; chờ nghiệm thu môi trường thật**

Mục tiêu là giúp nhân viên nhận biết cảnh báo vận hành và theo dõi phiếu xử lý
liên quan.

- SmartGrid: tìm theo điểm đo/khách hàng/nội dung; lọc theo loại, trạng thái
  phiếu và khoảng thời gian; mở chi tiết và xem lịch sử phiếu liên kết.
- Danh sách phiếu có phân trang và nút tải thêm; lỗi tải thêm có thể thử lại.
- Dreamhome: xem lịch sử sự kiện theo thiết bị, nhận thông báo khi có sự kiện
  mới chưa thực hiện trong bước này.

Giới hạn dữ liệu hiện tại: API nguồn chỉ cung cấp cảnh báo vận hành hiện có,
không có lịch sử cảnh báo đã xóa/khôi phục và không có mức độ được nghiệp vụ
phê duyệt. App không tự suy diễn mức độ hay xem một cảnh báo không còn trong
nguồn là đã khôi phục. Lịch sử lưu trữ hiện là lịch sử phiếu, chưa phải lịch sử
đầy đủ của cảnh báo.

### Bước 2 — Quy trình xử lý sự cố SmartGrid

**Trạng thái: Đã tích hợp app/API; người dùng đã deploy API; chờ nghiệm thu môi trường thật**

- Phiếu lưu PostgreSQL, liên kết cảnh báo nguồn (nếu được tạo từ cảnh báo) và
  chống tạo trùng theo khóa cảnh báo.
- Luồng trạng thái: `open → accepted → assigned → verified → closed`; bước
  giao việc ghi nhận đội/người phụ trách dạng văn bản.
- Mỗi thao tác ghi người thực hiện, ghi chú và thời điểm vào lịch sử.
- Cập nhật yêu cầu `expectedStage`/`expectedVersion`; xung đột trả HTTP 409
  thay vì âm thầm ghi đè.
- Đọc yêu cầu quyền Dashboard `xem`; tạo/cập nhật yêu cầu `sua`. Danh mục được
  lấy từ tài khoản đăng nhập, không tin danh mục do app gửi lên.
- Chưa có danh bạ người dùng/đội, hạn xử lý/SLA, cảnh báo quá hạn, chuyển cấp
  hoặc tệp đính kèm.

**Còn cần xác minh khi triển khai:** áp dụng migration; kiểm tra quyền và phạm
vi dữ liệu bằng tài khoản thực; kiểm tra tạo, phân công, chuyển trạng thái,
phân trang, xung đột đồng thời và tải lại lịch sử từ database.

### Hợp đồng API bước 1–2 hiện tại

- `GET /api/mobile/v1/alerts?type=...&meterId=...`: cảnh báo vận hành hiện
  tại trong danh mục tài khoản, kèm khóa nguồn và phiếu liên kết (nếu có).
- `GET /api/mobile/v1/incidents?status=...&meterId=...&page=1&limit=50`:
  `{ incidents, page, hasMore }`; `limit` tối đa 200.
- `GET /api/mobile/v1/incidents/:incidentId`: chi tiết phiếu và lịch sử.
- `POST /api/mobile/v1/incidents`: tạo phiếu; trả `201` khi tạo mới, `200` khi
  khóa cảnh báo đã có phiếu tương ứng.
- `PATCH /api/mobile/v1/incidents/:incidentId`: cập nhật bước tiếp theo với
  `expectedStage`, `expectedVersion`, `note` và `assignee` khi cần; xung đột
  trả `409`.
- Năm route yêu cầu đăng nhập. API đặt `Cache-Control: no-store`; migration
  tạo bảng `mobile_incidents` và `mobile_incident_history`.

### Tích hợp app sau deploy API đợt 1

- Thêm GET chi tiết phiếu theo ID, hiển thị historyEvents và updatedAt.
- Mở phiếu liên kết từ cảnh báo; xử lý được phiếu không có thiết bị trên trang
  đang tải hoặc chưa nằm trong trang danh sách phiếu hiện tại.
- 409 tải lại trạng thái và giữ ghi chú; không tự gửi lại thao tác. Lỗi ghi
  chưa xác định buộc đọc lại thành công trước khi xử lý tiếp.
- Chưa nghiệm thu bằng tài khoản thật; kết quả kiểm thử và checklist nằm
  trong tài liệu bàn giao app 5.2.1.

### Bước 3 — Quản lý thiết bị Dreamhome và hỗ trợ hộ gia đình

**Trạng thái: Chờ API thiết bị/hộ gia đình**

- Đồng bộ thiết bị và vị trí lắp đặt theo tài khoản/hộ gia đình thay vì chỉ lưu
  cục bộ.
- Hỗ trợ nhiều thành viên được chia sẻ quyền phù hợp; ghi rõ ai có thể xem,
  thêm hoặc gỡ thiết bị.
- Xem lịch sử trạng thái/cảnh báo, lần nhận dữ liệu gần nhất và tình trạng kết
  nối broker.
- Cung cấp đường dẫn yêu cầu hỗ trợ hoặc liên hệ kỹ thuật từ trang chi tiết
  cảnh báo.
- Chỉ thêm quét mã/kiểm tra thiết bị nếu thiết bị và backend có định danh, quy
  trình xác thực tương ứng.

**Tiêu chí nghiệm thu:** danh sách thiết bị không mất khi đổi máy; dữ liệu chỉ
hiển thị cho tài khoản được cấp quyền; mất kết nối được phân biệt với trạng
thái bình thường.

### Bước 4 — Thông báo và báo cáo vận hành

**Trạng thái: Sau khi hoàn tất các bước dữ liệu và phân quyền**

- Đăng ký/hủy đăng ký thiết bị nhận push; tùy chọn nhóm thông báo không làm mất
  cảnh báo ưu tiên cao theo chính sách nghiệp vụ.
- SmartGrid: báo cáo sự cố tồn đọng, sự cố lặp lại và thời gian xử lý.
- Dreamhome: thông báo có ngữ cảnh thiết bị/vị trí và liên kết mở đúng màn hình.
- Cho phép người dùng gửi phản hồi về cảnh báo hoặc báo dữ liệu sai.

**Tiêu chí nghiệm thu:** push không chứa thông tin nhạy cảm trên màn hình khóa
ngoài nội dung đã được duyệt; mở push đưa đến đúng sự cố/thiết bị; có thể theo
dõi lỗi gửi và trạng thái nhận ở phía dịch vụ.

## Yêu cầu chung cho API tích hợp

- Quyền được kiểm tra ở backend theo tài khoản, vai trò và phạm vi trạm/hộ gia
  đình; không dựa vào việc ẩn nút trên app.
- ID ổn định; thời gian ISO 8601 có múi giờ; định nghĩa rõ enum mức độ/trạng
  thái và ý nghĩa của trạng thái dữ liệu cũ.
- Có phân trang/lọc cho danh sách lớn, mã lỗi nhất quán và thông tin tương quan
  để truy vết yêu cầu.
- API cập nhật trạng thái cần chống ghi đè đồng thời hoặc trả lỗi xung đột có
  thể xử lý; thao tác lặp lại không tạo nhiều bản ghi ngoài ý muốn.
- Không ghi token, mật khẩu hoặc payload nhạy cảm vào log; chỉ dùng HTTPS.
- Trước phát hành cần chạy migration theo quy trình database của dự án, xác
  nhận các route trên môi trường tích hợp và kiểm thử bằng tài khoản/role được
  cấp quyền; chưa có kiểm thử database hoặc deploy trong lần cập nhật này.

## Quy tắc quản lý tiến độ

- Cập nhật trạng thái từng bước trong tài liệu này: `Chờ API`, `Đang làm`,
  `Chờ kiểm thử` hoặc `Hoàn tất`.
- Không đánh dấu tính năng hoàn tất khi mới có giao diện hoặc dữ liệu giả.
- Mỗi bước cần kiểm thử thành công, lỗi API, mất mạng, quyền không hợp lệ và
  tải lại dữ liệu.
- Không thêm điều khiển thiết bị điện từ xa nếu chưa có thiết kế an toàn,
  phân quyền, xác nhận thao tác và phê duyệt nghiệp vụ riêng.
