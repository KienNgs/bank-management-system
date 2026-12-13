# Bank Management System

Cơ sở dữ liệu cho ngân hàng quy mô nhỏ, quản lý người dùng, tài khoản, giao dịch chuyển tiền, lịch sử biến động số dư và phân quyền theo vai trò (RBAC).

## Yêu cầu
- MySQL 8.0.16 trở lên (đã chạy thử trên 9.7.0; từ phiên bản 8.0.16 ràng buộc `CHECK` mới được kiểm tra thực tế).
- Engine: InnoDB.
- Bảng mã: `utf8mb4`.

## Cài đặt nhanh
1. Clone repository:
   ```bash
   git clone https://github.com/KienNgs/bank-management-system.git
   cd bank-management-system
   ```
2. Nạp toàn bộ cơ sở dữ liệu bằng `sql/install.sql` tại thư mục gốc của repo (dùng tài khoản `root`):
   ```bash
   mysql -u root -p --commands --force < sql/install.sql
   ```
   Hoặc mở `mysql` client (`mysql -u <user> -p --force --table`) rồi chạy trong dấu nhắc `mysql>`:
   ```sql
   source sql/install.sql
   ```
   > **Ghi chú**: Cờ `--force` giúp các lệnh cố tình sai trong file kiểm tra không làm dừng quá trình chạy file. Lệnh `source` trong `sql/install.sql` chỉ dùng được với `mysql` client dòng lệnh (trên MySQL 9.x cần `--commands` khi chạy qua `<`), không dùng được trong một số công cụ đồ họa như MySQL Workbench.

## Lược đồ và dữ liệu mẫu

### Mô hình dữ liệu

![Sơ đồ CSDL bank_db](docs/erd.png)

| Bảng | Vai trò | Khóa chính |
| :--- | :--- | :--- |
| `APP_USER` | Lưu thông tin người dùng và mật khẩu băm | `user_id` |
| `CURRENCY` | Danh mục loại tiền tệ hỗ trợ | `currency_code` |
| `ROLE` | Danh mục vai trò người dùng (`CUSTOMER`, `TELLER`, `AUDITOR`, `ADMIN`) | `role_id` |
| `PERMISSION` | Danh mục quyền hạn theo tài nguyên và hành động | `permission_id` |
| `ACCOUNT` | Lưu tài khoản ngân hàng, loại tiền và số dư | `account_number` |
| `TRANSFER` | Lưu lệnh chuyển tiền giữa hai tài khoản | `transfer_id` |
| `BALANCE_HISTORY` | Ghi nhận biến động số dư của từng tài khoản | `(account_number, entry_no)` |
| `USER_ROLE` | Gán vai trò cho người dùng | `(user_id, role_id)` |
| `ROLE_PERMISSION` | Gán quyền hạn cho từng vai trò | `(role_id, permission_id)` |

`BALANCE_HISTORY` là thực thể yếu phụ thuộc vào `ACCOUNT`; `USER_ROLE` và `ROLE_PERMISSION` là hai bảng kết hợp cho quan hệ nhiều-nhiều; `TRANSFER` có hai khóa ngoại cùng trỏ về `ACCOUNT` (`from_account` là tài khoản nguồn, `to_account` là tài khoản đích). Số tiền được lưu bằng `BIGINT` theo đơn vị nhỏ nhất của từng loại tiền.

### Quy tắc nghiệp vụ bảo vệ bằng ràng buộc
| Mã | Quy tắc | Cơ chế cài đặt trong `01_schema.sql` |
| :--- | :--- | :--- |
| BR1 | Số dư tài khoản không âm | `CHECK (balance >= 0)` (`chk_account_balance_nonneg`) |
| BR2 | Số tiền giao dịch và số tiền biến động lớn hơn 0 | `CHECK (amount > 0)` (`chk_transfer_amount_pos`), `CHECK (change_amount > 0)` (`chk_bh_change_amount_pos`) |
| BR3 | Tài khoản nguồn phải khác tài khoản đích | `CHECK (from_account <> to_account)` (`chk_transfer_diff_accounts`) |
| BR6 | Khóa chống trùng lặp giao dịch là duy nhất | `UNIQUE (idempotency_key)` (`uq_transfer_idempotency_key`) |
| BR8 | Số dư sau khớp với số dư trước cộng/trừ số tiền biến động | `CHECK` công thức theo `entry_type` (`chk_bh_balance_math`) |
| BR10 | Email và số điện thoại người dùng là duy nhất | `UNIQUE (email)` (`uq_app_user_email`), `UNIQUE (phone)` (`uq_app_user_phone`) |
| BR11 | Mỗi người dùng tối đa một tài khoản cho mỗi loại tiền | `UNIQUE (user_id, currency_code)` (`uq_account_user_currency`) |
| Khác | Giới hạn giá trị hợp lệ của trạng thái, loại tài khoản, loại biến động và liên kết `transfer_id` | `CHECK` (`chk_account_type`, `chk_account_status`, `chk_transfer_status`, `chk_bh_entry_type`, `chk_bh_balance_before_nonneg`, `chk_bh_balance_after_nonneg`, `chk_bh_transfer_link`) |

