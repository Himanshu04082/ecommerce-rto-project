# E-commerce RTO and Returns Analysis

An end-to-end project on Return to Origin (RTO) orders: cleaning, SQL, EDA, Excel, Power BI, a prediction model and a Streamlit app.

**Data:** synthetic data generated with the help of Claude (an AI assistant) for learning. Relationships such as higher RTO for COD and for one courier were built into the data, so the findings show the analysis method, not real market behaviour. The generation script is not included.

## Business Problem
RTO orders create shipping costs without any revenue. This project looks for where RTO and returns are high, and which orders to confirm before shipping.

## Data
- 107,625 raw order rows, 20 columns; 105,000 unique orders after cleaning
- 18,000 customers and 600 products
- Order dates: January 2025 to November 2026

## Cleaning
- Removed 2,625 duplicate rows
- Standardised payment mode, order status, city, courier and category values
- Repaired 210 invalid prices and 417 invalid quantities
- Set 300 delivery dates earlier than the order date to missing

## Key Findings
- Overall RTO rate is 7.55% of shipped orders
- COD RTO rate is 14.62%, against about 1.8% for prepaid modes
- COD accounts for 86.21% of known RTO shipping loss (total Rs. 10,73,978)
- COD RTO is highest in Muzaffarpur, Gorakhpur and Alwar
- DTDC has the highest COD RTO rate in all three city tiers (an association, not proof of cause)
- Footwear and Fashion return rates are about 15%, against about 8% for other categories

See [Business Insights and Recommendations](BUSINESS_REPORT.md) for details.

## Prediction Model
Logistic Regression, using information available at order time. Trained on orders before July 2026 and tested on later orders.

| Test result | Value |
|---|---|
| ROC-AUC | 0.774 |
| PR-AUC | 0.199 |
| Precision | 19.1% |
| Recall | 47.0% |

| Rule on test period | Orders flagged | Precision | Recall |
|---|---|---|---|
| Every COD order | 9,037 | 14.9% | 87.1% |
| Model (threshold 0.15) | 3,788 | 19.1% | 47.0% |

## Is Acting Worth It? (assumption based)
Assumed: a confirmation prevents 30% of RTOs and an RTO costs about Rs. 144 in shipping. Test period only.

| Rule | Break-even cost per order | Net with Rs. 1 message | Net with Rs. 15 call |
|---|---|---|---|
| Every COD order | Rs. 6.42 | +Rs. 49,024 | -Rs. 77,494 |
| Model | Rs. 8.27 | +Rs. 27,532 | -Rs. 25,500 |

A cheap message to every COD order saves more than using the model. The 30% figure has not been measured.

## Limitations
- Most of the model's ranking power comes from payment mode. Within COD orders, test ROC-AUC is only 0.59, so the gain over simple rules is modest
- About 81 of every 100 flagged orders are not RTO, so a flag should not be used to reject an order
- The effect of confirmation calls is not measured; a controlled pilot is needed
- Courier is assumed to be known at order time
- An RTO result is assumed to be known within 15 days
- November 2026 is incomplete because many orders are still in transit

## Dashboard
![Executive summary](powerbi/screenshots/page1_summary.png)
![Risk analysis](powerbi/screenshots/page2_risk.png)
![City detail](powerbi/screenshots/page3_city.png)

## Streamlit App
**Live app:** https://rto-risk-predictor.streamlit.app/

The app shows a customer's order history, scores a new order and suggests an action from the expected saving (assumption based).

![Customer profile](app/app_screenshot.png)
![Customer charts and order history](app/app_screenshot1.png)
![Risk prediction](app/app_screenshot2.png)

## Tools
Python (Pandas, Matplotlib, SciPy, scikit-learn), MySQL, Excel, Power BI, Streamlit

## Folder Structure
- `data/raw`, `data/cleaned`: original and cleaned files
- `notebooks`: 01 cleaning, 02 EDA, 03 MySQL load, 04 model
- `sql`: table creation and 25 analysis queries
- `excel`: KPI report and pivot chart
- `powerbi`: dashboard and screenshots
- `src`: cleaning script
- `models`: saved model
- `app`: Streamlit app

## How to Run (Windows)
1. `python -m venv .venv`
2. `.\.venv\Scripts\Activate.ps1`
3. `pip install -r requirements.txt`
4. Run `python src/clean.py` to clean the data (or notebook 01), then notebook 02 for the analysis.
5. For SQL: run `sql/01_create_tables.sql` in MySQL, then notebook 03 (it clears and reloads the tables), then `sql/02_analysis_queries.sql`.
6. Run notebook 04 to train the model.
7. `streamlit run app/app.py`