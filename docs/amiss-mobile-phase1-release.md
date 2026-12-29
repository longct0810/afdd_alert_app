# Amiss Mobile 5.2.1 — tích hợp API cảnh báo và phiếu

## Phạm vi bàn giao

Người dùng đã xác nhận cập nhật API đợt 1 lên server. Bản app này sử dụng API
đã bàn giao trong SMARTGRID_; không yêu cầu thêm endpoint hoặc migration.
Chưa đăng nhập/kiểm tra dữ liệu thật trên server trong lần làm app này.

- GET chi tiết phiếu theo ID mỗi khi mở màn hình; tải lại khi làm mới dữ liệu.
  Chỉ bật thao tác sau khi tải chi tiết thành công; lỗi đọc vẫn giữ bản ghi
  trước và chỉ rõ cần tải lại trước khi xử lý.
- Mở phiếu liên kết trực tiếp từ chi tiết cảnh báo. Phiếu không có sẵn trong
  trang danh sách đã tải vẫn mở được và được cập nhật vào trạng thái app.
- Cho phép gửi thao tác phiếu API ngay cả khi điểm đo không có trong danh sách
  thiết bị đang mở. Backend vẫn quyết định quyền ghi; app không suy diễn
  quyền theo thiết bị có/không có trên trang hiện tại.
- Hiển thị lịch sử có hành động, ghi chú, mã tài khoản và thời gian địa phương;
  giữ tương thích trường lịch sử dạng chuỗi cũ khi chưa có historyEvents.
- PATCH gửi expectedStage và expectedVersion lấy từ bản ghi vừa đọc. HTTP 409
  tự đọc lại chi tiết, giữ ghi chú và yêu cầu người dùng kiểm tra trạng thái
  trước thao tác tiếp; không tự gửi lại PATCH.
- Khi kết quả ghi chưa xác định do mất mạng/lỗi phản hồi, giữ ghi chú và khóa
  nút xử lý đến khi đọc lại thành công. Không xem lỗi mạng là thao tác đã thất bại
  chắc chắn, vì server có thể đã lưu.
- Tránh chèn trùng phiếu khi server trả phiếu có sẵn. Mã điểm đo dùng chuỗi,
  bao gồm bộ lọc API, để giữ đầy đủ 20 chữ số.
- Thông báo lỗi phân biệt thiếu quyền, hết phiên, cảnh báo không còn, điểm đo
  ngoài phạm vi và dịch vụ chưa sẵn sàng. Hiện requestId hợp lệ để tra cứu;
  không hiện nội dung lỗi nội bộ tùy ý từ server.
- Phiên AMI hết hạn khi tải danh sách được xử lý bằng cùng luồng xóa phiên
  đã lưu như các loại tài khoản SmartGrid khác.

Phiên bản pubspec: `5.2.1+50201`, nhận diện trong app: `v5.2.1`.
Android hiện giữ quy ước versionName của dự án: `v5.2.1m`.

## Kiểm thử

Kết quả tại workspace:

- Kiểm thử riêng repository/cảnh báo/quy trình phiếu: 29/29 thành công.
- Toàn bộ app: 82 thành công, 4 lỗi cũ ở widget_test.dart như ghi chú dưới.
- Analyze: 28 lint mức info, cùng số lượng/mã lint trên bản gốc; không thêm
  error/warning hoặc lint ở các file production được sửa.
- Build Android debug thành công. Đã kiểm tra manifest APK: versionCode 50201,
  versionName v5.2.1m, minSdk 24, targetSdk 36.

APK thử nghiệm: `build/app/outputs/flutter-apk/app-debug.apk`.

Các kiểm thử repository/widget dùng HTTP giả lập; chưa thay thế nghiệm thu
server bằng tài khoản thật. Bao phủ API chi tiết và ID không khớp, dữ liệu lịch
sử, mã điểm đo dài, mã lỗi an toàn, mở phiếu liên kết ngoài trang đã tải,
khóa thao tác khi chưa đọc được chi tiết, 409 và mất mạng trong lúc ghi.

Bộ kiểm thử chung có 4 test cũ lỗi tại `test/widget_test.dart` liên quan màn
đăng nhập/định tuyến. Đã tái hiện cả 4 lỗi trên mã Git HEAD `d33f35b` trong
thư mục tạm với cùng dependency hiện có. Các test dùng lựa chọn/viewport cũ;
chưa sửa chúng trong phạm vi tích hợp phiếu.

`flutter analyze --no-pub` trên bản gốc ghi nhận 28 lint mức info, không có
error/warning. Đối chiếu lại sau cập nhật để phát hiện lint mới.

Lệnh kiểm tra:

```sh
flutter test --no-pub
flutter test --no-pub test/incident_workflow_test.dart test/ami_alerts_test.dart test/stations_repository_test.dart
flutter analyze --no-pub
flutter build apk --debug --no-pub
```

## Thử nghiệm trên server đã deploy

1. Đăng nhập tài khoản AMI có quyền Dashboard xem/sửa trong danh mục thử nghiệm.
2. Vào Cảnh báo → Chi tiết → Tạo phiếu. Xác nhận app mở phiếu, có bản ghi lịch
   sử tạo phiếu. Thử lại cùng cảnh báo phải mở cùng phiếu, không thêm bản sao.
3. Từ cảnh báo đã có phiếu, chọn Mở phiếu xử lý. Kiểm tra trạng thái/phiên bản
   mới nhất; thử mở phiếu cũ không thuộc trang đầu danh sách đã tải.
4. Tiếp nhận → Giao việc (nhập đội) → Xác minh kết quả (ghi chú) → Đóng phiếu.
   Đăng xuất/đăng nhập lại để kiểm tra dữ liệu còn trên backend.
5. Dùng hai phiên ở cùng phiếu: cập nhật ở phiên thứ nhất, thao tác bản cũ ở
   phiên thứ hai. Phiên thứ hai phải đọc lại trạng thái và giữ ghi chú, không
   tự gửi lại thao tác bằng version mới.
6. Ngắt mạng lúc đọc/lúc ghi: app báo lỗi, giữ bản ghi/ghi chú và cho tải lại.
7. Tài khoản chỉ có quyền xem vẫn đọc được nhưng backend từ chối ghi; tài
   khoản danh mục khác không mở được phiếu ngoài phạm vi.
8. Thử phân trang phiếu và chuyển giữa cảnh báo, phiếu, tổng quan; kiểm tra
   thời gian hiển thị theo múi giờ của điện thoại.

Hiện tạo phiếu thủ công vẫn tuân hợp đồng API đợt 1: điểm đo phải có trong
cảnh báo vận hành hiện tại. Khi điểm đo chưa có trong nguồn này, app báo lý
do và hướng người dùng sang trung tâm cảnh báo.

## Phạm vi các đợt sau

Trang chủ theo vai trò, lịch sử AFDD trên backend, đồng bộ hộ gia đình, push,
danh bạ giao việc/SLA và đính kèm hiện trường chưa thuộc bản 5.2.1. Tiếp tục
quy trình API trên SMARTGRID_ → người dùng deploy → tích hợp app cho mỗi đợt.
