# AFDD MQTT cho tài khoản loại 2

Với `loaitaikhoan_mb = 2`, ứng dụng mở màn hình AFDD và nhận dữ liệu qua MQTT TCP:

- Broker: `iot.infras.com.vn:6306`
- Topic thiết bị: `HES/AMI/{imei}/{id-thiet-bi}`
- Người dùng nhập IMEI và ID thiết bị dạng số. Thiết bị chỉ được lưu sau khi broker xác nhận đăng ký topic thành công.
- Khi khai báo, người dùng chọn phòng khách, phòng bếp, phòng ngủ, phòng làm việc, phòng trẻ em, hành lang hoặc nhập vị trí khác. Vị trí được lưu cùng thiết bị trên máy.
- Danh sách thiết bị được lưu cục bộ; ứng dụng đăng ký lại các topic đó khi kết nối.
- Icon thiết bị hiển thị chấm xanh khi có dữ liệu MQTT trong 3 phút gần nhất và broker còn kết nối; chấm đỏ khi không có kết nối hoặc dữ liệu đã cũ. Huy hiệu trên icon phân biệt cảnh báo hồ quang, trạng thái bình thường và chưa có dữ liệu.

Thông tin xác thực phải được truyền vào lúc build/run, không ghi vào mã nguồn:

```sh
flutter run \
  "--dart-define=AFDD_MQTT_USERNAME=<username>" \
  "--dart-define=AFDD_MQTT_PASSWORD=<password>"
```

Thay giá trị giữ chỗ bằng thông tin xác thực được cấp trong môi trường triển khai. `dart-define` được đóng gói vào ứng dụng, không phải kho bí mật; tài khoản broker nên giới hạn quyền vào đúng topic cần thiết. Kết nối TCP thường không mã hóa thông tin xác thực hoặc payload trên đường truyền.

Khi build APK release cũng phải truyền cả hai giá trị; nếu bỏ qua, ứng dụng sẽ
báo `Bản cài đặt thiếu cấu hình kết nối thiết bị.` và không thử kết nối broker:

```sh
flutter build apk --release \
  "--dart-define=AFDD_MQTT_USERNAME=<username>" \
  "--dart-define=AFDD_MQTT_PASSWORD=<password>"
```

Payload JSON hiện hỗ trợ các trường `imei`, `socongto`, `sukien`, `time`, `value`. `sukien = C_53_99` với `value` bắt đầu bằng `START` hiển thị cảnh báo phóng hồ quang; `STOP` xóa trạng thái cảnh báo đang hoạt động. Những sự kiện khác vẫn được hiển thị trong thông tin payload nhưng không thay đổi trạng thái hồ quang.
