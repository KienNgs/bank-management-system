DROP DATABASE IF EXISTS bank_db;
CREATE DATABASE bank_db CHARACTER SET utf8mb4;
USE bank_db;

-- 1) APP_USER: Lưu thông tin người dùng hệ thống (BR10: email và phone duy nhất; mật khẩu lưu dạng băm)
CREATE TABLE APP_USER (
    user_id       INT          NOT NULL AUTO_INCREMENT,
    full_name     VARCHAR(100) NOT NULL,
    email         VARCHAR(100) NOT NULL,
    phone         VARCHAR(15)  NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    created_at    DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT pk_app_user PRIMARY KEY (user_id),
    CONSTRAINT uq_app_user_email UNIQUE (email),
    CONSTRAINT uq_app_user_phone UNIQUE (phone)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 2) CURRENCY: Danh mục loại tiền tệ hỗ trợ (BR5, BR11)
CREATE TABLE CURRENCY (
    currency_code CHAR(3)     NOT NULL,
    name          VARCHAR(50) NOT NULL,
    symbol        VARCHAR(5)  NULL,
    CONSTRAINT pk_currency PRIMARY KEY (currency_code)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 3) ROLE: Danh mục vai trò phân quyền RBAC (CUSTOMER, TELLER, AUDITOR, ADMIN)
