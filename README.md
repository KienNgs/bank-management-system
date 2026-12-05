# Cơ sở dữ liệu quản lý tài khoản và chuyển tiền ngân hàng (Nhóm 5)

## Yêu cầu công nghệ
- MySQL 8.0.16 trở lên (đã chạy thật trên 9.7.0)
- Engine: InnoDB
- Charset: `utf8mb4`

## Cấu trúc thư mục
- `sql/`: kịch bản tạo schema (`01_schema.sql`) và dữ liệu mẫu (`06_seed.sql`)
- `demo/`: kịch bản kiểm tra ràng buộc và đối soát (`day1_checks.sql`)
- `docs/`: tài liệu dự án

## Cách chạy (tại thư mục gốc của repo)
Mở terminal ở thư mục gốc của repo và kết nối MySQL:

```bash
mysql -u root -p --force --table
```

Sau đó trong dấu nhắc `mysql>` gõ lần lượt theo thứ tự:

```sql
source sql/01_schema.sql
source sql/06_seed.sql
source demo/day1_checks.sql
```

> **Ghi chú**: Cờ `--force` dùng để các lệnh cố tình vi phạm ở Phần A trong `demo/day1_checks.sql` không làm dừng quá trình chạy file; ở lần chạy đầu tiên khi chưa có CSDL `bank_db`, lệnh `DROP DATABASE IF EXISTS` có 1 cảnh báo là bình thường.

## Kết quả mong đợi
- **Số bảng**: 9 bảng
- **Số dòng dữ liệu mẫu (seed)**:
  - `CURRENCY`: 2
  - `ROLE`: 4
  - `PERMISSION`: 14
  - `ROLE_PERMISSION`: 19
  - `APP_USER`: 6
  - `USER_ROLE`: 6
  - `ACCOUNT`: 6
  - `BALANCE_HISTORY`: 5
  - `TRANSFER`: 0
- **Kiểm tra Phần A (`demo/day1_checks.sql`)**: 12/12 lệnh sai bị từ chối đúng dự kiến
- **Đối soát BR8**: trả về rỗng (0 dòng)
- **Chỉ mục (NFR4)**: 3 chỉ mục (`idx_bh_account_changed`, `idx_transfer_from_created`, `idx_transfer_to_created`)
- **Ràng buộc `CHECK`**: tổng 12 ràng buộc `CHECK`

## Trạng thái tiến độ
- **Ngày 1**: Hoàn thành (schema, seed, kiểm tra ràng buộc).
- **Ngày 2 trở đi**: Trigger, hàm phân quyền, thủ tục, báo cáo, demo.
