-- =========================================================
-- CREATE DATABASE
-- =========================================================

CREATE DATABASE IF NOT EXISTS customer_segmentation_rfm;
USE customer_segmentation_rfm;

-- =========================================================
-- TABLE STRUCTURES
-- =========================================================

CREATE TABLE customers (
    customer_id INT PRIMARY KEY,
    customer_name VARCHAR(100),
    gender VARCHAR(20),
    age INT,
    city VARCHAR(100),
    state VARCHAR(100),
    join_date DATE
);

CREATE TABLE products (
    product_id INT PRIMARY KEY,
    product_name VARCHAR(100),
    category VARCHAR(100),
    price DECIMAL(10,2)
);

CREATE TABLE orders (
    order_id INT PRIMARY KEY,
    customer_id INT,
    product_id INT,
    order_date DATE,
    quantity INT,
    FOREIGN KEY (customer_id)
        REFERENCES customers(customer_id),
    FOREIGN KEY (product_id)
        REFERENCES products(product_id)
);

CREATE TABLE transactions (
    transaction_id INT PRIMARY KEY,
    order_id INT,
    customer_id INT,
    amount DECIMAL(12,2),
    payment_method VARCHAR(50),
    transaction_date DATE,
    FOREIGN KEY (order_id)
        REFERENCES orders(order_id),
    FOREIGN KEY (customer_id)
        REFERENCES customers(customer_id)
);

-- =========================================================
-- EXECUTIVE DASHBOARD QUERIES
-- =========================================================

-- Total Revenue
SELECT
    SUM(amount) AS Total_Revenue
FROM transactions;

-- Total Orders
SELECT
    COUNT(order_id) AS Total_Orders
FROM orders;

-- Total Customers
SELECT
    COUNT(customer_id) AS Total_Customers
FROM customers;

-- Active Customers
SELECT
    COUNT(DISTINCT customer_id) AS Active_Customers
FROM transactions;

-- Average Order Value
SELECT
    ROUND(
        SUM(amount) /
        COUNT(DISTINCT order_id),
        2
    ) AS Average_Order_Value
FROM transactions;

-- Monthly Revenue Trend
SELECT
    YEAR(transaction_date) AS Year,
    MONTH(transaction_date) AS Month,
    SUM(amount) AS Revenue
FROM transactions
GROUP BY
    YEAR(transaction_date),
    MONTH(transaction_date)
ORDER BY
    Year,
    Month;

-- Revenue by State
SELECT
    c.state,
    SUM(t.amount) AS Revenue
FROM customers c
JOIN transactions t
    ON c.customer_id = t.customer_id
GROUP BY c.state
ORDER BY Revenue DESC;

-- Revenue by Payment Method
SELECT
    payment_method,
    SUM(amount) AS Revenue
FROM transactions
GROUP BY payment_method
ORDER BY Revenue DESC;

-- Top 10 Customers by Revenue
SELECT
    c.customer_id,
    c.customer_name,
    SUM(t.amount) AS Revenue
FROM customers c
JOIN transactions t
    ON c.customer_id = t.customer_id
GROUP BY
    c.customer_id,
    c.customer_name
ORDER BY Revenue DESC
LIMIT 10;

-- =========================================================
-- RFM ANALYSIS
-- =========================================================

-- Recency
SELECT
    customer_id,
    DATEDIFF(
        MAX(transaction_date),
        MIN(transaction_date)
    ) AS Recency
FROM transactions
GROUP BY customer_id;

-- Frequency
SELECT
    customer_id,
    COUNT(order_id) AS Frequency
FROM orders
GROUP BY customer_id;

-- Monetary
SELECT
    customer_id,
    SUM(amount) AS Monetary
FROM transactions
GROUP BY customer_id;

-- Complete RFM Table
SELECT
    t.customer_id,

    DATEDIFF(
        MAX(transaction_date),
        MIN(transaction_date)
    ) AS Recency,

    COUNT(DISTINCT o.order_id)
        AS Frequency,

    SUM(t.amount)
        AS Monetary

FROM transactions t
JOIN orders o
    ON t.customer_id = o.customer_id

GROUP BY t.customer_id
ORDER BY Monetary DESC;

-- Customer Purchase Frequency Ranking
SELECT
    customer_id,
    COUNT(order_id)
        AS Purchase_Frequency
FROM orders
GROUP BY customer_id
ORDER BY Purchase_Frequency DESC;

-- Top Revenue Customers
SELECT
    customer_id,
    SUM(amount)
        AS Revenue
FROM transactions
GROUP BY customer_id
ORDER BY Revenue DESC;

