
CREATE DATABASE gym_management;
GO

USE gym_management;
GO

-- 1. Admin
CREATE TABLE Admin (
    admin_id    INT PRIMARY KEY,
    first_name  NVARCHAR(50)  NOT NULL,
    last_name   NVARCHAR(50)  NOT NULL,
    phone       VARCHAR(20),
    email       NVARCHAR(100) UNIQUE
);

-- 2. Receptionist
CREATE TABLE Receptionist (
    receptionist_id INT PRIMARY KEY,
    first_name      NVARCHAR(50)  NOT NULL,
    last_name       NVARCHAR(50)  NOT NULL,
    phone           VARCHAR(20),
    email           NVARCHAR(100) UNIQUE
);

-- 3. Trainer (Admin manages Trainer: 1..1 -> admin_id NOT NULL)
CREATE TABLE Trainer (
    trainer_id  INT PRIMARY KEY,
    admin_id    INT NOT NULL,
    first_name  NVARCHAR(50) NOT NULL,
    last_name   NVARCHAR(50) NOT NULL,
    phone       VARCHAR(20),
    street      NVARCHAR(100),
    city        NVARCHAR(50),
    CONSTRAINT fk_trainer_admin
        FOREIGN KEY (admin_id) REFERENCES Admin(admin_id)
);

-- 4. Subscription_Plan (Admin defines Plan: 1..1)
CREATE TABLE Subscription_Plan (
    subscription_plan_id INT PRIMARY KEY,
    admin_id             INT NOT NULL,
    plan_name            NVARCHAR(100) NOT NULL,
    duration_months      INT NOT NULL CHECK (duration_months > 0),
    price                DECIMAL(10,2) NOT NULL CHECK (price >= 0),
    description          NVARCHAR(MAX),
    CONSTRAINT fk_plan_admin
        FOREIGN KEY (admin_id) REFERENCES Admin(admin_id)
);

-- 5. Member
--    registers: Receptionist -> Member 1..1 (receptionist_id NOT NULL)
--    coaches:   Trainer -> Member 0..1      (trainer_id nullable)
CREATE TABLE Member (
    membership_id     INT PRIMARY KEY,
    trainer_id        INT NULL,
    receptionist_id   INT NOT NULL,
    first_name        NVARCHAR(50) NOT NULL,
    last_name         NVARCHAR(50) NOT NULL,
    phone             VARCHAR(20),
    street            NVARCHAR(100),
    city              NVARCHAR(50),
    registration_date DATE NOT NULL DEFAULT (CAST(GETDATE() AS DATE)),
    CONSTRAINT fk_member_trainer
        FOREIGN KEY (trainer_id) REFERENCES Trainer(trainer_id)
        ON DELETE SET NULL,
    CONSTRAINT fk_member_receptionist
        FOREIGN KEY (receptionist_id) REFERENCES Receptionist(receptionist_id)
);

-- 6. Subscription (weak entity of Member via "holds"; also chosen_plan and handles)
CREATE TABLE Subscription (
    subscription_id      INT PRIMARY KEY,
    membership_id        INT NOT NULL,
    subscription_plan_id INT NOT NULL,
    receptionist_id      INT NOT NULL,
    start_date           DATE NOT NULL,
    end_date             DATE NOT NULL,
    agreed_price         DECIMAL(10,2) NOT NULL CHECK (agreed_price >= 0),
    CONSTRAINT chk_sub_dates CHECK (end_date >= start_date),
    CONSTRAINT fk_sub_member
        FOREIGN KEY (membership_id) REFERENCES Member(membership_id)
        ON DELETE CASCADE,
    CONSTRAINT fk_sub_plan
        FOREIGN KEY (subscription_plan_id) REFERENCES Subscription_Plan(subscription_plan_id),
    CONSTRAINT fk_sub_receptionist
        FOREIGN KEY (receptionist_id) REFERENCES Receptionist(receptionist_id)
);

-- 7. Payment (weak entity of Subscription via "paid_by"; processed by Receptionist)
CREATE TABLE Payment (
    subscription_id INT NOT NULL,
    payment_no      INT NOT NULL,
    receptionist_id INT NOT NULL,
    amount          DECIMAL(10,2) NOT NULL CHECK (amount > 0),
    payment_date    DATE NOT NULL DEFAULT (CAST(GETDATE() AS DATE)),
    payment_method  VARCHAR(30) NOT NULL,
    PRIMARY KEY (subscription_id, payment_no),
    CONSTRAINT chk_payment_method
        CHECK (payment_method IN ('Cash','Card','Bank Transfer','Mobile Wallet')),
    CONSTRAINT fk_payment_sub
        FOREIGN KEY (subscription_id) REFERENCES Subscription(subscription_id)
        ON DELETE CASCADE,
    CONSTRAINT fk_payment_receptionist
        FOREIGN KEY (receptionist_id) REFERENCES Receptionist(receptionist_id)
);

