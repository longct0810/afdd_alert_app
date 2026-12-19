enum UserRole { manager, customer }

enum ArcFaultStatus { normal, seriesArc, parallelArc, warning }

class AfddIncident {
  final String ticketId;
  final String locationName;
  final String address;
  final String deviceCode; // Ví dụ: YCAFDD-63
  final String faultType;  // Hồ quang nối tiếp (Series Arc)
  final String breakerStatus; // Đã tự động cắt (NC Open)
  final String detectedAt;
  final String teamAssigned;
  final int stepProgress; // 0: Phát hiện, 1: Xác nhận, 2: Đang xử lý, 3: Nghiệm thu

  const AfddIncident({
    required this.ticketId,
    required this.locationName,
    required this.address,
    required this.deviceCode,
    required this.faultType,
    required this.breakerStatus,
    required this.detectedAt,
    required this.teamAssigned,
    required this.stepProgress,
  });
}

class RoomBranch {
  final String name;
  final String deviceCode;
  final bool isNcClosed; // true = NC khép mạch (An toàn), false = NC hở mạch
  final ArcFaultStatus status;

  const RoomBranch({
    required this.name,
    required this.deviceCode,
    required this.isNcClosed,
    required this.status,
  });
}