-- =========================================================
-- CUSTOMER LIFETIME VALUE (CLV)
-- =========================================================

SELECT
    customer_id,
    COUNT(order_id)
        AS Total_Orders,
    SUM(amount)
        AS Lifetime_Value
FROM transactions
GROUP BY customer_id
ORDER BY Lifetime_Value DESC;

-- Average Customer Lifetime Value
SELECT
    ROUND(
        AVG(Lifetime_Value),
        2
    ) AS Avg_CLV
FROM
(
    SELECT
        customer_id,
        SUM(amount)
            AS Lifetime_Value
    FROM transactions
    GROUP BY customer_id
) AS clv;

-- =========================================================
-- CHURN ANALYSIS
-- =========================================================

-- Last Purchase Date
SELECT
    customer_id,
    MAX(transaction_date)
        AS Last_Purchase_Date
FROM transactions
GROUP BY customer_id;

-- Days Inactive
SELECT
    customer_id,
    MAX(transaction_date)
        AS Last_Purchase_Date,

    DATEDIFF(
        CURDATE(),
        MAX(transaction_date)
    ) AS Days_Inactive

FROM transactions
GROUP BY customer_id;

-- Customers At Risk of Churn
SELECT
    customer_id,
    MAX(transaction_date)
        AS Last_Purchase_Date,

    DATEDIFF(
        CURDATE(),
        MAX(transaction_date)
    ) AS Days_Inactive

FROM transactions
GROUP BY customer_id
HAVING Days_Inactive > 90;

-- Churn Rate
SELECT
    ROUND(
        COUNT(
            CASE
                WHEN DATEDIFF(
                    CURDATE(),
                    Last_Purchase_Date
                ) > 90
                THEN customer_id
            END
        ) * 100.0
        /
        COUNT(customer_id),
        2
    ) AS Churn_Rate

FROM
(
    SELECT
        customer_id,
        MAX(transaction_date)
            AS Last_Purchase_Date
    FROM transactions
    GROUP BY customer_id
) AS churn_data;

-- =========================================================
-- COHORT ANALYSIS
-- =========================================================

-- First Purchase Date
SELECT
    customer_id,
    MIN(transaction_date)
        AS First_Purchase_Date
FROM transactions
GROUP BY customer_id;

-- Cohort Month
SELECT
    customer_id,
    DATE_FORMAT(
        MIN(transaction_date),
        '%Y-%m'
    ) AS CohortMonth
FROM transactions
GROUP BY customer_id;

-- Customer Retention Count
WITH cohort AS
(
    SELECT
        customer_id,
        DATE_FORMAT(
            MIN(transaction_date),
            '%Y-%m'
        ) AS CohortMonth
    FROM transactions
    GROUP BY customer_id
),

retention AS
(
    SELECT
        t.customer_id,
        c.CohortMonth,

        TIMESTAMPDIFF(
            MONTH,
            STR_TO_DATE(
                CONCAT(
                    c.CohortMonth,
                    '-01'
                ),
                '%Y-%m-%d'
            ),
            t.transaction_date
        ) + 1 AS Period

    FROM transactions t
    JOIN cohort c
        ON t.customer_id = c.customer_id
)

SELECT
    CohortMonth,
    Period,
    COUNT(DISTINCT customer_id)
        AS Customers_Retained
FROM retention
GROUP BY
    CohortMonth,
    Period
ORDER BY
    CohortMonth,
    Period;

-- Retention Rate %
WITH cohort AS
(
    SELECT
        customer_id,
        DATE_FORMAT(
            MIN(transaction_date),
            '%Y-%m'
        ) AS CohortMonth
    FROM transactions
    GROUP BY customer_id
),

retention AS
(
    SELECT
        t.customer_id,
        c.CohortMonth,

        TIMESTAMPDIFF(
            MONTH,
            STR_TO_DATE(
                CONCAT(
                    c.CohortMonth,
                    '-01'
                ),
                '%Y-%m-%d'
            ),
            t.transaction_date
        ) + 1 AS Period

    FROM transactions t
    JOIN cohort c
        ON t.customer_id = c.customer_id
)

SELECT
    CohortMonth,
    Period,

    ROUND(
        COUNT(DISTINCT customer_id)
        /
        FIRST_VALUE(
            COUNT(DISTINCT customer_id)
        )
        OVER (
            PARTITION BY CohortMonth
            ORDER BY Period
        ),
        4
    ) AS Retention_Rate

FROM retention
GROUP BY
    CohortMonth,
    Period
ORDER BY
    CohortMonth,
    Period;