CREATE TABLE ROLE (
    role_id     INT          NOT NULL AUTO_INCREMENT,
    role_name   VARCHAR(30)  NOT NULL,
    description VARCHAR(255) NULL,
    CONSTRAINT pk_role PRIMARY KEY (role_id),
    CONSTRAINT uq_role_name UNIQUE (role_name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 4) PERMISSION: Danh mục quyền hạn theo tài nguyên và hành động (FR phân quyền)
CREATE TABLE PERMISSION (
    permission_id INT         NOT NULL AUTO_INCREMENT,
    resource      VARCHAR(30) NOT NULL,
    action        VARCHAR(30) NOT NULL,
    CONSTRAINT pk_permission PRIMARY KEY (permission_id),
    CONSTRAINT uq_permission_resource_action UNIQUE (resource, action)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 5) ACCOUNT: Tài khoản ngân hàng của người dùng (BR1: số dư >= 0, BR4: trạng thái, BR11: tối đa 1 TK/loại tiền)
CREATE TABLE ACCOUNT (
    account_number VARCHAR(20) NOT NULL,
    user_id        INT         NOT NULL,
    currency_code  CHAR(3)     NOT NULL,
    account_type   VARCHAR(10) NOT NULL,
    balance        BIGINT      NOT NULL DEFAULT 0,
    status         VARCHAR(10) NOT NULL DEFAULT 'ACTIVE',
    opened_at      DATETIME    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT pk_account PRIMARY KEY (account_number),
    CONSTRAINT fk_account_user FOREIGN KEY (user_id)
        REFERENCES APP_USER (user_id)
        ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_account_currency FOREIGN KEY (currency_code)
        REFERENCES CURRENCY (currency_code)
        ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT uq_account_user_currency UNIQUE (user_id, currency_code),
    CONSTRAINT chk_account_type CHECK (account_type IN ('CHECKING', 'SAVINGS')),
    CONSTRAINT chk_account_balance_nonneg CHECK (balance >= 0),
    CONSTRAINT chk_account_status CHECK (status IN ('ACTIVE', 'FROZEN', 'CLOSED'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 6) TRANSFER: Giao dịch chuyển tiền nội bộ (BR2: amount > 0, BR3: nguồn <> đích, BR6: idempotency_key duy nhất)
CREATE TABLE TRANSFER (
    transfer_id     BIGINT       NOT NULL AUTO_INCREMENT,
    from_account    VARCHAR(20)  NOT NULL,
    to_account      VARCHAR(20)  NOT NULL,
    amount          BIGINT       NOT NULL,
    status          VARCHAR(10)  NOT NULL DEFAULT 'PENDING',
    description     VARCHAR(255) NULL,
    idempotency_key VARCHAR(64)  NOT NULL,
    created_at      DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT pk_transfer PRIMARY KEY (transfer_id),
    CONSTRAINT fk_transfer_from_account FOREIGN KEY (from_account)
        REFERENCES ACCOUNT (account_number)
        ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_transfer_to_account FOREIGN KEY (to_account)
        REFERENCES ACCOUNT (account_number)
        ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT uq_transfer_idempotency_key UNIQUE (idempotency_key),
    CONSTRAINT chk_transfer_amount_pos CHECK (amount > 0),
    CONSTRAINT chk_transfer_status CHECK (status IN ('PENDING', 'SUCCESS', 'FAILED')),
    CONSTRAINT chk_transfer_diff_accounts CHECK (from_account <> to_account)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 7) BALANCE_HISTORY: Thực thể yếu ghi nhận biến động số dư bất biến (BR2, BR7, BR8)
CREATE TABLE BALANCE_HISTORY (
    account_number VARCHAR(20) NOT NULL,
    entry_no       INT         NOT NULL,
    entry_type     VARCHAR(10) NOT NULL,
    change_amount  BIGINT      NOT NULL,
    balance_before BIGINT      NOT NULL,
    balance_after  BIGINT      NOT NULL,
    changed_at     DATETIME    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    transfer_id    BIGINT      NULL,
    CONSTRAINT pk_balance_history PRIMARY KEY (account_number, entry_no),
    CONSTRAINT fk_bh_account FOREIGN KEY (account_number)
        REFERENCES ACCOUNT (account_number)
        ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_bh_transfer FOREIGN KEY (transfer_id)
        REFERENCES TRANSFER (transfer_id)
        ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT chk_bh_entry_type CHECK (entry_type IN ('DEBIT', 'CREDIT', 'DEPOSIT', 'WITHDRAW')),
    CONSTRAINT chk_bh_change_amount_pos CHECK (change_amount > 0),
    CONSTRAINT chk_bh_balance_before_nonneg CHECK (balance_before >= 0),
    CONSTRAINT chk_bh_balance_after_nonneg CHECK (balance_after >= 0),
    CONSTRAINT chk_bh_balance_math CHECK (
        (entry_type IN ('CREDIT', 'DEPOSIT') AND balance_after = balance_before + change_amount)
        OR
        (entry_type IN ('DEBIT', 'WITHDRAW') AND balance_after = balance_before - change_amount)
    ),
    CONSTRAINT chk_bh_transfer_link CHECK (
        (entry_type IN ('DEBIT', 'CREDIT') AND transfer_id IS NOT NULL)
        OR
        (entry_type IN ('DEPOSIT', 'WITHDRAW') AND transfer_id IS NULL)
    )
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 8) USER_ROLE: Bảng kết hợp N-N giữa APP_USER và ROLE (FR phân quyền)
CREATE TABLE USER_ROLE (
    user_id     INT      NOT NULL,
    role_id     INT      NOT NULL,
    assigned_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT pk_user_role PRIMARY KEY (user_id, role_id),
    CONSTRAINT fk_user_role_user FOREIGN KEY (user_id)
        REFERENCES APP_USER (user_id)
        ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_user_role_role FOREIGN KEY (role_id)
        REFERENCES ROLE (role_id)
        ON DELETE RESTRICT ON UPDATE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 9) ROLE_PERMISSION: Bảng kết hợp N-N giữa ROLE và PERMISSION (FR phân quyền)
CREATE TABLE ROLE_PERMISSION (
    role_id       INT NOT NULL,
    permission_id INT NOT NULL,
    CONSTRAINT pk_role_permission PRIMARY KEY (role_id, permission_id),
    CONSTRAINT fk_role_perm_role FOREIGN KEY (role_id)
        REFERENCES ROLE (role_id)
        ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_role_perm_perm FOREIGN KEY (permission_id)
        REFERENCES PERMISSION (permission_id)
        ON DELETE RESTRICT ON UPDATE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Chỉ mục tối ưu truy vấn lịch sử và giao dịch (NFR4)
CREATE INDEX idx_bh_account_changed ON BALANCE_HISTORY (account_number, changed_at);
CREATE INDEX idx_transfer_from_created ON TRANSFER (from_account, created_at);
CREATE INDEX idx_transfer_to_created ON TRANSFER (to_account, created_at);
