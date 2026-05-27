CREATE DATABASE customers_transactions;
UPDATE customers SET Gender = NULL WHERE Gender ='';
UPDATE customers SET Age = NULL WHERE Age =''; 

ALTER TABLE customers MODIFY AGE INT NULL;

SELECT * FROM customers;

CREATE  TABLE Transactions
(date_new DATE,
Id_check INT,
ID_client INT,
Count_products DECIMAL (10,3),
Sum_payment DECIMAL (10,2));

LOAD DATA INFILE "C:\\ProgramData\\MySQL\\MySQL Server 8.0\\Uploads\\Transactions.csv"
INTO TABLE Transactions
FIELDS TERMINATED BY ','
LINES TERMINATED BY '\n'
IGNORE 1 ROWS;

WITH month_stat AS (
    SELECT
        ID_client,
        DATE_FORMAT(date_new, '%Y-%m') AS ym,

        COUNT(DISTINCT Id_check) AS operations_cnt,
        SUM(Sum_payment) AS total_sum,
        AVG(Sum_payment) AS avg_check

    FROM Transactions
    WHERE date_new >= '2015-06-01'
      AND date_new <  '2016-06-02'

    GROUP BY
        ID_client,
        DATE_FORMAT(date_new, '%Y-%m')
),

continuous_clients AS (
    SELECT ID_client
    FROM month_stat
    GROUP BY ID_client
    HAVING COUNT(DISTINCT ym) = 12
)

SELECT
    ms.ID_client,

    ROUND(AVG(ms.avg_check),2) AS avg_check_period,

    ROUND(SUM(ms.total_sum)/12,2)
        AS avg_monthly_purchase,

    SUM(ms.operations_cnt)
        AS total_operations

FROM month_stat ms
JOIN continuous_clients cc
    ON ms.ID_client = cc.ID_client

GROUP BY ms.ID_client
ORDER BY ms.ID_client;

# АНАЛИТИКА ПО МЕСЯЦАМ

WITH monthly_data AS (
    SELECT
        DATE_FORMAT(date_new,'%Y-%m') AS ym,

        COUNT(DISTINCT Id_check) AS operations_cnt,

        SUM(Sum_payment) AS total_amount,

        AVG(Sum_payment) AS avg_check,

        COUNT(DISTINCT ID_client) AS clients_cnt

    FROM Transactions
    WHERE date_new >= '2015-06-01'
      AND date_new <  '2016-06-02'

    GROUP BY DATE_FORMAT(date_new,'%Y-%m')
),

year_data AS (
    SELECT
        COUNT(DISTINCT Id_check) AS total_operations_year,
        SUM(Sum_payment) AS total_amount_year
    FROM Transactions
    WHERE date_new >= '2015-06-01'
      AND date_new <  '2016-06-02'
)

SELECT
    md.ym,

    ROUND(md.avg_check,2)
        AS avg_check_month,

    ROUND(md.operations_cnt / md.clients_cnt,2)
        AS avg_operations_per_client,

    md.clients_cnt
        AS avg_clients_month,

    ROUND(
        md.operations_cnt * 100 /
        yd.total_operations_year,
        2
    ) AS operations_share_year_percent,

    ROUND(
        md.total_amount * 100 /
        yd.total_amount_year,
        2
    ) AS amount_share_percent

FROM monthly_data md
CROSS JOIN year_data yd
ORDER BY md.ym;

# M / F / NA ПО МЕСЯЦАМ + ДОЛЯ ЗАТРАТ
WITH gender_month AS (
    SELECT
        DATE_FORMAT(t.date_new,'%Y-%m') AS ym,

        CASE
            WHEN c.Gender IN ('M','F')
                THEN c.Gender
            ELSE 'NA'
        END AS gender_group,

        COUNT(DISTINCT t.ID_client) AS clients_cnt,

        SUM(t.Sum_payment) AS total_spent

    FROM Transactions t
    LEFT JOIN customer_info c
        ON t.ID_client = c.Id_client

    WHERE t.date_new >= '2015-06-01'
      AND t.date_new <  '2016-06-02'

    GROUP BY
        DATE_FORMAT(t.date_new,'%Y-%m'),

        CASE
            WHEN c.Gender IN ('M','F')
                THEN c.Gender
            ELSE 'NA'
        END
),

month_total AS (
    SELECT
        DATE_FORMAT(date_new,'%Y-%m') AS ym,

        COUNT(DISTINCT ID_client) AS total_clients,

        SUM(Sum_payment) AS total_amount

    FROM Transactions
    WHERE date_new >= '2015-06-01'
      AND date_new <  '2016-06-02'

    GROUP BY DATE_FORMAT(date_new,'%Y-%m')
)

