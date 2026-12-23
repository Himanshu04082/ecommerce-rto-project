# E-commerce RTO and Returns Analysis

**Note:** This project uses synthetic data. Findings show the analysis method, not real market behaviour.

## Business Problem
RTO (Return to Origin) orders create shipping costs without revenue. This project finds where RTO and returns are high.

## Key Findings
- 105,000 unique orders after cleaning. RTO rate is 7.55%.
- COD RTO rate is 14.62%, against about 1.8% for prepaid modes.
- COD accounts for 86.21% of known RTO shipping loss (total Rs. 10,73,978).
- DTDC has the highest COD RTO rate in all three city tiers.
- Footwear and Fashion return rates are about 15%, against about 8% for other categories.

## Assumptions
- Valid quantity is 1 to 5 and valid age is 18 to 70.
- City tiers were defined for this analysis.

## Tools
Python, Pandas, Matplotlib, SciPy, Jupyter Notebook

## Folder Structure
- `data/raw`: original messy files
- `data/cleaned`: cleaned files
- `notebooks`: data cleaning and EDA

## How to Run
1. `python -m venv .venv`
2. `.\.venv\Scripts\Activate.ps1`
3. `pip install -r requirements.txt`
4. Run notebook 01 (cleaning), then 02 (EDA).

## Next Steps
SQL, Excel, Power BI, machine learning model and Streamlit app.