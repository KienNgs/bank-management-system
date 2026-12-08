# Từ điển dữ liệu (`bank_db`)

CSDL sử dụng engine **InnoDB**, bảng mã **utf8mb4**, mọi khóa ngoại dùng `ON DELETE RESTRICT ON UPDATE RESTRICT`, số tiền lưu bằng `BIGINT` theo đơn vị nhỏ nhất của từng loại tiền.

## 1. `APP_USER`
Lưu thông tin người dùng hệ thống và chuỗi mật khẩu băm.

| Cột | Kiểu | Khóa | Ràng buộc | Ý nghĩa |
| :--- | :--- | :--- | :--- | :--- |
| `user_id` | `INT` | `PK` | `NOT NULL`, `AUTO_INCREMENT` | Mã định danh người dùng |
| `full_name` | `VARCHAR(100)` | | `NOT NULL` | Họ và tên đầy đủ |
| `email` | `VARCHAR(100)` | `UQ` | `NOT NULL`, `UNIQUE` | Địa chỉ email đăng ký (duy nhất) |
| `phone` | `VARCHAR(15)` | `UQ` | `NOT NULL`, `UNIQUE` | Số điện thoại liên hệ (duy nhất) |
| `password_hash` | `VARCHAR(255)` | | `NOT NULL` | Chuỗi mật khẩu đã băm |
| `created_at` | `DATETIME` | | `NOT NULL`, `DEFAULT CURRENT_TIMESTAMP` | Thời điểm tạo người dùng |

Ràng buộc cấp bảng:
- `PRIMARY KEY`: `pk_app_user` (`user_id`)
- `UNIQUE`: `uq_app_user_email` (`email`) — BR10
- `UNIQUE`: `uq_app_user_phone` (`phone`) — BR10

## 2. `CURRENCY`
Danh mục loại tiền tệ hỗ trợ trong hệ thống.

| Cột | Kiểu | Khóa | Ràng buộc | Ý nghĩa |
| :--- | :--- | :--- | :--- | :--- |
| `currency_code` | `CHAR(3)` | `PK` | `NOT NULL` | Mã tiền tệ chuẩn ISO 4217 (`VND`, `USD`) |
| `name` | `VARCHAR(50)` | | `NOT NULL` | Tên loại tiền tệ |
| `symbol` | `VARCHAR(5)` | | `NULL` | Ký hiệu tiền tệ (`₫`, `$`) |

Ràng buộc cấp bảng:
- `PRIMARY KEY`: `pk_currency` (`currency_code`)

## 3. `ROLE`
Danh mục vai trò phân quyền theo RBAC.

| Cột | Kiểu | Khóa | Ràng buộc | Ý nghĩa |
| :--- | :--- | :--- | :--- | :--- |
| `role_id` | `INT` | `PK` | `NOT NULL`, `AUTO_INCREMENT` | Mã vai trò |
| `role_name` | `VARCHAR(30)` | `UQ` | `NOT NULL`, `UNIQUE` | Tên vai trò (`CUSTOMER`, `TELLER`, `AUDITOR`, `ADMIN`) |
| `description` | `VARCHAR(255)` | | `NULL` | Mô tả vai trò |

Ràng buộc cấp bảng:
- `PRIMARY KEY`: `pk_role` (`role_id`)
- `UNIQUE`: `uq_role_name` (`role_name`)

## 4. `PERMISSION`
Danh mục quyền hạn theo cặp tài nguyên và hành động.

| Cột | Kiểu | Khóa | Ràng buộc | Ý nghĩa |
| :--- | :--- | :--- | :--- | :--- |
| `permission_id` | `INT` | `PK` | `NOT NULL`, `AUTO_INCREMENT` | Mã quyền hạn |
| `resource` | `VARCHAR(30)` | `UQ` | `NOT NULL` | Tên tài nguyên (`ACCOUNT`, `TRANSFER`, `DEPOSIT`, `WITHDRAW`, `USER`, `ROLE`, `HISTORY`) |
| `action` | `VARCHAR(30)` | `UQ` | `NOT NULL` | Hành động trên tài nguyên (`READ_OWN`, `READ_ALL`, `OPEN`, `FREEZE`, `CLOSE`, `CREATE`, `MANAGE`, `ASSIGN`) |

Ràng buộc cấp bảng:
- `PRIMARY KEY`: `pk_permission` (`permission_id`)
- `UNIQUE`: `uq_permission_resource_action` (`resource`, `action`)

## 5. `ACCOUNT`
Lưu tài khoản ngân hàng của người dùng, loại tiền tệ, số dư và trạng thái hoạt động.

