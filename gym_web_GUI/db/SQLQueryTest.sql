USE gym_management;
GO



--1: Cairo members registered after February 2026, or any member from Giza
SELECT first_name, last_name, city, registration_date
FROM   Member
WHERE  (city = 'Cairo' AND registration_date >= '2026-02-01')
    OR  city = 'Giza';

--2: Payments details that is between 1000 - 2500 made in the first half of 2026
SELECT subscription_id, payment_no, amount, payment_date, payment_method
FROM   Payment
WHERE  amount BETWEEN 1000 AND 2500
  AND  payment_date BETWEEN '2026-01-01' AND '2026-09-30';

--3: Payments made by Cash or Mobile Wallet
SELECT subscription_id, payment_no, amount, payment_method
FROM   Payment
WHERE  payment_method IN ('Cash', 'Mobile Wallet');

--4: Members whose first name starts with S, or who live on a Tahrir street
SELECT first_name, street, city
FROM   Member
WHERE  first_name LIKE 'S%'
    OR street LIKE '%Tahrir%';

--5: Display distinct cities where trainers live by alphabet
SELECT DISTINCT city
FROM Trainer
WHERE city IS NOT NULL
ORDER BY city ;

-- 5: Top 3 most expensive subscription plans
SELECT TOP 3 plan_name, duration_months, price
FROM   Subscription_Plan
ORDER BY price DESC;


--6: Payment statistics per method (only methods used more than twice)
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

--8: Cities that have more than 3 members
SELECT city, COUNT(*) AS members_count
FROM   Member
GROUP BY city
HAVING COUNT(*) > 3;

--9: Display members and their trainers
SELECT DISTINCT m.first_name,
       m.last_name,
       t.first_name AS trainer_name
FROM Member m
INNER JOIN Trainer t
ON m.trainer_id = t.trainer_id;

--10: LEFT JOIN - members who never booked a class
SELECT m.membership_id, m.first_name, m.last_name
FROM   Member m
LEFT JOIN Class_Booking b ON b.membership_id = m.membership_id
WHERE  b.class_id IS NULL;

--11: INNER JOIN (3 tables) - subscriptions with member name and plan name
SELECT
    m.first_name,
    s.subscription_id,
    p.plan_name
FROM Subscription s
INNER JOIN Member m
    ON s.membership_id = m.membership_id
INNER JOIN Subscription_Plan p
    ON s.Subscription_plan_id = p.Subscription_plan_id;

--12: JOIN + aggregate - total money collected by each receptionist
SELECT
    r.first_name,
    SUM(p.amount) AS total_payments
FROM Receptionist r
INNER JOIN Payment p
    ON r.receptionist_id = p.receptionist_id
GROUP BY r.first_name;

--13: Plans priced above the average plan price
SELECT plan_name, price
FROM   Subscription_Plan
WHERE  price > (SELECT AVG(price) FROM Subscription_Plan);

--14: Members who attended at least one class
SELECT membership_id, first_name, last_name
FROM Member
WHERE membership_id IN (
    SELECT membership_id
    FROM Class_Booking
    WHERE booking_status = 'Attended'

);