-- 8. Attendance (weak entity of Member via "attends"; recorded by Receptionist)
CREATE TABLE Attendance (
    membership_id   INT NOT NULL,
    check_in_at     DATETIME2 NOT NULL,
    receptionist_id INT NOT NULL,
    check_out_at    DATETIME2 NULL,
    PRIMARY KEY (membership_id, check_in_at),
    CONSTRAINT chk_att_times CHECK (check_out_at IS NULL OR check_out_at >= check_in_at),
    CONSTRAINT fk_att_member
        FOREIGN KEY (membership_id) REFERENCES Member(membership_id)
        ON DELETE CASCADE,
    CONSTRAINT fk_att_receptionist
        FOREIGN KEY (receptionist_id) REFERENCES Receptionist(receptionist_id)
);

-- 9. Class (Trainer teaches Class: 1..1)
CREATE TABLE Class (
    class_id         INT PRIMARY KEY,
    trainer_id       INT NOT NULL,
    class_name       NVARCHAR(100) NOT NULL,
    start_at         DATETIME2 NOT NULL,
    duration_minutes INT NOT NULL CHECK (duration_minutes > 0),
    capacity         INT NOT NULL CHECK (capacity > 0),
    CONSTRAINT fk_class_trainer
        FOREIGN KEY (trainer_id) REFERENCES Trainer(trainer_id)
);

-- 10. Class_Booking (M:N Member <-> Class, with booked_at and booking_status)
CREATE TABLE Class_Booking (
    membership_id  INT NOT NULL,
    class_id       INT NOT NULL,
    booked_at      DATETIME2 NOT NULL DEFAULT SYSDATETIME(),
    booking_status VARCHAR(20) NOT NULL DEFAULT 'Booked',
    PRIMARY KEY (membership_id, class_id),
    CONSTRAINT chk_booking_status
        CHECK (booking_status IN ('Booked','Cancelled','Attended','No-Show')),
    CONSTRAINT fk_booking_member
        FOREIGN KEY (membership_id) REFERENCES Member(membership_id)
        ON DELETE CASCADE,
    CONSTRAINT fk_booking_class
        FOREIGN KEY (class_id) REFERENCES Class(class_id)
        ON DELETE CASCADE
);
GO

-- ------------------------------------------------------------------
-- ALTER TABLE: structural modifications (project requirement)
-- ------------------------------------------------------------------

-- Alter 1: add a UNIQUE constraint so two plans cannot share the same name
ALTER TABLE Subscription_Plan
    ADD CONSTRAINT uq_plan_name UNIQUE (plan_name);

-- Alter 2: add a CHECK constraint to keep class capacity realistic
ALTER TABLE Class
    ADD CONSTRAINT chk_class_capacity_max CHECK (capacity <= 200);
GO

-- Indexes on foreign keys not already covered by a primary key
CREATE INDEX idx_member_trainer      ON Member(trainer_id);
CREATE INDEX idx_member_receptionist ON Member(receptionist_id);
CREATE INDEX idx_sub_member          ON Subscription(membership_id);
CREATE INDEX idx_sub_plan            ON Subscription(subscription_plan_id);
CREATE INDEX idx_class_trainer       ON Class(trainer_id);
CREATE INDEX idx_booking_class       ON Class_Booking(class_id);
GO

-- ------------------------------------------------------------------
-- Derived attributes (shown as "()" in the diagram) implemented as views
-- ------------------------------------------------------------------


-- Trainer.assigned_member_count()
CREATE VIEW v_trainer_member_count AS
SELECT t.trainer_id,
       COUNT(m.membership_id) AS assigned_member_count
FROM Trainer t
LEFT JOIN Member m ON m.trainer_id = t.trainer_id
GROUP BY t.trainer_id;
GO

-- Attendance.visit_duration() in minutes
CREATE VIEW v_attendance_duration AS
SELECT membership_id,
       check_in_at,
       check_out_at,
       DATEDIFF(MINUTE, check_in_at, check_out_at) AS visit_duration_minutes
FROM Attendance;
GO

