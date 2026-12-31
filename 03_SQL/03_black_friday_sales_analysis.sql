-- =====================================================================
-- Black Friday Sales Analysis
-- SQL Script: Schema (DDL), Data Ingestion, Validation and Business Analysis
-- Platform: MySQL 8.0.16 or higher (required for CHECK constraints)
-- Usage: Open in MySQL Workbench and run the whole script (lightning icon)
-- =====================================================================


-- =====================================================================
-- PART 1: DATABASE DESIGN (DDL)
-- =====================================================================

CREATE DATABASE IF NOT EXISTS black_friday_db;
USE black_friday_db;

-- Drop views before the table so the table can be recreated safely
DROP VIEW  IF EXISTS customer_info;
DROP VIEW  IF EXISTS product_info;
DROP VIEW  IF EXISTS transaction_data;
DROP TABLE IF EXISTS black_friday_data;

-- ---------------------------------------------------------------------
-- Main table: one row per (customer, product) purchase.
-- Excel validation confirmed there are no duplicate (User_ID, Product_ID)
-- pairs, so this pair is used as a composite primary key.
-- ---------------------------------------------------------------------
CREATE TABLE black_friday_data (
    User_ID                    INT              NOT NULL,   -- Customer ID (maximum value 1006040)
    Product_ID                 VARCHAR(10)      NOT NULL,   -- Product ID, e.g. P00069042 (some IDs have 8 characters)
    Gender                     CHAR(1)          NOT NULL,   -- M or F
    Age                        VARCHAR(5)       NOT NULL,   -- Age bins: 0-17 to 55+
    Occupation                 TINYINT UNSIGNED NOT NULL,   -- Masked occupation code (0-20)
    City_Category              CHAR(1)          NOT NULL,   -- City category: A, B or C
    Stay_In_Current_City_Years VARCHAR(2)       NOT NULL,   -- 0, 1, 2, 3 or 4+ (stored as text because of "4+")
    Marital_Status             TINYINT UNSIGNED NOT NULL,   -- 0 = Single, 1 = Married
    Product_Category_1         TINYINT UNSIGNED NOT NULL,   -- Primary category (always present)
    Product_Category_2         TINYINT UNSIGNED NULL,       -- Secondary category (31.57% missing)
    Product_Category_3         TINYINT UNSIGNED NULL,       -- Tertiary category (69.67% missing)
    Purchase                   INT              NOT NULL,   -- Purchase amount per transaction

    PRIMARY KEY (User_ID, Product_ID),

    -- Data integrity constraints
    CONSTRAINT chk_purchase_positive CHECK (Purchase > 0),
    CONSTRAINT chk_gender   CHECK (Gender IN ('M', 'F')),
    CONSTRAINT chk_marital  CHECK (Marital_Status IN (0, 1)),
    CONSTRAINT chk_city     CHECK (City_Category IN ('A', 'B', 'C')),
    CONSTRAINT chk_age      CHECK (Age IN ('0-17','18-25','26-35','36-45','46-50','51-55','55+')),
    CONSTRAINT chk_stay     CHECK (Stay_In_Current_City_Years IN ('0','1','2','3','4+')),

    -- Indexes to speed up the grouping queries used in later steps
    INDEX idx_product (Product_ID),
    INDEX idx_city    (City_Category),
    INDEX idx_age     (Age),
    INDEX idx_cat1    (Product_Category_1)
);

-- ---------------------------------------------------------------------
-- Dimension-style views
-- Each customer has identical demographics on every row, and each product
-- has one fixed category combination, so DISTINCT returns exactly one row
-- per customer and per product.
-- ---------------------------------------------------------------------
CREATE VIEW customer_info AS
SELECT DISTINCT
    User_ID, Gender, Age, Occupation, City_Category,
    Stay_In_Current_City_Years, Marital_Status
FROM black_friday_data;

CREATE VIEW product_info AS
SELECT DISTINCT
    Product_ID, Product_Category_1, Product_Category_2, Product_Category_3