### Chạy
Trong dấu nhắc `mysql>`, chạy lần lượt:
```sql
source sql/01_schema.sql
source sql/06_seed.sql
```
> **Cảnh báo**: `01_schema.sql` sẽ xóa và tạo lại CSDL `bank_db`. Ở lần chạy đầu tiên khi chưa có `bank_db`, lệnh `DROP DATABASE IF EXISTS` phát sinh 1 cảnh báo, điều này là bình thường.

### Dữ liệu mẫu
Bộ dữ liệu mẫu trong `sql/06_seed.sql` gồm 2 loại tiền (`VND`, `USD`), 4 vai trò, 14 quyền, 6 người dùng và 6 tài khoản (trong đó có một tài khoản số dư bằng 0 và một tài khoản ở trạng thái `FROZEN` để thử nghiệm các tình huống biên). Toàn bộ dữ liệu và chuỗi mật khẩu băm đều là giá trị giả, chỉ dùng cho mục đích học tập.

### Kiểm tra
Trong dấu nhắc `mysql>`, chạy:
```sql
source demo/checks_1.sql
```
Kết quả đúng khi kiểm tra:
- Có 9 bảng trong `bank_db`.
- 12 lệnh sai ở Phần A đều bị từ chối.
- Truy vấn đối soát số dư theo BR8 trả về rỗng.
- Có 3 chỉ mục (`idx_bh_account_changed` trên lịch sử số dư theo thời gian, `idx_transfer_from_created` và `idx_transfer_to_created` trên giao dịch theo tài khoản nguồn và đích).
- Tổng cộng 12 ràng buộc `CHECK`. Số dòng dữ liệu mẫu từng bảng xem trong `demo/checks_1.sql`.

## Hàm kiểm tra quyền và trigger

### Hàm kiểm tra
| Tên hàm | Mô tả |
| :--- | :--- |
| `fn_has_permission(p_user_id, p_resource, p_action)` | Trả về `1` nếu người dùng có vai trò được cấp quyền `(resource, action)` khớp trong hệ thống RBAC, ngược lại trả về `0` |
| `fn_owns_account(p_user_id, p_account_number)` | Trả về `1` nếu `p_account_number` thuộc quyền sở hữu của `p_user_id`, ngược lại trả về `0` |

`fn_has_permission` truy vấn kết hợp 4 bảng RBAC (`USER_ROLE`, `ROLE_PERMISSION`, `PERMISSION`, cùng tham chiếu người dùng và vai trò) để xác định quyền hạn theo tài nguyên và hành động.

### Trigger bảo vệ quy tắc nghiệp vụ
| Trigger | Quy tắc | Bảng |
| :--- | :--- | :--- |
| `trg_bh_before_insert_active` | BR4 | `BALANCE_HISTORY` |
| `trg_transfer_before_insert` | BR4, BR5 | `TRANSFER` |
| `trg_bh_no_update` | BR7 | `BALANCE_HISTORY` |
| `trg_bh_no_delete` | BR7 | `BALANCE_HISTORY` |
| `trg_transfer_no_update_success` | BR9 | `TRANSFER` |
| `trg_transfer_no_delete_success` | BR9 | `TRANSFER` |
| `trg_account_before_update_close` | BR12 | `ACCOUNT` |

> **Ghi chú**: Dòng `TRANSFER` ở trạng thái `FAILED` không bị trigger BR4/BR5 chặn vì chỉ dùng để ghi lại một lần thử giao dịch bị từ chối, không phát sinh dịch chuyển tiền.

