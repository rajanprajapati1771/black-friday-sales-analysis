# Black Friday Sales Analysis

End-to-end analysis of about 550,000 Black Friday transactions: data validation in Excel, relational design and analysis in MySQL, exploratory and statistical analysis in Python, and interactive dashboards in Power BI.

**Tools:** Excel · MySQL · Python (pandas, SciPy, statsmodels, seaborn) · Power BI (DAX, row-level security)

## Business problem
A retailer wants to know which customer segments, product categories and cities drive Black Friday sales, and where marketing, stock and offers should be focused.

## Dashboards
![Executive dashboard](images/executive_dashboard.png)
![Marketing dashboard](images/marketing_dashboard.png)

## Key findings
- **Sales are concentrated:** Product Categories 1, 5 and 8 bring 72.7% of total sales.
- **A fifth of customers bring over half the sales:** the top 20% of customers (1,179) account for 55.4% of purchase value.
- **City C is the repeat-purchase gap:** it holds 53% of customers but only 32.7% of sales, with 54.5 transactions per customer against 141.4 in City A and 135.4 in City B.
- **Demographics explain little:** age, gender, occupation and marital status together explain about 1% of purchase size (R² = 0.01). Adding product category raises R² to 0.64.
- **Breadth of products matters:** customers who buy from 14 or more categories spend about nine times more than those who buy from 1 to 5.

## Recommendations
1. Run repeat-purchase offers and loyalty prompts in City C. Reaching 65 to 75 transactions per customer would add an estimated 6% to 12% of total sales.
2. Protect the top 20% of customers with early access and tiered rewards.
3. Build category bundles and cross-sell prompts.
4. Plan stock and promotions around Categories 1, 5 and 8.

Impact figures are scenarios built on this data, not forecasts.

## Project structure
| Folder | Contents |
|---|---|
| `01_Business_Understanding` | Business note (PowerPoint): context, goals, KPIs, hypotheses, approach |
| `02_Excel` | Data validation workbook with Data Quality Checks and Data Quality Log |
| `03_SQL` | MySQL script (schema, constraints, ingestion, views, validation, 14 analysis queries) and ER diagram |
| `04_Python` | Jupyter notebook (cleaning, EDA, statistics) and its HTML export |
| `05_Power_BI` | Power BI report with Executive and Marketing dashboards and city-level row-level security |
| `06_Reports` | 2-page executive report (PDF), analytical report deck and presentation deck |

## Method
1. **Validate (Excel):** missing values, duplicates, IQR outlier rule, Data Quality Log.
2. **Store (MySQL):** table with composite primary key (`User_ID`, `Product_ID`), CHECK constraints and three views (`customer_info`, `product_info`, `transaction_data`).
3. **Analyse (Python):** cleaning, customer segments, category affinity, hypothesis tests (Welch t-test, ANOVA, chi-square) and regression.
4. **Visualise (Power BI):** Executive and Marketing pages with slicers and row-level security by city.

## How to run
**Data:** the dataset (`Black Friday Data.csv`, 550,068 rows, 12 columns) was provided with the course and is not included in this repository. Place it in the `04_Python` folder before running the notebook.

**SQL:** copy the CSV into the MySQL `secure_file_priv` folder, update the file path in the `LOAD DATA INFILE` statement and run `03_SQL/03_black_friday_sales_analysis.sql` in MySQL Workbench (MySQL 8.0.16 or higher).

**Python:** requires Python 3.10+, pandas, numpy, matplotlib, seaborn, scipy, statsmodels, sqlalchemy and pymysql.
- `USE_MYSQL = True` reads from MySQL. The password is requested at run time with `getpass` and is never stored.
- `USE_MYSQL = False` reads the CSV directly. Set `CSV_PATH` to the file location.
- An HTML copy with outputs is included for quick viewing.

**Power BI:** open the `.pbix` file in Power BI Desktop. Row-level security roles `City_A`, `City_B` and `City_C` can be tested with Modeling, View as.

## Data notes and limitations
- The data has no date column and no promotion flag, so the Deal-Seeker segment is a proxy (lowest-quartile average purchase).
- City, occupation and product categories are masked codes. Category 2 (31.6%) and Category 3 (69.7%) are partly blank and grouped as Unknown.
- A transaction is a distinct customer-product line (primary key: `User_ID` + `Product_ID`).
- Segment rules are defined for this project: High-Value is the top 20% by total spend, Loyal is at least 54 transactions (the median), Deal-Seeker is average purchase in the lowest quartile, and Regular is everyone else.

## Author
Rajan Prajapati · rajanprajapati1771@gmail.com