FROM black_friday_data;

CREATE VIEW transaction_data AS
SELECT User_ID, Product_ID, Purchase
FROM black_friday_data;

-- Confirm that the objects were created
SELECT VERSION();                    -- Must be 8.0.16 or higher, otherwise CHECK constraints are ignored
DESCRIBE black_friday_data;
SHOW FULL TABLES IN black_friday_db;


-- =====================================================================
-- PART 2: DATA INGESTION
-- Note: The CSV file must be placed in the folder returned by
--       SHOW VARIABLES LIKE 'secure_file_priv';
--       Update the file path below if your folder is different.
-- =====================================================================

USE black_friday_db;

LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/black_friday.csv'
INTO TABLE black_friday_data
FIELDS TERMINATED BY ','
LINES TERMINATED BY '\r\n'
IGNORE 1 LINES                                  -- Skip the header row
(User_ID, Product_ID, Gender, Age, Occupation, City_Category,
 Stay_In_Current_City_Years, Marital_Status, Product_Category_1,
 @c2, @c3, Purchase)
SET Product_Category_2 = NULLIF(@c2, ''),       -- Convert blank values to NULL
    Product_Category_3 = NULLIF(@c3, '');


-- =====================================================================
-- PART 3: DATA VALIDATION (SANITY CHECKS)
-- =====================================================================

USE black_friday_db;

-- Total number of transaction records (expected: 550068)
SELECT COUNT(*) AS total_records FROM black_friday_data;

-- Distinct customers (expected: 5891)
SELECT COUNT(DISTINCT User_ID) AS customers FROM black_friday_data;

-- Distinct products (expected: 3631)
SELECT COUNT(DISTINCT Product_ID) AS products FROM black_friday_data;

-- Total sales (expected: 5095812742)
SELECT SUM(Purchase) AS total_sales FROM black_friday_data;

-- Missing values in optional category columns (expected: 173638 and 383247)
SELECT COUNT(*) AS cat2_null FROM black_friday_data WHERE Product_Category_2 IS NULL;
SELECT COUNT(*) AS cat3_null FROM black_friday_data WHERE Product_Category_3 IS NULL;

-- Spot check: 10 random rows
SELECT * FROM black_friday_data ORDER BY RAND() LIMIT 10;

-- Row counts of the dimension views (expected: 5891 and 3631)
SELECT COUNT(*) AS customer_info_rows FROM customer_info;
SELECT COUNT(*) AS product_info_rows  FROM product_info;

-- Row counts per table and view
SELECT 'black_friday_data' AS object_name, COUNT(*) AS row_count FROM black_friday_data
UNION ALL SELECT 'customer_info',    COUNT(*) FROM customer_info
UNION ALL SELECT 'product_info',     COUNT(*) FROM product_info
UNION ALL SELECT 'transaction_data', COUNT(*) FROM transaction_data;

-- Referential consistency between the views (expected: 0 and 0)
SELECT COUNT(*) AS orphan_customers
FROM transaction_data t LEFT JOIN customer_info c ON c.User_ID = t.User_ID
WHERE c.User_ID IS NULL;

SELECT COUNT(*) AS orphan_products
FROM transaction_data t LEFT JOIN product_info p ON p.Product_ID = t.Product_ID
WHERE p.Product_ID IS NULL;

-- Integrity: every customer has exactly one demographic profile and every
-- product exactly one category combination (expected: 0 and 0)
SELECT COUNT(*) AS customers_with_conflicting_profile
FROM (SELECT User_ID FROM customer_info GROUP BY User_ID HAVING COUNT(*) > 1) x;

SELECT COUNT(*) AS products_with_conflicting_categories
FROM (SELECT Product_ID FROM product_info GROUP BY Product_ID HAVING COUNT(*) > 1) x;


-- =====================================================================
-- PART 4: SQL ANALYSIS
-- Each query is preceded by the business question it answers.
-- =====================================================================

