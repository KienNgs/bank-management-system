# Sơ đồ thực thể – kết hợp (ERD)

```mermaid
erDiagram
    APP_USER {
        INT user_id PK
        VARCHAR full_name
        VARCHAR email UK
        VARCHAR phone UK
        VARCHAR password_hash
        DATETIME created_at
    }

    CURRENCY {
        CHAR currency_code PK
        VARCHAR name
        VARCHAR symbol
    }

    ACCOUNT {
        VARCHAR account_number PK
        INT user_id FK
        CHAR currency_code FK
        VARCHAR account_type
        BIGINT balance
        VARCHAR status
        DATETIME opened_at
    }

    TRANSFER {
        BIGINT transfer_id PK
        VARCHAR from_account FK
        VARCHAR to_account FK
        BIGINT amount
        VARCHAR status
        VARCHAR description
        VARCHAR idempotency_key UK
        DATETIME created_at
    }

    BALANCE_HISTORY {
        VARCHAR account_number PK,FK
        INT entry_no PK
        VARCHAR entry_type
        BIGINT change_amount
        BIGINT balance_before
        BIGINT balance_after
        DATETIME changed_at
        BIGINT transfer_id FK
    }

    ROLE {
        INT role_id PK
        VARCHAR role_name UK
        VARCHAR description
    }

    PERMISSION {
        INT permission_id PK
        VARCHAR resource UK
        VARCHAR action UK
    }

    USER_ROLE {
        INT user_id PK,FK
        INT role_id PK,FK
        DATETIME assigned_at
    }

    ROLE_PERMISSION {
        INT role_id PK,FK
        INT permission_id PK,FK
    }

    APP_USER ||--o{ ACCOUNT : "so_huu"
    CURRENCY ||--o{ ACCOUNT : "don_vi_tien"
    ACCOUNT ||--o{ TRANSFER : "gui"
    ACCOUNT ||--o{ TRANSFER : "nhan"
    ACCOUNT ||--o{ BALANCE_HISTORY : "lich_su"
    TRANSFER |o--o{ BALANCE_HISTORY : "phat_sinh"
    APP_USER ||--o{ USER_ROLE : "gan_vai_tro"
    ROLE ||--o{ USER_ROLE : "thuoc_vai_tro"
    ROLE ||--o{ ROLE_PERMISSION : "cap_quyen"
    PERMISSION ||--o{ ROLE_PERMISSION : "duoc_cap"
```

## Giải thích mô hình
- `BALANCE_HISTORY` là thực thể yếu phụ thuộc định danh vào `ACCOUNT` với khóa chính kép `(account_number, entry_no)`; cột `transfer_id` bắt buộc khác `NULL` đối với `DEBIT`/`CREDIT` và bằng `NULL` đối với `DEPOSIT`/`WITHDRAW`.
- `USER_ROLE` và `ROLE_PERMISSION` là hai bảng kết hợp giải quyết hai quan hệ nhiều-nhiều trong mô hình phân quyền RBAC giữa `APP_USER`, `ROLE` và `PERMISSION`.
- `TRANSFER` có hai khóa ngoại cùng trỏ về `ACCOUNT` (`from_account` đóng vai trò tài khoản nguồn gửi tiền và `to_account` đóng vai trò tài khoản đích nhận tiền).
- Toàn bộ giá trị tiền tệ (`balance`, `amount`, `change_amount`, `balance_before`, `balance_after`) được lưu bằng số nguyên `BIGINT` theo đơn vị nhỏ nhất của loại tiền tệ.