### Chạy
Trong dấu nhắc `mysql>`, sau khi đã nạp `sql/01_schema.sql` và `sql/06_seed.sql`, chạy lần lượt:
```sql
source sql/02_functions.sql
source sql/02_triggers.sql
```
> **Lưu ý thứ tự**: Phải nạp `06_seed.sql` trước `02_triggers.sql` vì dữ liệu mẫu có chèn lịch sử khởi tạo cho tài khoản `FROZEN`, nếu cài trigger BR4 trước sẽ bị chặn.

### Kiểm tra
Trong dấu nhắc `mysql>`, chạy:
```sql
source demo/checks_2.sql
```
Kết quả đúng khi kiểm tra:
- Các lệnh sai đều bị từ chối với thông báo bắt đầu bằng mã quy tắc (`BR4`, `BR5`, `BR7`, `BR9`, `BR12`).
- Các lệnh hợp lệ và các lệnh gọi hàm kiểm tra đều thành công đúng giá trị kỳ vọng.
- Có 7 trigger và 2 hàm trong `bank_db`.
- Dữ liệu trở về nguyên trạng sau `ROLLBACK`.

## Thủ tục lưu trữ

Các thủ tục kiểm tra quyền bằng `fn_has_permission` trước khi ghi dữ liệu và phát sinh lỗi qua `SIGNAL`.

### Danh sách thủ tục
| Thủ tục | Mô tả | Quyền cần có |
| :--- | :--- | :--- |
| `sp_register_user` | Tạo người dùng mới và gán vai trò mặc định `CUSTOMER` trong cùng giao dịch | `('USER', 'MANAGE')` |
| `sp_open_account` | Mở tài khoản mới với số dư `0` và trạng thái `ACTIVE` | `('ACCOUNT', 'OPEN')` |
| `sp_set_account_status` | Đổi trạng thái tài khoản sang `ACTIVE`, `FROZEN` hoặc `CLOSED` | `('ACCOUNT', 'FREEZE')` cho `ACTIVE`/`FROZEN`; `('ACCOUNT', 'CLOSE')` cho `CLOSED` |
| `sp_assign_role` | Gán thêm vai trò cho người dùng | `('ROLE', 'ASSIGN')` |
| `sp_deposit` | Nạp tiền vào tài khoản và ghi nhận lịch sử `DEPOSIT` trong cùng giao dịch | `('DEPOSIT', 'CREATE')` |
| `sp_withdraw` | Rút tiền từ tài khoản (kiểm tra đủ số dư) và ghi nhận lịch sử `WITHDRAW` trong cùng giao dịch | `('WITHDRAW', 'CREATE')` |
| `sp_transfer` | Chuyển tiền nguyên tử giữa hai tài khoản cùng loại tiền: khóa hai tài khoản theo thứ tự số tài khoản tăng dần; gửi lại cùng `idempotency_key` không trừ tiền lần nữa; lần bị từ chối vì nghiệp vụ được ghi lại bằng dòng trạng thái `FAILED`; tự thử lại tối đa 3 lần khi bế tắc | `('TRANSFER', 'CREATE')` và sở hữu tài khoản nguồn (`fn_owns_account`) |

### Quy ước thông báo lỗi
- Nhãn `AUTH:`, `INPUT:`, `STATE:`: lỗi nghiệp vụ kiểm tra quyền, dữ liệu đầu vào hoặc trạng thái bên trong thủ tục.
- Nhãn `BRx:`: lỗi quy tắc nghiệp vụ do trigger chặn (ví dụ `BR4`, `BR12`).
- Lỗi ràng buộc `UNIQUE` / `CHECK`: do MySQL tự báo (ví dụ trùng mã khóa `1062` cho `BR10`, `BR11`).

### Chạy
Trong dấu nhắc `mysql>`, nạp theo đúng thứ tự:
```sql
source sql/01_schema.sql
source sql/06_seed.sql
source sql/02_functions.sql
source sql/02_triggers.sql
source sql/03_procedures_admin.sql
source sql/03_procedures_money.sql
source sql/03_procedures_transfer.sql
```