USE black_friday_db;

-- Q1. What is the overall size and value of the campaign?
SELECT COUNT(*)                         AS transactions,
       COUNT(DISTINCT User_ID)          AS customers,
       COUNT(DISTINCT Product_ID)       AS products,
       SUM(Purchase)                    AS total_sales,
       ROUND(AVG(Purchase), 2)          AS avg_purchase
FROM black_friday_data;

-- Q2. How much does each city contribute to total sales, and how do customers differ by city?
SELECT City_Category,
       COUNT(DISTINCT User_ID)                                        AS customers,
       COUNT(*)                                                       AS transactions,
       SUM(Purchase)                                                  AS total_sales,
       ROUND(100 * SUM(Purchase) / SUM(SUM(Purchase)) OVER (), 2)     AS sales_share_pct,
       ROUND(100 * COUNT(DISTINCT User_ID)
             / SUM(COUNT(DISTINCT User_ID)) OVER (), 2)               AS customer_share_pct,
       ROUND(COUNT(*) / COUNT(DISTINCT User_ID), 1)                   AS transactions_per_customer,
       ROUND(AVG(Purchase), 2)                                        AS avg_purchase
FROM black_friday_data
GROUP BY City_Category
ORDER BY total_sales DESC;

-- Q3. Which gender spends more, in total and per purchase?
SELECT Gender,
       COUNT(DISTINCT User_ID)                                    AS customers,
       SUM(Purchase)                                              AS total_sales,
       ROUND(100 * SUM(Purchase) / SUM(SUM(Purchase)) OVER (), 2) AS sales_share_pct,
       ROUND(AVG(Purchase), 2)                                    AS avg_purchase
FROM black_friday_data
GROUP BY Gender
ORDER BY total_sales DESC;

-- Q4. Which age groups contribute most to sales?
SELECT Age,
       COUNT(DISTINCT User_ID)                                    AS customers,
       SUM(Purchase)                                              AS total_sales,
       ROUND(100 * SUM(Purchase) / SUM(SUM(Purchase)) OVER (), 2) AS sales_share_pct,
       ROUND(AVG(Purchase), 2)                                    AS avg_purchase
FROM black_friday_data
GROUP BY Age
ORDER BY total_sales DESC;

-- Q5. Which occupations contribute a disproportionate share of sales (share of sales vs share of customers)?
SELECT Occupation,
       COUNT(DISTINCT User_ID)                                    AS customers,
       SUM(Purchase)                                              AS total_sales,
       ROUND(100 * SUM(Purchase) / SUM(SUM(Purchase)) OVER (), 2) AS sales_share_pct,
       ROUND(AVG(Purchase), 2)                                    AS avg_purchase
FROM black_friday_data
GROUP BY Occupation
ORDER BY total_sales DESC;

-- Q6. Does marital status or length of stay in the city change purchase size?
SELECT 'Marital_Status' AS dimension, CAST(Marital_Status AS CHAR) AS value,
       COUNT(DISTINCT User_ID) AS customers, SUM(Purchase) AS total_sales, ROUND(AVG(Purchase), 2) AS avg_purchase
FROM black_friday_data GROUP BY Marital_Status
UNION ALL
SELECT 'Stay_In_Current_City_Years', Stay_In_Current_City_Years,
       COUNT(DISTINCT User_ID), SUM(Purchase), ROUND(AVG(Purchase), 2)
FROM black_friday_data GROUP BY Stay_In_Current_City_Years;

-- Q7. Which primary product categories dominate sales?
SELECT Product_Category_1                                         AS category,
       COUNT(*)                                                   AS transactions,
       SUM(Purchase)                                              AS total_sales,
       ROUND(100 * SUM(Purchase) / SUM(SUM(Purchase)) OVER (), 2) AS sales_share_pct,
       ROUND(100 * SUM(SUM(Purchase)) OVER (ORDER BY SUM(Purchase) DESC)
             / SUM(SUM(Purchase)) OVER (), 2)                     AS cumulative_share_pct,
       ROUND(AVG(Purchase), 2)                                    AS avg_purchase
