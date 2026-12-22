# AFDD MQTT cho tài khoản loại 2

Với `loaitaikhoan_mb = 2`, ứng dụng mở màn hình AFDD và nhận dữ liệu qua MQTT TCP:

- Broker: `iot.infras.com.vn:6306`
- Topic thiết bị: `HES/AMI/{imei}/{id-thiet-bi}`
- Người dùng nhập IMEI và ID thiết bị dạng số. Thiết bị chỉ được lưu sau khi broker xác nhận đăng ký topic thành công.
- Danh sách thiết bị được lưu cục bộ; ứng dụng đăng ký lại các topic đó khi kết nối.

Thông tin xác thực phải được truyền vào lúc build/run, không ghi vào mã nguồn:

```sh
flutter run \
  "--dart-define=AFDD_MQTT_USERNAME=<username>" \
  "--dart-define=AFDD_MQTT_PASSWORD=<password>"
```

Thay giá trị giữ chỗ bằng thông tin xác thực được cấp trong môi trường triển khai. `dart-define` được đóng gói vào ứng dụng, không phải kho bí mật; tài khoản broker nên giới hạn quyền vào đúng topic cần thiết. Kết nối TCP thường không mã hóa thông tin xác thực hoặc payload trên đường truyền.

Payload JSON hiện hỗ trợ các trường `imei`, `socongto`, `sukien`, `time`, `value`. `sukien = C_53_99` với `value` bắt đầu bằng `START` hiển thị cảnh báo phóng hồ quang; `STOP` xóa trạng thái cảnh báo đang hoạt động. Những sự kiện khác vẫn được hiển thị trong thông tin payload nhưng không thay đổi trạng thái hồ quang.