### Kiểm tra
Trong dấu nhắc `mysql>`, trên CSDL vừa nạp mới, chạy các kịch bản kiểm tra thủ tục:
```sql
source demo/admin_checks.sql
source demo/transfer_checks.sql
```
> **Lưu ý**: Các file kiểm tra thủ tục (`demo/admin_checks.sql`, `demo/transfer_checks.sql`) làm thay đổi dữ liệu thật vì thủ tục tự mở và xác nhận giao dịch bên trong; khi cần chạy lại phải nạp lại từ `sql/01_schema.sql`.

## Báo cáo và tra cứu

Các đối tượng báo cáo phục vụ xuất sao kê, lọc giao dịch theo phạm vi phân quyền và đối soát số dư.

### Danh sách đối tượng
| Đối tượng | Loại | Mô tả | Quyền cần có |
| :--- | :--- | :--- | :--- |
| `sp_account_statement` | Thủ tục | Xuất sao kê biến động số dư của tài khoản theo khoảng thời gian `changed_at` | `('HISTORY', 'READ_ALL')` hoặc `('HISTORY', 'READ_OWN')` kèm sở hữu tài khoản |
| `sp_search_transfers` | Thủ tục | Tra cứu giao dịch chuyển tiền theo trạng thái, loại tiền, khoảng tiền và thời gian | `('TRANSFER', 'READ_ALL')` xem tất cả; `('TRANSFER', 'READ_OWN')` xem giao dịch liên quan |
| `v_balance_mismatch` | View | Đối soát số dư `ACCOUNT` với `balance_after` của dòng lịch sử mới nhất (trả về rỗng khi khớp BR8) | Đọc trên view |

### Chạy
Trong dấu nhắc `mysql>`, nạp sau tất cả các file schema, seed, hàm, trigger và thủ tục:
```sql
source sql/04_reports.sql
```

### Kiểm tra
Trong dấu nhắc `mysql>`, trên CSDL vừa nạp mới, chạy:
```sql
source demo/report_checks.sql
```
> **Lưu ý**: `demo/report_checks.sql` có gọi thủ tục giao dịch để dựng dữ liệu kiểm tra nên khi chạy lại phải nạp lại từ `sql/01_schema.sql`.

## Phân quyền cơ sở dữ liệu

Người dùng ứng dụng không thao tác trực tiếp lên bảng: các MySQL role không được cấp quyền `SELECT`, `INSERT`, `UPDATE`, `DELETE` trên bảng của `bank_db`. Mọi thay đổi dữ liệu đi qua thủ tục lưu trữ được cấp `EXECUTE` theo nguyên tắc tối thiểu (các thủ tục chạy theo `SQL SECURITY DEFINER` mặc định nên người gọi không cần quyền trên bảng hay hàm kiểm tra quyền).

### Role và quyền được cấp
| Role | Thủ tục được `EXECUTE` | Quyền khác |
| :--- | :--- | :--- |
| `role_customer` | `sp_transfer`, `sp_account_statement`, `sp_search_transfers` | Không |
| `role_teller` | `sp_open_account`, `sp_deposit`, `sp_withdraw`, `sp_account_statement`, `sp_search_transfers` | Không |
| `role_auditor` | `sp_account_statement`, `sp_search_transfers` | `SELECT` trên view `v_balance_mismatch`; không có quyền ghi |
| `role_admin` | `sp_register_user`, `sp_open_account`, `sp_set_account_status`, `sp_assign_role` | Không |

Bốn tài khoản demo `app_customer`, `app_teller`, `app_auditor`, `app_admin` (`@'localhost'`) được gán lần lượt bốn role trên và có role mặc định tương ứng. Mật khẩu demo nằm trong `sql/05_security.sql`, chỉ dùng cho demo và cần đổi khi triển khai thật.

### Chạy
Chạy bằng tài khoản quản trị (root), sau khi nạp các file schema, seed, hàm, trigger, thủ tục và báo cáo:
```sql
source sql/05_security.sql
```

### Kiểm tra
Nạp mới từ `sql/01_schema.sql` đến `sql/05_security.sql`, sau đó chạy từng phần của `demo/security_checks.sql` bằng tài khoản tương ứng:
```bash
mysql -u root -p --force --table             # Phần A: SHOW GRANTS
mysql -u app_customer -p --force --table     # Phần B
mysql -u app_teller -p --force --table       # Phần C
mysql -u app_auditor -p --force --table      # Phần D
mysql -u app_admin -p --force --table        # Phần E
```
Các lệnh bị từ chối ở tầng quyền MySQL (mã `1142` cho bảng, `1370` cho thủ tục). File kiểm tra làm thay đổi dữ liệu thật nên chạy lại phải nạp lại từ `sql/01_schema.sql`.