FROM black_friday_data
GROUP BY Product_Category_1
ORDER BY total_sales DESC;

-- Q8. Who are the top 10 customers by total spend, and how much of total sales do they bring?
SELECT User_ID,
       COUNT(*)                                                   AS transactions,
       SUM(Purchase)                                              AS total_spend,
       ROUND(AVG(Purchase), 2)                                    AS avg_purchase,
       ROUND(100 * SUM(Purchase) / (SELECT SUM(Purchase) FROM black_friday_data), 3) AS sales_share_pct
FROM black_friday_data
GROUP BY User_ID
ORDER BY total_spend DESC
LIMIT 10;

-- Q9. Which are the top 10 products by sales?
SELECT Product_ID,
       COUNT(*)                AS times_purchased,
       SUM(Purchase)           AS total_sales,
       ROUND(AVG(Purchase), 2) AS avg_purchase
FROM black_friday_data
GROUP BY Product_ID
ORDER BY total_sales DESC
LIMIT 10;

-- Q10. How concentrated is spending? Share of sales by customer quintile (quintile 1 = top 20% of customers).
WITH customer_spend AS (
    SELECT User_ID, SUM(Purchase) AS total_spend
    FROM black_friday_data
    GROUP BY User_ID
),
ranked AS (
    SELECT total_spend, NTILE(5) OVER (ORDER BY total_spend DESC) AS quintile
    FROM customer_spend
)
SELECT quintile,
       COUNT(*)                                                       AS customers,
       SUM(total_spend)                                               AS total_sales,
       ROUND(100 * SUM(total_spend) / SUM(SUM(total_spend)) OVER (), 2) AS sales_share_pct
FROM ranked
GROUP BY quintile
ORDER BY quintile;

-- Q11. Which city and age group combinations sell most (under-penetrated segments have low share)?
SELECT City_Category, Age,
       COUNT(DISTINCT User_ID)                                    AS customers,
       SUM(Purchase)                                              AS total_sales,
       ROUND(100 * SUM(Purchase) / SUM(SUM(Purchase)) OVER (), 2) AS sales_share_pct
FROM black_friday_data
GROUP BY City_Category, Age
ORDER BY total_sales DESC;

-- Q12. Which cities show weak repeat purchasing? Distribution of purchase lines per customer by city.
SELECT City_Category,
       COUNT(*)                          AS customers,
       ROUND(AVG(txn_count), 1)          AS avg_transactions_per_customer,
       MIN(txn_count)                    AS min_transactions,
       MAX(txn_count)                    AS max_transactions,
       SUM(CASE WHEN txn_count < 20 THEN 1 ELSE 0 END) AS customers_under_20_transactions
FROM (
    SELECT User_ID, City_Category, COUNT(*) AS txn_count
    FROM black_friday_data
    GROUP BY User_ID, City_Category
) t
GROUP BY City_Category
ORDER BY City_Category;

-- Q13. Where are the cross-sell opportunities? Most frequent primary + secondary category pairs.
SELECT Product_Category_1 AS category_1,
       Product_Category_2 AS category_2,
       COUNT(*)           AS transactions,
       SUM(Purchase)      AS total_sales
FROM black_friday_data
WHERE Product_Category_2 IS NOT NULL
GROUP BY Product_Category_1, Product_Category_2
ORDER BY transactions DESC
LIMIT 10;

-- Q14. Where are the upsell opportunities? Average purchase by number of categories a product belongs to.
SELECT 1 + (Product_Category_2 IS NOT NULL) + (Product_Category_3 IS NOT NULL) AS categories_per_product,
       COUNT(*)                AS transactions,
       ROUND(AVG(Purchase), 2) AS avg_purchase
FROM black_friday_data
GROUP BY categories_per_product
ORDER BY categories_per_product;