SELECT
    gm.ym,

    gm.gender_group,

    gm.clients_cnt,

    ROUND(
        gm.clients_cnt * 100 /
        mt.total_clients,
        2
    ) AS clients_percent,

    ROUND(gm.total_spent,2)
        AS total_spent,

    ROUND(
        gm.total_spent * 100 /
        mt.total_amount,
        2
    ) AS spent_share_percent

FROM gender_month gm
JOIN month_total mt
    ON gm.ym = mt.ym

ORDER BY gm.ym, gm.gender_group;

#ВОЗРАСТНЫЕ ГРУППЫ,  ШАГ 10 ЛЕТ + UNKNOWN
WITH age_groups AS (
    SELECT
        Id_client,

        CASE

            WHEN Age IS NULL
                THEN 'UNKNOWN'

            WHEN Age < 10
                THEN '0-9'

            WHEN Age BETWEEN 10 AND 19
                THEN '10-19'

            WHEN Age BETWEEN 20 AND 29
                THEN '20-29'

            WHEN Age BETWEEN 30 AND 39
                THEN '30-39'

            WHEN Age BETWEEN 40 AND 49
                THEN '40-49'

            WHEN Age BETWEEN 50 AND 59
                THEN '50-59'

            ELSE '60+'

        END AS age_group

    FROM customer_info
),

full_period AS (
    SELECT
        ag.age_group,

        COUNT(DISTINCT t.Id_check)
            AS operations_cnt,

        ROUND(SUM(t.Sum_payment),2)
            AS total_amount

    FROM Transactions t
    LEFT JOIN age_groups ag
        ON t.ID_client = ag.Id_client

    WHERE t.date_new >= '2015-06-01'
      AND t.date_new <  '2016-06-02'

    GROUP BY ag.age_group
)

SELECT *
FROM full_period
ORDER BY age_group;
# ПОКВАРТАЛЬНАЯ АНАЛИТИКА ПО ВОЗРАСТАМ
WITH age_groups AS (
    SELECT
        Id_client,

        CASE

            WHEN Age IS NULL
                THEN 'UNKNOWN'

            WHEN Age < 10
                THEN '0-9'

            WHEN Age BETWEEN 10 AND 19
                THEN '10-19'

            WHEN Age BETWEEN 20 AND 29
                THEN '20-29'

            WHEN Age BETWEEN 30 AND 39
                THEN '30-39'

            WHEN Age BETWEEN 40 AND 49
                THEN '40-49'

            WHEN Age BETWEEN 50 AND 59
                THEN '50-59'

            ELSE '60+'

        END AS age_group

    FROM customer_info
),

quarter_data AS (
    SELECT
        ag.age_group,

        CONCAT(
            YEAR(t.date_new),
            '-Q',
            QUARTER(t.date_new)
        ) AS quarter_name,

        COUNT(DISTINCT t.Id_check)
            AS operations_cnt,

        SUM(t.Sum_payment)
            AS total_amount,

        AVG(t.Sum_payment)
            AS avg_check

    FROM Transactions t
    LEFT JOIN age_groups ag
        ON t.ID_client = ag.Id_client

    WHERE t.date_new >= '2015-06-01'
      AND t.date_new <  '2016-06-02'

    GROUP BY
        ag.age_group,
        CONCAT(
            YEAR(t.date_new),
            '-Q',
            QUARTER(t.date_new)
        )
),

quarter_total AS (
    SELECT
        CONCAT(
            YEAR(date_new),
            '-Q',
            QUARTER(date_new)
        ) AS quarter_name,

        COUNT(DISTINCT Id_check)
            AS total_operations,

        SUM(Sum_payment)
            AS total_amount

    FROM Transactions

    WHERE date_new >= '2015-06-01'
      AND date_new <  '2016-06-02'

    GROUP BY
        CONCAT(
            YEAR(date_new),
            '-Q',
            QUARTER(date_new)
        )
)

SELECT
    qd.age_group,

    qd.quarter_name,

    qd.operations_cnt,

    ROUND(qd.total_amount,2)
        AS total_amount,

    ROUND(qd.avg_check,2)
        AS avg_check,

    ROUND(
        qd.operations_cnt * 100 /
        qt.total_operations,
        2
    ) AS operations_percent,

    ROUND(
        qd.total_amount * 100 /
        qt.total_amount,
        2
    ) AS amount_percent

FROM quarter_data qd
JOIN quarter_total qt
    ON qd.quarter_name = qt.quarter_name

ORDER BY
    qd.age_group,
    qd.quarter_name;