| Cột | Kiểu | Khóa | Ràng buộc | Ý nghĩa |
| :--- | :--- | :--- | :--- | :--- |
| `account_number` | `VARCHAR(20)` | `PK` | `NOT NULL` | Số tài khoản ngân hàng |
| `user_id` | `INT` | `FK`, `UQ` | `NOT NULL` | Chủ sở hữu tài khoản, tham chiếu `APP_USER(user_id)` |
| `currency_code` | `CHAR(3)` | `FK`, `UQ` | `NOT NULL` | Mã tiền tệ tài khoản, tham chiếu `CURRENCY(currency_code)` |
| `account_type` | `VARCHAR(10)` | | `NOT NULL`, `CHECK` | Loại tài khoản (`CHECKING`, `SAVINGS`) |
| `balance` | `BIGINT` | | `NOT NULL`, `DEFAULT 0`, `CHECK` | Số dư hiện tại theo đơn vị nhỏ nhất (`>= 0`) |
| `status` | `VARCHAR(10)` | | `NOT NULL`, `DEFAULT 'ACTIVE'`, `CHECK` | Trạng thái (`ACTIVE`, `FROZEN`, `CLOSED`) |
| `opened_at` | `DATETIME` | | `NOT NULL`, `DEFAULT CURRENT_TIMESTAMP` | Thời điểm mở tài khoản |

Ràng buộc cấp bảng:
- `PRIMARY KEY`: `pk_account` (`account_number`)
- `FOREIGN KEY`: `fk_account_user` (`user_id`) → `APP_USER(user_id)` (`ON DELETE RESTRICT ON UPDATE RESTRICT`)
- `FOREIGN KEY`: `fk_account_currency` (`currency_code`) → `CURRENCY(currency_code)` (`ON DELETE RESTRICT ON UPDATE RESTRICT`)
- `UNIQUE`: `uq_account_user_currency` (`user_id`, `currency_code`) — BR11
- `CHECK`: `chk_account_type` (`account_type IN ('CHECKING', 'SAVINGS')`)
- `CHECK`: `chk_account_balance_nonneg` (`balance >= 0`) — BR1
- `CHECK`: `chk_account_status` (`status IN ('ACTIVE', 'FROZEN', 'CLOSED')`)

## 6. `TRANSFER`
Lưu lệnh chuyển tiền nội bộ giữa hai tài khoản cùng loại tiền.

| Cột | Kiểu | Khóa | Ràng buộc | Ý nghĩa |
| :--- | :--- | :--- | :--- | :--- |
| `transfer_id` | `BIGINT` | `PK` | `NOT NULL`, `AUTO_INCREMENT` | Mã giao dịch chuyển tiền |
| `from_account` | `VARCHAR(20)` | `FK` | `NOT NULL` | Tài khoản nguồn, tham chiếu `ACCOUNT(account_number)` |
| `to_account` | `VARCHAR(20)` | `FK` | `NOT NULL` | Tài khoản đích, tham chiếu `ACCOUNT(account_number)` |
| `amount` | `BIGINT` | | `NOT NULL`, `CHECK` | Số tiền chuyển (`> 0`) |
| `status` | `VARCHAR(10)` | | `NOT NULL`, `DEFAULT 'PENDING'`, `CHECK` | Trạng thái giao dịch (`PENDING`, `SUCCESS`, `FAILED`) |
| `description` | `VARCHAR(255)` | | `NULL` | Nội dung diễn giải giao dịch |
| `idempotency_key` | `VARCHAR(64)` | `UQ` | `NOT NULL`, `UNIQUE` | Khóa chống gửi lặp giao dịch |
| `created_at` | `DATETIME` | | `NOT NULL`, `DEFAULT CURRENT_TIMESTAMP` | Thời điểm tạo giao dịch |

Ràng buộc cấp bảng:
- `PRIMARY KEY`: `pk_transfer` (`transfer_id`)
- `FOREIGN KEY`: `fk_transfer_from_account` (`from_account`) → `ACCOUNT(account_number)` (`ON DELETE RESTRICT ON UPDATE RESTRICT`)
- `FOREIGN KEY`: `fk_transfer_to_account` (`to_account`) → `ACCOUNT(account_number)` (`ON DELETE RESTRICT ON UPDATE RESTRICT`)
- `UNIQUE`: `uq_transfer_idempotency_key` (`idempotency_key`) — BR6
- `CHECK`: `chk_transfer_amount_pos` (`amount > 0`) — BR2
- `CHECK`: `chk_transfer_status` (`status IN ('PENDING', 'SUCCESS', 'FAILED')`)
- `CHECK`: `chk_transfer_diff_accounts` (`from_account <> to_account`) — BR3

## 7. `BALANCE_HISTORY`
Thực thể yếu ghi nhận lịch sử biến động số dư bất biến của từng tài khoản.

| Cột | Kiểu | Khóa | Ràng buộc | Ý nghĩa |
| :--- | :--- | :--- | :--- | :--- |
| `account_number` | `VARCHAR(20)` | `PK`, `FK` | `NOT NULL` | Tài khoản biến động, tham chiếu `ACCOUNT(account_number)` |
| `entry_no` | `INT` | `PK` | `NOT NULL` | Số thứ tự bút toán tăng dần trong từng tài khoản |
| `entry_type` | `VARCHAR(10)` | | `NOT NULL`, `CHECK` | Loại biến động (`DEBIT`, `CREDIT`, `DEPOSIT`, `WITHDRAW`) |
| `change_amount` | `BIGINT` | | `NOT NULL`, `CHECK` | Số tiền thay đổi (`> 0`) |
| `balance_before` | `BIGINT` | | `NOT NULL`, `CHECK` | Số dư trước biến động (`>= 0`) |
| `balance_after` | `BIGINT` | | `NOT NULL`, `CHECK` | Số dư sau biến động (`>= 0`) |
| `changed_at` | `DATETIME` | | `NOT NULL`, `DEFAULT CURRENT_TIMESTAMP` | Thời điểm ghi nhận biến động |
| `transfer_id` | `BIGINT` | `FK` | `NULL` | Mã giao dịch liên quan (`NOT NULL` khi `DEBIT`/`CREDIT`, `NULL` khi `DEPOSIT`/`WITHDRAW`) |

