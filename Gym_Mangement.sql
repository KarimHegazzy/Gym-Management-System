
-- DATABASE, TABLES, CONSTRAINTS, INDEXES AND VIEWS

CREATE DATABASE gym_management;
GO

USE gym_management;
GO


CREATE TABLE Admin (
    admin_id    INT PRIMARY KEY,
    first_name  NVARCHAR(50)  NOT NULL,
    last_name   NVARCHAR(50)  NOT NULL,
    phone       VARCHAR(20),
    email       NVARCHAR(100) UNIQUE
);


CREATE TABLE Receptionist (
    receptionist_id INT PRIMARY KEY,
    first_name      NVARCHAR(50)  NOT NULL,
    last_name       NVARCHAR(50)  NOT NULL,
    phone           VARCHAR(20),
    email           NVARCHAR(100) UNIQUE
);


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


CREATE TABLE Class_Booking (
    membership_id  INT NOT NULL,
    class_id       INT NOT NULL,
    booked_at      DATETIME2 NOT NULL DEFAULT GETDATE(),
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



ALTER TABLE Subscription_Plan
    ADD CONSTRAINT uq_plan_name UNIQUE (plan_name);


ALTER TABLE Class
    ADD CONSTRAINT chk_class_capacity_max CHECK (capacity <= 200);
GO


CREATE INDEX idx_member_trainer      ON Member(trainer_id);
CREATE INDEX idx_member_receptionist ON Member(receptionist_id);
CREATE INDEX idx_sub_member          ON Subscription(membership_id);
CREATE INDEX idx_sub_plan            ON Subscription(subscription_plan_id);
CREATE INDEX idx_class_trainer       ON Class(trainer_id);
CREATE INDEX idx_booking_class       ON Class_Booking(class_id);
GO


CREATE VIEW v_trainer_member_count AS
SELECT t.trainer_id,
       COUNT(m.membership_id) AS assigned_member_count
FROM Trainer t
LEFT JOIN Member m ON m.trainer_id = t.trainer_id
GROUP BY t.trainer_id;
GO


CREATE VIEW v_attendance_duration AS
SELECT membership_id,
       check_in_at,
       check_out_at,
       DATEDIFF(MINUTE, check_in_at, check_out_at) AS visit_duration_minutes
FROM Attendance;
GO


-- SAMPLE DATA (INSERT) AND UPDATE / DELETE WITH WHERE


INSERT INTO Admin (admin_id, first_name, last_name, phone, email)
VALUES
    (240001, 'Mahmoud', 'Hassan', '01001234501', 'mahmoud.hassan@powerfit.eg'),
    (240002, 'Salma', 'Farouk', '01112345602', 'salma.farouk@powerfit.eg'),
    (240003, 'Karim', 'Abdelrahman', '01223456703', 'karim.abdelrahman@powerfit.eg'),
    (240004, 'Nourhan', 'Samir', '01554567804', 'nourhan.samir@powerfit.eg'),
    (240005, 'Tarek', 'Mostafa', '01065678905', 'tarek.mostafa@powerfit.eg');

INSERT INTO Receptionist (receptionist_id, first_name, last_name, phone, email)
VALUES
    (200001, 'Heba', 'Adel', '01012340011', 'heba.adel@powerfit.eg'),
    (200002, 'Omar', 'Khaled', '01123450022', 'omar.khaled@powerfit.eg'),
    (200003, 'Mona', 'Ibrahim', '01234560033', 'mona.ibrahim@powerfit.eg'),
    (200004, 'Youssef', 'Nabil', '01545670044', 'youssef.nabil@powerfit.eg'),
    (200005, 'Dina', 'Ashraf', '01056780055', 'dina.ashraf@powerfit.eg');

INSERT INTO Trainer (trainer_id, admin_id, first_name, last_name, phone, street, city)
VALUES
    (230001, 240001, 'Ahmed', 'Salah', '01011112222', '12 El-Nasr Street', 'Cairo'),
    (230002, 240001, 'Mariam', 'Fathy', '01122223333', '5 Tahrir Street', 'Giza'),
    (230003, 240002, 'Hossam', 'Taha', '01233334444', '27 Port Said Street', 'Alexandria'),
    (230004, 240002, 'Rania', 'Magdy', '01544445555', '8 El-Haram Street', 'Giza'),
    (230005, 240003, 'Mostafa', 'Ragab', '01055556666', '31 El-Geish Street', 'Cairo'),
    (230006, 240003, 'Laila', 'Mansour', '01166667777', '14 Corniche Road', 'Alexandria');

INSERT INTO Subscription_Plan (subscription_plan_id, admin_id, plan_name, duration_months, price, description)
VALUES
    (1, 240001, 'Monthly Basic', 1, 450.00, 'Gym access for one month during open hours'),
    (2, 240001, 'Quarterly Standard', 3, 1200.00, 'Gym access and group classes for three months'),
    (3, 240002, 'Semi-Annual Plus', 6, 2200.00, 'Gym access, group classes and one fitness assessment'),
    (4, 240002, 'Annual Premium', 12, 4000.00, 'Full access, unlimited classes and personal trainer sessions'),
    (5, 240003, 'Student Monthly', 1, 350.00, 'Discounted monthly plan for students with a valid ID');

INSERT INTO Member (membership_id, trainer_id, receptionist_id, first_name, last_name, phone, street, city, registration_date)
VALUES
    (250001, 230001, 200001, 'Ali', 'Hassan', '01010000001', '3 Salah Salem Street', 'Cairo', '2026-01-10'),
    (250002, 230002, 200002, 'Fatma', 'Ibrahim', '01120000002', '18 El-Tahrir Street', 'Giza', '2026-02-03'),
    (250003, 230001, 200001, 'Mohamed', 'Sherif', '01230000003', '45 El-Haram Street', 'Giza', '2026-03-15'),
    (250004, 230004, 200003, 'Nada', 'Ayman', '01540000004', '9 Syria Street', 'Alexandria', '2026-04-20'),
    (250005, 230003, 200002, 'Youssef', 'Mahmoud', '01050000005', '22 Corniche Road', 'Alexandria', '2026-05-08'),
    (250006, NULL, 200004, 'Hana', 'Tamer', '01160000006', '7 Makram Ebeid Street', 'Cairo', '2026-06-12'),
    (250007, 230005, 200003, 'Omar', 'Fawzy', '01270000007', '60 El-Nasr Street', 'Cairo', '2026-08-01'),
    (250008, NULL, 200005, 'Salma', 'Wael', '01580000008', '15 El-Thawra Street', 'Cairo', '2026-09-18'),
    (250009, 230006, 200004, 'Karim', 'Nasser', '01090000009', '28 Gamal Abdel Nasser Street', 'Alexandria', '2026-10-05'),
    (250010, 230004, 200001, 'Laila', 'Hamdy', '01100000010', '6 Gameat El-Dowal Street', 'Giza', '2026-11-22');

INSERT INTO Subscription (subscription_id, membership_id, subscription_plan_id, receptionist_id, start_date, end_date, agreed_price)
VALUES
    (100, 250001, 3, 200001, '2026-01-10', '2026-07-09', 2200.00),
    (101, 250001, 4, 200003, '2026-07-10', '2027-07-09', 3800.00),
    (102, 250002, 4, 200002, '2026-02-03', '2027-02-02', 4000.00),
    (103, 250003, 2, 200001, '2026-03-15', '2026-06-14', 1200.00),
    (104, 250004, 3, 200003, '2026-04-20', '2026-10-19', 2200.00),
    (105, 250005, 4, 200002, '2026-05-08', '2027-05-07', 4000.00),
    (106, 250006, 3, 200004, '2026-06-12', '2026-12-11', 2200.00),
    (107, 250006, 1, 200004, '2026-12-12', '2027-01-11', 450.00),
    (108, 250007, 3, 200003, '2026-08-01', '2027-01-31', 2200.00),
    (109, 250008, 2, 200005, '2026-09-18', '2026-12-17', 1200.00),
    (110, 250009, 2, 200004, '2026-10-05', '2027-01-04', 1100.00),
    (111, 250010, 5, 200001, '2026-11-22', '2026-12-21', 350.00);

INSERT INTO Payment (subscription_id, payment_no, receptionist_id, amount, payment_date, payment_method)
VALUES
    (100, 1, 200001, 2200.00, '2026-01-10', 'Cash'),
    (101, 1, 200003, 2000.00, '2026-07-10', 'Card'),
    (101, 2, 200003, 1800.00, '2026-08-10', 'Card'),
    (102, 1, 200002, 4000.00, '2026-02-03', 'Bank Transfer'),
    (103, 1, 200001, 1200.00, '2026-03-15', 'Cash'),
    (104, 1, 200003, 2200.00, '2026-04-20', 'Mobile Wallet'),
    (105, 1, 200002, 2000.00, '2026-05-08', 'Card'),
    (105, 2, 200002, 2000.00, '2026-06-08', 'Cash'),
    (106, 1, 200004, 2200.00, '2026-06-12', 'Cash'),
    (107, 1, 200004, 450.00, '2026-12-12', 'Mobile Wallet'),
    (108, 1, 200003, 1500.00, '2026-08-01', 'Card'),
    (109, 1, 200005, 600.00, '2026-09-18', 'Cash'),
    (109, 2, 200005, 600.00, '2026-10-18', 'Cash'),
    (110, 1, 200004, 1100.00, '2026-10-05', 'Bank Transfer'),
    (111, 1, 200001, 350.00, '2026-11-22', 'Cash');

INSERT INTO Attendance (membership_id, check_in_at, receptionist_id, check_out_at)
VALUES
    (250003, '2026-05-20 18:00:00', 200001, '2026-05-20 19:15:00'),
    (250004, '2026-09-10 17:30:00', 200003, '2026-09-10 18:45:00'),
    (250001, '2026-12-07 07:05:00', 200001, '2026-12-07 08:20:00'),
    (250001, '2026-12-08 07:50:00', 200001, '2026-12-08 09:10:00'),
    (250002, '2026-12-08 07:55:00', 200002, '2026-12-08 09:05:00'),
    (250002, '2026-12-08 18:30:00', 200002, '2026-12-08 20:00:00'),
    (250001, '2026-12-09 07:10:00', 200001, '2026-12-09 08:25:00'),
    (250002, '2026-12-09 18:50:00', 200002, '2026-12-09 20:10:00'),
    (250009, '2026-12-09 18:55:00', 200004, '2026-12-09 20:05:00'),
    (250005, '2026-12-09 20:15:00', 200005, '2026-12-09 21:45:00'),
    (250001, '2026-12-10 17:50:00', 200001, '2026-12-10 19:00:00'),
    (250002, '2026-12-10 18:25:00', 200002, '2026-12-10 19:55:00'),
    (250007, '2026-12-10 17:40:00', 200003, '2026-12-10 19:10:00'),
    (250008, '2026-12-11 19:00:00', 200005, '2026-12-11 20:15:00'),
    (250009, '2026-12-12 16:30:00', 200004, '2026-12-12 17:50:00'),
    (250005, '2026-12-12 16:50:00', 200005, '2026-12-12 18:10:00'),
    (250010, '2026-12-13 09:50:00', 200001, '2026-12-13 11:05:00'),
    (250006, '2026-12-13 12:10:00', 200004, '2026-12-13 13:20:00'),
    (250010, '2026-12-13 15:00:00', 200001, '2026-12-13 16:30:00'),
    (250001, '2026-12-14 07:00:00', 200001, NULL),
    (250008, '2026-12-14 08:30:00', 200005, '2026-12-14 09:45:00'),
    (250008, '2026-12-15 19:20:00', 200005, '2026-12-15 20:40:00'),
    (250001, '2026-12-16 18:20:00', 200001, '2026-12-16 19:20:00');

INSERT INTO Class (class_id, trainer_id, class_name, start_at, duration_minutes, capacity)
VALUES
    (1000, 230002, 'Morning Yoga', '2026-12-08 08:00:00', 60, 15),
    (1001, 230004, 'Zumba Dance', '2026-12-09 19:00:00', 60, 25),
    (1002, 230001, 'Spinning Cycle', '2026-12-10 18:00:00', 45, 12),
    (1003, 230005, 'CrossFit WOD', '2026-12-12 17:00:00', 60, 15),
    (1004, 230006, 'Pilates Core', '2026-12-13 10:00:00', 50, 12),
    (1005, 230003, 'Boxing Basics', '2026-12-15 19:30:00', 60, 20),
    (1006, 230001, 'HIIT Burn', '2026-12-16 18:30:00', 40, 20),
    (1007, 230002, 'Evening Yoga', '2026-12-17 20:00:00', 60, 15);

INSERT INTO Class_Booking (membership_id, class_id, booked_at, booking_status)
VALUES
    (250001, 1000, '2026-12-05 09:15:00', 'Attended'),
    (250002, 1000, '2026-12-06 11:00:00', 'Attended'),
    (250008, 1000, '2026-12-06 14:20:00', 'No-Show'),
    (250002, 1001, '2026-12-07 10:30:00', 'Attended'),
    (250009, 1001, '2026-12-07 12:00:00', 'Attended'),
    (250010, 1001, '2026-12-08 09:45:00', 'Cancelled'),
    (250001, 1002, '2026-12-08 08:00:00', 'Attended'),
    (250007, 1002, '2026-12-08 13:30:00', 'Attended'),
    (250005, 1003, '2026-12-10 18:10:00', 'Attended'),
    (250010, 1004, '2026-12-11 16:20:00', 'Attended'),
    (250008, 1005, '2026-12-12 10:10:00', 'Attended'),
    (250009, 1005, '2026-12-13 17:30:00', 'No-Show'),
    (250001, 1006, '2026-12-13 08:45:00', 'Attended'),
    (250007, 1006, '2026-12-13 19:05:00', 'Cancelled'),
    (250002, 1007, '2026-12-14 07:30:00', 'Booked');


UPDATE Subscription_Plan
SET    price = price * 1.10
WHERE  plan_name = 'Monthly Basic';


UPDATE Member
SET    trainer_id = 230002
WHERE  membership_id = 250008;


DELETE FROM Class_Booking
WHERE  booking_status = 'Cancelled';
GO


-- TEST QUERIES (SELECT)


SELECT first_name, last_name, city, registration_date
FROM   Member
WHERE  (city = 'Cairo' AND registration_date >= '2026-02-01')
    OR  city = 'Giza';


SELECT subscription_id, payment_no, amount, payment_date, payment_method
FROM   Payment
WHERE  amount BETWEEN 1000 AND 2500
  AND  payment_date BETWEEN '2026-01-01' AND '2026-09-30';


SELECT subscription_id, payment_no, amount, payment_method
FROM   Payment
WHERE  payment_method IN ('Cash', 'Mobile Wallet');


SELECT first_name, street, city
FROM   Member
WHERE  first_name LIKE 'S%'
    OR street LIKE '%Tahrir%';


SELECT DISTINCT city
FROM Trainer
WHERE city IS NOT NULL
ORDER BY city ;


SELECT TOP 3 plan_name, duration_months, price
FROM   Subscription_Plan
ORDER BY price DESC;


SELECT payment_method,
       COUNT(*)    AS payments_count,
       SUM(amount) AS total_amount,
       AVG(amount) AS avg_amount,
       MAX(amount) AS max_amount,
       MIN(amount) AS min_amount
FROM   Payment
GROUP BY payment_method
HAVING COUNT(*) > 2
ORDER BY total_amount DESC;


SELECT city, COUNT(*) AS members_count
FROM   Member
GROUP BY city
HAVING COUNT(*) > 3;


SELECT DISTINCT m.first_name,
       m.last_name,
       t.first_name AS trainer_name
FROM Member m
INNER JOIN Trainer t
ON m.trainer_id = t.trainer_id;


SELECT m.membership_id, m.first_name, m.last_name
FROM   Member m
LEFT JOIN Class_Booking b ON b.membership_id = m.membership_id
WHERE  b.class_id IS NULL;


SELECT
    m.first_name,
    s.subscription_id,
    p.plan_name
FROM Subscription s
INNER JOIN Member m
    ON s.membership_id = m.membership_id
INNER JOIN Subscription_Plan p
    ON s.Subscription_plan_id = p.Subscription_plan_id;


SELECT
    r.first_name,
    SUM(p.amount) AS total_payments
FROM Receptionist r
INNER JOIN Payment p
    ON r.receptionist_id = p.receptionist_id
GROUP BY r.first_name;


SELECT plan_name, price
FROM   Subscription_Plan
WHERE  price > (SELECT AVG(price) FROM Subscription_Plan);


SELECT membership_id, first_name, last_name
FROM Member
WHERE membership_id IN (
    SELECT membership_id
    FROM Class_Booking
    WHERE booking_status = 'Attended'

);
GO
