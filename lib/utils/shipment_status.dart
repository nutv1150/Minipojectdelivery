import 'package:flutter/material.dart';

class ShipmentStatus {
  static String text(int s) {
    switch (s) {
      case 1:
        return 'รอไรเดอร์รับ';
      case 2:
        return 'กำลังไปรับสินค้า';
      case 3:
        return 'กำลังจัดส่ง';
      case 4:
        return 'จัดส่งสำเร็จ';
      default:
        return 'ไม่ทราบสถานะ';
    }
  }

  static Color color(int s) {
    switch (s) {
      case 1:
        return Colors.orange;
      case 2:
        return Colors.blue;
      case 3:
        return Colors.teal;
      case 4:
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  static IconData icon(int s) {
    switch (s) {
      case 1:
        return Icons.schedule;
      case 2:
        return Icons.local_shipping_outlined;
      case 3:
        return Icons.delivery_dining;
      case 4:
        return Icons.check_circle;
      default:
        return Icons.help_outline;
    }
  }
}