Ràng buộc cấp bảng:
- `PRIMARY KEY`: `pk_balance_history` (`account_number`, `entry_no`)
- `FOREIGN KEY`: `fk_bh_account` (`account_number`) → `ACCOUNT(account_number)` (`ON DELETE RESTRICT ON UPDATE RESTRICT`)
- `FOREIGN KEY`: `fk_bh_transfer` (`transfer_id`) → `TRANSFER(transfer_id)` (`ON DELETE RESTRICT ON UPDATE RESTRICT`)
- `CHECK`: `chk_bh_entry_type` (`entry_type IN ('DEBIT', 'CREDIT', 'DEPOSIT', 'WITHDRAW')`)
- `CHECK`: `chk_bh_change_amount_pos` (`change_amount > 0`) — BR2
- `CHECK`: `chk_bh_balance_before_nonneg` (`balance_before >= 0`)
- `CHECK`: `chk_bh_balance_after_nonneg` (`balance_after >= 0`)
- `CHECK`: `chk_bh_balance_math` (`(entry_type IN ('CREDIT', 'DEPOSIT') AND balance_after = balance_before + change_amount) OR (entry_type IN ('DEBIT', 'WITHDRAW') AND balance_after = balance_before - change_amount)`) — BR8
- `CHECK`: `chk_bh_transfer_link` (`(entry_type IN ('DEBIT', 'CREDIT') AND transfer_id IS NOT NULL) OR (entry_type IN ('DEPOSIT', 'WITHDRAW') AND transfer_id IS NULL)`)

## 8. `USER_ROLE`
Bảng kết hợp của quan hệ nhiều-nhiều giữa `APP_USER` và `ROLE`.

| Cột | Kiểu | Khóa | Ràng buộc | Ý nghĩa |
| :--- | :--- | :--- | :--- | :--- |
| `user_id` | `INT` | `PK`, `FK` | `NOT NULL` | Mã người dùng, tham chiếu `APP_USER(user_id)` |
| `role_id` | `INT` | `PK`, `FK` | `NOT NULL` | Mã vai trò, tham chiếu `ROLE(role_id)` |
| `assigned_at` | `DATETIME` | | `NOT NULL`, `DEFAULT CURRENT_TIMESTAMP` | Thời điểm gán vai trò |

Ràng buộc cấp bảng:
- `PRIMARY KEY`: `pk_user_role` (`user_id`, `role_id`)
- `FOREIGN KEY`: `fk_user_role_user` (`user_id`) → `APP_USER(user_id)` (`ON DELETE RESTRICT ON UPDATE RESTRICT`)
- `FOREIGN KEY`: `fk_user_role_role` (`role_id`) → `ROLE(role_id)` (`ON DELETE RESTRICT ON UPDATE RESTRICT`)

## 9. `ROLE_PERMISSION`
Bảng kết hợp của quan hệ nhiều-nhiều giữa `ROLE` và `PERMISSION`.

| Cột | Kiểu | Khóa | Ràng buộc | Ý nghĩa |
| :--- | :--- | :--- | :--- | :--- |
| `role_id` | `INT` | `PK`, `FK` | `NOT NULL` | Mã vai trò, tham chiếu `ROLE(role_id)` |
| `permission_id` | `INT` | `PK`, `FK` | `NOT NULL` | Mã quyền hạn, tham chiếu `PERMISSION(permission_id)` |

Ràng buộc cấp bảng:
- `PRIMARY KEY`: `pk_role_permission` (`role_id`, `permission_id`)
- `FOREIGN KEY`: `fk_role_perm_role` (`role_id`) → `ROLE(role_id)` (`ON DELETE RESTRICT ON UPDATE RESTRICT`)
- `FOREIGN KEY`: `fk_role_perm_perm` (`permission_id`) → `PERMISSION(permission_id)` (`ON DELETE RESTRICT ON UPDATE RESTRICT`)

## Chỉ mục tối ưu truy vấn (NFR4)
- `idx_bh_account_changed` trên `BALANCE_HISTORY (account_number, changed_at)`: tăng tốc truy vấn sao kê theo tài khoản và khoảng thời gian.
- `idx_transfer_from_created` trên `TRANSFER (from_account, created_at)`: tăng tốc tra cứu giao dịch gửi theo thời gian.
- `idx_transfer_to_created` trên `TRANSFER (to_account, created_at)`: tăng tốc tra cứu giao dịch nhận theo thời gian.
