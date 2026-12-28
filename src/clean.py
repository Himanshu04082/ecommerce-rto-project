"""Clean the raw files. Run from the project root: python src/clean.py

Same rules as notebooks/01_data_inspection.ipynb.
"""
from pathlib import Path

import pandas as pd

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT / "data" / "raw"
CLEAN = ROOT / "data" / "cleaned"

PAYMENT = {"cod": "COD", "c.o.d": "COD", "cash on delivery": "COD", "upi": "UPI",
           "card": "Card", "credit card": "Card", "debit card": "Card",
           "net banking": "Net Banking", "netbanking": "Net Banking"}
STATUS = {"delivered": "Delivered", "deliverd": "Delivered",
          "returned": "Returned", "return": "Returned",
          "rto": "RTO", "return to origin": "RTO",
          "cancelled": "Cancelled", "canceled": "Cancelled",
          "in transit": "In Transit"}
CITY = {"Dehli": "Delhi", "Bombay": "Mumbai", "Bangalore": "Bengaluru",
        "Jaipurr": "Jaipur", "Hyderbad": "Hyderabad",
        "Calcutta": "Kolkata", "Lucknw": "Lucknow"}
COURIER = {"delhivery": "Delhivery", "blue dart": "Blue Dart",
           "ecom express": "Ecom Express", "xpressbees": "XpressBees",
           "dtdc": "DTDC"}
CATEGORY = {"fashion": "Fashion", "footwear": "Footwear",
            "electronics": "Electronics", "home & kitchen": "Home & Kitchen",
            "home and kitchen": "Home & Kitchen", "beauty": "Beauty"}
GENDER = {"male": "Male", "m": "Male", "female": "Female", "f": "Female"}


def standardise(column, mapping):
    return column.str.strip().str.lower().map(mapping)


def to_number(column, *remove):
    for text in remove:
        column = column.str.replace(text, "", regex=False)
    return pd.to_numeric(column.str.strip(), errors="coerce")


def parse_dates(column):
    text = column.str.strip()
    result = pd.to_datetime(text, format="%Y-%m-%d", errors="coerce")
    for fmt in ["%d-%m-%Y", "%d/%m/%Y", "%d %b %Y"]:
        result = result.fillna(pd.to_datetime(text, format=fmt, errors="coerce"))
    return result


def clean_orders(df, products):
    df["payment_mode"] = standardise(df["payment_mode"], PAYMENT).fillna("Unknown")
    df["order_status"] = standardise(df["order_status"], STATUS).fillna("Unknown")
    df["ship_city"] = df["ship_city"].str.strip().str.title().replace(CITY)
    df = df.drop_duplicates().reset_index(drop=True)

    df["unit_price"] = to_number(df["unit_price"], "₹")
    df["discount_pct"] = to_number(df["discount_pct"], "%")
    df["order_value"] = to_number(df["order_value"], "Rs.", ",")
    df["quantity"] = to_number(df["quantity"])

    # Repair invalid prices from MRP and discount, then from order value
    bad_price = (df["unit_price"] <= 0) | (df["unit_price"] == 999999)
    mrp = df["product_id"].map(products.set_index("product_id")["mrp"])
    expected = (mrp * (1 - df["discount_pct"] / 100)).round(2)
    fix = bad_price & expected.notna()
    df.loc[fix, "unit_price"] = expected[fix]

    bad_price = (df["unit_price"] <= 0) | (df["unit_price"] == 999999)
    fix = bad_price & df["quantity"].between(1, 5) & df["order_value"].notna()
    df.loc[fix, "unit_price"] = (df["order_value"] / df["quantity"])[fix].round(2)

    # Repair invalid quantities
    good_price = (df["unit_price"] > 0) & (df["unit_price"] != 999999)
    calc_qty = df["order_value"] / df["unit_price"]
    whole = (calc_qty - calc_qty.round()).abs() < 0.01
    fix = (~df["quantity"].between(1, 5) & good_price & whole
           & calc_qty.round().between(1, 5))
    df.loc[fix, "quantity"] = calc_qty[fix].round().astype(int)
    df["quantity"] = df["quantity"].where(df["quantity"].between(1, 5))
    df["order_value"] = df["order_value"].fillna(
        (df["unit_price"] * df["quantity"]).round(2))

    # Dates
    df["order_date"] = parse_dates(df["order_date"])
    df["delivery_date"] = parse_dates(df["delivery_date"])
    wrong = df["delivery_date"] < df["order_date"]
    df["delivery_date_invalid"] = wrong
    df.loc[wrong, "delivery_date"] = pd.NaT

    # Remaining columns
    df["courier_partner"] = standardise(df["courier_partner"], COURIER).fillna("Unknown")
    df["sales_channel"] = df["sales_channel"].str.strip().str.title()
    lookup = df.dropna(subset=["ship_state"]).drop_duplicates("ship_city")
    df["ship_state"] = df["ship_state"].fillna(
        df["ship_city"].map(lookup.set_index("ship_city")["ship_state"]))
    df["pincode"] = df["pincode"].where(
        df["pincode"].str.fullmatch(r"[1-9]\d{5}", na=False))
    for col in ["forward_shipping_cost", "return_shipping_cost"]:
        df[col] = to_number(df[col])
    cancelled = ((df["order_status"] == "Cancelled")
                 & df["forward_shipping_cost"].isna())
    df.loc[cancelled, "forward_shipping_cost"] = 0
    return df


def main():
    CLEAN.mkdir(parents=True, exist_ok=True)

    products = pd.read_csv(RAW / "products_raw.csv")
    orders = pd.read_csv(RAW / "orders_raw.csv", dtype=str, encoding="utf-8")
    orders = clean_orders(orders, products)

    products["category"] = standardise(products["category"], CATEGORY)

    customers = pd.read_csv(RAW / "customers_raw.csv", dtype=str)
    customers["gender"] = standardise(customers["gender"], GENDER).fillna("Unknown")
    age = pd.to_numeric(customers["age"], errors="coerce")
    customers["age"] = age.where(age.between(18, 70))
    customers["signup_date"] = parse_dates(customers["signup_date"])

    # Checks before saving
    assert orders["order_id"].is_unique, "Duplicate order_id"
    assert orders["quantity"].dropna().between(1, 5).all(), "Invalid quantity"
    assert (orders["order_status"] != "Unknown").all(), "Unmapped order status"
    assert products["category"].notna().all(), "Unmapped category"

    orders.to_csv(CLEAN / "orders_clean.csv", index=False)
    products.to_csv(CLEAN / "products_clean.csv", index=False)
    customers.to_csv(CLEAN / "customers_clean.csv", index=False)
    print(f"Saved {len(orders)} orders, {len(products)} products, "
          f"{len(customers)} customers")


if __name__ == "__main__":
    main()