> **Giới hạn đã biết**: `p_actor_id` do tầng ứng dụng đã xác thực người dùng cuối truyền vào; tầng cơ sở dữ liệu không xác thực người dùng cuối (đăng nhập, phiên nằm ngoài phạm vi). Trong triển khai thật, mỗi tài khoản MySQL ở trên là tài khoản dịch vụ của backend, không phải của từng khách hàng.

## DEMO

File `demo/demo.sql` tổng hợp kịch bản trình diễn bảo vệ dự án gồm các bước.

### Cách chạy
Nạp mới toàn bộ từ `sql/01_schema.sql` đến `sql/05_security.sql`, sau đó đăng nhập bằng tài khoản `root` với cờ `--force --table` và chạy từng đoạn trong MySQL Workbench hoặc `mysql` client (hoặc `source demo/demo.sql`). Để chạy lại từ đầu, nạp lại từ `sql/01_schema.sql`.

### Tóm tắt các bước
1. Giới thiệu mô hình 9 bảng, số dòng dữ liệu mẫu, danh sách tài khoản và vai trò người dùng.
2. Chứng minh các ràng buộc tự bảo vệ của lược đồ (`BR1`, `BR2`, `BR3`, `BR8`, `BR10`, `BR11`).
3. Chuyển tiền nguyên tử thành công qua `sp_transfer` và đối chiếu 2 dòng `BALANCE_HISTORY`.
4. Chứng minh chống gửi lặp (`BR6`) với cùng `idempotency_key` không trừ tiền lần thứ hai.
5. Từ chối giao dịch vi phạm (vượt số dư, tài khoản `FROZEN`, khác loại tiền) và ghi lại dòng `FAILED`.
6. Chứng minh lịch sử số dư (`BR7`) và giao dịch `SUCCESS` (`BR9`) bất biến trước `UPDATE`/`DELETE`.
7. Nạp, rút tiền bởi `TELLER` và kiểm tra quy tắc đóng tài khoản số dư bằng `0` (`BR12`).
8. Kiểm tra phân quyền nghiệp vụ RBAC (`AUTH: permission denied`).
9. Xuất sao kê (`sp_account_statement`), lọc giao dịch (`sp_search_transfers`), kiểm tra `v_balance_mismatch` và tổng số dư hệ thống.
10. Đối soát cuối cùng theo `BR8` trên toàn bộ tài khoản.
11. Hướng dẫn trình diễn khóa đồng thời và chống bế tắc (`NFR2`) trên hai cửa sổ kết nối song song.

## Cấu trúc thư mục
```text
.
├── README.md
├── demo/
│   ├── admin_checks.sql
│   ├── checks_1.sql
│   ├── checks_2.sql
│   ├── demo.sql
│   ├── report_checks.sql
│   ├── security_checks.sql
│   └── transfer_checks.sql
├── docs/
│   ├── HUS.png
│   ├── data_dictionary.md
│   ├── erd.md
│   ├── erd.png
│   ├── report.pdf
│   ├── report.tex
│   └── traceability.md
└── sql/
    ├── 01_schema.sql
    ├── 02_functions.sql
    ├── 02_triggers.sql
    ├── 03_procedures_admin.sql
    ├── 03_procedures_money.sql
    ├── 03_procedures_transfer.sql
    ├── 04_reports.sql
    ├── 05_security.sql
    ├── 06_seed.sql
    └── install.sql
```

## Tài liệu
- [Báo cáo dự án cuối kỳ (PDF)](docs/report.pdf)
- [Mã nguồn báo cáo LaTeX (TEX)](docs/report.tex)
- [Sơ đồ thực thể – kết hợp (Mermaid)](docs/erd.md)
- [Sơ đồ cơ sở dữ liệu (PNG)](docs/erd.png)
- [Từ điển dữ liệu & phân tích chuẩn hóa BCNF (9 bảng)](docs/data_dictionary.md)
- [Bảng truy vết yêu cầu FR / BR / NFR](docs/traceability.md)
